import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:homizi/core/config/app_config_provider.dart';
import 'package:homizi/core/format/inr.dart';
import 'package:homizi/core/format/ordered_range.dart';
import 'package:homizi/core/l10n/translate.dart';
import 'package:homizi/core/location/city_locality_field.dart';
import 'package:homizi/core/routing/route_paths.dart';
import 'package:homizi/core/theme/homizi_colors.dart';
import 'package:homizi/core/widgets/homizi_back.dart';
import 'package:homizi/core/widgets/homizi_date_field.dart';
import 'package:homizi/features/demo/demo_success.dart';
import 'package:homizi/features/inventory/inventory_gateway.dart';
import 'package:homizi/features/inventory/inventory_providers.dart';
import 'package:homizi/features/office/office_repository.dart';
import 'package:homizi/features/office/saved_office_field.dart';
import 'package:homizi/features/publish/publish_gate.dart';
import 'package:homizi/features/requirements/domain/requirement_draft.dart';
import 'package:homizi/features/requirements/search_setup.dart';
import 'package:homizi/features/roles/role_provider.dart';
import 'package:homizi/features/roommates/flatmate_return.dart';
import 'package:homizi/features/roommates/roommate_gateway.dart';
import 'package:homizi/features/roommates/roommate_providers.dart';
import 'package:homizi/features/session/session_controller.dart';
import 'package:homizi/features/shell/min_touch.dart';
import 'package:homizi/ui/design/hz.dart';
import 'package:homizi/ui/design/hz_signup.dart';
import 'package:homizi/ui/design/hz_social.dart';
import 'package:homizi/ui/design/hz_wizard.dart';
import 'package:homizi/ui/kit/kit.dart';

/// Multi-step brief for a tenant or a roommate.
/// Progress, back, and next stay on screen. Save keeps the draft for later.
class RequirementFormScreen extends ConsumerStatefulWidget {
  const RequirementFormScreen({
    this.seekerKind,
    this.firstSearch = false,
    super.key,
  });

  /// `tenant` or `roommate`. Null follows the saved brief, then the role.
  final String? seekerKind;

  /// Opened by the first tap on Search: asked once, then Search opens.
  final bool firstSearch;

  @override
  ConsumerState<RequirementFormScreen> createState() =>
      _RequirementFormScreenState();
}

class _RequirementFormScreenState extends ConsumerState<RequirementFormScreen> {
  final _locality = TextEditingController();
  final _work = TextEditingController();
  final _commute = TextEditingController();
  final _about = TextEditingController();
  final _flatmate = TextEditingController();
  final _localities = <String>[];
  int _budgetMin = InrRangeScale.presetMin;
  int _budgetMax = InrRangeScale.presetMax;
  String? _id;
  String _city = '';
  DateTime? _moveIn;
  int _occupancy = 0;
  final List<String> _furnishings = [];
  String _kind = 'tenant';
  int _lease = 0;
  final List<String> _rooms = [];
  final List<String> _parking = [];
  final List<String> _floors = [];
  var _lift = false;
  final List<String> _pets = [];
  final List<String> _foods = [];
  final List<String> _smoking = [];
  final List<String> _drinking = [];
  String _gender = '';
  String _occupancyPreference = '';
  final List<String> _professions = [];
  final List<String> _guests = [];
  final Set<String> _amenities = {};
  var _discoverable = false;
  final List<String> _sleeps = [];
  int _cleanliness = 0;
  final List<String> _socials = [];
  var _wfh = false;
  var _wfhChosen = false;
  final List<String> _cooking = [];
  final Set<String> _languages = {};
  final Set<String> _hobbies = {};
  List<String> _errors = const [];
  String? _note;
  var _loading = true;
  var _busy = false;
  var _step = 0;

