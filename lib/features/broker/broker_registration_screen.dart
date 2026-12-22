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
import 'package:homizi/core/widgets/homizi_back.dart';
import 'package:homizi/features/broker/broker_auth.dart';
import 'package:homizi/features/broker/broker_profile.dart';
import 'package:homizi/features/broker/broker_providers.dart';
import 'package:homizi/features/discovery/data/locality_seed.dart';
import 'package:homizi/features/session/session_controller.dart';
import 'package:homizi/features/session/session_state.dart';
import 'package:homizi/ui/design/hz.dart';
import 'package:homizi/ui/design/hz_owner.dart';
import 'package:homizi/ui/design/hz_social.dart';
import 'package:homizi/ui/kit/kit.dart';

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
        if (_errors.isNotEmpty && mounted) {
          setState(_clearErrors);
        }
      });
    }
    unawaited(_load());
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
        body: Center(child: CircularProgressIndicator()),
      );
    }
    final phase = ref.watch(sessionProvider).phase;
    final signedOut =
        phase == SessionPhase.signedOut || phase == SessionPhase.booting;
    if (_confirmed) {
      return _confirmation(context);
    }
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
                padding: const EdgeInsets.fromLTRB(20, 8, 20, 110),
                children: [
                  Text(
                    homiziText(context, 'About you'),
                    style: Hz.display.copyWith(fontSize: 19),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    homiziText(
                      context,
                      'You can list homes you manage and see briefs from people who opted in.',
                    ),
                    style: const TextStyle(fontSize: 12.5, color: Hz.muted),
                  ),
                  const SizedBox(height: 16),
                  TextField(
                    key: const Key('broker-name'),
                    controller: _name,
                    textCapitalization: TextCapitalization.words,
                    decoration: InputDecoration(
                      labelText: homiziText(context, 'Your name'),
                    ),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    key: const Key('broker-agency'),
                    controller: _agency,
                    decoration: InputDecoration(
                      labelText: homiziText(context, 'Agency name'),
                    ),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    key: const Key('broker-rera'),
                    controller: _rera,
                    decoration: InputDecoration(
                      labelText: homiziText(
                        context,
                        'RERA registration number',
                      ),
                      helperText: homiziText(
                        context,
                        'Optional. Enter it as shown on your RERA certificate.',
                      ),
                    ),
                  ),
                  const SizedBox(height: 18),
                  Text(
                    homiziText(context, 'Cities you cover'),
                    style: Hz.display.copyWith(fontSize: 19),
                  ),
                  const SizedBox(height: 8),
                  OptionGrid(
                    children: [
                      for (final city in exploreCities)
                        OptionTile(
                          key: Key('broker-city-$city'),
                          label: homiziText(context, city),
                          icon: RealLifeIcons.locality,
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
                  const SizedBox(height: 16),
                  PlaceAutocompleteField(
                    fieldKey: const Key('broker-locality'),
                    controller: _locality,
                    labelText: homiziText(context, 'Locality'),
                    hintText: homiziText(context, 'Search a locality'),
                    includedPrimaryTypes: const ['sublocality', 'neighborhood'],
                    nearbyLocalities: catalogLocalitySuggestions(
                      _cities.isEmpty ? '' : _cities.first,
                    ),
                    biasPoint: cityCentreFor(
                      _cities.isEmpty ? '' : _cities.first,
                    ),
                    commitLabel: false,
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
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    children: [
                      for (final name in _localities)
                        InputChip(
                          label: Text(homiziText(context, name)),
                          onDeleted: () => setState(() {
                            _clearErrors();
                            _localities.remove(name);
                          }),
                        ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    key: const Key('broker-phone'),
                    controller: _phone,
                    keyboardType: TextInputType.phone,
                    decoration: InputDecoration(
                      labelText: homiziText(context, 'Mobile number'),
                      helperText: homiziText(context, '10-digit Indian mobile'),
                    ),
                  ),
                  const SizedBox(height: 12),
                  Text(
                    homiziText(context, 'Years of experience: $_years'),
                    key: const Key('broker-years-label'),
                  ),
                  Slider(
                    key: const Key('broker-years'),
                    value: _years.toDouble(),
                    max: 40,
                    divisions: 40,
                    label: '$_years',
                    onChanged: (value) => setState(() {
                      _clearErrors();
                      _years = value.round();
                    }),
                  ),
                  for (final error in _errors)
                    Text(
                      homiziText(context, error),
                      key: Key('broker-error-$error'),
                      style: TextStyle(
                        color: Theme.of(context).colorScheme.error,
                      ),
                    ),
                  const SizedBox(height: 8),
                  HzCta(
                    buttonKey: const Key('broker-save'),
                    label: _busy ? 'Saving…' : 'Save',
                    onPressed: () {
                      if (!_busy) {
                        unawaited(_save());
                      }
                    },
                  ),
                  if (signedOut)
                    TextButton(
                      key: const Key('broker-create-profile'),
                      onPressed: () => _open(brokerProfileSignInLocation()),
                      child: Text(homiziText(context, 'Create profile')),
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
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 6),
      child: Row(
        children: [
          HomiziBackButton(
            key: const Key('broker-profile-back'),
            onPressed: () => unawaited(_back()),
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
                        style: Hz.serifName.copyWith(fontSize: 26),
                      ),
                      TextSpan(
                        text: homiziText(context, 'registration'),
                        style: Hz.serif.copyWith(fontSize: 26),
                      ),
                    ],
                  ),
                ),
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
