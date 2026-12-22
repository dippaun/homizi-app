import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:homizi/core/format/inr.dart';
import 'package:homizi/core/ids/local_id.dart';
import 'package:homizi/core/l10n/translate.dart';
import 'package:homizi/core/location/location_models.dart';
import 'package:homizi/core/location/place_autocomplete_field.dart';
import 'package:homizi/core/theme/homizi_colors.dart';
import 'package:homizi/core/widgets/homizi_back.dart';
import 'package:homizi/features/payments/domain/payment_rules.dart';
import 'package:homizi/features/payments/payment_gateway.dart';
import 'package:homizi/features/tools/domain/smart_split.dart';
import 'package:homizi/features/tools/domain/tool_records.dart';
import 'package:homizi/features/tools/rent_split/rent_split_repository.dart';
import 'package:homizi/ui/design/hz.dart';
import 'package:homizi/ui/kit/kit.dart';

/// Seed localities for the picker. Any place can be typed.
const splitSeedLocalities = <String>[
  'Andheri East, Mumbai',
  'Powai, Mumbai',
  'Koramangala, Bengaluru',
  'HSR Layout, Bengaluru',
  'Indiranagar, Bengaluru',
  'Baner, Pune',
  'Viman Nagar, Pune',
  'Gachibowli, Hyderabad',
  'Velachery, Chennai',
  'Sector 62, Noida',
];

enum SplitStep { setup, rooms, result, review, done }

/// Smart Rent Split: property → rooms & occupancy → result → review & agree
/// → confirmation. Works on the device; the server copy is optional.
class SplitScreen extends ConsumerStatefulWidget {
  const SplitScreen({
    super.key,
    this.roommates = const [],
    this.initialBhk,
    this.initialLocality,
    this.initialRentInr,
  });

  /// First names to prefill, e.g. from a mutual-interest roommate list.
  final List<String> roommates;

  /// Prefill from a shared home, e.g. `3 BHK`, `Andheri East, Mumbai`.
  final String? initialBhk;
  final String? initialLocality;
  final int? initialRentInr;

  @override
  ConsumerState<SplitScreen> createState() => _SplitScreenState();
}

class _SplitScreenState extends ConsumerState<SplitScreen> {
  SplitStep _step = SplitStep.setup;
  late String _bhk = splitBhkOptions.contains(widget.initialBhk)
      ? widget.initialBhk!
      : '3 BHK';
  late final _locality = TextEditingController(
    text: (widget.initialLocality ?? '').trim().isEmpty
        ? 'Andheri East, Mumbai'
        : widget.initialLocality!.trim(),
  );
  late final _rent = TextEditingController(
    text: (widget.initialRentInr ?? 0) > 0
        ? '${widget.initialRentInr}'
        : '30000',
  );
  final _maintenance = TextEditingController();
  final _utilities = TextEditingController();
  late int _people = widget.roommates.isEmpty
      ? 3
      : (widget.roommates.length + 1).clamp(1, 12);
  SplitHome _home = const SplitHome(bhk: '3 BHK', locality: '', rentInr: 0);
  List<SplitRoom> _rooms = const [];
  String? _roomsFor;
  SplitMode _mode = SplitMode.smart;
  final _custom = <int, TextEditingController>{};
  final _agreed = <int>{};
  String? _note;
  var _busy = false;
  SavedRentSplit? _saved;
  bool _savedRemotely = false;
  PaymentRecord? _paid;
  List<SavedRentSplit> _history = const [];

  @override
  void initState() {
    super.initState();
    unawaited(_loadHistory());
  }

  @override
  void dispose() {
    _locality.dispose();
    _rent.dispose();
    _maintenance.dispose();
    _utilities.dispose();
    for (final c in _custom.values) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _loadHistory() async {
    final list = await ref.read(rentSplitRepositoryProvider).list();
    if (mounted) {
      setState(() => _history = list);
    }
  }

  SplitOutcome get _outcome => computeSplit(
    home: _home,
    rooms: _rooms,
    mode: _mode,
    custom: {
      for (final e in _custom.entries) e.key: wholeRupees(e.value.text) ?? 0,
    },
  );

  void _go(SplitStep step) {
    setState(() {
      _step = step;
      _note = null;
    });
  }

  void _back() {
    switch (_step) {
      case SplitStep.rooms:
        _go(SplitStep.setup);
      case SplitStep.result:
        _go(SplitStep.rooms);
      case SplitStep.review:
        _go(SplitStep.result);
      case SplitStep.setup:
      case SplitStep.done:
        HomiziBackButton.leave(context);
    }
  }

  void _toRooms() {
    final rent = wholeRupees(_rent.text);
    final maintenance = _maintenance.text.trim().isEmpty
        ? 0
        : wholeRupees(_maintenance.text);
    final utilities = _utilities.text.trim().isEmpty
        ? 0
        : wholeRupees(_utilities.text);
    final place = _locality.text.trim();
    if (rent == null || rent <= 0) {
      setState(() => _note = 'Enter the monthly rent in whole rupees.');
      return;
    }
    if (maintenance == null || utilities == null) {
      setState(
        () => _note = 'Enter whole rupees for maintenance and utilities.',
      );
      return;
    }
    if (place.isEmpty) {
      setState(() => _note = 'Add the locality.');
      return;
    }
    final capacity = bedroomsFor(_bhk) * maxPeoplePerRoom;
    if (_people > capacity) {
      setState(
        () => _note = 'A $_bhk fits up to $capacity people at 3 per room.',
      );
      return;
    }
    final key = '$_bhk/$_people';
    setState(() {
      _home = SplitHome(
        bhk: _bhk,
        locality: place,
        rentInr: rent,
        maintenanceInr: maintenance,
        utilitiesInr: utilities,
      );
      if (_roomsFor != key) {
        _rooms = defaultRooms(
          _bhk,
          _people,
          names: ['You', ...widget.roommates],
        );
        _roomsFor = key;
        _resetCustom();
      }
      _step = SplitStep.rooms;
      _note = null;
    });
  }

  void _resetCustom() {
    for (final c in _custom.values) {
      c.dispose();
    }
    _custom.clear();
    _agreed.clear();
  }

  void _setOccupancy(int room, int count) {
    final current = _rooms[room].occupants;
    final total = peopleIn(_rooms).length;
    final next = [...current];
    var serial = total;
    while (next.length < count) {
      serial += 1;
      next.add('Roommate $serial');
    }
    while (next.length > count) {
      next.removeLast();
    }
    setState(() {
      _rooms = [
        for (var i = 0; i < _rooms.length; i++)
          i == room ? _rooms[i].copyWith(occupants: next) : _rooms[i],
      ];
      _people = peopleIn(_rooms).length;
      _roomsFor = '$_bhk/$_people';
      _resetCustom();
    });
  }

  Future<void> _editRoom(int index) async {
    final next = await showHomiziSheet<SplitRoom>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      builder: (context) =>
          _RoomSheet(title: roomTitle(_rooms, index), room: _rooms[index]),
    );
    if (next == null || !mounted) {
      return;
    }
    setState(() {
      _rooms = [
        for (var i = 0; i < _rooms.length; i++) i == index ? next : _rooms[i],
      ];
    });
  }

