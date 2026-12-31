import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:homizi/core/format/inr.dart';
import 'package:homizi/core/l10n/translate.dart';
import 'package:homizi/core/widgets/homizi_back.dart';
import 'package:homizi/features/browse/browse_place.dart';
import 'package:homizi/features/shared_home/domain/occupancy.dart';
import 'package:homizi/features/shared_home/shared_home_paths.dart';
import 'package:homizi/features/shared_home/shared_home_providers.dart';
import 'package:homizi/ui/design/hz.dart';
import 'package:homizi/ui/design/hz_audit_flatmate.dart';

/// Which design the search screen follows.
enum OccupancyEntry {
  /// "Smart occupancy matching: Search a home".
  occupancy,

  /// "Find your roomie: share an existing home".
  roomie,
}

/// Search a home by actual room availability, or set roomie preferences
/// for a shared home. Both save one [OccupancyNeed].
class OccupancySearchScreen extends ConsumerStatefulWidget {
  const OccupancySearchScreen({
    super.key,
    this.entry = OccupancyEntry.occupancy,
    this.group = false,
  });

  final OccupancyEntry entry;

  /// Opens on "We are a group".
  final bool group;

  @override
  ConsumerState<OccupancySearchScreen> createState() =>
      _OccupancySearchScreenState();
}

class _OccupancySearchScreenState extends ConsumerState<OccupancySearchScreen> {
  late OccupancyNeed _need;
  var _touched = false;
  String? _note;

  bool get _roomie => widget.entry == OccupancyEntry.roomie;

  /// The canvas budget steps, my share a month.
  static const _budgets = [
    ('Under ₹10k', 0, 10000),
    ('₹10k – ₹16k', 10000, 16000),
    ('₹16k – ₹22k', 16000, 22000),
    ('₹22k+', 22000, 200000),
  ];

  @override
  void initState() {
    super.initState();
    _need = ref.read(occupancyNeedProvider);
    if (widget.group) {
      _need = _need.copyWith(mode: JoinMode.group);
    }
  }

  void _edit(OccupancyNeed next) {
    setState(() {
      _need = next;
      _touched = true;
      _note = null;
    });
  }

  Future<void> _find() async {
    // The canvas has no area box: until the seeker saves once, the area is
    // their own city instead of the starting value.
    final city = ref.read(feedCityProvider).trim();
    final need = !_need.saved && city.isNotEmpty
        ? _need.copyWith(locality: city)
        : _need;
    final problem = need.problem;
    if (problem != null) {
      setState(() => _note = problem);
      return;
    }
    await ref.read(occupancyNeedProvider.notifier).save(need);
    if (!mounted) {
      return;
    }
    await context.push(
      SharedHomePaths.results(entry: _roomie ? 'roomie' : 'occupancy'),
    );
  }

  Future<void> _pickDate() async {
    final now = DateTime.now();
    final first = DateTime(now.year, now.month, now.day);
    final current = _need.moveIn;
    final picked = await showDatePicker(
      context: context,
      initialDate: current != null && !current.isBefore(first)
          ? current
          : first,
      firstDate: first,
      lastDate: DateTime(now.year + 2),
    );
    if (picked != null) {
      _edit(_need.copyWith(moveIn: picked));
    }
  }

  /// Homes whose free rooms fit and whose share is inside the budget.
  int _matches(List<SharedHome> homes) {
    var n = 0;
    for (final home in homes) {
      final price = home.placeInr;
      final inBudget =
          price <= 0 ||
          (price >= _need.budgetMinInr && price <= _need.budgetMaxInr);
      if (inBudget && fitFor(home, _need).fits) {
        n++;
      }
    }
    return n;
  }

