import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:homizi/core/l10n/translate.dart';
import 'package:homizi/core/location/city_locality_field.dart';
import 'package:homizi/core/routing/route_paths.dart';
import 'package:homizi/core/theme/homizi_colors.dart';
import 'package:homizi/features/account/live_account_sync.dart';
import 'package:homizi/features/fit/fit_providers.dart';
import 'package:homizi/features/priorities/priorities_screen.dart';
import 'package:homizi/features/priorities/priority_canvas.dart';
import 'package:homizi/features/roommates/finder/finder_controller.dart';
import 'package:homizi/features/roommates/finder/flatmate_wants_sync.dart';
import 'package:homizi/features/roommates/finder/roommate_ask.dart';
import 'package:homizi/features/roommates/finder/roommate_finder_screen.dart';
import 'package:homizi/ui/design/hz.dart';
import 'package:homizi/ui/design/hz_final_priorities.dart';
import 'package:homizi/ui/design/hz_signup.dart';
import 'package:homizi/ui/kit/homizi_loader.dart';
import 'package:homizi/ui/kit/homizi_sheet.dart';

/// Rank your flatmate priorities: the canvas rank page (Priorities.dc.html,
/// Tenant 13) with flatmate factors. Each row is ranked, Must or Flexible,
/// and opens its answer. Saving writes the same data the finder always
/// saved (the roommate brief, role_tenant_flatmate_wants and the flatmate
/// match_preferences), refreshes every flatmate %, then opens the canvas
/// "Priorities saved" page.
class RoommatePrioritiesScreen extends ConsumerStatefulWidget {
  const RoommatePrioritiesScreen({super.key});

  @override
  ConsumerState<RoommatePrioritiesScreen> createState() =>
      _RoommatePrioritiesScreenState();
}

/// Space the fixed back button takes above the page content.
const _backSpace = 62.0;