  void _toResult() {
    if (peopleIn(_rooms).isEmpty) {
      setState(() => _note = 'Add at least one person to a room.');
      return;
    }
    _go(SplitStep.result);
  }

  void _setMode(SplitMode mode) {
    setState(() {
      if (mode == SplitMode.custom && _custom.isEmpty) {
        final smart = computeSplit(
          home: _home,
          rooms: _rooms,
          mode: SplitMode.smart,
        );
        for (var i = 0; i < smart.shares.length; i++) {
          _custom[i] = TextEditingController(
            text: '${smart.shares[i].rentInr}',
          );
        }
      }
      _mode = mode;
      _agreed.clear();
    });
  }

  Future<void> _copySummary() async {
    final outcome = _outcome;
    await Clipboard.setData(
      ClipboardData(
        text: splitSummaryText(
          home: _home,
          rooms: _rooms,
          mode: _mode,
          shares: outcome.shares,
        ),
      ),
    );
    if (mounted) {
      ScaffoldMessenger.maybeOf(context)?.showSnackBar(
        SnackBar(
          content: Text(
            homiziText(context, 'Summary copied. Paste it in your flat chat.'),
          ),
        ),
      );
    }
  }

  Future<void> _finalize() async {
    final outcome = _outcome;
    setState(() => _busy = true);
    final split = SavedRentSplit(
      id: newLocalId(),
      home: _home,
      rooms: _rooms,
      mode: _mode,
      shares: outcome.shares,
      agreed: [
        for (final i in _agreed.toList()..sort()) outcome.shares[i].name,
      ],
      finalizedAt: DateTime.now(),
    );
    final repo = ref.read(rentSplitRepositoryProvider);
    final remote = await repo.save(split);
    final history = await repo.list();
    if (!mounted) {
      return;
    }
    setState(() {
      _busy = false;
      _saved = split;
      _savedRemotely = remote;
      _history = history;
      _paid = null;
      _step = SplitStep.done;
    });
  }

  Future<void> _payMyShare() async {
    final split = _saved;
    if (split == null || split.shares.isEmpty) {
      return;
    }
    setState(() {
      _busy = true;
      _note = null;
    });
    try {
      final gateway = ref.read(rentSplitPaymentsProvider);
      final mine = split.shares.first;
      final session = await gateway.start(
        matchId: 'rent-split-${split.id}',
        kind: PaymentKind.rent,
        amountInr: mine.totalInr,
        counterpartyName: 'Flat rent pool · ${split.home.locality}',
        periodLabel: 'This month',
      );
      final done = await gateway.completeDemo(
        paymentId: session.payment.id,
        success: true,
      );
      if (mounted) {
        setState(() => _paid = done);
      }
    } on PaymentFailure catch (error) {
      if (mounted) {
        setState(() => _note = error.message);
      }
    } finally {
      if (mounted) {
        setState(() => _busy = false);
      }
    }
  }

  void _startOver() {
    setState(() {
      _step = SplitStep.setup;
      _saved = null;
      _paid = null;
      _mode = SplitMode.smart;
      _resetCustom();
      _note = null;
    });
  }