  @override
  Widget build(BuildContext context) {
    ref.listen(occupancyNeedProvider, (previous, next) {
      if (!_touched && next.saved) {
        setState(() => _need = next);
      }
    });
    final homes = ref.watch(sharedHomesProvider).homes;
    final n = _matches(homes);
    return FmPage(
      scaffoldKey: Key(_roomie ? 'roomie-search-screen' : 'occ-search-screen'),
      title: FmTitleBar(
        plain: 'Find your',
        italic: 'roomie',
        subtitle: 'Find a spot in a shared home',
        onBack: () => HomiziBackButton.leave(context),
      ),
      bottom: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _MatchBar(
            count: n,
            total: homes.length,
            summary: _summary(),
          ),
          const SizedBox(height: 12),
          FmCta(
            buttonKey: Key(_roomie ? 'roomie-find' : 'occ-find'),
            label: n > 0 ? 'See $n homes' : 'See homes',
            onPressed: () => unawaited(_find()),
          ),
        ],
      ),
      body: ListView(
        key: const Key('occ-search-list'),
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
        children: [
          Text(
            homiziText(
              context,
              'Find the right home based on actual room availability, not just BHK.',
            ),
            style: const TextStyle(fontSize: 13.5, color: Hz.muted),
          ),
          const SizedBox(height: 16),
          FmOption(
            titleKey: const Key('occ-mode-individual'),
            art: 'share_single',
            title: 'I need a room',
            line: 'A room in a shared home',
            selected: _need.mode == JoinMode.individual,
            onTap: () => _edit(_need.copyWith(mode: JoinMode.individual)),
          ),
          const SizedBox(height: 10),
          FmOption(
            titleKey: const Key('occ-mode-group'),
            art: 'role_flatmate',
            title: 'We are a group',
            line: 'Rooms for me and friends',
            selected: _need.mode == JoinMode.group,
            onTap: () => _edit(_need.copyWith(mode: JoinMode.group)),
          ),
          if (_need.mode == JoinMode.group) ...[
            const SizedBox(height: 10),
            _groupStepper(),
          ],
          const SizedBox(height: 20),
          const FmLegend('Desired occupancy'),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final (option, label, art) in const [
                (DesiredOccupancy.single, 'Single', 'share_single'),
                (DesiredOccupancy.double, 'Double', 'share_double'),
                (DesiredOccupancy.flexible, 'Any', 'share_four'),
              ])
                FmChip(
                  chipKey: Key('occ-occupancy-${option.wire}'),
                  label: label,
                  art: art,
                  selected: _need.occupancy == option,
                  onTap: () => _edit(_need.copyWith(occupancy: option)),
                ),
            ],
          ),
          const SizedBox(height: 16),
          const FmLegend('Budget, my share per month'),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (var i = 0; i < _budgets.length; i++)
                FmChip(
                  chipKey: Key('occ-budget-$i'),
                  label: _budgets[i].$1,
                  selected:
                      _need.budgetMinInr == _budgets[i].$2 &&
                      _need.budgetMaxInr == _budgets[i].$3,
                  onTap: () => _edit(
                    _need.copyWith(
                      budgetMinInr: _budgets[i].$2,
                      budgetMaxInr: _budgets[i].$3,
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 16),
          const FmLegend('Food preference'),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final (wire, label, art) in const [
                ('veg', 'Veg', 'food_veg'),
                ('non_veg', 'Non-veg OK', 'food_non_veg'),
                ('eggetarian', 'Eggs OK', 'food_egg'),
              ])
                FmChip(
                  chipKey: Key('occ-food-$wire'),
                  label: label,
                  art: art,
                  selected: _need.food == wire,
                  onTap: () => _edit(
                    _need.copyWith(food: _need.food == wire ? 'any' : wire),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 16),
          const FmLegend('Housemate gender'),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              FmChip(
                chipKey: const Key('occ-gender-female'),
                label: 'Women',
                art: 'live_women',
                selected: _need.housemateGender == 'female',
                onTap: () => _edit(_need.copyWith(housemateGender: 'female')),
              ),
              FmChip(
                chipKey: const Key('occ-gender-male'),
                label: 'Men',
                art: 'live_men',
                selected: _need.housemateGender == 'male',
                onTap: () => _edit(_need.copyWith(housemateGender: 'male')),
              ),
              const FmChip(
                chipKey: Key('occ-gender-any'),
                label: 'Any',
                art: 'live_any',
                selected: false,
                onTap: null,
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            homiziText(context, 'Mixed homes are not offered on HOMIZI.'),
            style: const TextStyle(fontSize: 12, color: Hz.muted),
          ),
          const SizedBox(height: 16),
          _moveIn(),
          if (_note != null) ...[
            const SizedBox(height: 10),
            Text(
              homiziText(context, _note!),
              key: const Key('occ-note'),
              style: const TextStyle(color: Hz.danger),
            ),
          ],
        ],
      ),
    );
  }

  String _summary() {
    final budget = [
      for (final b in _budgets)
        if (_need.budgetMinInr == b.$2 && _need.budgetMaxInr == b.$3)
          b.$1.replaceAll(' ', ''),
    ];
    return [
      if (_need.mode == JoinMode.group)
        'Group of ${_need.groupSize}'
      else
        'Just me',
      switch (_need.occupancy) {
        DesiredOccupancy.single => 'Single',
        DesiredOccupancy.double => 'Double',
        DesiredOccupancy.flexible => 'Any room',
      },
      if (budget.isNotEmpty)
        budget.first
      else
        budgetLine(_need),
      if (_need.housemateGender == 'female') 'Women',
      if (_need.housemateGender == 'male') 'Men',
    ].join(' · ');
  }

  Widget _groupStepper() {
    Widget step(String key, String label, VoidCallback? onTap) => Semantics(
      button: true,
      label: homiziText(context, label),
      excludeSemantics: true,
      child: GestureDetector(
        key: Key(key),
        onTap: onTap,
        child: Container(
          width: 32,
          height: 32,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: Colors.white,
            border: Border.all(color: const Color(0xFFE7DCD3), width: 1.5),
          ),
          child: Text(
            key.endsWith('minus') ? '−' : '+',
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w700,
              color: onTap == null ? Hz.line : Hz.ink,
            ),
          ),
        ),
      ),
    );
    return Container(
      key: const Key('occ-group'),
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
      decoration: BoxDecoration(
        color: const Color(0xFFFFFBF8),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: const Color(0xFFF2B79F), width: 1.5),
      ),
      child: Row(
        children: [
          Expanded(
            child: Text(
              homiziText(context, 'How many of you?'),
              style: const TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: Hz.ink,
              ),
            ),
          ),
          step(
            'occ-group-minus',
            'Fewer people',
            _need.groupSize > 2
                ? () => _edit(_need.copyWith(groupSize: _need.groupSize - 1))
                : null,
          ),
          SizedBox(
            width: 30,
            child: Text(
              '${_need.groupSize}',
              key: const Key('occ-group-size'),
              textAlign: TextAlign.center,
              style: Hz.display.copyWith(fontSize: 16),
            ),
          ),
          step(
            'occ-group-plus',
            'More people',
            _need.groupSize < 6
                ? () => _edit(_need.copyWith(groupSize: _need.groupSize + 1))
                : null,
          ),
        ],
      ),
    );
  }

  Widget _moveIn() {
    final date = _need.moveIn;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const FmLegend('Move-in date'),
        GestureDetector(
          key: const Key('occ-move-in'),
          onTap: _pickDate,
          child: Container(
            height: 50,
            padding: const EdgeInsets.symmetric(horizontal: 14),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: Hz.line, width: 1.5),
            ),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    date == null
                        ? homiziText(context, 'Pick a date')
                        : formatMoveIn(date),
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w500,
                      color: date == null ? Hz.muted : Hz.ink,
                    ),
                  ),
                ),
                const Icon(
                  Icons.calendar_month_outlined,
                  size: 20,
                  color: Hz.ink,
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

/// The live "N homes match" card with its fill bar.
class _MatchBar extends StatelessWidget {
  const _MatchBar({
    required this.count,
    required this.total,
    required this.summary,
  });

  final int count;
  final int total;
  final String summary;

  @override
  Widget build(BuildContext context) {
    final pct = total == 0 ? 0.0 : (count / total).clamp(0.0, 1.0);
    return Column(
      key: const Key('occ-match-bar'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Container(
          padding: const EdgeInsets.fromLTRB(14, 10, 14, 10),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: const Color(0xFFF1E3D8)),
            boxShadow: const [
              BoxShadow(
                color: Color(0x12172033),
                blurRadius: 24,
                offset: Offset(0, 10),
              ),
            ],
          ),
          child: Row(
            children: [
              for (final art in const ['bhk_3', 'home_room', 'home_shared_room'])
                Padding(
                  padding: const EdgeInsets.only(right: 4),
                  child: Container(
                    width: 34,
                    height: 34,
                    padding: const EdgeInsets.all(3),
                    decoration: BoxDecoration(
                      color: const Color(0xFFFFF1EB),
                      shape: BoxShape.circle,
                      border: Border.all(color: const Color(0xFFF2B79F)),
                    ),
                    child: FmArt(art, size: 26),
                  ),
                ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text.rich(
                      TextSpan(
                        children: [
                          TextSpan(
                            text: '$count ',
                            style: Hz.display.copyWith(fontSize: 16),
                          ),
                          TextSpan(text: homiziText(context, 'homes match')),
                        ],
                      ),
                      key: const Key('occ-match-count'),
                      style: const TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        color: Hz.ink,
                      ),
                    ),
                    Text(
                      summary,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontSize: 11.5, color: Hz.muted),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 10),
        ClipRRect(
          borderRadius: BorderRadius.circular(99),
          child: SizedBox(
            height: 4,
            child: Stack(
              children: [
                const Positioned.fill(
                  child: ColoredBox(color: Color(0xFFF3E5DB)),
                ),
                FractionallySizedBox(
                  widthFactor: pct,
                  heightFactor: 1,
                  child: const ColoredBox(color: Hz.orange),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

/// "₹10,000 – ₹20,000".
String budgetLine(OccupancyNeed need) =>
    '${formatInr(need.budgetMinInr)} – ${formatInr(need.budgetMaxInr)}';