  @override
  void initState() {
    super.initState();
    if (widget.seekerKind == 'roommate' || widget.seekerKind == 'tenant') {
      _kind = widget.seekerKind!;
    }
    if (_kind == 'roommate') {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) {
          return;
        }
        ref.read(flatmateReturnProvider.notifier).clear();
      });
    }
    for (final field in [_locality, _work, _commute, _about, _flatmate]) {
      _clearOnEdit(field);
    }
    unawaited(_load());
  }

  /// A field or choice changed, so the form's old error and notice lines
  /// no longer apply. A new error or a save result sets its own line.
  void _edit(VoidCallback change) {
    setState(() {
      change();
      _errors = const [];
      _note = null;
    });
  }

  /// Typing in a field clears the old lines too. A cursor move does not.
  void _clearOnEdit(TextEditingController field) {
    var seen = field.text;
    field.addListener(() {
      if (field.text == seen) {
        return;
      }
      seen = field.text;
      if (mounted && (_errors.isNotEmpty || _note != null)) {
        setState(() {
          _errors = const [];
          _note = null;
        });
      }
    });
  }

  @override
  void dispose() {
    _locality.dispose();
    _work.dispose();
    _commute.dispose();
    _about.dispose();
    _flatmate.dispose();
    super.dispose();
  }

  List<String> get _steps {
    if (_kind == 'tenant') {
      // What they want first, then how they live, then whether hosts may
      // contact them; Publish and Save draft sit on that last step. Work and
      // commute are asked at sign-up, and About me lives on the profile.
      return const [
        'place',
        'budget',
        'timing',
        'home',
        'building',
        'amenities',
        'living',
        'people',
        'guests',
        'discover',
      ];
    }
    return [
      'place',
      'budget',
      'timing',
      'home',
      'building',
      'living',
      'people',
      'work',
      'guests',
      'amenities',
      'about',
      'discover',
      if (_kind == 'roommate') 'lifestyle',
      'review',
    ];
  }

  Future<void> _load() async {
    if (widget.seekerKind == null) {
      final role = ref.read(currentRoleProvider);
      if (role == HomiziRole.roommate) {
        _kind = 'roommate';
      }
    }
    try {
      final loaded = await ref
          .read(inventoryGatewayProvider)
          .loadLatestRequirement();
      if (!mounted) {
        return;
      }
      if (loaded != null) {
        _apply(loaded);
      }
    } on InventoryFailure catch (error) {
      _note = error.message;
    }
    if (mounted) {
      setState(() => _loading = false);
    }
  }

  void _apply(RequirementDraft loaded) {
    _id = loaded.id;
    _city = loaded.city.isEmpty ? _city : loaded.city;
    _localities
      ..clear()
      ..addAll(loaded.localityList);
    _locality.clear();
    final budget = clampOrdered(
      start: loaded.budgetMinInr,
      end: loaded.budgetMaxInr,
      min: InrRangeScale.min,
      max: InrRangeScale.max,
      fallbackStart: InrRangeScale.presetMin,
      fallbackEnd: InrRangeScale.presetMax,
    );
    _budgetMin = budget.start;
    _budgetMax = budget.end;
    _moveIn = loaded.moveInDate;
    _occupancy = loaded.occupancy;
    _replace(_furnishings, loaded.furnishings);
    if (widget.seekerKind == null) {
      _kind = loaded.seekerKind;
    }
    _lease = loaded.leaseMonths;
    _replace(_rooms, loaded.roomTypes);
    _replace(_parking, loaded.parkingNeeds);
    _replace(_floors, loaded.preferredFloors);
    _lift = loaded.liftNeeded;
    _replace(_pets, loaded.pets);
    _replace(_foods, loaded.foodHabits);
    _replace(_smoking, loaded.smoking);
    _replace(_drinking, loaded.drinking);
    if (loaded.genderPreference.isNotEmpty) {
      _gender = loaded.genderPreference;
    }
    if (loaded.occupancyPreference.isNotEmpty) {
      _occupancyPreference = loaded.occupancyPreference;
    }
    _replace(_professions, loaded.professions);
    _work.text = loaded.workLocation;
    _commute.text = loaded.commute;
    _replace(_guests, loaded.guestsPolicies);
    _amenities
      ..clear()
      ..addAll(loaded.amenities);
    _about.text = loaded.aboutMe;
    _discoverable = loaded.discoverable;
    _replace(_sleeps, loaded.sleepSchedules);
    _cleanliness = loaded.cleanliness;
    _replace(_socials, loaded.socialStyles);
    _wfh = loaded.workFromHome;
    _wfhChosen = loaded.workFromHomeChosen;
    _replace(_cooking, loaded.cooking);
    if (loaded.languages.isNotEmpty) {
      _languages
        ..clear()
        ..addAll(loaded.languages);
    }
    _hobbies
      ..clear()
      ..addAll(loaded.hobbies);
    _flatmate.text = loaded.flatmateNote;
    final steps = _steps;
    _step = loaded.wizardStep.clamp(0, steps.length - 1);
  }

  void _replace(List<String> target, List<String> values) {
    target
      ..clear()
      ..addAll(values);
  }

  void _toggle(List<String> target, String value, List<String> options) {
    final next = toggleRequirementChoice(
      selected: target,
      value: value,
      options: options,
    );
    _replace(target, next);
  }

  void _absorbLocality() {
    final next = _locality.text.trim();
    if (next.isEmpty || _localities.contains(next)) {
      return;
    }
    _localities.add(next);
    _locality.clear();
  }

  RequirementDraft _draft() {
    return RequirementDraft(
      id: _id,
      budgetMinInr: _budgetMin,
      budgetMaxInr: _budgetMax,
      city: _city,
      locality: _localities.isEmpty ? '' : _localities.first,
      localities: List<String>.from(_localities),
      moveInDate: _moveIn,
      occupancy: _occupancy,
      propertyType: _rooms.isEmpty ? '' : propertyTypeForRoom(_rooms.first),
      furnishings: List<String>.from(_furnishings),
      seekerKind: _kind,
      leaseMonths: _lease,
      roomTypes: List<String>.from(_rooms),
      parkingNeeds: List<String>.from(_parking),
      preferredFloors: List<String>.from(_floors),
      liftNeeded: _lift,
      pets: List<String>.from(_pets),
      foodHabits: List<String>.from(_foods),
      smoking: List<String>.from(_smoking),
      drinking: List<String>.from(_drinking),
      genderPreference: _gender,
      occupancyPreference: _occupancyPreference,
      professions: List<String>.from(_professions),
      workLocation:
          ref.read(officeRepositoryProvider).primary?.label ?? _work.text,
      commute: _commute.text,
      guestsPolicies: List<String>.from(_guests),
      amenities: _amenities.toList(),
      aboutMe: _about.text,
      discoverable: _discoverable,
      sleepSchedules: List<String>.from(_sleeps),
      cleanliness: _cleanliness,
      socialStyles: List<String>.from(_socials),
      workFromHome: _wfh,
      workFromHomeChosen: _wfhChosen,
      cooking: List<String>.from(_cooking),
      languages: _languages.toList(),
      hobbies: _hobbies.toList(),
      flatmateNote: _flatmate.text,
      wizardStep: _step,
    );
  }

  Future<void> _pickDate() async {
    final now = DateTime.now();
    final picked = await pickHomiziDate(
      context,
      firstDate: DateTime(now.year, now.month, now.day),
      lastDate: DateTime(now.year + 2),
      initial: _moveIn,
    );
    if (picked != null) {
      _edit(() => _moveIn = picked);
    }
  }

  void _continue() {
    setState(_absorbLocality);
    final draft = _draft();
    final issues = _stepIssues(draft);
    if (issues.isNotEmpty && !demoModeOn(ref)) {
      setState(() {
        _errors = issues;
        _note = null;
      });
      return;
    }
    setState(() {
      _errors = const [];
      _note = null;
      _step = (_step + 1).clamp(0, _steps.length - 1);
    });
  }

  List<String> _stepIssues(RequirementDraft draft) {
    final all = draft.errors(today: DateTime.now());
    final id = _steps[_step];
    return switch (id) {
      'place' => [
        for (final issue in all)
          if (issue.startsWith('Choose a city') ||
              issue.startsWith('Add at least one locality'))
            issue,
      ],
      'budget' => [
        for (final issue in all)
          if (issue.contains('budget')) issue,
      ],
      'timing' => [
        for (final issue in all)
          if (issue.startsWith('Move-in') || issue.startsWith('Choose a lease'))
            issue,
      ],
      'people' => [
        for (final issue in all)
          if (issue.startsWith('Occupancy must')) issue,
      ],
      _ => const [],
    };
  }

  Future<void> _write({required bool publish}) async {
    if (publish && !await requireSignedInToPublish(context, ref)) {
      return;
    }
    if (!mounted) {
      return;
    }
    setState(_absorbLocality);
    final draft = _draft();
    final errors = draft.errors(today: DateTime.now());
    if (errors.isNotEmpty) {
      setState(() {
        _errors = errors;
        _note = null;
      });
      return;
    }
    setState(() {
      _busy = true;
      _errors = const [];
    });
    try {
      final gateway = ref.read(inventoryGatewayProvider);
      final result = publish
          ? await gateway.publishRequirement(draft)
          : await gateway.saveRequirement(draft);
      if (!mounted) {
        return;
      }
      if (_kind == 'roommate') {
        try {
          await ref.read(roommateProfileGatewayProvider).save(result.draft);
        } on RoommateFailure catch (error) {
          if (!publish) {
            if (!mounted) {
              return;
            }
            setState(() {
              _id = result.draft.id;
              _note = '${result.message} ${error.message}';
              _busy = false;
            });
            return;
          }
        }
      }
      if (!mounted) {
        return;
      }
      final refused =
          publish &&
          !result.publishedByServer &&
          result.message != InventoryCopy.demoRequirementUnpublished;
      setState(() {
        _id = result.draft.id;
        _note = publish && !refused ? null : result.message;
        _busy = false;
      });
      if (widget.firstSearch && (!publish || !refused)) {
        await _finishSetup(published: publish);
        return;
      }
      if (publish && !refused) {
        await showBriefLive(
          context,
          ref,
          result.draft,
          onServer: result.publishedByServer,
        );
      }
    } on InventoryFailure catch (error) {
      if (!mounted) {
        return;
      }
      setState(() {
        _note = error.message;
        _busy = false;
      });
    }
  }

  /// Marks the one-time Search setup done and opens Search.
  Future<void> _finishSetup({
    bool published = false,
    bool skipped = false,
  }) async {
    final userId = ref.read(sessionProvider).userId;
    if (userId != null && userId.isNotEmpty) {
      await markSearchSetupDone(userId);
    }
    if (!mounted) {
      return;
    }
    if (!skipped) {
      ScaffoldMessenger.maybeOf(context)?.showSnackBar(
        SnackBar(
          content: Text(
            homiziText(
              context,
              published
                  ? 'Your post is live. Here are your matches.'
                  : 'Saved as a draft. Here are your matches.',
            ),
          ),
        ),
      );
    }
    context.go(RoutePaths.explore);
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) {
      return const Scaffold(
        backgroundColor: HomiziColors.white,
        body: Center(
          child: CircularProgressIndicator(key: Key('requirement-loading')),
        ),
      );
    }
    final steps = _steps;
    final id = steps[_step];
    final draft = _draft();
    final demo = ref.watch(appConfigProvider).demoSkipLogin;
    final ready = draft.errors(today: DateTime.now()).isEmpty || demo;
    final last = _step == steps.length - 1;
    final otherErrors = [
      for (final error in _errors)
        if (!_errorOnCurrentStep(error)) error,
    ];
    return MinTouchScope(
      child: Scaffold(
        backgroundColor: HomiziColors.white,
        body: SafeArea(
          bottom: false,
          child: ListView(
            padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
            children: [
              Row(
                children: [
                  HzBackButton(
                    key: _kind == 'roommate'
                        ? const Key('flatmate-profile-back')
                        : null,
                    onPressed: () {
                      if (_step > 0) {
                        setState(() {
                          _errors = const [];
                          _note = null;
                          _step -= 1;
                        });
                        return;
                      }
                      ref.read(flatmateReturnProvider.notifier).clear();
                      if (_kind == 'roommate') {
                        if (context.canPop()) {
                          context.pop();
                        } else {
                          context.go(RoutePaths.roommates);
                        }
                        return;
                      }
                      HomiziBackButton.leave(context);
                    },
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
                                text: homiziText(
                                  context,
                                  _kind == 'roommate'
                                      ? 'Roommate '
                                      : 'Your home ',
                                ),
                              ),
                              TextSpan(
                                text: homiziText(context, 'brief'),
                                style: Hz.serif.copyWith(fontSize: 23),
                              ),
                            ],
                          ),
                          style: const TextStyle(
                            fontFamily: 'PlusJakartaSans',
                            color: Hz.ink,
                            fontSize: 21,
                            fontWeight: FontWeight.w800,
                            height: 1.2,
                          ),
                        ),
                        Text(
                          homiziText(
                            context,
                            'Owners and brokers see this and send you homes',
                          ),
                          style: const TextStyle(
                            color: Hz.muted,
                            fontSize: 12.5,
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (_kind == 'tenant')
                    HzIconButton(
                      buttonKey: const Key('tenant-brief-home'),
                      icon: Icons.home_outlined,
                      label: 'Tenant home',
                      onPressed: () {
                        final router = GoRouter.maybeOf(context);
                        if (router == null) {
                          return;
                        }
                        router.go(RoutePaths.home);
                      },
                    ),
                ],
              ),
              const SizedBox(height: 16),
              _LiveBrief(
                line: _briefLine(context),
                step: _step + 1,
                total: steps.length,
              ),
              if (widget.firstSearch && _step == 0) ...[
                const SizedBox(height: 16),
                Text(
                  homiziText(
                    context,
                    'Before your first search: tell us what you want and how you live, so every match % is accurate. We ask this once.',
                  ),
                  key: const Key('requirement-setup-intro'),
                  style: const TextStyle(
                    color: HomiziColors.muted,
                    height: 1.45,
                  ),
                ),
                Align(
                  alignment: Alignment.centerLeft,
                  child: TextButton(
                    key: const Key('requirement-setup-skip'),
                    onPressed: _busy
                        ? null
                        : () => unawaited(_finishSetup(skipped: true)),
                    child: Text(homiziText(context, 'Skip for now')),
                  ),
                ),
              ],
              const SizedBox(height: 24),
              StepTransition(stepKey: id, child: _body(context, id)),
            ],
          ),
        ),
        bottomNavigationBar: Material(
          color: HomiziColors.white,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(24, 8, 24, 16),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (_errors.isNotEmpty)
                  LiveLabel(
                    key: const Key('requirement-errors'),
                    message: _errors
                        .map((error) => homiziText(context, error))
                        .join(' '),
                  ),
                for (final error in otherErrors)
                  LiveNotice(
                    message: homiziText(context, error),
                    isError: true,
                  ),
                if (last && !ready && _errors.isEmpty)
                  LiveNotice(
                    key: const Key('requirement-blocked'),
                    message: draft
                        .errors(today: DateTime.now())
                        .map((error) => homiziText(context, error))
                        .join(' '),
                    isError: true,
                  ),
                if (_note != null)
                  LiveNotice(
                    key: const Key('requirement-note'),
                    message: homiziText(context, _note!),
                  ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    if (!last)
                      Expanded(
                        child: HzSignupButton(
                          buttonKey: const Key('requirement-continue'),
                          label: 'Next',
                          onPressed: _continue,
                        ),
                      ),
                    if (last) ...[
                      Expanded(
                        flex: 10,
                        child: HzOutlineButton(
                          buttonKey: const Key('requirement-save'),
                          label: 'Save draft',
                          onPressed: _busy
                              ? null
                              : () => unawaited(_write(publish: false)),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        flex: 16,
                        child: HzSignupButton(
                          buttonKey: const Key('requirement-publish'),
                          label: _busy
                              ? 'Publishing…'
                              : (_kind == 'roommate'
                                    ? 'Publish'
                                    : 'Send to owners'),
                          busy: _busy,
                          onPressed: !ready
                              ? null
                              : () => unawaited(_write(publish: true)),
                        ),
                      ),
                    ],
                  ],
                ),
                if (!last)
                  Align(
                    alignment: Alignment.centerLeft,
                    child: TextButton(
                      key: const Key('requirement-save-draft'),
                      onPressed: _busy
                          ? null
                          : () => unawaited(_write(publish: false)),
                      child: Text(homiziText(context, 'Save and resume later')),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  /// The live brief sentence from what is filled in so far.
  String _briefLine(BuildContext context) {
    String t(String text) => homiziText(context, text);
    final rooms = [
      for (final room in _rooms) t(requirementRoomTypeLabel(room)),
    ];
    final what = rooms.isEmpty ? t('a home') : rooms.take(2).join(', ');
    final where = _localities.isNotEmpty
        ? (_localities.length <= 2
              ? _localities.join(' ${t('and')} ')
              : '${_localities.take(2).join(', ')} +${_localities.length - 2}')
        : _city;
    final parts = <String>[
      '${t('Looking for')} $what${where.isEmpty ? '' : ' ${t('in')} $where'}',
      '${formatInr(_budgetMin)} – ${formatInr(_budgetMax)} ${t('a month')}',
      if (_moveIn != null) '${t('moving')} ${formatHomiziDay(_moveIn!)}',
      if (_lease > 0) '${t('for')} $_lease ${t('months')}',
    ];
    return '${parts.join(', ')}.';
  }

  bool _errorOnCurrentStep(String error) {
    final id = _steps[_step];
    if (error.startsWith('Choose a city') ||
        error.startsWith('Add at least one locality')) {
      return id == 'place';
    }
    if (error.toLowerCase().contains('budget')) {
      return id == 'budget';
    }
    if (error.startsWith('Move-in') || error.startsWith('Choose a lease')) {
      return id == 'timing';
    }
    return false;
  }

  String? _issue(bool Function(String error) test) {
    for (final error in _errors) {
      if (test(error)) {
        return error;
      }
    }
    return null;
  }

  String? _shownIssue(bool Function(String error) test) {
    final issue = _issue(test);
    if (issue == null || !_errorOnCurrentStep(issue)) {
      return null;
    }
    return homiziText(context, issue);
  }

  Widget _body(BuildContext context, String id) {
    return switch (id) {
      'place' => _place(context),
      'budget' => _budget(context),
      'timing' => _timing(context),
      'home' => _home(context),
      'building' => _building(context),
      'living' => _living(context),
      'people' => _people(context),
      'work' => _workStep(context),
      'guests' => _choice(
        context,
        title: 'Guests',
        prompt: 'How often can people stay over?',
        options: requirementGuests,
        labelOf: requirementGuestLabel,
        selected: _guests,
        onToggled: (value) =>
            _edit(() => _toggle(_guests, value, requirementGuests)),
      ),
      'amenities' => _amenitiesStep(context),
      'about' => _aboutStep(context),
      'discover' => _discover(context),
      'lifestyle' => _lifestyle(context),
      _ => _review(context),
    };
  }

  Widget _place(BuildContext context) {
    final placeError = _shownIssue(
      (error) =>
          error.startsWith('Choose a city') ||
          error.startsWith('Add at least one locality'),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const _StepHead('City and localities'),
        const SizedBox(height: 8),
        Text(
          homiziText(
            context,
            'Add every locality you would actually live in. A street address is not collected.',
          ),
        ),
        const SizedBox(height: 16),
        CityLocalityField(
          cityKey: const Key('requirement-city'),
          localityKey: const Key('requirement-locality'),
          addKey: const Key('requirement-add-locality'),
          city: _city,
          localities: [
            for (final name in _localities) PickedPlace(label: name),
          ],
          onChanged: (selection) => _edit(() {
            _city = selection.city;
            _localities
              ..clear()
              ..addAll([for (final place in selection.localities) place.label]);
          }),
        ),
        if (placeError != null) ...[
          const SizedBox(height: 8),
          Text(
            placeError,
            style: TextStyle(color: Theme.of(context).colorScheme.error),
          ),
        ],
      ],
    );
  }

  Widget _budget(BuildContext context) {
    final budgetError = _shownIssue(
      (error) => error.toLowerCase().contains('budget'),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const _StepHead('Monthly budget'),
        const SizedBox(height: 8),
        Text(homiziText(context, 'Rent you can pay, including a range.')),
        const SizedBox(height: 16),
        RangeSliderField(
          min: InrRangeScale.min,
          max: InrRangeScale.max,
          step: InrRangeScale.step,
          format: formatInr,
          start: _budgetMin,
          end: _budgetMax,
          sliderKey: const Key('requirement-budget-slider'),
          valueKey: const Key('requirement-budget-value'),
          onChanged: (start, end) => _edit(() {
            _budgetMin = start;
            _budgetMax = end;
          }),
        ),
        if (budgetError != null) ...[
          const SizedBox(height: 8),
          Text(
            budgetError,
            key: const Key('requirement-budget-error'),
            style: TextStyle(color: Theme.of(context).colorScheme.error),
          ),
        ],
      ],
    );
  }

  Widget _timing(BuildContext context) {
    final moveLabel = _moveIn == null
        ? 'Choose a move-in date'
        : formatHomiziDay(_moveIn!);
    final moveError = _shownIssue((error) => error.startsWith('Move-in'));
    final leaseError = _shownIssue(
      (error) => error.startsWith('Choose a lease'),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const _StepHead('When you move'),
        const SizedBox(height: 16),
        MergeSemantics(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              OutlinedButton(
                key: const Key('requirement-move-in'),
                onPressed: _pickDate,
                child: Text(homiziText(context, moveLabel)),
              ),
              if (moveError != null)
                Text(
                  moveError,
                  key: const Key('requirement-move-error'),
                  style: TextStyle(color: Theme.of(context).colorScheme.error),
                ),
            ],
          ),
        ),
        const SizedBox(height: 20),
        Text(homiziText(context, 'Lease length')),
        const SizedBox(height: 8),
        MergeSemantics(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final months in requirementLeaseMonths)
                    IconChoiceChip(
                      key: Key('requirement-lease-$months'),
                      multi: false,
                      label: Text(homiziText(context, '$months months')),
                      selected: _lease == months,
                      onSelected: (_) => _edit(() => _lease = months),
                    ),
                ],
              ),
              if (leaseError != null)
                Text(
                  leaseError,
                  key: const Key('requirement-lease-error'),
                  style: TextStyle(color: Theme.of(context).colorScheme.error),
                ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _home(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _choice(
          context,
          title: 'Home',
          prompt: 'Private room, shared room, 1 RK, or a BHK.',
          options: requirementRoomTypes,
          labelOf: requirementRoomTypeLabel,
          selected: _rooms,
          onToggled: (value) =>
              _edit(() => _toggle(_rooms, value, requirementRoomTypes)),
        ),
        const SizedBox(height: 16),
        Text(homiziText(context, 'Furnishing')),
        const SizedBox(height: 8),
        _chips(
          context,
          options: requirementFurnishings,
          labelOf: requirementFurnishingLabel,
          selected: _furnishings,
          onToggled: (value) =>
              _edit(() => _toggle(_furnishings, value, requirementFurnishings)),
        ),
      ],
    );
  }

  Widget _building(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _choice(
          context,
          title: 'Building',
          prompt: 'Parking you need.',
          options: requirementParkingNeeds,
          labelOf: requirementParkingLabel,
          selected: _parking,
          onToggled: (value) =>
              _edit(() => _toggle(_parking, value, requirementParkingNeeds)),
        ),
        const SizedBox(height: 16),
        Text(homiziText(context, 'Preferred floor')),
        const SizedBox(height: 8),
        _chips(
          context,
          options: requirementFloors,
          labelOf: requirementFloorLabel,
          selected: _floors,
          onToggled: (value) =>
              _edit(() => _toggle(_floors, value, requirementFloors)),
        ),
        const SizedBox(height: 8),
        SwitchListTile(
          key: const Key('requirement-lift'),
          contentPadding: EdgeInsets.zero,
          title: Text(homiziText(context, 'Lift required')),
          value: _lift,
          onChanged: (value) => _edit(() => _lift = value),
        ),
      ],
    );
  }

  Widget _living(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _choice(
          context,
          title: 'How you live',
          prompt: 'Pets',
          options: requirementPets,
          labelOf: requirementPetLabel,
          selected: _pets,
          onToggled: (value) =>
              _edit(() => _toggle(_pets, value, requirementPets)),
        ),
        const SizedBox(height: 16),
        Text(homiziText(context, 'Food')),
        const SizedBox(height: 8),
        _chips(
          context,
          options: requirementFoodHabits,
          labelOf: requirementFoodLabel,
          selected: _foods,
          onToggled: (value) =>
              _edit(() => _toggle(_foods, value, requirementFoodHabits)),
        ),
        const SizedBox(height: 16),
        Text(homiziText(context, 'Smoking')),
        const SizedBox(height: 8),
        _chips(
          context,
          options: requirementHabits,
          labelOf: requirementHabitLabel,
          selected: _smoking,
          onToggled: (value) =>
              _edit(() => _toggle(_smoking, value, requirementHabits)),
        ),
        const SizedBox(height: 16),
        Text(homiziText(context, 'Drinking')),
        const SizedBox(height: 8),
        _chips(
          context,
          options: requirementHabits,
          labelOf: requirementHabitLabel,
          selected: _drinking,
          onToggled: (value) =>
              _edit(() => _toggle(_drinking, value, requirementHabits)),
        ),
        if (_kind == 'tenant') ...[
          const SizedBox(height: 16),
          Text(
            homiziText(
              context,
              _cleanliness < 1
                  ? 'Cleanliness'
                  : 'Cleanliness $_cleanliness of 5',
            ),
            key: const Key('requirement-cleanliness'),
          ),
          Slider(
            value: (_cleanliness < 1 ? 1 : _cleanliness).toDouble(),
            min: 1,
            max: 5,
            divisions: 4,
            label: '$_cleanliness',
            onChanged: (value) => _edit(() => _cleanliness = value.round()),
          ),
        ],
      ],
    );
  }

  Widget _people(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _choice(
          context,
          title: 'Who you live with',
          prompt:
              'Gender preference for flatmates. This is not used in the match score.',
          options: requirementGenders,
          labelOf: requirementGenderLabel,
          selected: [_gender],
          multi: false,
          onToggled: (value) => _edit(() => _gender = value),
        ),
        const SizedBox(height: 16),
        Text(homiziText(context, 'Occupancy')),
        const SizedBox(height: 8),
        _chips(
          context,
          options: requirementOccupancyPreferences,
          labelOf: requirementOccupancyPreferenceLabel,
          selected: [_occupancyPreference],
          multi: false,
          onToggled: (value) => _edit(() => _occupancyPreference = value),
        ),
        ListTile(
          contentPadding: EdgeInsets.zero,
          title: Text(homiziText(context, 'People in the home')),
          trailing: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              IconButton(
                tooltip: homiziText(context, 'Fewer people'),
                onPressed: _occupancy > 1
                    ? () => _edit(() => _occupancy -= 1)
                    : null,
                icon: const Icon(Icons.remove),
              ),
              Text(homiziText(context, '$_occupancy')),
              IconButton(
                tooltip: homiziText(context, 'More people'),
                onPressed: _occupancy < 20
                    ? () => _edit(() => _occupancy += 1)
                    : null,
                icon: const Icon(Icons.add),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _workStep(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _choice(
          context,
          title: 'Work and commute',
          prompt: 'Student or working.',
          options: requirementProfessions,
          labelOf: requirementProfessionLabel,
          selected: _professions,
          onToggled: (value) =>
              _edit(() => _toggle(_professions, value, requirementProfessions)),
        ),
        const SizedBox(height: 16),
        // The one saved office or college (sign-up, Profile, Office screen).
        // Shown, never asked again; a new person picks it here once.
        const SavedOfficeField(key: Key('requirement-work')),
      ],
    );
  }

  Widget _amenitiesStep(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const _StepHead('Amenities'),
        const SizedBox(height: 8),
        Text(homiziText(context, 'Pick what the home should have.')),
        const SizedBox(height: 12),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final item in requirementAmenities)
              IconChoiceChip(
                key: Key('requirement-amenity-$item'),
                label: Text(homiziText(context, requirementAmenityLabel(item))),
                selected: _amenities.contains(item),
                onSelected: (selected) => _edit(() {
                  if (selected) {
                    _amenities.add(item);
                  } else {
                    _amenities.remove(item);
                  }
                }),
              ),
          ],
        ),
      ],
    );
  }

  Widget _aboutStep(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const _StepHead('About you'),
        const SizedBox(height: 8),
        Text(
          homiziText(
            context,
            'A short note hosts can read. Leave out your phone number and email.',
          ),
        ),
        const SizedBox(height: 16),
        TextField(
          key: const Key('requirement-about'),
          controller: _about,
          minLines: 4,
          maxLines: 6,
          maxLength: 500,
          decoration: InputDecoration(
            labelText: homiziText(context, 'About me'),
          ),
        ),
      ],
    );
  }

  Widget _discover(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const _StepHead('Who can find you'),
        const SizedBox(height: 8),
        Text(
          homiziText(
            context,
            'Your phone stays hidden until you both match and you choose to share it.',
          ),
        ),
        const SizedBox(height: 12),
        SwitchListTile(
          key: const Key('requirement-discoverable'),
          contentPadding: EdgeInsets.zero,
          title: Text(
            homiziText(context, 'Let verified hosts and brokers contact me'),
          ),
          value: _discoverable,
          onChanged: (value) => _edit(() => _discoverable = value),
        ),
      ],
    );
  }

  Widget _lifestyle(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const _StepHead('Flatmate fit'),
        const SizedBox(height: 16),
        Text(homiziText(context, 'Sleep schedule')),
        const SizedBox(height: 8),
        _chips(
          context,
          options: requirementSleep,
          labelOf: requirementSleepLabel,
          selected: _sleeps,
          onToggled: (value) =>
              _edit(() => _toggle(_sleeps, value, requirementSleep)),
        ),
        const SizedBox(height: 16),
        Text(
          homiziText(
            context,
            _cleanliness < 1 ? 'Cleanliness' : 'Cleanliness $_cleanliness of 5',
          ),
          key: const Key('requirement-cleanliness'),
        ),
        Semantics(
          label: homiziText(
            context,
            _cleanliness < 1 ? 'Cleanliness' : 'Cleanliness $_cleanliness of 5',
          ),
          child: Slider(
            value: (_cleanliness < 1 ? 1 : _cleanliness).toDouble(),
            min: 1,
            max: 5,
            divisions: 4,
            label: '$_cleanliness',
            onChanged: (value) => _edit(() => _cleanliness = value.round()),
          ),
        ),
        Text(homiziText(context, 'Home style')),
        const SizedBox(height: 8),
        _chips(
          context,
          options: requirementSocial,
          labelOf: requirementSocialLabel,
          selected: _socials,
          onToggled: (value) =>
              _edit(() => _toggle(_socials, value, requirementSocial)),
        ),
        SwitchListTile(
          key: const Key('requirement-wfh'),
          contentPadding: EdgeInsets.zero,
          title: Text(homiziText(context, 'I work from home')),
          value: _wfh,
          onChanged: (value) => _edit(() {
            _wfh = value;
            _wfhChosen = true;
          }),
        ),
        Text(homiziText(context, 'Cooking')),
        const SizedBox(height: 8),
        _chips(
          context,
          options: requirementCooking,
          labelOf: requirementCookingLabel,
          selected: _cooking,
          onToggled: (value) =>
              _edit(() => _toggle(_cooking, value, requirementCooking)),
        ),
        const SizedBox(height: 16),
        Text(homiziText(context, 'Languages')),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final item in requirementLanguages)
              IconChoiceChip(
                label: Text(homiziText(context, item)),
                selected: _languages.contains(item),
                onSelected: (selected) => _edit(() {
                  if (selected) {
                    _languages.add(item);
                  } else {
                    _languages.remove(item);
                  }
                }),
              ),
          ],
        ),
        const SizedBox(height: 16),
        Text(homiziText(context, 'Hobbies')),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final item in requirementHobbies)
              IconChoiceChip(
                label: Text(homiziText(context, item)),
                selected: _hobbies.contains(item),
                onSelected: (selected) => _edit(() {
                  if (selected) {
                    _hobbies.add(item);
                  } else {
                    _hobbies.remove(item);
                  }
                }),
              ),
          ],
        ),
        const SizedBox(height: 16),
        TextField(
          key: const Key('requirement-flatmate-note'),
          controller: _flatmate,
          minLines: 3,
          maxLines: 5,
          maxLength: 500,
          decoration: InputDecoration(
            labelText: homiziText(
              context,
              "What I'm looking for in a flatmate",
            ),
          ),
        ),
      ],
    );
  }

  /// Joins the answers that exist. A question left unanswered adds nothing,
  /// so the summary never shows an empty slot.
  String _reviewLine(List<String> parts) {
    return [
      for (final part in parts)
        if (part.trim().isNotEmpty) part.trim(),
    ].join(' · ');
  }

  Widget _review(BuildContext context) {
    final draft = _draft();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const _StepHead('Review'),
        const SizedBox(height: 12),
        Text(
          homiziText(
            context,
            '${draft.city} · ${draft.localityList.join(', ')}',
          ),
        ),
        const SizedBox(height: 8),
        Text(
          homiziText(
            context,
            _reviewLine([
              '${formatInr(draft.budgetMinInr ?? 0)} – ${formatInr(draft.budgetMaxInr ?? 0)}',
              joinRequirementLabels(draft.roomTypes, requirementRoomTypeLabel),
              joinRequirementLabels(
                draft.furnishings,
                requirementFurnishingLabel,
              ),
            ]),
          ),
        ),
        const SizedBox(height: 8),
        Text(
          homiziText(
            context,
            _reviewLine([
              joinRequirementLabels(draft.foodHabits, requirementFoodLabel),
              joinRequirementLabels(
                draft.professions,
                requirementProfessionLabel,
              ),
              draft.discoverable
                  ? 'Hosts and brokers can see this brief'
                  : 'Hidden from hosts and brokers',
            ]),
          ),
        ),
        if (draft.aboutMe.trim().isNotEmpty) ...[
          const SizedBox(height: 8),
          Text(homiziText(context, draft.aboutMe.trim())),
        ],
        const SizedBox(height: 12),
        Text(
          homiziText(
            context,
            'Saving keeps a private draft. Publish makes this brief live. You can verify your profile later.',
          ),
        ),
      ],
    );
  }

  Widget _choice(
    BuildContext context, {
    required String title,
    required String prompt,
    required List<String> options,
    required String Function(String value) labelOf,
    required List<String> selected,
    required ValueChanged<String> onToggled,
    bool multi = true,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _StepHead(title),
        const SizedBox(height: 8),
        Text(homiziText(context, prompt)),
        const SizedBox(height: 12),
        _chips(
          context,
          options: options,
          labelOf: labelOf,
          selected: selected,
          onToggled: onToggled,
          multi: multi,
        ),
      ],
    );
  }

  Widget _chips(
    BuildContext context, {
    required List<String> options,
    required String Function(String value) labelOf,
    required List<String> selected,
    required ValueChanged<String> onToggled,
    bool multi = true,
  }) {
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        for (final option in options)
          IconChoiceChip(
            multi: multi,
            label: Text(homiziText(context, labelOf(option))),
            selected: selected.contains(option),
            onSelected: (_) => onToggled(option),
          ),
      ],
    );
  }
}