  @override
  Widget build(BuildContext context) {
    final cta = _cta(context);
    return Scaffold(
      backgroundColor: Colors.white,
      body: SafeArea(
        bottom: false,
        child: Column(
          children: [
            _Header(subtitle: _subtitle(context), onBack: _back),
            Expanded(
              child: ListView(
                key: Key('split-step-${_step.name}'),
                padding: const EdgeInsets.fromLTRB(20, 14, 20, 24),
                children: [
                  if (_step != SplitStep.done) _Steps(step: _step),
                  ...switch (_step) {
                    SplitStep.setup => _setup(context),
                    SplitStep.rooms => _roomsStep(context),
                    SplitStep.result => _result(context),
                    SplitStep.review => _review(context),
                    SplitStep.done => _done(context),
                  },
                  if (_note != null) ...[
                    const SizedBox(height: 12),
                    Text(
                      homiziText(context, _note!),
                      key: const Key('split-note'),
                      style: const TextStyle(
                        color: HomiziColors.error,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ],
              ),
            ),
            if (cta != null)
              Container(
                padding: EdgeInsets.fromLTRB(
                  20,
                  10,
                  20,
                  14 + MediaQuery.paddingOf(context).bottom,
                ),
                decoration: const BoxDecoration(
                  color: Colors.white,
                  border: Border(top: BorderSide(color: Color(0xFFF0EBE6))),
                ),
                child: cta,
              ),
          ],
        ),
      ),
    );
  }

  String _subtitle(BuildContext context) {
    if (_step == SplitStep.setup || _home.locality.isEmpty) {
      return homiziText(context, 'Fair shares for everyone');
    }
    return '${homiziText(context, _home.bhk)}, ${_home.locality} · ${homiziText(context, 'this month')}';
  }

  Widget? _cta(BuildContext context) {
    switch (_step) {
      case SplitStep.setup:
        return _Cta(
          buttonKey: const Key('split-start'),
          icon: Icons.calculate_outlined,
          label: 'Calculate rent split',
          onPressed: _toRooms,
        );
      case SplitStep.rooms:
        return _Cta(
          buttonKey: const Key('split-calculate'),
          icon: Icons.calculate_outlined,
          label: 'Calculate',
          onPressed: _toResult,
        );
      case SplitStep.result:
        final ok = _outcome.problem == null;
        return _Cta(
          buttonKey: const Key('split-review'),
          icon: Icons.how_to_reg_outlined,
          label: 'Review & agree',
          onPressed: ok ? () => _go(SplitStep.review) : null,
        );
      case SplitStep.review:
        final outcome = _outcome;
        final allAgreed =
            outcome.shares.isNotEmpty &&
            _agreed.length == outcome.shares.length;
        return _Cta(
          buttonKey: const Key('split-finalize'),
          icon: Icons.handshake_outlined,
          label: allAgreed
              ? 'Finalize split'
              : 'Waiting for ${outcome.shares.length - _agreed.length} to agree',
          busy: _busy,
          onPressed: allAgreed && !_busy ? () => unawaited(_finalize()) : null,
        );
      case SplitStep.done:
        return null;
    }
  }

  List<Widget> _setup(BuildContext context) {
    return [
      const _Hero(),
      const SizedBox(height: 18),
      const _Title(
        text: 'Set up rent split',
        body:
            'Work out each person’s share from room size, attached bathroom, and who lives where.',
      ),
      const SizedBox(height: 18),
      const _H2('Home size'),
      const SizedBox(height: 10),
      Wrap(
        spacing: 8,
        runSpacing: 8,
        children: [
          for (final option in splitBhkOptions)
            _Chip(
              chipKey: Key('split-bhk-$option'),
              label: option,
              selected: _bhk == option,
              onTap: () => setState(() {
                _bhk = option;
                _people = _people.clamp(
                  1,
                  bedroomsFor(option) * maxPeoplePerRoom,
                );
              }),
            ),
        ],
      ),
      const SizedBox(height: 18),
      PlaceAutocompleteField(
        fieldKey: const Key('split-locality'),
        controller: _locality,
        labelText: homiziText(context, 'Locality'),
        stackedLabel: true,
        textCapitalization: TextCapitalization.words,
        prefixIcon: const Icon(Icons.place_outlined),
        nearbyLocalities: [
          for (final place in splitSeedLocalities)
            PlaceSuggestion(label: place),
        ],
        onSelected: (place) {
          final area = (place.locality ?? '').trim();
          _locality.text = area.isNotEmpty
              ? area
              : place.label.split(',').first.trim();
        },
      ),
      const SizedBox(height: 16),
      Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          const _Pic('bhk_3', size: 44),
          const SizedBox(width: 12),
          Expanded(
            child: _Field(
              fieldKey: const Key('split-rent'),
              label: 'Rent per month',
              controller: _rent,
            ),
          ),
        ],
      ),
      const SizedBox(height: 14),
      Row(
        key: const Key('split-bills'),
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          const _Pic('db_bills', size: 44),
          const SizedBox(width: 12),
          Expanded(
            child: _Field(
              fieldKey: const Key('split-maintenance'),
              label: 'Maintenance',
              controller: _maintenance,
              hint: 'Optional',
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: _Field(
              fieldKey: const Key('split-utilities'),
              label: 'Bills',
              controller: _utilities,
              hint: 'Wi-Fi, power',
            ),
          ),
        ],
      ),
      const SizedBox(height: 6),
      Padding(
        padding: const EdgeInsets.only(left: 56),
        child: Text(
          homiziText(context, 'Maintenance and bills are shared equally.'),
          style: const TextStyle(fontSize: 12, color: Hz.muted),
        ),
      ),
      const SizedBox(height: 16),
      Container(
        padding: const EdgeInsets.fromLTRB(12, 10, 8, 10),
        decoration: Hz.card(),
        child: Row(
          children: [
            const _Pic('glass_flatmates', size: 48),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    homiziText(context, 'Total people'),
                    style: Hz.display.copyWith(fontSize: 15),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    homiziText(context, 'Including you'),
                    style: const TextStyle(fontSize: 12.5, color: Hz.muted),
                  ),
                ],
              ),
            ),
            _RoundIcon(
              buttonKey: const Key('split-people-minus'),
              tooltip: 'Fewer people',
              icon: Icons.remove_rounded,
              onPressed: _people > 1
                  ? () => setState(() => _people -= 1)
                  : null,
            ),
            SizedBox(
              width: 36,
              child: Text(
                '$_people',
                key: const Key('split-people'),
                textAlign: TextAlign.center,
                style: Hz.display.copyWith(fontSize: 18),
              ),
            ),
            _RoundIcon(
              buttonKey: const Key('split-people-plus'),
              tooltip: 'More people',
              icon: Icons.add_rounded,
              onPressed: _people < bedroomsFor(_bhk) * maxPeoplePerRoom
                  ? () => setState(() => _people += 1)
                  : null,
            ),
          ],
        ),
      ),
      const SizedBox(height: 10),
      Text(
        homiziText(
          context,
          widget.initialRentInr != null
              ? 'Filled in from your shared home. Check the total rent.'
              : 'Sample values shown. Change them to your home.',
        ),
        style: const TextStyle(fontSize: 12, color: Hz.muted),
      ),
      if (_history.isNotEmpty) ...[
        const SizedBox(height: 24),
        const _H2('Your saved splits'),
        const SizedBox(height: 12),
        DecoratedBox(
          decoration: Hz.card(),
          child: Column(
            children: [
              for (final (i, split) in _history.take(3).indexed)
                Container(
                  key: Key('split-history-${split.id}'),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 12,
                  ),
                  decoration: i == 0
                      ? null
                      : const BoxDecoration(
                          border: Border(
                            top: BorderSide(color: Color(0xFFF0EBE6)),
                          ),
                        ),
                  child: Row(
                    children: [
                      const _Pic('paid_both', size: 44),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Text(
                          homiziText(
                            context,
                            '${split.home.bhk}, ${split.home.locality} · ${formatInr(split.home.rentInr)} · ${split.shares.length} people',
                          ),
                          style: const TextStyle(
                            fontSize: 13.5,
                            fontWeight: FontWeight.w600,
                            color: Hz.ink,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
            ],
          ),
        ),
      ],
    ];
  }

  List<Widget> _roomsStep(BuildContext context) {
    return [
      const _Title(
        text: 'Add room & occupancy details',
        body: 'Tap a room to change its size, bathroom, or who stays there.',
      ),
      const SizedBox(height: 16),
      for (var i = 0; i < _rooms.length; i++)
        Padding(
          padding: const EdgeInsets.only(bottom: 12),
          child: _RoomCard(
            index: i,
            title: roomTitle(_rooms, i),
            room: _rooms[i],
            onEdit: () => unawaited(_editRoom(i)),
            onOccupancy: (count) => _setOccupancy(i, count),
          ),
        ),
    ];
  }

  List<Widget> _result(BuildContext context) {
    final outcome = _outcome;
    final ok = outcome.problem == null;
    final shares = outcome.shares;
    return [
      const _Title(text: 'Rent split result'),
      const SizedBox(height: 14),
      Row(
        key: const Key('split-total-rent'),
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          const _Pic('bhk_3', size: 44),
          const SizedBox(width: 10),
          Expanded(
            child: _ReadBox(
              label: 'Rent',
              value:
                  '${formatInr(_home.rentInr)} / ${homiziText(context, 'month')}',
            ),
          ),
          if (_home.billsInr > 0) ...[
            const SizedBox(width: 10),
            const _Pic('db_bills', size: 44),
            const SizedBox(width: 10),
            Expanded(
              child: _ReadBox(label: 'Bills', value: formatInr(_home.billsInr)),
            ),
          ],
        ],
      ),
      const SizedBox(height: 22),
      const _H2('Who pays what'),
      const SizedBox(height: 10),
      Wrap(
        spacing: 8,
        runSpacing: 8,
        children: [
          for (final mode in SplitMode.values)
            _Chip(
              chipKey: Key('split-mode-${mode.wire}'),
              label: mode.label,
              selected: _mode == mode,
              onTap: () => _setMode(mode),
            ),
        ],
      ),
      const SizedBox(height: 6),
      Text(
        homiziText(context, _mode.hint),
        style: const TextStyle(fontSize: 12, color: Hz.muted),
      ),
      const SizedBox(height: 12),
      DecoratedBox(
        decoration: Hz.card(),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 4),
          child: Column(
            children: [
              for (var i = 0; i < shares.length; i++)
                _PersonRow(
                  index: i,
                  share: shares[i],
                  room: _rooms[shares[i].roomIndex],
                  roomLabel: roomTitle(_rooms, shares[i].roomIndex),
                  custom: _mode == SplitMode.custom ? _custom[i] : null,
                  onCustomChanged: () => setState(() => _agreed.clear()),
                ),
            ],
          ),
        ),
      ),
      const SizedBox(height: 12),
      _TotalCard(
        ok: ok,
        label: ok
            ? '${homiziText(context, 'Total')}: ${formatInr(outcome.grandTotal)}'
            : homiziText(context, outcome.problem!),
        amount: ok ? formatInr(outcome.grandTotal) : null,
        shares: ok ? shares : const [],
      ),
      const SizedBox(height: 16),
      const _HowItWorks(),
      const SizedBox(height: 16),
      _Outline(
        buttonKey: const Key('split-copy'),
        icon: Icons.copy_rounded,
        label: 'Copy summary for flat chat',
        onPressed: ok ? () => unawaited(_copySummary()) : null,
      ),
    ];
  }

  List<Widget> _review(BuildContext context) {
    final outcome = _outcome;
    return [
      const _Title(
        text: 'Review & agree',
        body:
            'Share the summary with your roommates. Tick each person once they say yes. HOMIZI does not message anyone for you.',
      ),
      const SizedBox(height: 14),
      Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          gradient: const LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [Hz.wash, Colors.white],
          ),
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: const Color(0xFFF6E4D9)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              splitSummaryText(
                home: _home,
                rooms: _rooms,
                mode: _mode,
                shares: outcome.shares,
              ),
              key: const Key('split-summary'),
              style: const TextStyle(
                fontSize: 13.5,
                height: 1.45,
                color: Hz.ink,
              ),
            ),
            const SizedBox(height: 10),
            GestureDetector(
              key: const Key('split-copy-review'),
              onTap: () => unawaited(_copySummary()),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(Icons.copy_rounded, size: 17, color: Hz.accent),
                  const SizedBox(width: 6),
                  Text(
                    homiziText(context, 'Copy summary'),
                    style: const TextStyle(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w700,
                      color: Hz.accent,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
      const SizedBox(height: 18),
      const _H2('Who has agreed'),
      const SizedBox(height: 12),
      DecoratedBox(
        decoration: Hz.card(),
        child: Column(
          children: [
            for (var i = 0; i < outcome.shares.length; i++)
              _AgreeRow(
                index: i,
                share: outcome.shares[i],
                agreed: _agreed.contains(i),
                onTap: () => setState(() {
                  if (!_agreed.remove(i)) {
                    _agreed.add(i);
                  }
                }),
              ),
          ],
        ),
      ),
    ];
  }

  List<Widget> _done(BuildContext context) {
    final split = _saved!;
    final mine = split.shares.first;
    final paid = _paid;
    return [
      const SizedBox(height: 8),
      Container(
        height: 180,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(26),
          gradient: const RadialGradient(
            radius: 0.9,
            colors: [Colors.white, Color(0xFFFFF1E7), Color(0xFFFDE2D3)],
            stops: [0, 0.6, 1],
          ),
        ),
        alignment: Alignment.center,
        child: const _Pic('paid_both', size: 130),
      ),
      const SizedBox(height: 18),
      Text(
        homiziText(context, 'Rent split finalized'),
        key: const Key('split-done'),
        textAlign: TextAlign.center,
        style: Hz.display.copyWith(fontSize: 24, height: 1.2),
      ),
      const SizedBox(height: 6),
      Text(
        homiziText(
          context,
          '${split.home.bhk}, ${split.home.locality} · ${split.mode.label} · everyone agreed.',
        ),
        textAlign: TextAlign.center,
        style: const TextStyle(fontSize: 13.5, height: 1.5, color: Hz.muted),
      ),
      const SizedBox(height: 16),
      DecoratedBox(
        decoration: Hz.card(),
        child: Column(
          children: [
            for (final (i, share) in split.shares.indexed)
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 12,
                ),
                decoration: i == 0
                    ? null
                    : const BoxDecoration(
                        border: Border(
                          top: BorderSide(color: Color(0xFFF0EBE6)),
                        ),
                      ),
                child: Row(
                  children: [
                    _Initials(name: share.name),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        homiziText(
                          context,
                          '${share.name} · ${roomTitle(split.rooms, share.roomIndex)}',
                        ),
                        style: const TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w600,
                          color: Hz.ink,
                        ),
                      ),
                    ),
                    Text(
                      formatInr(share.totalInr),
                      style: Hz.display.copyWith(fontSize: 15),
                    ),
                  ],
                ),
              ),
          ],
        ),
      ),
      const SizedBox(height: 10),
      Text(
        homiziText(
          context,
          _savedRemotely
              ? 'Saved to your HOMIZI account.'
              : 'Saved on this device.',
        ),
        key: const Key('split-saved-where'),
        textAlign: TextAlign.center,
        style: const TextStyle(fontSize: 12, color: Hz.muted),
      ),
      const SizedBox(height: 18),
      if (paid == null)
        _Cta(
          buttonKey: const Key('split-pay'),
          icon: Icons.account_balance_wallet_outlined,
          label: 'Pay my share ${formatInr(mine.totalInr)} (demo)',
          busy: _busy,
          onPressed: _busy ? null : () => unawaited(_payMyShare()),
        )
      else
        Container(
          key: const Key('split-paid'),
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: HomiziColors.successWash,
            borderRadius: BorderRadius.circular(16),
          ),
          child: Row(
            children: [
              const Icon(Icons.verified_rounded, color: HomiziColors.success),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  homiziText(
                    context,
                    'Demo payment of ${formatInr(paid.amountInr)} recorded. No real money moved.',
                  ),
                  style: const TextStyle(
                    color: HomiziColors.success,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
        ),
      const SizedBox(height: 10),
      _Outline(
        buttonKey: const Key('split-finish'),
        label: 'Done',
        onPressed: () => HomiziBackButton.leave(context),
      ),
      const SizedBox(height: 6),
      Center(
        child: TextButton(
          key: const Key('split-new'),
          onPressed: _startOver,
          child: Text(
            homiziText(context, 'Start a new split'),
            style: const TextStyle(
              fontWeight: FontWeight.w700,
              color: Hz.accent,
            ),
          ),
        ),
      ),
      const SizedBox(height: 8),
      Text(
        homiziText(context, 'Payments in HOMIZI are demo only for now'),
        textAlign: TextAlign.center,
        style: const TextStyle(
          fontSize: 12,
          fontWeight: FontWeight.w600,
          color: Hz.muted,
        ),
      ),
    ];
  }
}

