import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:homizi/core/theme/homizi_colors.dart';
import 'package:homizi/core/widgets/current_user_avatar.dart';
import 'package:homizi/core/widgets/homizi_back.dart';
import 'package:homizi/features/homi_house/homi_house_models.dart';
import 'package:homizi/features/homi_house/homi_house_plan.dart';
import 'package:homizi/features/homi_house/homi_house_repository.dart';
import 'package:homizi/features/homi_house/homi_house_routes.dart';
import 'package:homizi/features/session/session_controller.dart';
import 'package:homizi/ui/kit/option_tile.dart';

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
      await ref
          .read(homiHouseRepositoryProvider)
          .create(
            name: name,
            layout: _layout,
            city: city,
            locality: _area.text.trim().isEmpty ? null : _area.text.trim(),
            rentPerBed: rent,
          );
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
      backgroundColor: HomiziColors.soft,
      appBar: AppBar(
        backgroundColor: HomiziColors.soft,
        leading: const HomiziBackButton(),
        title: const Text('Create your Homi House'),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 120),
        children: [
          const Text(
            'Size of the flat',
            style: TextStyle(fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 8),
          OptionGrid(
            minTileWidth: 96,
            children: [
              for (final layout in homiLayouts)
                OptionTile(
                  key: Key('homi-layout-$layout'),
                  dense: true,
                  label: homiLayoutLabel(layout),
                  group: 'Size of the flat',
                  selected: _layout == layout,
                  onTap: () => setState(() => _layout = layout),
                ),
            ],
          ),
          const SizedBox(height: 8),
          HomiHousePlan(house: preview, compact: true),
          const Text(
            'You start in the first bed. Add beds and move after.',
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 12, color: HomiziColors.muted),
          ),
          const SizedBox(height: 16),
          TextField(
            key: const Key('homi-name'),
            controller: _name,
            maxLength: 40,
            textCapitalization: TextCapitalization.words,
            decoration: const InputDecoration(
              labelText: 'House name',
              hintText: 'Kothrud flat',
            ),
          ),
          TextField(
            key: const Key('homi-city'),
            controller: _city,
            readOnly: cityFromProfile,
            textCapitalization: TextCapitalization.words,
            decoration: InputDecoration(
              labelText: 'City',
              helperText: cityFromProfile
                  ? 'From your profile. Change it in your profile.'
                  : null,
              suffixIcon: cityFromProfile
                  ? const Icon(Icons.lock_outline, size: 18)
                  : null,
            ),
          ),
          const SizedBox(height: 8),
          TextField(
            key: const Key('homi-area'),
            controller: _area,
            textCapitalization: TextCapitalization.words,
            decoration: const InputDecoration(
              labelText: 'Area (optional)',
              hintText: 'Kothrud',
            ),
          ),
          const SizedBox(height: 8),
          TextField(
            key: const Key('homi-rent'),
            controller: _rent,
            keyboardType: TextInputType.number,
            inputFormatters: [FilteringTextInputFormatter.digitsOnly],
            decoration: const InputDecoration(
              labelText: 'Rent for one bed, a month (optional)',
              prefixText: '₹ ',
            ),
          ),
          if (_error != null) ...[
            const SizedBox(height: 12),
            Text(_error!, style: const TextStyle(color: HomiziColors.error)),
          ],
          const SizedBox(height: 20),
          FilledButton(
            key: const Key('homi-create-save'),
            onPressed: _busy ? null : () => unawaited(_save()),
            child: Text(_busy ? 'Creating…' : 'Create house and get code'),
          ),
        ],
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

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      key: const Key('homi-join-screen'),
      backgroundColor: HomiziColors.soft,
      appBar: AppBar(
        backgroundColor: HomiziColors.soft,
        leading: const HomiziBackButton(),
        title: const Text('Join a Homi House'),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 120),
        children: [
          const Text(
            'Ask a flatmate for the house code. It is in their Homi House.',
            style: TextStyle(color: HomiziColors.muted, height: 1.4),
          ),
          const SizedBox(height: 16),
          TextField(
            key: const Key('homi-code-input'),
            controller: _code,
            maxLength: 6,
            autofocus: true,
            textAlign: TextAlign.center,
            textCapitalization: TextCapitalization.characters,
            inputFormatters: [
              FilteringTextInputFormatter.allow(RegExp('[A-Za-z0-9]')),
            ],
            style: const TextStyle(
              fontFamily: 'PlusJakartaSans',
              fontSize: 28,
              letterSpacing: 8,
              fontWeight: FontWeight.w800,
            ),
            decoration: InputDecoration(
              hintText: 'K7P2QX',
              errorText: _error,
              counterText: '',
            ),
            onSubmitted: (_) => unawaited(_join()),
          ),
          const SizedBox(height: 20),
          FilledButton(
            key: const Key('homi-join-save'),
            onPressed: _busy ? null : () => unawaited(_join()),
            child: Text(_busy ? 'Joining…' : 'Join house'),
          ),
        ],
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
    return Scaffold(
      key: const Key('homi-done-screen'),
      backgroundColor: HomiziColors.soft,
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const CircleAvatar(
                radius: 36,
                backgroundColor: HomiziColors.accentWash,
                child: Icon(
                  Icons.check_rounded,
                  size: 40,
                  color: HomiziColors.primary,
                ),
              ),
              const SizedBox(height: 18),
              Text(
                title,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontFamily: 'PlusJakartaSans',
                  fontSize: 24,
                  fontWeight: FontWeight.w800,
                  color: HomiziColors.ink,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                text,
                textAlign: TextAlign.center,
                style: const TextStyle(color: HomiziColors.muted, height: 1.4),
              ),
              if (made && house?.joinCode != null) ...[
                const SizedBox(height: 20),
                SelectableText(
                  house!.joinCode!,
                  key: const Key('homi-done-code'),
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    fontFamily: 'PlusJakartaSans',
                    fontSize: 34,
                    letterSpacing: 8,
                    fontWeight: FontWeight.w800,
                    color: HomiziColors.ink,
                  ),
                ),
                TextButton.icon(
                  onPressed: () {
                    unawaited(
                      Clipboard.setData(ClipboardData(text: house.joinCode!)),
                    );
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(content: Text('Code copied.')),
                    );
                  },
                  icon: const Icon(Icons.copy),
                  label: const Text('Copy code'),
                ),
              ],
              const SizedBox(height: 24),
              FilledButton(
                key: const Key('homi-done-open'),
                onPressed: () => context.go(HomiHouseRoutes.mine),
                child: Text(left ? 'Create or join a house' : 'Open my house'),
              ),
              const SizedBox(height: 8),
              TextButton(
                key: const Key('homi-done-home'),
                onPressed: () => context.go('/home'),
                child: const Text('Back to Home'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
