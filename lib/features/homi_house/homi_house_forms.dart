import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:homizi/core/widgets/current_user_avatar.dart';
import 'package:homizi/core/widgets/homizi_back.dart';
import 'package:homizi/features/homi_house/homi_house_models.dart';
import 'package:homizi/features/homi_house/homi_house_repository.dart';
import 'package:homizi/features/homi_house/homi_house_routes.dart';
import 'package:homizi/features/session/session_controller.dart';
import 'package:homizi/ui/design/hz.dart';
import 'package:homizi/ui/design/hz_audit_flatmate.dart';

/// Create a Homi House: name, size, city and area, rent per bed. Ends on
/// the confirmation screen with the code.
class HomiHouseCreateScreen extends ConsumerStatefulWidget {
  const HomiHouseCreateScreen({super.key});

  @override
  ConsumerState<HomiHouseCreateScreen> createState() =>
      _HomiHouseCreateScreenState();
}

class _HomiHouseCreateScreenState extends ConsumerState<HomiHouseCreateScreen> {
  final _name = TextEditingController();
  final _city = TextEditingController();
  final _area = TextEditingController();
  final _rent = TextEditingController();
  var _layout = '2bhk';

  /// Beds wanted in each bedroom, by its place in the plan.
  final _beds = <int, int>{};
  var _busy = false;
  String? _error;
  var _cityFilled = false;

  @override
  void dispose() {
    _name.dispose();
    _city.dispose();
    _area.dispose();
    _rent.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final name = _name.text.trim();
    // The server uses the city on your profile; the box is only used when
    // the profile has none.
    final profileCity = ref.read(ownCityProvider).asData?.value.trim() ?? '';
    final city = profileCity.isNotEmpty ? profileCity : _city.text.trim();
    final rent = int.tryParse(_rent.text.replaceAll(RegExp(r'[^0-9]'), ''));
    if (name.length < 2) {
      setState(() => _error = 'Give your house a name, like "Kothrud flat".');
      return;
    }
    if (city.length < 2) {
      setState(() => _error = 'Add the city.');
      return;
    }
    if (rent != null && (rent < 500 || rent > 200000)) {
      setState(() => _error = 'Rent a bed between ₹500 and ₹2,00,000.');
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final repo = ref.read(homiHouseRepositoryProvider);
      final house = await repo.create(
        name: name,
        layout: _layout,
        city: city,
        locality: _area.text.trim().isEmpty ? null : _area.text.trim(),
        rentPerBed: rent,
      );
      await _applyBeds(repo, house);
      ref.invalidate(myHomiHouseProvider);
      if (mounted) {
        context.go('${HomiHouseRoutes.done}?made=1');
      }
    } on HomiHouseFailure catch (error) {
      if (mounted) {
        setState(() {
          _busy = false;
          _error = error.message;
        });
      }
    }
  }