/// `.hd`: round back button, "Split rent *&* bills" and a muted line.
class _Header extends StatelessWidget {
  const _Header({required this.subtitle, required this.onBack});

  final String subtitle;
  final VoidCallback onBack;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 0),
      child: Row(
        children: [
          Container(
            width: 44,
            height: 44,
            decoration: const BoxDecoration(
              color: Colors.white,
              shape: BoxShape.circle,
              boxShadow: [
                BoxShadow(
                  color: Color(0x1A172033),
                  blurRadius: 12,
                  offset: Offset(0, 2),
                ),
              ],
            ),
            alignment: Alignment.center,
            child: BackButton(color: Hz.ink, onPressed: onBack),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text.rich(
                  TextSpan(
                    children: [
                      TextSpan(text: '${homiziText(context, 'Split rent')} '),
                      TextSpan(
                        text: '&',
                        style: Hz.serif.copyWith(color: Hz.orange),
                      ),
                      TextSpan(text: ' ${homiziText(context, 'bills')}'),
                    ],
                  ),
                  style: Hz.display.copyWith(fontSize: 24, height: 1.15),
                ),
                const SizedBox(height: 3),
                Text(
                  subtitle,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontSize: 12.5, color: Hz.muted),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _Steps extends StatelessWidget {
  const _Steps({required this.step});

  final SplitStep step;

  @override
  Widget build(BuildContext context) {
    const labels = ['Home', 'Rooms', 'Result', 'Agree'];
    final at = step.index;
    return Padding(
      padding: const EdgeInsets.only(bottom: 18),
      child: Row(
        children: [
          for (var i = 0; i < labels.length; i++) ...[
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    height: 6,
                    decoration: BoxDecoration(
                      color: i < at
                          ? const Color(0xFFFFA27F)
                          : i == at
                          ? Hz.orange
                          : const Color(0xFFF0EBE6),
                      borderRadius: BorderRadius.circular(99),
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    homiziText(context, labels[i]),
                    style: TextStyle(
                      fontSize: 11.5,
                      color: i <= at ? Hz.ink : Hz.muted,
                      fontWeight: i == at ? FontWeight.w700 : FontWeight.w500,
                    ),
                  ),
                ],
              ),
            ),
            if (i < labels.length - 1) const SizedBox(width: 6),
          ],
        ],
      ),
    );
  }
}