class _RoommatePrioritiesScreenState
    extends ConsumerState<RoommatePrioritiesScreen> {
  RoommateAsk? _base;
  RoommateAsk? _draft;
  var _busy = false;

  @override
  void initState() {
    super.initState();
    final current = ref.read(finderProvider).ask;
    if (roommatePostTestsSkipPrompt()) {
      _take(current);
      return;
    }
    Future.microtask(() async {
      RoommateAsk? saved;
      try {
        saved = await RoommateAskStore.read();
      } on Object {
        saved = null;
      }
      if (!mounted) {
        return;
      }
      setState(() => _take(saved ?? current));
    });
  }

  void _take(RoommateAsk ask) {
    _base = ask;
    _draft = ask.want ?? blankWant(ask);
  }

  void _update(RoommateAsk next) => setState(() => _draft = next);

  void _back() {
    final router = GoRouter.of(context);
    if (router.canPop()) {
      router.pop();
    } else {
      router.go(RoutePaths.roommate);
    }
  }

  @override
  Widget build(BuildContext context) {
    final draft = _draft;
    return RepaintBoundary(
      key: const Key('roommate-priorities-shot'),
      child: Scaffold(
        key: const Key('roommate-priorities-screen'),
        backgroundColor: Colors.white,
        body: SafeArea(
          bottom: false,
          child: Stack(
            children: [
              Positioned.fill(
                child: draft == null
                    ? const Padding(
                        padding: EdgeInsets.only(top: _backSpace),
                        child: Center(
                          child: HomiziLoader(
                            size: 56,
                            label: 'Loading your priorities',
                          ),
                        ),
                      )
                    : _page(draft),
              ),
              Positioned(
                left: 20,
                top: 18,
                child: Tooltip(
                  message: homiziText(context, 'Back'),
                  child: HzBackButton(
                    key: const Key('roommate-wants-back'),
                    onPressed: _back,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _page(RoommateAsk draft) {
    final ranked = draft.active;
    final must = ranked.where(draft.isMust).length;
    final hidden = [
      for (final id in RoommateAsk.wantOrder)
        if (!draft.includes(id)) id,
    ];
    return Column(
      children: [
        Expanded(
          child: ReorderableListView(
            key: const Key('roommate-requirements-list'),
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
            buildDefaultDragHandles: false,
            header: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                PriorityHero(
                  lead: 'What matters in a ',
                  word: 'flatmate',
                  body:
                      'Rank them. Every flatmate gets a match score from this.',
                  tags: [
                    for (final id in ranked.take(3))
                      roommateAskShort(draft, id),
                  ],
                ),
                const PriorityDragHint(subject: 'flatmate'),
              ],
            ),
            onReorderItem: (from, to) => _update(draft.moved(from, to)),
            footer: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (ranked.isNotEmpty)
                  PriorityTally(must: must, flexible: ranked.length - must),
                if (hidden.isNotEmpty) ...[
                  const SizedBox(height: 12),
                  PriorityAddMoreButton(
                    onPressed: () => unawaited(_add(draft, hidden)),
                  ),
                ],
              ],
            ),
            children: [
              for (var i = 0; i < ranked.length; i++)
                PriRankRow(
                  key: ValueKey(ranked[i].name),
                  wire: 'ask-${ranked[i].name}',
                  index: i,
                  weight: priorityWeightShare(i),
                  art: roommateAskArt(draft, ranked[i]),
                  title: roommateAskTitle(ranked[i]),
                  line: roommateAskValue(draft, ranked[i]),
                  must: draft.isMust(ranked[i]),
                  onMust: (value) {
                    if (value != draft.isMust(ranked[i])) {
                      _update(draft.toggled(ranked[i]));
                    }
                  },
                  onTap: () => unawaited(_edit(draft, ranked[i])),
                ),
            ],
          ),
        ),
        Padding(
          padding: EdgeInsets.fromLTRB(
            20,
            10,
            20,
            16 + MediaQuery.paddingOf(context).bottom,
          ),
          child: HzSignupButton(
            buttonKey: const Key('roommate-requirements-save'),
            label: 'Save my priorities',
            busy: _busy,
            onPressed: () => unawaited(_save(draft)),
          ),
        ),
      ],
    );
  }

  Future<void> _add(RoommateAsk draft, List<RoommateAskId> hidden) async {
    final picked = await showHomiziSheet<RoommateAskId>(
      context: context,
      backgroundColor: HomiziColors.white,
      builder: (context) => PriorityAddSheet(
        rows: [
          for (final id in hidden)
            (
              key: 'roommate-add-${id.name}',
              art: roommateAskArt(draft, id),
              title: roommateAskTitle(id),
              line: roommateAskValue(draft, id),
              value: id,
            ),
        ],
      ),
    );
    if (picked != null && mounted) {
      _update(draft.added(picked));
    }
  }

  Future<void> _edit(RoommateAsk draft, RoommateAskId id) async {
    final next = await showHomiziSheet<RoommateAsk>(
      context: context,
      isScrollControlled: true,
      backgroundColor: HomiziColors.white,
      builder: (context) => _AskEditSheet(
        value: draft,
        id: id,
        canRemove: draft.order.length > 3,
      ),
    );
    if (next != null && mounted) {
      _update(next);
    }
  }

  Future<void> _save(RoommateAsk want) async {
    setState(() => _busy = true);
    final base = _base ?? ref.read(finderProvider).ask;
    final ask = base.copyWith(want: want);
    ref.read(finderProvider.notifier).saveAsk(ask);
    await LiveAccountSync.roommateBrief(ask.toJson());
    // role_tenant_flatmate_wants + match_preferences (flatmate): what
    // flatmate_fit reads. Refetch every flatmate % afterwards.
    final saved = await FlatmateWantsSync.save(want);
    if (!mounted) {
      return;
    }
    setState(() => _busy = false);
    if (!saved && FlatmateWantsSync.signedIn) {
      // Never show "Priorities saved" for priorities that were not.
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            homiziText(
              context,
              'Your priorities were not saved. Check the connection and try again.',
            ),
          ),
        ),
      );
      return;
    }
    _base = ask;
    refreshFits(ref.read(fitEpochProvider.notifier));
    unawaited(context.push(RoutePaths.roommateSaved));
  }
}

class _AskEditSheet extends StatefulWidget {
  const _AskEditSheet({
    required this.value,
    required this.id,
    required this.canRemove,
  });

  final RoommateAsk value;
  final RoommateAskId id;
  final bool canRemove;

  @override
  State<_AskEditSheet> createState() => _AskEditSheetState();
}

class _AskEditSheetState extends State<_AskEditSheet> {
  late RoommateAsk _value = widget.value;
  late final TextEditingController _min = TextEditingController(
    text: '${widget.value.budgetMin}',
  );
  late final TextEditingController _max = TextEditingController(
    text: '${widget.value.budgetMax}',
  );
  late final TextEditingController _ageMin = TextEditingController(
    text: '${widget.value.ageMin}',
  );
  late final TextEditingController _ageMax = TextEditingController(
    text: '${widget.value.ageMax}',
  );
  late final TextEditingController _home = TextEditingController(
    text: widget.value.hometown,
  );
  String? _problem;

  @override
  void dispose() {
    _min.dispose();
    _max.dispose();
    _ageMin.dispose();
    _ageMax.dispose();
    _home.dispose();
    super.dispose();
  }

  void _done() {
    var next = _value;
    if (widget.id == RoommateAskId.city) {
      if (_value.city.trim().isEmpty) {
        setState(() => _problem = 'Choose a city from the suggestions.');
        return;
      }
      next = _value;
    }
    if (widget.id == RoommateAskId.budget) {
      final low = int.tryParse(_min.text.trim());
      final high = int.tryParse(_max.text.trim());
      if (low == null || high == null || low < 1000 || high < low) {
        setState(
          () => _problem =
              'Enter a monthly budget, with the top at least the bottom.',
        );
        return;
      }
      next = next.copyWith(budgetMin: low, budgetMax: high);
    }
    if (widget.id == RoommateAskId.age) {
      final low = int.tryParse(_ageMin.text.trim());
      final high = int.tryParse(_ageMax.text.trim());
      if (low == null || high == null || low < 18 || high < low || high > 80) {
        setState(() => _problem = 'Use an age range from 18 upward.');
        return;
      }
      next = next.copyWith(ageMin: low, ageMax: high);
    }
    if (widget.id == RoommateAskId.hometown) {
      next = next.copyWith(hometown: _home.text.trim());
    }
    Navigator.of(context).pop(next);
  }

  @override
  Widget build(BuildContext context) {
    final id = widget.id;
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: SafeArea(
        child: SingleChildScrollView(
          key: const Key('roommate-ask-sheet'),
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                children: [
                  PriArt(roommateAskArt(_value, id), width: 42, height: 38),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      homiziText(context, roommateAskTitle(id)),
                      style: Hz.display.copyWith(fontSize: 18),
                    ),
                  ),
                ],
              ),
              if (roommateAskNote(id) != null) ...[
                const SizedBox(height: 6),
                Text(
                  homiziText(context, roommateAskNote(id)!),
                  style: const TextStyle(color: HomiziColors.inkSoft),
                ),
              ],
              const SizedBox(height: 12),
              ..._fields(id),
              if (_problem != null) ...[
                const SizedBox(height: 8),
                Text(
                  homiziText(context, _problem!),
                  style: const TextStyle(color: HomiziColors.error),
                ),
              ],
              const SizedBox(height: 16),
              HzSignupButton(
                buttonKey: const Key('roommate-ask-done'),
                label: 'Done',
                onPressed: _done,
              ),
              if (widget.canRemove)
                TextButton(
                  key: const Key('roommate-ask-remove'),
                  onPressed: () =>
                      Navigator.of(context).pop(_value.removed(id)),
                  child: Text(
                    homiziText(context, 'Remove from my priorities'),
                    style: const TextStyle(color: HomiziColors.inkSoft),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  List<Widget> _fields(RoommateAskId id) {
    if (id == RoommateAskId.city) {
      final pins = _value.pins.isNotEmpty
          ? _value.pins
          : [for (final name in _value.localityList) RoommatePin(name: name)];
      return [
        CityLocalityField(
          cityKey: const Key('roommate-ask-city'),
          localityKey: const Key('roommate-ask-localities'),
          addKey: const Key('roommate-ask-add-locality'),
          city: _value.city,
          localities: [
            for (final pin in pins)
              PickedPlace(
                label: pin.name,
                latitude: pin.latitude,
                longitude: pin.longitude,
              ),
          ],
          onChanged: (selection) {
            final names = [
              for (final place in selection.localities) place.label,
            ];
            setState(() {
              _value = _value.copyWith(
                city: selection.city,
                localities: names.join(', '),
                pins: [
                  for (final place in selection.localities)
                    RoommatePin(
                      name: place.label,
                      latitude: place.latitude,
                      longitude: place.longitude,
                    ),
                ],
              );
              _problem = null;
            });
          },
        ),
      ];
    }
    if (id == RoommateAskId.budget) {
      return [
        _money(_min, 'From (₹ / month)'),
        const SizedBox(height: 12),
        _money(_max, 'To (₹ / month)'),
      ];
    }
    if (id == RoommateAskId.age) {
      return [
        _money(_ageMin, 'From age'),
        const SizedBox(height: 12),
        _money(_ageMax, 'To age'),
      ];
    }
    if (id == RoommateAskId.hometown) {
      return [
        TextField(
          controller: _home,
          decoration: InputDecoration(
            labelText: homiziText(context, 'Hometown or region'),
          ),
        ),
      ];
    }
    if (id == RoommateAskId.moveIn) {
      return [
        ListTile(
          contentPadding: EdgeInsets.zero,
          leading: const PriArt('fee_days', width: 36, height: 32),
          title: Text(homiziText(context, 'Move in from')),
          subtitle: Text(roommateAskValue(_value, id)),
          onTap: () async {
            final now = DateTime.now();
            final first = DateTime(now.year, now.month, now.day);
            final current = _value.moveIn.isBefore(first)
                ? first
                : _value.moveIn;
            final picked = await showDatePicker(
              context: context,
              initialDate: DateTime(current.year, current.month, current.day),
              firstDate: first,
              lastDate: first.add(const Duration(days: 365)),
            );
            if (picked != null && mounted) {
              setState(
                () => _value = _value.copyWith(
                  moveYear: picked.year,
                  moveMonth: picked.month,
                  moveDay: picked.day,
                ),
              );
            }
          },
        ),
      ];
    }
    final options = roommateAskOptions(id);
    if (options.isEmpty) {
      return const [SizedBox.shrink()];
    }
    final multi = id == RoommateAskId.languages || id == RoommateAskId.hobbies;
    return [
      Wrap(
        spacing: 8,
        runSpacing: 8,
        children: [
          for (final entry in options.entries)
            _ArtTile(
              tileKey: Key('roommate-ask-option-${entry.key}'),
              art: roommateAskArt(_pick(id, entry.key, false), id),
              label: entry.value,
              selected: multi
                  ? (id == RoommateAskId.languages
                        ? _value.languages.contains(entry.key)
                        : _value.hobbies.contains(entry.key))
                  : _selected(id) == entry.key,
              onTap: () => setState(() => _value = _pick(id, entry.key, multi)),
            ),
        ],
      ),
    ];
  }

  Widget _money(TextEditingController controller, String label) {
    return TextField(
      controller: controller,
      keyboardType: TextInputType.number,
      inputFormatters: [FilteringTextInputFormatter.digitsOnly],
      decoration: InputDecoration(labelText: homiziText(context, label)),
    );
  }

  String _selected(RoommateAskId id) {
    return switch (id) {
      RoommateAskId.gender => _value.gender,
      RoommateAskId.occupation => _value.occupation,
      RoommateAskId.schedule => _value.schedule,
      RoommateAskId.food => _value.food,
      RoommateAskId.cooking => _value.cooking,
      RoommateAskId.smoking => _value.smoking,
      RoommateAskId.drinking => _value.drinking,
      RoommateAskId.sleep => _value.sleep,
      RoommateAskId.cleanliness => '${_value.cleanliness}',
      RoommateAskId.guests => _value.guests,
      RoommateAskId.noise => _value.noise,
      RoommateAskId.pets => _value.pets,
      RoommateAskId.faith => _value.faith,
      RoommateAskId.chores => _value.chores,
      RoommateAskId.utilities => _value.utilities,
      RoommateAskId.room => _value.room,
      RoommateAskId.furnishing => _value.furnishing,
      RoommateAskId.lookingFor => _value.lookingFor,
      RoommateAskId.lease => '${_value.leaseMonths}',
      _ => '',
    };
  }

  RoommateAsk _pick(RoommateAskId id, String value, bool multi) {
    if (id == RoommateAskId.languages) {
      final next = [..._value.languages];
      next.contains(value) ? next.remove(value) : next.add(value);
      return _value.copyWith(languages: next);
    }
    if (id == RoommateAskId.hobbies) {
      final next = [..._value.hobbies];
      next.contains(value) ? next.remove(value) : next.add(value);
      return _value.copyWith(hobbies: next);
    }
    return switch (id) {
      RoommateAskId.gender => _value.copyWith(gender: value),
      RoommateAskId.occupation => _value.copyWith(occupation: value),
      RoommateAskId.schedule => _value.copyWith(schedule: value),
      RoommateAskId.food => _value.copyWith(food: value),
      RoommateAskId.cooking => _value.copyWith(cooking: value),
      RoommateAskId.smoking => _value.copyWith(smoking: value),
      RoommateAskId.drinking => _value.copyWith(drinking: value),
      RoommateAskId.sleep => _value.copyWith(sleep: value),
      RoommateAskId.cleanliness => _value.copyWith(
        cleanliness: int.tryParse(value) ?? _value.cleanliness,
      ),
      RoommateAskId.guests => _value.copyWith(guests: value),
      RoommateAskId.noise => _value.copyWith(noise: value),
      RoommateAskId.pets => _value.copyWith(pets: value),
      RoommateAskId.faith => _value.copyWith(faith: value),
      RoommateAskId.chores => _value.copyWith(chores: value),
      RoommateAskId.utilities => _value.copyWith(utilities: value),
      RoommateAskId.room => _value.copyWith(room: value),
      RoommateAskId.furnishing => _value.copyWith(furnishing: value),
      RoommateAskId.lookingFor => _value.copyWith(lookingFor: value),
      RoommateAskId.lease => _value.copyWith(
        leaseMonths: int.tryParse(value) ?? _value.leaseMonths,
      ),
      _ => _value,
    };
  }
}

class _ArtTile extends StatelessWidget {
  const _ArtTile({
    required this.tileKey,
    required this.art,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final Key tileKey;
  final String art;
  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: selected ? const Color(0xFFFFF1EB) : const Color(0xFFF7F4F1),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(
          color: selected ? Hz.accent : Colors.transparent,
          width: 1.5,
        ),
      ),
      child: InkWell(
        key: tileKey,
        borderRadius: BorderRadius.circular(16),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(8, 8, 12, 8),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              PriArt(art, width: 30, height: 28),
              const SizedBox(width: 8),
              Text(
                homiziText(context, label),
                style: const TextStyle(
                  fontFamily: 'Inter',
                  fontSize: 13.5,
                  fontWeight: FontWeight.w600,
                  color: Hz.ink,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