/// `.sh`: a step heading with its picture, as on the canvas brief.
class _StepHead extends StatelessWidget {
  const _StepHead(this.title);

  final String title;

  @override
  Widget build(BuildContext context) {
    final art = switch (title) {
      'City and localities' => 'step_areas',
      'Monthly budget' => 'paid_tenant',
      'When you move' => 'fee_one_month',
      'Amenities' => 'am_wifi',
      'About you' => 'scene_chat',
      'Who can find you' => 'scene_verified',
      'Flatmate fit' => 'glass_flatmates',
      'Review' => 'step_rules',
      _ => null,
    };
    return Row(
      children: [
        if (art != null) ...[HzArt(art, size: 44), const SizedBox(width: 12)],
        Expanded(
          child: Text(
            homiziText(context, title),
            style: const TextStyle(
              fontFamily: 'PlusJakartaSans',
              color: Hz.ink,
              fontSize: 18,
              fontWeight: FontWeight.w800,
              letterSpacing: -0.27,
            ),
          ),
        ),
      ],
    );
  }
}

/// `.lb`: the live brief card. The sentence is built only from answers the
/// person gave; the bar shows how far through the steps they are.
class _LiveBrief extends StatelessWidget {
  const _LiveBrief({
    required this.line,
    required this.step,
    required this.total,
  });