/// `.eh`: the peach picture panel with the "Fair shares" pill.
class _Hero extends StatelessWidget {
  const _Hero();

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 190,
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(26),
        gradient: const RadialGradient(
          center: Alignment(0, -0.1),
          radius: 0.9,
          colors: [Colors.white, Color(0xFFFFF1E7), Color(0xFFFDE2D3)],
          stops: [0, 0.6, 1],
        ),
      ),
      child: Stack(
        children: [
          const Center(child: _Pic('glass_flatmates', size: 170)),
          Positioned(
            top: 14,
            left: 14,
            child: Container(
              height: 28,
              padding: const EdgeInsets.symmetric(horizontal: 11),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(99),
                boxShadow: const [
                  BoxShadow(
                    color: Color(0x14172033),
                    blurRadius: 10,
                    offset: Offset(0, 4),
                  ),
                ],
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: 7,
                    height: 7,
                    decoration: const BoxDecoration(
                      color: Color(0xFF1E9E50),
                      shape: BoxShape.circle,
                    ),
                  ),
                  const SizedBox(width: 7),
                  Text(
                    homiziText(context, 'Room by room, not just equal'),
                    style: const TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w700,
                      color: Hz.ink,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _Title extends StatelessWidget {
  const _Title({required this.text, this.body});

  final String text;
  final String? body;

  @override
  Widget build(BuildContext context) {
    final line = body;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          homiziText(context, text),
          style: Hz.display.copyWith(fontSize: 21, height: 1.2),
        ),
        if (line != null) ...[
          const SizedBox(height: 6),
          Text(
            homiziText(context, line),
            style: const TextStyle(
              fontSize: 13.5,
              height: 1.5,
              color: Hz.muted,
            ),
          ),
        ],
      ],
    );
  }
}

/// `.h2`
class _H2 extends StatelessWidget {
  const _H2(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    return Text(
      homiziText(context, text),
      style: Hz.display.copyWith(fontSize: 18, letterSpacing: -0.27),
    );
  }
}

/// `.pic`: a floating picture with a soft shadow.
class _Pic extends StatelessWidget {
  const _Pic(this.name, {this.size = 56});

  final String name;
  final double size;

  @override
  Widget build(BuildContext context) => HzArt(name, size: size);
}

/// `.chipr`: a pill; selected is peach with an orange edge.
class _Chip extends StatelessWidget {
  const _Chip({
    required this.chipKey,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final Key chipKey;
  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      selected: selected,
      button: true,
      child: GestureDetector(
        key: chipKey,
        onTap: onTap,
        child: Container(
          height: 36,
          padding: const EdgeInsets.symmetric(horizontal: 14),
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: selected ? Hz.wash : Colors.white,
            borderRadius: BorderRadius.circular(999),
            border: Border.all(
              color: selected ? Hz.orange : Hz.line,
              width: selected ? 1.5 : 1,
            ),
          ),
          child: Text(
            homiziText(context, label),
            style: TextStyle(
              fontSize: 13,
              fontWeight: selected ? FontWeight.w700 : FontWeight.w600,
              color: selected ? Hz.accent : Hz.ink,
            ),
          ),
        ),
      ),
    );
  }
}

/// `.fld` + `.inp`: a label over a 50px rounded box.
class _Field extends StatelessWidget {
  const _Field({
    required this.fieldKey,
    required this.label,
    required this.controller,
    this.hint,
  });

  final Key fieldKey;
  final String label;
  final TextEditingController controller;
  final String? hint;

