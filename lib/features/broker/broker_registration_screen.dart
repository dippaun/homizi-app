import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:homizi/core/l10n/translate.dart';
import 'package:homizi/core/location/city_locality_field.dart';
import 'package:homizi/core/location/location_models.dart';
import 'package:homizi/core/location/place_autocomplete_field.dart';
import 'package:homizi/core/routing/route_paths.dart';
import 'package:homizi/core/theme/homizi_colors.dart';
import 'package:homizi/features/account/account_gateway.dart';
import 'package:homizi/features/account/account_providers.dart';
import 'package:homizi/features/broker/broker_auth.dart';
import 'package:homizi/features/broker/broker_profile.dart';
import 'package:homizi/features/broker/broker_providers.dart';
import 'package:homizi/features/discovery/data/locality_seed.dart';
import 'package:homizi/features/profile/avatar_actions.dart';
import 'package:homizi/features/session/session_controller.dart';
import 'package:homizi/features/session/session_state.dart';
import 'package:homizi/ui/design/hz.dart';
import 'package:homizi/ui/design/hz_batch2.dart';
import 'package:homizi/ui/design/hz_final_broker.dart';
import 'package:homizi/ui/design/hz_owner.dart';
import 'package:homizi/ui/design/hz_signup.dart';
import 'package:homizi/ui/design/hz_social.dart';
import 'package:homizi/ui/kit/homizi_loader.dart';

class BrokerRegistrationScreen extends ConsumerStatefulWidget {
  const BrokerRegistrationScreen({super.key});

  @override
  ConsumerState<BrokerRegistrationScreen> createState() =>
      _BrokerRegistrationScreenState();
}