  final String line;
  final int step;
  final int total;

  @override
  Widget build(BuildContext context) {
    final share = total < 1 ? 0.0 : (step / total).clamp(0.0, 1.0);
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 14),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: const Color(0xFFF6DDD1)),
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFFFFF6F1), Colors.white],
          stops: [0, 0.8],
        ),
        boxShadow: const [
          BoxShadow(
            color: Color(0x1AD63E12),
            blurRadius: 30,
            offset: Offset(0, 14),
          ),
        ],
      ),
      child: Stack(
        children: [
          const Positioned(
            right: -6,
            top: -4,
            child: HzArt('hero_glass_city', size: 84),
          ),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    width: 7,
                    height: 7,
                    decoration: const BoxDecoration(
                      color: Color(0xFF3BD07A),
                      shape: BoxShape.circle,
                    ),
                  ),
                  const SizedBox(width: 6),
                  Text(
                    homiziText(context, 'Live brief').toUpperCase(),
                    style: const TextStyle(
                      color: Color(0xFFCC3015),
                      fontSize: 10.5,
                      fontWeight: FontWeight.w800,
                      letterSpacing: 1.5,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Padding(
                padding: const EdgeInsets.only(right: 80),
                child: Text(
                  line,
                  style: const TextStyle(
                    fontFamily: 'PlusJakartaSans',
                    color: Color(0xFF3A4356),
                    fontSize: 15,
                    fontWeight: FontWeight.w600,
                    height: 1.5,
                  ),
                ),
              ),
              const SizedBox(height: 14),
              Text(
                'Step $step of $total',
                key: const Key('requirement-step-label'),
                style: const TextStyle(
                  color: Hz.muted,
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 8),
              ClipRRect(
                key: const Key('requirement-progress'),
                borderRadius: BorderRadius.circular(6),
                child: Stack(
                  children: [
                    Container(height: 6, color: const Color(0xFFF3E6DE)),
                    FractionallySizedBox(
                      widthFactor: share,
                      child: Container(
                        height: 6,
                        decoration: const BoxDecoration(
                          gradient: LinearGradient(
                            colors: [Color(0xFFF75620), Color(0xFFFFB08F)],
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