  @override
  Widget build(BuildContext context) {
    final border = OutlineInputBorder(
      borderRadius: BorderRadius.circular(14),
      borderSide: const BorderSide(color: Hz.line, width: 1.5),
    );
    final tip = hint;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          homiziText(context, label),
          style: const TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.w600,
            color: Hz.ink,
          ),
        ),
        const SizedBox(height: 6),
        SizedBox(
          height: 50,
          child: TextField(
            key: fieldKey,
            controller: controller,
            keyboardType: TextInputType.number,
            style: const TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.w500,
              color: Hz.ink,
            ),
            decoration: InputDecoration(
              prefixText: '₹ ',
              hintText: tip == null ? null : homiziText(context, tip),
              filled: true,
              fillColor: Colors.white,
              contentPadding: const EdgeInsets.symmetric(horizontal: 14),
              border: border,
              enabledBorder: border,
              focusedBorder: border.copyWith(
                borderSide: const BorderSide(color: Hz.orange, width: 1.5),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

/// A read-only `.inp` box with its label.
class _ReadBox extends StatelessWidget {
  const _ReadBox({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          homiziText(context, label),
          style: const TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.w600,
            color: Hz.ink,
          ),
        ),
        const SizedBox(height: 6),
        Container(
          height: 50,
          padding: const EdgeInsets.symmetric(horizontal: 14),
          alignment: Alignment.centerLeft,
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: Hz.line, width: 1.5),
          ),
          child: Text(
            value,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.w600,
              color: Hz.ink,
            ),
          ),
        ),
      ],
    );
  }
}

class _RoundIcon extends StatelessWidget {
  const _RoundIcon({
    required this.buttonKey,
    required this.tooltip,
    required this.icon,
    required this.onPressed,
  });

  final Key buttonKey;
  final String tooltip;
  final IconData icon;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    final on = onPressed != null;
    return IconButton(
      key: buttonKey,
      tooltip: homiziText(context, tooltip),
      onPressed: onPressed,
      style: IconButton.styleFrom(
        backgroundColor: on ? Hz.wash : const Color(0xFFF6F4F2),
        side: BorderSide(color: on ? const Color(0xFFF6E4D9) : Hz.line),
        fixedSize: const Size(36, 36),
        minimumSize: const Size(36, 36),
        padding: EdgeInsets.zero,
      ),
      icon: Icon(icon, size: 20, color: on ? Hz.accent : Hz.muted),
    );
  }
}

/// The gradient main button, with disabled and busy states.
class _Cta extends StatelessWidget {
  const _Cta({
    required this.buttonKey,
    required this.label,
    required this.onPressed,
    this.icon,
    this.busy = false,
  });

  final Key buttonKey;
  final String label;
  final IconData? icon;
  final VoidCallback? onPressed;
  final bool busy;

  @override
  Widget build(BuildContext context) {
    const radius = BorderRadius.all(Radius.circular(16));
    final enabled = onPressed != null;
    return Opacity(
      opacity: enabled || busy ? 1 : 0.5,
      child: DecoratedBox(
        decoration: BoxDecoration(
          borderRadius: radius,
          gradient: const LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [Color(0xFFE04A1A), Color(0xFFD63E12), Color(0xFFA82F0C)],
            stops: [0, 0.45, 1],
          ),
          boxShadow: enabled
              ? const [
                  BoxShadow(
                    color: Color(0x47D63E12),
                    blurRadius: 18,
                    offset: Offset(0, 8),
                  ),
                ]
              : null,
        ),
        child: Material(
          type: MaterialType.transparency,
          child: InkWell(
            key: buttonKey,
            borderRadius: radius,
            onTap: onPressed,
            child: SizedBox(
              height: 54,
              child: Center(
                child: busy
                    ? const SizedBox(
                        width: 22,
                        height: 22,
                        child: CircularProgressIndicator(
                          strokeWidth: 2.5,
                          color: Colors.white,
                        ),
                      )
                    : Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          if (icon != null) ...[
                            Icon(icon, color: Colors.white, size: 19),
                            const SizedBox(width: 8),
                          ],
                          Flexible(
                            child: Text(
                              homiziText(context, label),
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                color: Colors.white,
                                fontWeight: FontWeight.w700,
                                fontSize: 16.5,
                              ),
                            ),
                          ),
                        ],
                      ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// A white pill button with a hairline edge.
class _Outline extends StatelessWidget {
  const _Outline({
    required this.buttonKey,
    required this.label,
    required this.onPressed,
    this.icon,
  });

  final Key buttonKey;
  final String label;
  final IconData? icon;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    final on = onPressed != null;
    return OutlinedButton(
      key: buttonKey,
      onPressed: onPressed,
      style: OutlinedButton.styleFrom(
        minimumSize: const Size.fromHeight(50),
        backgroundColor: Colors.white,
        foregroundColor: Hz.ink,
        side: const BorderSide(color: Hz.line, width: 1.5),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            Icon(icon, size: 18, color: on ? Hz.accent : Hz.muted),
            const SizedBox(width: 8),
          ],
          Text(
            homiziText(context, label),
            style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
          ),
        ],
      ),
    );
  }
}

String _roomArt(SplitRoom room) {
  if (room.size == SplitRoomSize.large) {
    return 'home_master_room';
  }
  if (room.balcony) {
    return 'am_balcony';
  }
  return 'glass_room';
}

String _initials(String name) {
  final parts = name.trim().split(RegExp(r'\s+')).where((p) => p.isNotEmpty);
  if (parts.isEmpty) {
    return '?';
  }
  if (parts.length == 1) {
    final word = parts.first.characters;
    return word.take(2).toString().toUpperCase();
  }
  return '${parts.first.characters.first}${parts.last.characters.first}'
      .toUpperCase();
}

/// `.ini`: the small blue initials badge.
class _Initials extends StatelessWidget {
  const _Initials({required this.name, this.size = 30});

  final String name;
  final double size;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: const Color(0xFFE8EEF9),
        shape: BoxShape.circle,
        border: Border.all(color: Colors.white, width: 2),
      ),
      child: Text(
        _initials(name),
        style: Hz.display.copyWith(
          fontSize: size * 0.36,
          color: const Color(0xFF24408E),
          letterSpacing: 0,
        ),
      ),
    );
  }
}

class _RoomCard extends StatelessWidget {
  const _RoomCard({
    required this.index,
    required this.title,
    required this.room,
    required this.onEdit,
    required this.onOccupancy,
  });

  final int index;
  final String title;
  final SplitRoom room;
  final VoidCallback onEdit;
  final ValueChanged<int> onOccupancy;