class _BrokerRegistrationScreenState
    extends ConsumerState<BrokerRegistrationScreen> {
  final _name = TextEditingController();
  final _agency = TextEditingController();
  final _rera = TextEditingController();
  final _locality = TextEditingController();
  final _phone = TextEditingController();
  final _cities = <String>{};
  final _localities = <String>[];
  var _years = 0;

  /// The experience chip that is on, or null before the broker picks one.

  /// The account photo, shared with the profile page.
  String? _avatar;
  String _accountName = '';
  var _loading = true;
  var _busy = false;
  var _confirmed = false;
  List<String> _errors = const [];

  /// Details the server still needs, shown on the confirmation.
  List<String> _missing = const [];

  @override
  void initState() {
    super.initState();
    for (final field in [_name, _agency, _rera, _locality, _phone]) {
      var seen = field.text;
      field.addListener(() {
        if (field.text == seen) {
          return;
        }
        seen = field.text;
        if (mounted) {
          setState(_clearErrors);
        }
      });
    }
    unawaited(_load());
    unawaited(_loadAvatar());
  }

  /// The account photo and name, so the canvas photo slot shows them.
  Future<void> _loadAvatar() async {
    try {
      final profile = await ref
          .read(accountGatewayProvider)
          .loadTenantProfile();
      if (!mounted) {
        return;
      }
      setState(() {
        _avatar = profile.avatarUrl;
        _accountName = profile.displayName;
      });
    } on AccountFailure {
      // Signed out or no member card yet: the initials stay.
    }
  }

  Future<void> _changeAvatar() {
    return chooseProfilePhoto(
      context: context,
      gateway: ref.read(accountGatewayProvider),
      photoRef: _avatar,
      onSaved: (next) {
        if (mounted) {
          setState(() => _avatar = next);
        }
      },
    );
  }

  /// The person changed the form, so the last error lines no longer apply.
  /// Called inside setState.
  void _clearErrors() {
    _errors = const [];
  }

  /// After a successful Save only: the account opens as a broker.
  Future<String?> _becomeBroker() async {
    final session = ref.read(sessionProvider);
    if (session.homiziWire == 'broker') {
      return null;
    }
    if (session.phase != SessionPhase.needsRole &&
        session.phase != SessionPhase.ready) {
      return null;
    }
    return ref.read(sessionProvider.notifier).selectPrimaryRole('broker');
  }

  Future<void> _back() async {
    final router = GoRouter.maybeOf(context);
    if (router == null) {
      return;
    }
    final back = GoRouterState.of(context).uri.queryParameters['back'];
    final target = back != null && back.startsWith('/') && !back.contains('..')
        ? back.split('?').first
        : RoutePaths.home;
    router.go(target);
  }

  @override
  void dispose() {
    _name.dispose();
    _agency.dispose();
    _rera.dispose();
    _locality.dispose();
    _phone.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    try {
      final loaded = await ref.read(brokerGatewayProvider).load();
      if (loaded != null && mounted) {
        _name.text = loaded.fullName;
        _agency.text = loaded.agencyName;
        _rera.text = loaded.reraNumber;
        _phone.text = loaded.phone;
        _cities.addAll(loaded.cities);
        _localities.addAll(loaded.localities);
        _years = loaded.yearsExperience;
      }
    } on BrokerFailure {
      // A missing row is a new registration.
    }
    if (mounted) {
      setState(() => _loading = false);
    }
  }

  BrokerProfileDraft _draft() {
    final pending = _locality.text.trim();
    return BrokerProfileDraft(
      fullName: _name.text,
      agencyName: _agency.text,
      reraNumber: _rera.text,
      cities: _cities.toList(),
      localities: [
        ..._localities,
        if (pending.isNotEmpty && !_localities.contains(pending)) pending,
      ],
      phone: _phone.text,
      yearsExperience: _years,
    );
  }

  Future<void> _save() async {
    final pending = _locality.text.trim();
    if (pending.isNotEmpty && !_localities.contains(pending)) {
      _localities.add(pending);
      _locality.clear();
    }
    final draft = _draft();
    final issues = draft.errors();
    if (issues.isNotEmpty) {
      setState(() => _errors = issues);
      return;
    }
    setState(() {
      _busy = true;
      _errors = const [];
    });
    try {
      final missing = await ref.read(brokerGatewayProvider).save(draft);
      final roleError = await _becomeBroker();
      if (!mounted) {
        return;
      }
      if (roleError != null) {
        setState(() {
          _busy = false;
          _errors = [roleError];
        });
        return;
      }
      setState(() {
        _busy = false;
        _missing = missing;
        _confirmed = true;
      });
    } on BrokerFailure catch (error) {
      if (!mounted) {
        return;
      }
      setState(() {
        _busy = false;
        _errors = [error.message];
      });
    }
  }

  void _open(String path) {
    if (GoRouter.maybeOf(context) != null) {
      context.go(path);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) {
      return const Scaffold(
        backgroundColor: Colors.white,
        body: Center(child: HomiziLoader()),
      );
    }
    final phase = ref.watch(sessionProvider).phase;
    final signedOut =
        phase == SessionPhase.signedOut || phase == SessionPhase.booting;
    if (_confirmed) {
      return _confirmation(context);
    }
    final nameOk = _name.text.trim().length >= 2;
    final agencyOk = _agency.text.trim().length >= 2;
    final rera = _rera.text.trim();
    final reraOk = rera.isNotEmpty && brokerReraPattern.hasMatch(rera);
    final phoneOk = BrokerProfileDraft(phone: _phone.text).phoneE164 != null;
    return Scaffold(
      key: const Key('broker-registration-screen'),
      backgroundColor: Colors.white,
      body: SafeArea(
        bottom: false,
        child: Column(
          children: [
            _header(context, 'Tell seekers who you are'),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(20, 18, 20, 24),
                children: [
                  HzBrokerAvatar(
                    key: const Key('broker-avatar'),
                    name: _accountName.trim().isNotEmpty
                        ? _accountName
                        : _name.text,
                    photoRef: _avatar,
                    onChange: signedOut
                        ? null
                        : () => unawaited(_changeAvatar()),
                  ),
                  const HzSectionHead(
                    'About you',
                    note: 'Shown on your profile',
                  ),
                  const HzBrokerLabel('Your name'),
                  TextField(
                    key: const Key('broker-name'),
                    controller: _name,
                    style: hzBrokerFieldText,
                    textCapitalization: TextCapitalization.words,
                    decoration: hzBrokerField(
                      context,
                      art: 'job_working',
                      ok: nameOk,
                    ),
                  ),
                  const SizedBox(height: 14),
                  const HzBrokerLabel('Agency name'),
                  TextField(
                    key: const Key('broker-agency'),
                    controller: _agency,
                    style: hzBrokerFieldText,
                    textCapitalization: TextCapitalization.words,
                    decoration: hzBrokerField(
                      context,
                      art: 'broker_agency',
                      ok: agencyOk,
                    ),
                  ),
                  const SizedBox(height: 14),
                  const HzBrokerLabel('RERA registration number'),
                  TextField(
                    key: const Key('broker-rera'),
                    controller: _rera,
                    style: hzBrokerFieldText,
                    decoration: hzBrokerField(
                      context,
                      art: 'scene_verified',
                      hint: 'Optional',
                      helper: 'Enter it as shown on your RERA certificate.',
                      ok: reraOk,
                    ),
                  ),
                  const SizedBox(height: 14),
                  const HzBrokerLabel('Mobile number'),
                  TextField(
                    key: const Key('broker-phone'),
                    controller: _phone,
                    style: hzBrokerFieldText,
                    keyboardType: TextInputType.phone,
                    decoration: hzBrokerField(
                      context,
                      art: 'scene_chat',
                      helper: '10-digit Indian mobile · stays private',
                      ok: phoneOk,
                    ),
                  ),
                  const HzSectionHead('Cities you cover', note: 'Tap to add'),
                  const HzBrokerLabel('Search a city or area'),
                  PlaceAutocompleteField(
                    fieldKey: const Key('broker-locality'),
                    controller: _locality,
                    hintText: homiziText(context, 'Search a city or area'),
                    includedPrimaryTypes: const ['sublocality', 'neighborhood'],
                    nearbyLocalities: catalogLocalitySuggestions(
                      _cities.isEmpty ? '' : _cities.first,
                    ),
                    biasPoint: cityCentreFor(
                      _cities.isEmpty ? '' : _cities.first,
                    ),
                    commitLabel: false,
                    prefixIcon: const Icon(
                      Icons.location_on_outlined,
                      color: Hz.accent,
                    ),
                    onSelected: (place) {
                      final city = _cities.isEmpty ? '' : _cities.first;
                      final name = pickedLocalityName(place, city);
                      if (name.isEmpty || _localities.contains(name)) {
                        _locality.clear();
                        return;
                      }
                      setState(() {
                        _clearErrors();
                        _localities.add(name);
                        _locality.clear();
                      });
                    },
                  ),
                  if (_localities.isNotEmpty) ...[
                    const SizedBox(height: 10),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        for (final name in _localities)
                          InputChip(
                            label: Text(homiziText(context, name)),
                            labelStyle: const TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                              color: Hz.ink,
                            ),
                            backgroundColor: Colors.white,
                            side: const BorderSide(color: Hz.line),
                            shape: const StadiumBorder(),
                            onDeleted: () => setState(() {
                              _clearErrors();
                              _localities.remove(name);
                            }),
                          ),
                      ],
                    ),
                  ],
                  const SizedBox(height: 12),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      for (final city in exploreCities)
                        _CityChip(
                          chipKey: Key('broker-city-$city'),
                          label: city,
                          selected: _cities.contains(city),
                          onTap: () => setState(() {
                            _clearErrors();
                            if (_cities.contains(city)) {
                              _cities.remove(city);
                            } else {
                              _cities.add(city);
                            }
                          }),
                        ),
                    ],
                  ),
                ],
              ),
            ),
            Container(
              padding: const EdgeInsets.fromLTRB(20, 14, 20, 30),
              decoration: const BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [Color(0x00FFFFFF), Colors.white],
                  stops: [0, 0.3],
                ),
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  for (final error in _errors)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 4),
                      child: Text(
                        homiziText(context, error),
                        key: Key('broker-error-$error'),
                        style: const TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                          color: Hz.danger,
                        ),
                      ),
                    ),
                  if (_errors.isNotEmpty) const SizedBox(height: 8),
                  HzSignupButton(
                    buttonKey: const Key('broker-save'),
                    label: 'Create profile',
                    busy: _busy,
                    onPressed: () => unawaited(_save()),
                  ),
                  if (signedOut)
                    HzTextButton(
                      buttonKey: const Key('broker-create-profile'),
                      label: 'Sign in to create it',
                      onPressed: () => _open(brokerProfileSignInLocation()),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _header(BuildContext context, String subtitle) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 17, 20, 0),
      child: Row(
        children: [
          KeyedSubtree(
            key: const Key('broker-profile-back'),
            child: HzBackButton(onPressed: () => unawaited(_back())),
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
                        text: '${homiziText(context, 'Broker')} ',
                        style: Hz.display.copyWith(fontSize: 23, height: 1.15),
                      ),
                      TextSpan(
                        text: homiziText(context, 'profile'),
                        style: Hz.serif.copyWith(fontSize: 23, height: 1.15),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  homiziText(context, subtitle),
                  style: const TextStyle(fontSize: 12.5, color: Hz.muted),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  /// The flow ends here: one confirmation page with the next steps.
  Widget _confirmation(BuildContext context) {
    return Scaffold(
      key: const Key('broker-registration-done'),
      backgroundColor: Colors.white,
      body: SafeArea(
        bottom: false,
        child: Column(
          children: [
            _header(context, 'Your profile is ready'),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(20, 24, 20, 110),
                children: [
                  const Center(
                    child: HzArt(
                      'scene_verified',
                      key: Key('broker-done-check'),
                      size: 140,
                    ),
                  ),
                  const SizedBox(height: 16),
                  Text(
                    homiziText(context, 'Your broker profile is saved.'),
                    key: const Key('broker-saved'),
                    textAlign: TextAlign.center,
                    style: Hz.display.copyWith(fontSize: 22),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    homiziText(
                      context,
                      'You can now list homes you manage and see briefs from people who opted in.',
                    ),
                    textAlign: TextAlign.center,
                    style: const TextStyle(color: Hz.muted, height: 1.35),
                  ),
                  if (_missing.isNotEmpty) ...[
                    const SizedBox(height: 12),
                    Text(
                      homiziText(
                        context,
                        'Still to add: ${_missing.join(', ')}.',
                      ),
                      key: const Key('broker-missing'),
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        color: HomiziColors.caution,
                        fontWeight: FontWeight.w700,
                        height: 1.35,
                      ),
                    ),
                    TextButton(
                      key: const Key('broker-add-details'),
                      onPressed: () => context.push(
                        '${RoutePaths.registerPlan}?role=broker&after=profile',
                      ),
                      child: Text(homiziText(context, 'Add details')),
                    ),
                  ],
                  const SizedBox(height: 28),
                  HzCta(
                    buttonKey: const Key('broker-post-listing'),
                    label: 'Post a listing',
                    onPressed: () => _open('${RoutePaths.postOwner}?broker=1'),
                  ),
                  const SizedBox(height: 10),
                  HzCardButton(
                    buttonKey: const Key('broker-see-seekers'),
                    label: 'Matching seekers',
                    onPressed: () => _open(RoutePaths.brokerSeekers),
                  ),
                  const SizedBox(height: 8),
                  TextButton(
                    key: const Key('broker-done-home'),
                    onPressed: () => _open(RoutePaths.home),
                    child: Text(homiziText(context, 'Back to Home')),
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

/// `.chip`: a city chip; dark when picked.
class _CityChip extends StatelessWidget {
  const _CityChip({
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
      button: true,
      selected: selected,
      child: GestureDetector(
        key: chipKey,
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          height: 38,
          padding: const EdgeInsets.symmetric(horizontal: 14),
          decoration: BoxDecoration(
            color: selected ? Hz.ink : Colors.white,
            borderRadius: BorderRadius.circular(99),
            border: Border.all(color: selected ? Hz.ink : Hz.line),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                homiziText(context, label),
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                  color: selected ? Colors.white : Hz.ink,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