  /// Adds or removes open beds so each bedroom has the beds picked above.
  /// The house is already made, so a bed that fails stays for the plan
  /// editor.
  Future<void> _applyBeds(HomiHouseRepository repo, HomiHouse house) async {
    final bedrooms = [
      for (final room in house.rooms)
        if (room.takesBeds && room.kind == 'bedroom') room,
    ];
    for (var i = 0; i < bedrooms.length; i++) {
      final room = bedrooms[i];
      final want = _beds[i];
      if (want == null) {
        continue;
      }
      final have = room.beds.length;
      try {
        for (var k = have; k < want; k++) {
          await repo.addBed(room.id);
        }
        final open = [
          for (final bed in room.beds.reversed)
            if (bed.open) bed,
        ];
        for (var k = 0; k < have - want && k < open.length; k++) {
          await repo.removeBed(open[k].id);
        }
      } on HomiHouseFailure catch (error) {
        debugPrint('homi beds: ${error.message}');
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final city = (ref.watch(ownCityProvider).asData?.value ?? '').trim();
    if (!_cityFilled && city.isNotEmpty) {
      _cityFilled = true;
      _city.text = city;
    }
    // The house's city comes from the profile, so it cannot be changed here.
    final cityFromProfile = city.isNotEmpty;
    final preview = sampleHouse(
      id: 'preview',
      name: '',
      layout: _layout,
      city: '',
      mine: true,
    );
    return Scaffold(
      key: const Key('homi-create-screen'),
      backgroundColor: Colors.white,
      body: SafeArea(
        bottom: false,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            FmTitleBar(
              plain: 'Create your',
              italic: 'Homi House',
              subtitle: 'You start in the first bed. Add beds and move after.',
              onBack: () => HomiziBackButton.leave(context),
            ),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(20, 10, 20, 24),
                children: [
                  _HouseField(
                    label: 'House name',
                    helper: 'Give your house a name, like "Kothrud flat".',
                    child: TextField(
                      key: const Key('homi-name'),
                      controller: _name,
                      maxLength: 40,
                      textCapitalization: TextCapitalization.words,
                      decoration: _houseInput(hint: 'Kothrud flat'),
                    ),
                  ),
                  const SizedBox(height: 16),
                  const Text('Size of the flat', style: _fieldLabel),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      for (final layout in homiLayouts)
                        _LayoutChip(
                          key: Key('homi-layout-$layout'),
                          layout: layout,
                          selected: _layout == layout,
                          onTap: () => setState(() {
                            _layout = layout;
                            _beds.clear();
                          }),
                        ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  _RoomsCard(
                    house: preview,
                    beds: _beds,
                    onBeds: (index, count) =>
                        setState(() => _beds[index] = count),
                  ),
                  const SizedBox(height: 18),
                  _HouseField(
                    label: 'City',
                    helper: cityFromProfile
                        ? 'From your profile. Change it in your profile.'
                        : null,
                    child: TextField(
                      key: const Key('homi-city'),
                      controller: _city,
                      readOnly: cityFromProfile,
                      textCapitalization: TextCapitalization.words,
                      decoration: _houseInput(
                        locked: cityFromProfile,
                        suffix: cityFromProfile
                            ? const Icon(
                                Icons.lock_outline,
                                size: 18,
                                color: Hz.muted,
                              )
                            : null,
                      ),
                    ),
                  ),
                  const SizedBox(height: 14),
                  _HouseField(
                    label: 'Area (optional)',
                    child: TextField(
                      key: const Key('homi-area'),
                      controller: _area,
                      textCapitalization: TextCapitalization.words,
                      decoration: _houseInput(hint: 'Kothrud'),
                    ),
                  ),
                  const SizedBox(height: 14),
                  _HouseField(
                    label: 'Rent for one bed, a month (optional)',
                    helper: 'Between ₹500 and ₹2,00,000.',
                    child: TextField(
                      key: const Key('homi-rent'),
                      controller: _rent,
                      keyboardType: TextInputType.number,
                      inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                      decoration: _houseInput(prefix: '₹ '),
                    ),
                  ),
                  if (_error != null) ...[
                    const SizedBox(height: 12),
                    Text(
                      _error!,
                      style: const TextStyle(
                        color: Hz.danger,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ],
              ),
            ),
            SafeArea(
              top: false,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(20, 8, 20, 16),
                child: FmCta(
                  buttonKey: const Key('homi-create-save'),
                  label: _busy ? 'Creating…' : 'Create house and get code',
                  onPressed: () {
                    if (!_busy) {
                      unawaited(_save());
                    }
                  },
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Join a house with its 6-character code. Ends on the confirmation screen.
class HomiHouseJoinScreen extends ConsumerStatefulWidget {
  const HomiHouseJoinScreen({super.key});

  @override
  ConsumerState<HomiHouseJoinScreen> createState() =>
      _HomiHouseJoinScreenState();
}

class _HomiHouseJoinScreenState extends ConsumerState<HomiHouseJoinScreen> {
  final _code = TextEditingController();
  var _busy = false;
  String? _error;

  @override
  void dispose() {
    _code.dispose();
    super.dispose();
  }

  Future<void> _join() async {
    final code = _code.text.trim().toUpperCase();
    if (!RegExp(r'^[A-Z0-9]{6}$').hasMatch(code)) {
      setState(() => _error = 'The code has 6 letters and numbers.');
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await ref.read(homiHouseRepositoryProvider).join(code);
      ref.invalidate(myHomiHouseProvider);
      if (mounted) {
        context.go('${HomiHouseRoutes.done}?joined=1');
      }
    } on HomiHouseFailure catch (error) {
      if (mounted) {
        setState(() {
          _busy = false;
          _error = error.message;
        });
      }
    }
  }

  Future<void> _paste() async {
    final data = await Clipboard.getData(Clipboard.kTextPlain);
    final text = (data?.text ?? '')
        .replaceAll(RegExp('[^A-Za-z0-9]'), '')
        .toUpperCase();
    if (!mounted || text.isEmpty) {
      return;
    }
    final code = text.length > 6 ? text.substring(0, 6) : text;
    setState(() {
      _code.text = code;
      _error = null;
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      key: const Key('homi-join-screen'),
      backgroundColor: Colors.white,
      body: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
                children: [
                  Align(
                    alignment: Alignment.centerLeft,
                    child: HzBackButton(
                      onPressed: () => HomiziBackButton.leave(context),
                    ),
                  ),
                  const Center(child: FmArt('bhk_3', size: 160, height: 120)),
                  const SizedBox(height: 14),
                  const _HouseHeadline(plain: 'Join a Homi', italic: 'House'),
                  const SizedBox(height: 8),
                  const Text(
                    'Ask a flatmate for the house code. It is in their Homi House.',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: Hz.muted,
                      fontSize: 14.5,
                      height: 1.45,
                    ),
                  ),
                  const SizedBox(height: 20),
                  _CodeBoxes(
                    controller: _code,
                    error: _error,
                    onChanged: () => setState(() => _error = null),
                    onSubmitted: () => unawaited(_join()),
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      const Expanded(
                        child: Text(
                          '6 letters and numbers',
                          style: TextStyle(fontSize: 12.5, color: Hz.muted),
                        ),
                      ),
                      TextButton.icon(
                        key: const Key('homi-code-paste'),
                        onPressed: () => unawaited(_paste()),
                        style: TextButton.styleFrom(foregroundColor: Hz.ink),
                        icon: const Icon(Icons.copy_rounded, size: 16),
                        label: const Text(
                          'Paste code',
                          style: TextStyle(fontWeight: FontWeight.w700),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  const _HowItWorks(
                    steps: [
                      ('glass_flatmates', 'Enter the code from your flatmate'),
                      (
                        'share_double',
                        'Tap your bed on the plan so your face shows there',
                      ),
                      (
                        'scene_chat',
                        'Say hi to your flatmates in the house chat',
                      ),
                    ],
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 16),
              child: FmCta(
                buttonKey: const Key('homi-join-save'),
                label: _busy ? 'Joining…' : 'Join house',
                onPressed: () {
                  if (!_busy) {
                    unawaited(_join());
                  }
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// The end of the create, join and leave flows.
class HomiHouseDoneScreen extends ConsumerWidget {
  const HomiHouseDoneScreen({
    this.made = false,
    this.joined = false,
    super.key,
  });

  final bool made;
  final bool joined;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final house = ref.watch(myHomiHouseProvider).asData?.value;
    final me = ref.watch(sessionProvider).userId;
    // An accepted invite already puts you on your bed, so only ask for a
    // tap when you joined by code and have no bed yet.
    final hasBed = me != null && house?.bedOf(me) != null;
    final left = !made && !joined;
    final joinedText = hasBed
        ? 'Your face is on your bed in the plan. Say hi to your flatmates.'
        : 'Tap your bed on the plan so your face shows there.';
    final title = made
        ? 'Your Homi House is ready'
        : joined
        ? 'You joined ${house?.name ?? 'the house'}'
        : 'You left the Homi House';
    final text = made
        ? 'Share the code with your flatmates. Each one joins and taps their bed, so their face shows on the plan.'
        : joined
        ? joinedText
        : 'You can create a new house or join another one any time.';
    final code = made ? house?.joinCode : null;
    return Scaffold(
      key: const Key('homi-done-screen'),
      backgroundColor: Colors.white,
      body: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(20, 28, 20, 16),
                children: [
                  Center(
                    child: FmArt(
                      made
                          ? 'bhk_3'
                          : joined
                          ? 'role_flatmate'
                          : 'who_friends',
                      size: 150,
                    ),
                  ),
                  const SizedBox(height: 14),
                  if (made)
                    const _HouseHeadline(
                      plain: 'Your Homi House is',
                      italic: 'ready',
                    )
                  else if (left)
                    const _HouseHeadline(
                      plain: 'You',
                      italic: 'left',
                      after: 'the Homi House',
                    )
                  else
                    Text(
                      title,
                      textAlign: TextAlign.center,
                      style: Hz.display.copyWith(fontSize: 25),
                    ),
                  const SizedBox(height: 8),
                  Text(
                    left ? 'Your bed opens up for someone new. $text' : text,
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      color: Hz.muted,
                      fontSize: 14.5,
                      height: 1.45,
                    ),
                  ),
                  if (joined && house != null)
                    _JoinedCard(house: house, me: me),
                  if (code != null) ...[
                    const SizedBox(height: 18),
                    _CodeCard(code: code),
                    const SizedBox(height: 18),
                    const Text('NEXT STEPS', style: Hz.label),
                    const SizedBox(height: 8),
                    const Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          child: _StepTile(
                            art: 'scene_chat',
                            title: 'Share the code',
                            line: 'With the people you live with',
                          ),
                        ),
                        SizedBox(width: 8),
                        Expanded(
                          child: _StepTile(
                            art: 'share_double',
                            title: 'Each taps a bed',
                            line: 'Their face shows on the plan',
                          ),
                        ),
                        SizedBox(width: 8),
                        Expanded(
                          child: _StepTile(
                            art: 'paid_both',
                            title: 'Split the bills',
                            line: 'Once everyone joins',
                          ),
                        ),
                      ],
                    ),
                  ],
                  if (left) ...[
                    const SizedBox(height: 18),
                    const Text('WHAT HAPPENS NEXT', style: Hz.label),
                    const SizedBox(height: 8),
                    const _NextRow(
                      art: 'share_double',
                      title: 'Your bed is open again',
                      line: 'Your old flatmates can add someone new to it.',
                    ),
                    const SizedBox(height: 10),
                    _NextRow(
                      art: 'bhk_2',
                      title: 'Start a new house',
                      line: 'Make a plan for your next flat.',
                      onTap: () => context.go(HomiHouseRoutes.create),
                    ),
                    const SizedBox(height: 10),
                    _NextRow(
                      art: 'glass_flatmates',
                      title: 'Join another house',
                      line: 'Use the code a flatmate shares.',
                      onTap: () => context.go(HomiHouseRoutes.join),
                    ),
                  ],
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  FmCta(
                    buttonKey: const Key('homi-done-open'),
                    label: left ? 'Create or join a house' : 'Open my house',
                    onPressed: () => context.go(HomiHouseRoutes.mine),
                  ),
                  const SizedBox(height: 10),
                  _OutlineButton(
                    buttonKey: const Key('homi-done-home'),
                    label: 'Back to Home',
                    onPressed: () => context.go('/home'),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Canvas HouseJoined: your flatmates and your spot in the plan.
class _JoinedCard extends StatelessWidget {
  const _JoinedCard({required this.house, required this.me});

  final HomiHouse house;
  final String? me;

  @override
  Widget build(BuildContext context) {
    final mates = [
      for (final person in house.occupants)
        if (person.userId != me) person,
    ];
    HomiRoom? room;
    HomiBed? bed;
    for (final r in house.rooms) {
      for (final b in r.beds) {
        if (me != null && b.occupant?.userId == me) {
          room = r;
          bed = b;
        }
      }
    }
    if (mates.isEmpty && bed == null) {
      return const SizedBox.shrink();
    }
    final names = mates.map((m) => m.firstName).toList();
    final who = names.length <= 1
        ? names.join()
        : '${names.sublist(0, names.length - 1).join(', ')} and ${names.last}';
    return Padding(
      key: const Key('homi-joined-card'),
      padding: const EdgeInsets.only(top: 18),
      child: DecoratedBox(
        decoration: Hz.card(),
        child: Column(
          children: [
            if (mates.isNotEmpty)
              Padding(
                padding: const EdgeInsets.all(14),
                child: Row(
                  children: [
                    SizedBox(
                      width: 44.0 + 26 * (mates.take(3).length - 1),
                      height: 44,
                      child: Stack(
                        children: [
                          for (var i = 0; i < mates.take(3).length; i++)
                            Positioned(
                              left: 26.0 * i,
                              child: Container(
                                width: 44,
                                height: 44,
                                alignment: Alignment.center,
                                decoration: BoxDecoration(
                                  color: const Color(0xFFE8EEF9),
                                  shape: BoxShape.circle,
                                  border: Border.all(
                                    color: Colors.white,
                                    width: 2,
                                  ),
                                ),
                                child: Text(
                                  _initials(mates[i].name),
                                  style: const TextStyle(
                                    fontSize: 14,
                                    fontWeight: FontWeight.w800,
                                    color: Color(0xFF24408E),
                                  ),
                                ),
                              ),
                            ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            who,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: Hz.display.copyWith(fontSize: 15),
                          ),
                          const Text(
                            'Live here · your flatmates',
                            style: TextStyle(fontSize: 12.5, color: Hz.muted),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            if (mates.isNotEmpty && bed != null)
              const Divider(
                height: 1,
                indent: 14,
                endIndent: 14,
                color: Color(0xFFF0EBE6),
              ),
            if (bed != null && room != null)
              Padding(
                padding: const EdgeInsets.all(14),
                child: Row(
                  children: [
                    const FmArt('home_room', size: 40),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            '${room.label} · Bed ${bed.position}',
                            style: const TextStyle(
                              fontSize: 14.5,
                              fontWeight: FontWeight.w700,
                              color: Hz.ink,
                            ),
                          ),
                          const Text(
                            'Your spot in the plan',
                            style: TextStyle(fontSize: 12.5, color: Hz.muted),
                          ),
                        ],
                      ),
                    ),
                    Container(
                      height: 24,
                      padding: const EdgeInsets.symmetric(horizontal: 9),
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: const Color(0xFFE7F5EC),
                        borderRadius: BorderRadius.circular(99),
                      ),
                      child: const Text(
                        'Yours',
                        style: TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w700,
                          color: Color(0xFF1E6B3A),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }
}

String _initials(String name) {
  final parts = name.trim().split(RegExp(r'\s+')).where((p) => p.isNotEmpty);
  return parts.take(2).map((p) => p[0].toUpperCase()).join();
}

const _fieldLabel = TextStyle(
  fontSize: 13.5,
  fontWeight: FontWeight.w700,
  color: Hz.ink,
);

/// The canvas text box: white, 14px corners, a warm thin border.
InputDecoration _houseInput({
  String? hint,
  String? prefix,
  Widget? suffix,
  bool locked = false,
}) {
  OutlineInputBorder edge(Color color, [double width = 1]) =>
      OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: BorderSide(color: color, width: width),
      );
  return InputDecoration(
    hintText: hint,
    prefixText: prefix,
    suffixIcon: suffix,
    filled: true,
    fillColor: locked ? const Color(0xFFF5F1EC) : Colors.white,
    counterText: '',
    contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 15),
    enabledBorder: edge(Hz.line),
    border: edge(Hz.line),
    focusedBorder: edge(locked ? Hz.line : Hz.accent, 1.5),
    errorBorder: edge(Hz.danger),
    focusedErrorBorder: edge(Hz.danger, 1.5),
  );
}

/// A bold label above the box and a small line under it.
class _HouseField extends StatelessWidget {
  const _HouseField({required this.label, required this.child, this.helper});

  final String label;
  final String? helper;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(label, style: _fieldLabel),
        const SizedBox(height: 8),
        child,
        if (helper != null) ...[
          const SizedBox(height: 6),
          Text(helper!, style: const TextStyle(fontSize: 12.5, color: Hz.ink)),
        ],
      ],
    );
  }
}

/// A flat size with its little plan picture; orange when chosen.
class _LayoutChip extends StatelessWidget {
  const _LayoutChip({
    required this.layout,
    required this.selected,
    required this.onTap,
    super.key,
  });

  final String layout;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final art = switch (layout) {
      '1rk' => 'bhk_1rk',
      '1bhk' => 'bhk_1',
      '2bhk' => 'bhk_2',
      '3bhk' => 'bhk_3',
      _ => 'bhk_4',
    };
    return Semantics(
      button: true,
      selected: selected,
      label: 'Size of the flat: ${homiLayoutLabel(layout)}',
      excludeSemantics: true,
      child: GestureDetector(
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          height: 42,
          padding: const EdgeInsets.fromLTRB(8, 0, 14, 0),
          decoration: BoxDecoration(
            color: selected ? const Color(0xFFFFF1EB) : Colors.white,
            borderRadius: BorderRadius.circular(999),
            border: Border.all(
              color: selected ? const Color(0xFFF2B79F) : Hz.line,
            ),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              FmArt(art, size: 26),
              const SizedBox(width: 6),
              Text(
                homiLayoutLabel(layout),
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  color: selected ? const Color(0xFFB3330F) : Hz.ink,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// A centred display title with one italic orange word.
class _HouseHeadline extends StatelessWidget {
  const _HouseHeadline({
    required this.plain,
    required this.italic,
    this.after = '',
  });

  final String plain;
  final String italic;
  final String after;

  @override
  Widget build(BuildContext context) {
    return Text.rich(
      TextSpan(
        children: [
          TextSpan(text: '$plain '),
          TextSpan(text: italic, style: Hz.serif.copyWith(fontSize: 26)),
          if (after.isNotEmpty) TextSpan(text: ' $after'),
        ],
      ),
      textAlign: TextAlign.center,
      style: Hz.display.copyWith(fontSize: 25),
    );
  }
}

/// "How it works": numbered steps on a warm card, a picture on each.
class _HowItWorks extends StatelessWidget {
  const _HowItWorks({required this.steps});

  final List<(String, String)> steps;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 14, 12, 8),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: const Color(0xFFF5DDD0)),
        gradient: const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xFFFFF6F1), Colors.white],
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text('HOW IT WORKS', style: Hz.label),
          const SizedBox(height: 8),
          for (var i = 0; i < steps.length; i++)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Row(
                children: [
                  Container(
                    width: 26,
                    height: 26,
                    alignment: Alignment.center,
                    decoration: const BoxDecoration(
                      color: Hz.accent,
                      shape: BoxShape.circle,
                    ),
                    child: Text(
                      '${i + 1}',
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 12.5,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      steps[i].$2,
                      style: const TextStyle(
                        fontSize: 14,
                        color: Hz.ink,
                        height: 1.35,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  FmArt(steps[i].$1, size: 42),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

/// The house code in six boxes on a dashed-look peach card, with Copy.
class _CodeCard extends StatelessWidget {
  const _CodeCard({required this.code});

  final String code;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(12, 16, 12, 16),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: const Color(0xFFF2B79F)),
        gradient: const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xFFFFF1EB), Color(0xFFFFF8F4)],
        ),
      ),
      child: Column(
        children: [
          const Text('HOUSE CODE', style: Hz.label),
          const SizedBox(height: 8),
          Semantics(
            label: 'House code $code',
            excludeSemantics: true,
            child: Stack(
              alignment: Alignment.center,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    for (final letter in code.split(''))
                      Container(
                        width: 40,
                        height: 46,
                        margin: const EdgeInsets.symmetric(horizontal: 3),
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: const Color(0xFFF2B79F)),
                        ),
                        child: Text(
                          letter,
                          style: Hz.display.copyWith(fontSize: 22),
                        ),
                      ),
                  ],
                ),
                // The code as one piece of text, so it can be selected and
                // found; the boxes above draw it.
                Opacity(
                  opacity: 0,
                  child: SelectableText(code, key: const Key('homi-done-code')),
                ),
              ],
            ),
          ),
          const SizedBox(height: 8),
          const Text(
            'Share it only with people who live in this flat.',
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 12, color: Hz.muted),
          ),
          const SizedBox(height: 10),
          TextButton.icon(
            onPressed: () {
              unawaited(Clipboard.setData(ClipboardData(text: code)));
              ScaffoldMessenger.of(
                context,
              ).showSnackBar(const SnackBar(content: Text('Code copied.')));
            },
            style: TextButton.styleFrom(
              foregroundColor: Hz.ink,
              backgroundColor: Colors.white,
              padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(999),
                side: const BorderSide(color: Color(0xFFF0E6DE)),
              ),
            ),
            icon: const Icon(Icons.copy_rounded, size: 17),
            label: const Text(
              'Copy code',
              style: TextStyle(fontWeight: FontWeight.w700),
            ),
          ),
        ],
      ),
    );
  }
}

/// A small next-step tile: picture, title, line.
class _StepTile extends StatelessWidget {
  const _StepTile({required this.art, required this.title, required this.line});

  final String art;
  final String title;
  final String line;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(8, 10, 8, 12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFF0E6DE)),
      ),
      child: Column(
        children: [
          FmArt(art, size: 52),
          const SizedBox(height: 6),
          Text(
            title,
            textAlign: TextAlign.center,
            style: const TextStyle(
              fontSize: 12.5,
              fontWeight: FontWeight.w700,
              color: Hz.ink,
            ),
          ),
          Text(
            line,
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 11, color: Hz.muted),
          ),
        ],
      ),
    );
  }
}

/// A "What happens next" row: picture, title and line, an arrow if tappable.
class _NextRow extends StatelessWidget {
  const _NextRow({
    required this.art,
    required this.title,
    required this.line,
    this.onTap,
  });

  final String art;
  final String title;
  final String line;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.white,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(18),
        side: const BorderSide(color: Color(0xFFF0E6DE)),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(12, 12, 12, 12),
          child: Row(
            children: [
              FmArt(art, size: 54),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(title, style: Hz.display.copyWith(fontSize: 14.5)),
                    Text(
                      line,
                      style: const TextStyle(fontSize: 12.5, color: Hz.muted),
                    ),
                  ],
                ),
              ),
              if (onTap != null)
                const Icon(Icons.chevron_right_rounded, color: Hz.ink),
            ],
          ),
        ),
      ),
    );
  }
}

/// `.btn.sec`: white, thin warm border, ink text.
class _OutlineButton extends StatelessWidget {
  const _OutlineButton({
    required this.buttonKey,
    required this.label,
    required this.onPressed,
  });

  final Key buttonKey;
  final String label;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      child: GestureDetector(
        key: buttonKey,
        onTap: onPressed,
        child: Container(
          height: 54,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: Hz.line, width: 1.5),
          ),
          child: Text(
            label,
            style: const TextStyle(
              fontFamily: 'PlusJakartaSans',
              fontSize: 17,
              fontWeight: FontWeight.w700,
              color: Hz.ink,
            ),
          ),
        ),
      ),
    );
  }
}

/// Six code boxes with a dash after the third, over one hidden field.
class _CodeBoxes extends StatefulWidget {
  const _CodeBoxes({
    required this.controller,
    required this.error,
    required this.onChanged,
    required this.onSubmitted,
  });

  final TextEditingController controller;
  final String? error;
  final VoidCallback onChanged;
  final VoidCallback onSubmitted;

  @override
  State<_CodeBoxes> createState() => _CodeBoxesState();
}

class _CodeBoxesState extends State<_CodeBoxes> {
  final _focus = FocusNode();

  @override
  void initState() {
    super.initState();
    widget.controller.addListener(_redraw);
    _focus.addListener(_redraw);
  }

  @override
  void dispose() {
    widget.controller.removeListener(_redraw);
    _focus.dispose();
    super.dispose();
  }

  void _redraw() {
    if (mounted) {
      setState(() {});
    }
  }

  Widget _box(String char, bool active) {
    return Expanded(
      child: Container(
        height: 60,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: active ? Hz.accent : Hz.line,
            width: active ? 2 : 1.5,
          ),
        ),
        child: Text(char, style: Hz.display.copyWith(fontSize: 24)),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final text = widget.controller.text.toUpperCase();
    final at = text.length.clamp(0, 5);
    final boxes = <Widget>[];
    for (var i = 0; i < 6; i++) {
      if (i == 3) {
        boxes.add(
          Container(
            width: 10,
            height: 2,
            margin: const EdgeInsets.symmetric(horizontal: 4),
            color: Hz.line,
          ),
        );
      } else if (i > 0) {
        boxes.add(const SizedBox(width: 8));
      }
      boxes.add(
        _box(
          i < text.length ? text[i] : '',
          _focus.hasFocus && i == at && text.length < 6,
        ),
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Stack(
          children: [
            Row(children: boxes),
            Positioned.fill(
              child: Opacity(
                opacity: 0.01,
                child: TextField(
                  key: const Key('homi-code-input'),
                  controller: widget.controller,
                  focusNode: _focus,
                  maxLength: 6,
                  autofocus: true,
                  showCursor: false,
                  enableInteractiveSelection: false,
                  textCapitalization: TextCapitalization.characters,
                  inputFormatters: [
                    FilteringTextInputFormatter.allow(RegExp('[A-Za-z0-9]')),
                  ],
                  decoration: const InputDecoration(
                    border: InputBorder.none,
                    counterText: '',
                  ),
                  onChanged: (_) => widget.onChanged(),
                  onSubmitted: (_) => widget.onSubmitted(),
                ),
              ),
            ),
          ],
        ),
        if (widget.error != null) ...[
          const SizedBox(height: 6),
          Text(
            widget.error!,
            style: const TextStyle(fontSize: 12.5, color: Hz.danger),
          ),
        ],
      ],
    );
  }
}

/// "Rooms and beds": how many beds each bedroom has, then the plan tiles.
class _RoomsCard extends StatelessWidget {
  const _RoomsCard({
    required this.house,
    required this.beds,
    required this.onBeds,
  });

  final HomiHouse house;
  final Map<int, int> beds;
  final void Function(int index, int count) onBeds;

  @override
  Widget build(BuildContext context) {
    final bedrooms = [
      for (final room in house.rooms)
        if (room.kind == 'bedroom') room,
    ];
    int count(int i) => beds[i] ?? bedrooms[i].beds.length.clamp(1, 3);
    final total = [
      for (var i = 0; i < bedrooms.length; i++) count(i),
    ].fold<int>(0, (a, b) => a + b);
    final rows = <Widget>[];
    for (var i = 0; i < bedrooms.length; i++) {
      if (i > 0) {
        rows.add(const Divider(height: 1, color: Color(0xFFF0EBE6)));
      }
      rows.add(
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 10),
          child: Row(
            children: [
              const FmArt('home_room', size: 40),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      bedrooms[i].label,
                      style: Hz.display.copyWith(
                        fontSize: 14.5,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    Text(
                      i == 0 ? 'Your room · how many beds?' : 'How many beds?',
                      style: const TextStyle(fontSize: 12.5, color: Hz.muted),
                    ),
                  ],
                ),
              ),
              _BedCount(
                key: Key('homi-beds-$i'),
                value: count(i),
                onChanged: (value) => onBeds(i, value),
              ),
            ],
          ),
        ),
      );
    }
    var bedroomNo = 0;
    final tiles = <Widget>[
      for (final room in house.rooms)
        _PlanTile(
          label: room.kind == 'bedroom' && bedroomNo++ == 0
              ? '${room.label} · you'
              : room.label,
          art: switch (room.kind) {
            'bedroom' => 'home_room',
            'hall' => 'furnished',
            'kitchen' => 'am_cook',
            _ => 'bath_shared',
          },
          copies: room.kind == 'bedroom'
              ? count(bedrooms.indexOf(room)).clamp(1, 3)
              : 1,
        ),
    ];
    return DecoratedBox(
      decoration: Hz.card(),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    'Rooms and beds',
                    style: Hz.display.copyWith(fontSize: 15),
                  ),
                ),
                const Text(
                  'Follows the flat size',
                  style: TextStyle(fontSize: 12, color: Hz.muted),
                ),
              ],
            ),
            const SizedBox(height: 4),
            ...rows,
            const SizedBox(height: 8),
            const Text('YOUR PLAN', style: Hz.label),
            const SizedBox(height: 8),
            GridView.count(
              crossAxisCount: 3,
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              mainAxisSpacing: 8,
              crossAxisSpacing: 8,
              childAspectRatio: 1.25,
              children: tiles,
            ),
            const SizedBox(height: 10),
            Text(
              [
                if (bedrooms.isNotEmpty)
                  '${bedrooms.length} ${bedrooms.length == 1 ? 'bedroom' : 'bedrooms'}',
                '$total ${total == 1 ? 'bed' : 'beds'}',
                'you take Bed 1',
              ].join(' · '),
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.w600,
                color: Hz.muted,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// A 1 · 2 · 3 picker on a sand track; the picked number sits on white.
class _BedCount extends StatelessWidget {
  const _BedCount({required this.value, required this.onChanged, super.key});

  final int value;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 44,
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(
        color: const Color(0xFFF0EBE6),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (var n = 1; n <= 3; n++)
            Semantics(
              button: true,
              selected: value == n,
              label: '$n beds',
              excludeSemantics: true,
              child: GestureDetector(
                onTap: () => onChanged(n),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 200),
                  width: 38,
                  height: 38,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: value == n ? Colors.white : Colors.transparent,
                    boxShadow: value == n
                        ? const [
                            BoxShadow(
                              color: Color(0x1A172033),
                              blurRadius: 6,
                              offset: Offset(0, 2),
                            ),
                          ]
                        : null,
                  ),
                  child: Text(
                    '$n',
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w700,
                      color: value == n ? Hz.accent : const Color(0xFF4A5262),
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// One dashed tile of "YOUR PLAN".
class _PlanTile extends StatelessWidget {
  const _PlanTile({
    required this.label,
    required this.art,
    required this.copies,
  });

  final String label;
  final String art;
  final int copies;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: const Color(0xFFE2DCD6)),
      ),
      child: Padding(
        padding: const EdgeInsets.all(6),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [for (var i = 0; i < copies; i++) FmArt(art, size: 26)],
            ),
            const SizedBox(height: 6),
            Text(
              label,
              textAlign: TextAlign.center,
              maxLines: 2,
              style: const TextStyle(
                fontSize: 11.5,
                fontWeight: FontWeight.w600,
                color: Hz.ink,
                height: 1.2,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