  @override
  Widget build(BuildContext context) {
    final count = room.occupants.length;
    return Container(
      decoration: Hz.card().copyWith(
        border: room.isMaster
            ? Border.all(color: const Color(0xFFF6C7B3), width: 1.5)
            : null,
      ),
      child: Column(
        children: [
          Material(
            type: MaterialType.transparency,
            child: InkWell(
              key: Key('split-room-$index'),
              borderRadius: const BorderRadius.vertical(
                top: Radius.circular(20),
              ),
              onTap: onEdit,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(14, 14, 10, 10),
                child: Row(
                  children: [
                    _Pic(_roomArt(room)),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            homiziText(context, title),
                            style: Hz.display.copyWith(fontSize: 15),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            homiziText(context, room.detail),
                            key: Key('split-room-detail-$index'),
                            style: const TextStyle(
                              fontSize: 12.5,
                              color: Hz.muted,
                            ),
                          ),
                          if (room.occupants.isNotEmpty)
                            Padding(
                              padding: const EdgeInsets.only(top: 3),
                              child: Text(
                                room.occupants.join(' · '),
                                style: const TextStyle(
                                  fontSize: 12.5,
                                  fontWeight: FontWeight.w600,
                                  color: Hz.ink,
                                ),
                              ),
                            ),
                        ],
                      ),
                    ),
                    const Icon(Icons.chevron_right_rounded, color: Hz.muted),
                  ],
                ),
              ),
            ),
          ),
          Container(
            key: Key('split-occupancy-$index'),
            padding: const EdgeInsets.fromLTRB(14, 10, 14, 14),
            decoration: const BoxDecoration(
              border: Border(top: BorderSide(color: Color(0xFFF0EBE6))),
            ),
            child: Row(
              children: [
                Text(
                  homiziText(context, 'People'),
                  style: const TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w600,
                    color: Hz.muted,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: [
                      for (var n = 0; n <= maxPeoplePerRoom; n++)
                        _Chip(
                          chipKey: Key('split-occupancy-$index-$n'),
                          label: n == 0 ? 'Empty' : '$n',
                          selected: count == n,
                          onTap: () {
                            if (count != n) {
                              onOccupancy(n);
                            }
                          },
                        ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _RoomSheet extends StatefulWidget {
  const _RoomSheet({required this.title, required this.room});

  final String title;
  final SplitRoom room;

  @override
  State<_RoomSheet> createState() => _RoomSheetState();
}

class _RoomSheetState extends State<_RoomSheet> {
  late SplitRoomSize _size = widget.room.size;
  late bool _bath = widget.room.attachedBath;
  late bool _balcony = widget.room.balcony;
  late final List<TextEditingController> _names = [
    for (final name in widget.room.occupants) TextEditingController(text: name),
  ];

  @override
  void dispose() {
    for (final c in _names) {
      c.dispose();
    }
    super.dispose();
  }

  Widget _toggle({
    required Key key,
    required String art,
    required String label,
    required bool value,
    required ValueChanged<bool> onChanged,
  }) {
    return InkWell(
      key: key,
      onTap: () => onChanged(!value),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
        child: Row(
          children: [
            _Pic(art, size: 40),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                homiziText(context, label),
                style: const TextStyle(
                  fontSize: 14.5,
                  fontWeight: FontWeight.w600,
                  color: Hz.ink,
                ),
              ),
            ),
            HzSwitch(value: value, onChanged: onChanged),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.fromLTRB(
        20,
        16,
        20,
        20 + MediaQuery.viewInsetsOf(context).bottom,
      ),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                _Pic(_roomArt(widget.room.copyWith(size: _size))),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    homiziText(context, widget.title),
                    style: Hz.display.copyWith(fontSize: 21),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            const _H2('Room size'),
            const SizedBox(height: 10),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final size in SplitRoomSize.values)
                  _Chip(
                    chipKey: Key('split-size-${size.wire}'),
                    label: size.label,
                    selected: _size == size,
                    onTap: () => setState(() => _size = size),
                  ),
              ],
            ),
            const SizedBox(height: 16),
            DecoratedBox(
              decoration: Hz.card(),
              child: Column(
                children: [
                  _toggle(
                    key: const Key('split-bath'),
                    art: 'home_master_room',
                    label: 'Attached bathroom',
                    value: _bath,
                    onChanged: (value) => setState(() => _bath = value),
                  ),
                  const Divider(height: 1, color: Color(0xFFF0EBE6)),
                  _toggle(
                    key: const Key('split-balcony'),
                    art: 'am_balcony',
                    label: 'Private balcony',
                    value: _balcony,
                    onChanged: (value) => setState(() => _balcony = value),
                  ),
                ],
              ),
            ),
            if (_names.isNotEmpty) ...[
              const SizedBox(height: 18),
              const _H2('Who stays here'),
              for (var i = 0; i < _names.length; i++)
                Padding(
                  padding: const EdgeInsets.only(top: 10),
                  child: TextField(
                    key: Key('split-person-$i'),
                    controller: _names[i],
                    decoration: InputDecoration(
                      labelText: homiziText(context, 'First name'),
                      prefixIcon: const Icon(Icons.person_outline),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                    ),
                  ),
                ),
            ],
            const SizedBox(height: 18),
            _Cta(
              buttonKey: const Key('split-room-save'),
              label: 'Save room',
              onPressed: () {
                final names = [
                  for (var i = 0; i < _names.length; i++)
                    _names[i].text.trim().isEmpty
                        ? widget.room.occupants[i]
                        : _names[i].text.trim(),
                ];
                Navigator.of(context).pop(
                  widget.room.copyWith(
                    size: _size,
                    attachedBath: _bath,
                    balcony: _balcony,
                    occupants: names,
                  ),
                );
              },
            ),
          ],
        ),
      ),
    );
  }
}

/// `.li`: room picture with initials, name, room and amount.
class _PersonRow extends StatelessWidget {
  const _PersonRow({
    required this.index,
    required this.share,
    required this.room,
    required this.roomLabel,
    required this.custom,
    required this.onCustomChanged,
  });

  final int index;
  final PersonShare share;
  final SplitRoom room;
  final String roomLabel;
  final TextEditingController? custom;
  final VoidCallback onCustomChanged;

  @override
  Widget build(BuildContext context) {
    final field = custom;
    return Container(
      key: Key('split-person-row-$index'),
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      decoration: index == 0
          ? null
          : const BoxDecoration(
              border: Border(top: BorderSide(color: Color(0xFFF0EBE6))),
            ),
      child: Row(
        children: [
          SizedBox(
            width: 66,
            height: 62,
            child: Stack(
              children: [
                _Pic(_roomArt(room)),
                Positioned(
                  left: 34,
                  top: 36,
                  child: _Initials(name: share.name, size: 26),
                ),
              ],
            ),
          ),
          const SizedBox(width: 6),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(share.name, style: Hz.display.copyWith(fontSize: 15)),
                const SizedBox(height: 2),
                Text(
                  homiziText(context, roomLabel),
                  style: const TextStyle(fontSize: 12.5, color: Hz.muted),
                ),
                if (share.billsInr > 0)
                  Text(
                    homiziText(
                      context,
                      'Rent ${formatInr(share.rentInr)} + bills ${formatInr(share.billsInr)}',
                    ),
                    style: const TextStyle(fontSize: 12, color: Hz.muted),
                  ),
              ],
            ),
          ),
          if (field != null)
            SizedBox(
              width: 108,
              child: TextField(
                key: Key('split-custom-$index'),
                controller: field,
                keyboardType: TextInputType.number,
                textAlign: TextAlign.end,
                onChanged: (_) => onCustomChanged(),
                style: Hz.display.copyWith(fontSize: 15),
                decoration: InputDecoration(
                  isDense: true,
                  prefixText: '₹ ',
                  contentPadding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 10,
                  ),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide: const BorderSide(color: Hz.line),
                  ),
                ),
              ),
            )
          else
            Text(
              formatInr(share.totalInr),
              key: Key('split-amount-$index'),
              style: Hz.display.copyWith(fontSize: 15),
            ),
        ],
      ),
    );
  }
}

const _shareColors = [
  Color(0xFFF75620),
  Color(0xFFFFA27F),
  Color(0xFFFFD3C2),
  Color(0xFFE0A58C),
  Color(0xFFFFC2A8),
];

/// `.tot`: total, picture, a bar of everyone's share and a legend.
class _TotalCard extends StatelessWidget {
  const _TotalCard({
    required this.ok,
    required this.label,
    required this.amount,
    required this.shares,
  });

  final bool ok;
  final String label;
  final String? amount;
  final List<PersonShare> shares;

  @override
  Widget build(BuildContext context) {
    final money = amount;
    final total = shares.fold<int>(0, (sum, s) => sum + s.totalInr);
    return Container(
      key: const Key('split-total-check'),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: ok
              ? const [Hz.wash, Colors.white]
              : const [Hz.dangerWash, Colors.white],
        ),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: ok ? const Color(0xFFF6E4D9) : const Color(0xFFF5C2C0),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: money == null
                    ? Text(
                        label,
                        key: const Key('split-total'),
                        style: const TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w700,
                          color: Hz.danger,
                        ),
                      )
                    : Text.rich(
                        TextSpan(
                          children: [
                            TextSpan(
                              text: label.substring(
                                0,
                                label.length - money.length,
                              ),
                              style: const TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w500,
                                color: Hz.muted,
                              ),
                            ),
                            TextSpan(
                              text: money,
                              style: Hz.display.copyWith(
                                fontSize: 28,
                                height: 1.15,
                              ),
                            ),
                          ],
                        ),
                        key: const Key('split-total'),
                      ),
              ),
              const _Pic('paid_both', size: 68),
            ],
          ),
          if (total > 0) ...[
            const SizedBox(height: 12),
            SizedBox(
              height: 10,
              child: Row(
                children: [
                  for (final (i, share) in shares.indexed) ...[
                    if (i > 0) const SizedBox(width: 4),
                    Expanded(
                      flex: share.totalInr <= 0 ? 1 : share.totalInr,
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          color: _shareColors[i % _shareColors.length],
                          borderRadius: BorderRadius.circular(99),
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 14,
              runSpacing: 4,
              children: [
                for (final (i, share) in shares.indexed)
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Container(
                        width: 8,
                        height: 8,
                        decoration: BoxDecoration(
                          color: _shareColors[i % _shareColors.length],
                          shape: BoxShape.circle,
                        ),
                      ),
                      const SizedBox(width: 5),
                      // RichText keeps the legend out of name lookups.
                      RichText(
                        text: TextSpan(
                          text: _initials(share.name),
                          style: const TextStyle(
                            fontSize: 11.5,
                            color: Hz.muted,
                          ),
                        ),
                      ),
                    ],
                  ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

class _AgreeRow extends StatelessWidget {
  const _AgreeRow({
    required this.index,
    required this.share,
    required this.agreed,
    required this.onTap,
  });

  final int index;
  final PersonShare share;
  final bool agreed;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      checked: agreed,
      button: true,
      child: InkWell(
        key: Key('split-agree-$index'),
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          decoration: index == 0
              ? null
              : const BoxDecoration(
                  border: Border(top: BorderSide(color: Color(0xFFF0EBE6))),
                ),
          child: Row(
            children: [
              _Initials(name: share.name, size: 36),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  homiziText(
                    context,
                    '${share.name} agrees to ${formatInr(share.totalInr)}',
                  ),
                  style: const TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                    color: Hz.ink,
                  ),
                ),
              ),
              AnimatedContainer(
                duration: const Duration(milliseconds: 180),
                width: 26,
                height: 26,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: agreed ? HomiziColors.success : Colors.white,
                  border: Border.all(
                    color: agreed ? HomiziColors.success : Hz.line,
                    width: 1.5,
                  ),
                ),
                child: agreed
                    ? const Icon(
                        Icons.check_rounded,
                        size: 17,
                        color: Colors.white,
                      )
                    : null,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _HowItWorks extends StatelessWidget {
  const _HowItWorks();

  @override
  Widget build(BuildContext context) {
    const points = <(String, String)>[
      (
        'home_master_room',
        'Considers room size (larger vs standard vs smaller).',
      ),
      (
        'am_balcony',
        'Adds weight for an attached bathroom or private balcony.',
      ),
      ('glass_flatmates', 'Splits a room’s share between the people in it.'),
      ('paid_both', 'You can switch to an equal split or set a custom split.'),
      ('scene_chat', 'Everyone reviews and agrees before it is final.'),
    ];
    return Container(
      key: const Key('split-how'),
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
      decoration: Hz.card(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text.rich(
            TextSpan(
              children: [
                TextSpan(text: '${homiziText(context, 'How the split')} '),
                TextSpan(
                  text: homiziText(context, 'works'),
                  style: Hz.serif.copyWith(color: Hz.orange),
                ),
              ],
            ),
            style: Hz.display.copyWith(fontSize: 16),
          ),
          const SizedBox(height: 6),
          for (final (art, line) in points)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 5),
              child: Row(
                children: [
                  _Pic(art, size: 36),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      homiziText(context, line),
                      style: const TextStyle(
                        fontSize: 13,
                        height: 1.4,
                        color: Hz.ink,
                      ),
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

/// `/tools/split?with=Amit,Rahul` prefills roommates. Up to 11 first names.
List<String> splitRoommatesFromQuery(String? raw) {
  if (raw == null || raw.trim().isEmpty) {
    return const [];
  }
  return [
    for (final part in raw.split(','))
      if (part.trim().isNotEmpty) part.trim().split(' ').first,
  ].take(11).toList();
}
