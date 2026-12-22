import 'dart:async';
import 'dart:typed_data';

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:homizi/core/backend/registration_codec.dart';
import 'package:homizi/core/backend/registration_repository.dart';
import 'package:homizi/core/config/app_config.dart';
import 'package:homizi/core/l10n/translate.dart';
import 'package:homizi/core/location/city_from_location.dart';
import 'package:homizi/core/location/city_locality_field.dart';
import 'package:homizi/core/location/location_models.dart';
import 'package:homizi/core/location/location_providers.dart';
import 'package:homizi/core/location/place_autocomplete_field.dart';
import 'package:homizi/core/media/avatar_ref.dart';
import 'package:homizi/core/routing/route_paths.dart';
import 'package:homizi/core/routing/sign_in_gate.dart';
import 'package:homizi/core/theme/homizi_colors.dart';
import 'package:homizi/core/widgets/current_user_avatar.dart';
import 'package:homizi/core/widgets/homizi_back.dart';
import 'package:homizi/core/widgets/homizi_date_field.dart';
import 'package:homizi/core/widgets/listing_widgets.dart';
import 'package:homizi/features/account/account_gateway.dart';
import 'package:homizi/features/account/account_providers.dart';
import 'package:homizi/features/auth/registration_gate.dart';
import 'package:homizi/features/profile/avatar_actions.dart';
import 'package:homizi/features/registration/location_gate.dart';
import 'package:homizi/features/registration/mobile_otp_field.dart';
import 'package:homizi/features/registration/registration_plan.dart';
import 'package:homizi/features/registration/test_photo.dart';
import 'package:homizi/features/roles/flatmate_mode.dart';
import 'package:homizi/features/roles/role_provider.dart';
import 'package:homizi/features/roles/spec_role_flow.dart';
import 'package:homizi/features/session/session_controller.dart';
import 'package:homizi/features/session/session_state.dart';
import 'package:homizi/features/session/sign_in_source.dart';
import 'package:homizi/ui/design/hz.dart';
import 'package:homizi/ui/design/hz_batch4.dart';
import 'package:homizi/ui/design/hz_signup.dart';
import 'package:homizi/ui/kit/choice_photos.dart';
import 'package:homizi/ui/kit/kit.dart';
import 'package:homizi/ui/motion/motion.dart';
import 'package:image_picker/image_picker.dart';
import 'package:supabase_flutter/supabase_flutter.dart' show Supabase;

/// One sign-up page per plan step. Questions come only from
/// [get_registration_plan]. Phone, email, photo, KYC, consent, and place
/// open the screens that already save them.
class PlanStepper extends StatefulWidget {
  const PlanStepper({
    required this.load,
    required this.save,
    required this.submit,
    this.onOpen,
    this.onConfirmed,
    this.focusLabel,
    this.areaCity,
    this.standaloneEdit = false,
    this.onLeaveEdit,
    super.key,
  });

  final Future<RegistrationPlan> Function() load;
  final Future<RegistrationPlan> Function(
    String fieldKey,
    Object? value,
    bool acceptedDefault,
  )
  save;
  final Future<List<String>> Function() submit;
  final Future<void> Function(RegistrationField field)? onOpen;
  final void Function(RegistrationPlan plan)? onConfirmed;

  /// A profile row the person tapped. The stepper opens on the step that asks
  /// that question instead of the resume step.
  final String? focusLabel;

  /// The city read from the person's location. The plan no longer asks for a
  /// city, so the areas question searches inside this one.
  final String? areaCity;

  /// Opened from Profile (or another finished screen) to change answers.
  /// It is a standalone edit: only the tapped question (plus questions the
  /// new answer makes necessary and that are not saved yet) is shown, never
  /// the sign-up wizard's other steps, and Back or Save returns to the
  /// screen that opened it.
  final bool standaloneEdit;

  /// Leaves a standalone edit back to where it started.
  final VoidCallback? onLeaveEdit;

  @override
  State<PlanStepper> createState() => _PlanStepperState();
}

class _PlanStepperState extends State<PlanStepper> {
  /// City lists already filled once from the device's city, so a city the
  /// person removes is not put back.
  final _autoCities = <String>{};

  /// The area list whose "Use my current area" lookup is running.
  String? _locating;

  final _errors = <String, String>{};
  final _edits = <String, Object?>{};
  final _touched = <String>{};
  final _texts = <String, TextEditingController>{};

  /// Terms and Privacy answers the person tapped on this page. Sign-in
  /// records both before the stepper opens (the session needs them), so a
  /// saved Yes is not shown as chosen until they tap it here themselves.
  final _consentTaps = <String>{};

  /// Leading steps sign-in already finished (the mobile step). They are
  /// left out of the "Step 1 of N" count of a new sign-up.
  var _hiddenLead = 0;

  RegistrationPlan? _plan;
  var _index = 0;
  var _loading = true;
  var _saving = false;
  String? _formError;
  String? _loadError;

  /// Standalone edit: the steps this edit may show, in plan order.
  List<String>? _editSteps;

  /// Standalone edit with a tapped row that no question matches.

  /// Field keys the plan showed when the edit opened.
  final _editKnownFields = <String>{};

  @override
  void initState() {
    super.initState();
    unawaited(_load(resume: true));
  }

  @override
  void dispose() {
    for (final controller in _texts.values) {
      controller.dispose();
    }
    super.dispose();
  }

  /// Profile row label -> the plan question it edits.
  static const _profileRowFields = <String, List<String>>{
    'full name': ['public_name'],
    'gender': ['gender'],
    'office or college': ['office', 'organisation_name'],
    'city': ['current_city', 'search_city'],
    'move-in date': ['move_in_date'],
    'min budget': ['budget_min'],
    'max budget': ['budget_max'],
    'household': ['household_type'],
    'role': ['looking_for', 'has_place_to_share', 'broker_listing_kind'],
    'find me as a flatmate': ['discoverable_as_flatmate'],
    'food': ['food'],
    'smoking': ['smoking'],
    'drinking': ['drinking'],
    'sleep': ['sleep_schedule'],
    'guests': ['guests'],
    'tidiness': ['cleanliness'],
    'cooking': ['cooking'],
    'pets': ['pets'],
    'accurate matching': ['owner_accurate_matching'],
    'looking for': ['owner_looking_for'],
    'smoker allowed': ['owner_smoker_allowed'],
    'drinker allowed': ['owner_drinker_allowed'],
    'late coming allowed': ['owner_late_coming_allowed'],
  };

  /// Step whose question or title matches the tapped profile row.
  int? _focusIndex(RegistrationPlan plan) {
    final want = (widget.focusLabel ?? '').trim().toLowerCase();
    if (want.isEmpty) {
      return null;
    }
    final mapped = _profileRowFields[want];
    if (mapped != null) {
      for (final key in mapped) {
        final at = plan.steps.indexWhere(
          (step) => step.fields.any((field) => field.key == key),
        );
        if (at >= 0) {
          return at;
        }
      }
      if (widget.standaloneEdit) {
        return null;
      }
    }
    bool same(String text) {
      final have = text.trim().toLowerCase();
      return have.isNotEmpty && (have == want || have.contains(want));
    }

    for (var i = 0; i < plan.steps.length; i++) {
      if (plan.steps[i].fields.any((field) => same(field.label))) {
        return i;
      }
    }
    for (var i = 0; i < plan.steps.length; i++) {
      if (same(plan.steps[i].title)) {
        return i;
      }
    }
    return null;
  }

  // The face photo is optional, as on the server: "Skip for now" or
  // Continue moves on without one, so sharing a room is never photo gated.
  bool _mustAnswer(RegistrationField field) => field.required;

  static const _signInConsents = {
    'consent_terms',
    'consent_privacy',
    'terms',
    'privacy',
  };

  /// A Terms or Privacy question in sign-up that the person has not tapped
  /// yet. It shows no answer, whatever sign-in stored.
  bool _consentUntapped(RegistrationField field) =>
      !widget.standaloneEdit &&
      field.input == 'consent' &&
      _signInConsents.contains(field.key) &&
      !_consentTaps.contains(field.key);

  Future<void> _load({required bool resume}) async {
    try {
      final plan = await widget.load();
      if (!mounted) {
        return;
      }
      setState(() {
        _plan = plan;
        _loading = false;
        _loadError = null;
        if (resume) {
          _index = _focusIndex(plan) ?? plan.resumeIndex;
          if (widget.standaloneEdit) {
            _startEdit(plan);
          }
          final lead = widget.standaloneEdit ? 0 : plan.signInStepsDone;
          _hiddenLead = _index >= lead ? lead : 0;
        }
      });
    } on Object catch (error) {
      if (!mounted) {
        return;
      }
      setState(() {
        _loading = false;
        _loadError = registrationErrorText(error);
      });
    }
  }

  Object? _shown(RegistrationField field) {
    if (_edits.containsKey(field.key)) {
      return _edits[field.key];
    }
    if (_consentUntapped(field)) {
      return null;
    }
    return field.shown;
  }

  void _edit(RegistrationField field, Object? value) {
    setState(() {
      _touched.add(field.key);
      if (field.input == 'consent') {
        _consentTaps.add(field.key);
      }
      _edits[field.key] = value;
      _errors.remove(field.key);
      _formError = null;
    });
  }

  TextEditingController _controller(String key, String text) {
    final existing = _texts[key];
    if (existing != null) {
      return existing;
    }
    final created = TextEditingController(text: text);
    _texts[key] = created;
    return created;
  }

  /// One GlobalKey per question, so a question that failed can be scrolled
  /// into view. Without it the message sat under a field below the screen
  /// and Continue looked dead.
  final _fieldAnchors = <String, GlobalKey>{};

  GlobalKey _anchor(String key) =>
      _fieldAnchors.putIfAbsent(key, GlobalKey.new);

  Future<void> _continue() async {
    await _continueStep();
    if (!mounted) {
      return;
    }
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || _errors.isEmpty) {
        return;
      }
      for (final key in _errors.keys) {
        final context = _fieldAnchors[key]?.currentContext;
        if (context != null) {
          unawaited(
            Scrollable.ensureVisible(
              context,
              duration: const Duration(milliseconds: 250),
              alignment: 0.2,
            ),
          );
          return;
        }
      }
    });
  }

  Future<void> _continueStep() async {
    final current = _plan;
    if (current == null || _saving) {
      return;
    }
    setState(() {
      _saving = true;
      _formError = null;
      _errors.clear();
    });
    if (current.steps.isEmpty) {
      await _submit(current);
      return;
    }
    final index = _index.clamp(0, current.steps.length - 1);
    var plan = current;
    final keys = [
      for (final field in _cityFirst(current.steps[index].fields)) field.key,
    ];
    for (final key in keys) {
      final field = plan.fieldByKey(key);
      if (field == null) {
        continue;
      }
      final touched = _touched.contains(key);
      // Terms and Privacy need the person's own Yes in this sign-up, even
      // though sign-in already stored one.
      if (!touched && _consentUntapped(field)) {
        if (_mustAnswer(field)) {
          setState(() {
            _plan = plan;
            _saving = false;
            _errors[key] = 'Pick an answer.';
          });
          return;
        }
        continue;
      }
      if (field.state == 'answered' && !touched) {
        continue;
      }
      // A suggestion is not an answer. Optional ones are left blank.
      // Required ones wait until the person picks.
      if (!touched && field.state == 'prefilled') {
        if (_mustAnswer(field)) {
          setState(() {
            _plan = plan;
            _saving = false;
            _errors[key] = 'Pick an answer.';
          });
          return;
        }
        continue;
      }
      if (!touched && field.state != 'answered') {
        if (_mustAnswer(field)) {
          setState(() {
            _plan = plan;
            _saving = false;
            _errors[key] = 'Pick an answer.';
          });
          return;
        }
        continue;
      }
      final value = _payload(field);
      try {
        plan = await widget.save(key, value, false);
      } on Object catch (error) {
        if (!mounted) {
          return;
        }
        setState(() {
          _plan = plan;
          _saving = false;
          _errors[key] = registrationErrorText(error);
        });
        return;
      }
      _edits.remove(key);
      _touched.remove(key);
      // A required consent stays unanswered on "No". Say so here instead
      // of letting the person finish every step and bounce back to it.
      final after = plan.fieldByKey(key);
      if (field.input == 'consent' &&
          value == false &&
          field.required &&
          after != null &&
          after.state != 'answered') {
        if (!mounted) {
          return;
        }
        setState(() {
          _plan = plan;
          _saving = false;
          _errors[key] =
              'Choose Yes to continue. This is needed for every '
              'account.';
        });
        return;
      }
    }
    if (!mounted) {
      return;
    }
    // An answer here can add a follow-up question to this step or an
    // earlier one (e.g. home size after "A whole home"). Show it there
    // instead of moving on and bouncing back at the end.
    final asked = plan.nextKey;
    if (asked != null) {
      final here = plan.steps.indexWhere(
        (step) => step.key == current.steps[index].key,
      );
      final askedAt = plan.steps.indexWhere(
        (step) => step.fields.any((field) => field.key == asked),
      );
      final askedField = plan.fieldByKey(asked);
      if (here >= 0 &&
          askedAt >= 0 &&
          askedAt <= here &&
          askedField != null &&
          askedField.required &&
          askedField.state != 'answered') {
        if (widget.standaloneEdit && askedAt != here) {
          final steps = [...?_editSteps];
          final key = plan.steps[askedAt].key;
          if (!steps.contains(key)) {
            steps.add(key);
            _editSteps = steps;
          }
        }
        setState(() {
          _plan = plan;
          _saving = false;
          _index = askedAt;
          // The new question can sit below the screen. Mark it so Continue
          // scrolls to it instead of looking dead.
          _errors[asked] = 'Please answer this too.';
        });
        return;
      }
    }
    if (widget.standaloneEdit) {
      _noteEditFollowUps(plan);
      final next = _nextEditStep(plan, current.steps[index].key);
      if (next == null) {
        await _submit(plan);
        return;
      }
      setState(() {
        _plan = plan;
        _saving = false;
        _index = next;
      });
      return;
    }
    final following = _laterStep(plan, current.steps[index].key);
    if (plan.nextKey == null && following == null) {
      await _submit(plan);
      return;
    }
    if (plan.nextKey == null) {
      // Required answers are in, but later optional steps are still shown.
      setState(() {
        _plan = plan;
        _saving = false;
        _index = following!;
      });
      return;
    }
    // The server may still point at a suggestion we refused to store.
    // Move on so an optional suggestion is not a dead end.
    final stuck = current.steps[index].fields.any(
      (field) =>
          field.key == plan.nextKey &&
          field.state == 'prefilled' &&
          !field.required &&
          !_touched.contains(field.key),
    );
    if (stuck) {
      if (index + 1 < current.steps.length) {
        setState(() {
          _plan = plan;
          _saving = false;
          _index = index + 1;
        });
        return;
      }
      await _submit(plan);
      return;
    }
    setState(() {
      _plan = plan;
      _saving = false;
      _index = _nextIndex(plan, current.steps[index].key);
    });
  }

  /// The step after [currentKey] in the new plan. A step is skipped only when
  /// every question on it already has a saved answer, so optional steps are
  /// still shown and the counter never jumps.
  /// A city question is shown, and checked, before the areas inside it, so
  /// "Pick an answer." lands under the field that is really empty.
  List<RegistrationField> _cityFirst(List<RegistrationField> fields) {
    final cities = [
      for (final field in fields)
        if (field.input == 'city') field,
    ];
    if (cities.isEmpty) {
      return fields;
    }
    final firstArea = fields.indexWhere(
      (field) => field.input == 'locality_multi',
    );
    if (firstArea < 0) {
      return fields;
    }
    final rest = [
      for (final field in fields)
        if (field.input != 'city') field,
    ];
    final at = rest.indexWhere((field) => field.input == 'locality_multi');
    return [...rest.sublist(0, at), ...cities, ...rest.sublist(at)];
  }

  int _nextIndex(RegistrationPlan plan, String currentKey) {
    return _laterStep(plan, currentKey) ?? plan.resumeIndex;
  }

  int? _laterStep(RegistrationPlan plan, String currentKey) {
    final at = plan.steps.indexWhere((step) => step.key == currentKey);
    if (at < 0) {
      return null;
    }
    for (var i = at + 1; i < plan.steps.length; i++) {
      final fields = plan.steps[i].fields;
      final saved =
          fields.isNotEmpty &&
          fields.every((field) => field.state == 'answered');
      if (!saved) {
        return i;
      }
    }
    return null;
  }

  Object? _payload(RegistrationField field) {
    final shown = _shown(field);
    switch (field.input) {
      case 'number':
      case 'money':
      case 'rating':
        if (shown is num) {
          return shown;
        }
        return num.tryParse(shown?.toString() ?? '');
      case 'toggle':
      case 'consent':
        return _toggleBool(shown);
      case 'multi_select':
      case 'locality_multi':
      case 'city_multi':
        if (shown is List) {
          return [
            for (final item in shown)
              if (item.toString().trim().isNotEmpty) item.toString().trim(),
          ];
        }
        return const <String>[];
      case 'city':
        final raw = shown?.toString().trim() ?? '';
        if (raw.isEmpty) {
          return null;
        }
        // "Pune City, Maharashtra" is stored as the canonical city "Pune".
        return canonicalCityName(raw.split(',').first);
      case 'date':
        final raw = shown?.toString() ?? '';
        return homiziDayIso(raw) ?? (raw.isEmpty ? null : raw);
      case 'place':
        if (shown is Map) {
          final area = shown['area']?.toString().trim() ?? '';
          return area.isEmpty ? null : Map<String, Object?>.from(shown);
        }
        final typed = shown?.toString().trim() ?? '';
        return typed.isEmpty ? null : typed;
      default:
        if (shown == null) {
          return null;
        }
        final text = shown.toString().trim();
        return text.isEmpty ? null : text;
    }
  }

  Future<void> _submit(RegistrationPlan plan) async {
    try {
      final missing = await widget.submit();
      if (!mounted) {
        return;
      }
      if (missing.isNotEmpty) {
        final key = missing.first;
        final step = plan.steps.indexWhere(
          (item) => item.fields.any((field) => field.key == key),
        );
        final label = plan.fieldByKey(key)?.label ?? key;
        setState(() {
          _plan = plan;
          _saving = false;
          if (step >= 0) {
            _index = step;
          }
          _errors[key] = '$label is still needed.';
        });
        return;
      }
      setState(() {
        _plan = plan;
        _saving = false;
      });
      widget.onConfirmed?.call(plan);
    } on Object catch (error) {
      if (!mounted) {
        return;
      }
      setState(() {
        _saving = false;
        _plan = plan;
        _formError = registrationErrorText(error);
      });
    }
  }

  /// Picks the steps a standalone edit shows.
  void _startEdit(RegistrationPlan plan) {
    final focus = (widget.focusLabel ?? '').trim();
    _editKnownFields
      ..clear()
      ..addAll([
        for (final step in plan.steps)
          for (final field in step.fields) field.key,
      ]);
    if (focus.isNotEmpty) {
      final at = _focusIndex(plan);
      if (at == null) {
        // Nothing in the plan edits this row: go straight back.
        _editSteps = const [];
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) {
            widget.onLeaveEdit?.call();
          }
        });
        return;
      }
      _editSteps = [plan.steps[at].key];
      _index = at;
      return;
    }
    // No tapped row (e.g. after switching role): only the steps that still
    // have a question without a saved answer.
    final open = [
      for (final step in plan.steps)
        if (step.fields.any((field) => field.state != 'answered')) step.key,
    ];
    _editSteps = open;
    if (open.isEmpty) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) {
          widget.onLeaveEdit?.call();
        }
      });
      return;
    }
    _index = plan.steps.indexWhere((step) => step.key == open.first);
  }

  /// After a save in a standalone edit: a question the new answer added to
  /// the plan, still unanswered, joins this edit.
  void _noteEditFollowUps(RegistrationPlan plan) {
    final steps = _editSteps;
    if (!widget.standaloneEdit || steps == null) {
      return;
    }
    final next = [...steps];
    for (final step in plan.steps) {
      final added = step.fields.any(
        (field) =>
            !_editKnownFields.contains(field.key) && field.state != 'answered',
      );
      if (added && !next.contains(step.key)) {
        next.add(step.key);
      }
      for (final field in step.fields) {
        _editKnownFields.add(field.key);
      }
    }
    next.sort(
      (a, b) => plan.steps
          .indexWhere((step) => step.key == a)
          .compareTo(plan.steps.indexWhere((step) => step.key == b)),
    );
    _editSteps = next;
  }

  /// The next edit step after [currentKey], or null when the edit is done.
  int? _nextEditStep(RegistrationPlan plan, String currentKey) {
    final steps = _editSteps ?? const <String>[];
    final at = steps.indexOf(currentKey);
    for (var i = at + 1; i < steps.length; i++) {
      final index = plan.steps.indexWhere((step) => step.key == steps[i]);
      if (index >= 0) {
        return index;
      }
    }
    return null;
  }

  void _back() {
    if (widget.standaloneEdit) {
      // Straight back to the screen that opened this edit.
      widget.onLeaveEdit?.call();
      return;
    }
    // The mobile step sign-in finished is not shown again: Back from the
    // first shown step leaves the stepper.
    final floor = _index >= _hiddenLead ? _hiddenLead : 0;
    if (_index > floor) {
      setState(() {
        _index -= 1;
        _formError = null;
        _errors.clear();
      });
      return;
    }
    final after = GoRouterState.of(context).uri.queryParameters['after'];
    if (after == 'post' || after == 'profile' || after == 'flats') {
      if (context.canPop()) {
        context.pop();
      } else {
        context.go(switch (after) {
          'profile' => RoutePaths.profile,
          'flats' => RoutePaths.roommate,
          _ => RoutePaths.home,
        });
      }
      return;
    }
    _toRolePicker();
  }

  /// The plan is pushed on top of the role picker. Pop back to it, so the
  /// picker shows again; a `go` to the same route left a spinner forever.
  void _toRolePicker() {
    if (context.canPop()) {
      context.pop();
    } else {
      context.go(RoutePaths.registerFinish);
    }
  }

  @override
  Widget build(BuildContext context) {
    final plan = _plan;
    if (_loading) {
      return const Scaffold(
        key: Key('plan-stepper-loading'),
        backgroundColor: HomiziColors.soft,
        body: Center(child: CircularProgressIndicator()),
      );
    }
    if (plan == null) {
      // Never a dead end: one Back, and Sign in for a guest who landed here.
      var signedIn = true;
      try {
        signedIn = ProviderScope.containerOf(
          context,
          listen: false,
        ).read(signedInProvider);
      } on Object {
        // No provider scope (a bare widget test): keep Try again.
      }
      return Scaffold(
        key: const Key('plan-stepper-error'),
        backgroundColor: HomiziColors.soft,
        appBar: AppBar(
          automaticallyImplyLeading: false,
          backgroundColor: HomiziColors.soft,
          leading: HomiziBackButton(
            key: const Key('plan-error-back'),
            onPressed: () {
              if (context.canPop()) {
                context.pop();
              } else {
                context.go(RoutePaths.home);
              }
            },
          ),
        ),
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  homiziText(
                    context,
                    signedIn
                        ? (_loadError ?? 'The questions could not be loaded.')
                        : 'Sign in to answer these questions.',
                  ),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 16),
                if (!signedIn)
                  FilledButton(
                    key: const Key('plan-error-sign-in'),
                    onPressed: () => context.go(
                      signInGateLogin(
                        returnTo: GoRouterState.of(context).uri.toString(),
                        signup: false,
                      ),
                    ),
                    child: Text(homiziText(context, 'Sign in')),
                  )
                else
                  FilledButton(
                    key: const Key('plan-error-retry'),
                    onPressed: () {
                      setState(() => _loading = true);
                      unawaited(_load(resume: true));
                    },
                    child: Text(homiziText(context, 'Try again')),
                  ),
              ],
            ),
          ),
        ),
      );
    }
    if (plan.steps.isEmpty) {
      return _frame(
        plan: plan,
        title: 'Registration',
        progress: 1,
        body: const SizedBox.shrink(),
      );
    }
    final index = _index.clamp(0, plan.steps.length - 1);
    final step = plan.steps[index];
    final progress = plan.total == 0 ? 0.0 : plan.answered / plan.total;
    return _frame(
      plan: plan,
      title: step.title,
      progress: progress,
      body: FadeUp(
        key: ValueKey('plan-step-${step.key}'),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 4),
              child: Text(
                homiziText(context, step.title),
                key: const Key('plan-step-title'),
                style: Hz.display.copyWith(fontSize: 26, height: 1.2),
              ),
            ),
            if (step.subtitle != null) ...[
              const SizedBox(height: 6),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 4),
                child: Text(
                  homiziText(context, step.subtitle!),
                  style: const TextStyle(
                    fontSize: 14.5,
                    height: 1.45,
                    color: Hz.muted,
                  ),
                ),
              ),
            ],
            const SizedBox(height: 16),
            for (final field in _cityFirst(step.fields)) ...[
              _field(field),
              const SizedBox(height: 8),
            ],
            if (_formError != null)
              Text(
                _formError!,
                key: const Key('plan-form-error'),
                style: const TextStyle(color: HomiziColors.error),
              ),
          ],
        ),
      ),
    );
  }

  Widget _frame({
    required RegistrationPlan plan,
    required String title,
    required double progress,
    required Widget body,
  }) {
    final count = plan.steps.isEmpty ? 1 : plan.steps.length;
    final index = plan.steps.isEmpty ? 0 : _index.clamp(0, count - 1);
    final lead = index >= _hiddenLead ? _hiddenLead : 0;
    final label = 'Step ${index - lead + 1} of ${count - lead}'.toUpperCase();
    final last = plan.nextKey == null && _index >= plan.steps.length - 1;
    final cta = _saving
        ? 'Saving'
        : widget.standaloneEdit
        ? (_nextEditStep(
                    plan,
                    plan.steps[_index.clamp(0, plan.steps.length - 1)].key,
                  ) ==
                  null
              ? 'Save'
              : 'Continue')
        : (last ? 'Finish' : 'Continue');
    return Scaffold(
      key: const Key('plan-stepper'),
      backgroundColor: Colors.white,
      body: SafeArea(
        bottom: false,
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 10, 20, 16),
              child: Row(
                children: [
                  HzOutlineBack(
                    buttonKey: const Key('plan-back'),
                    onPressed: _saving ? null : _back,
                  ),
                  const Spacer(),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 24),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Semantics(
                    label: homiziText(context, title),
                    child: HzStepBars(
                      count: count - lead,
                      done: progress >= 1 ? count - lead : index - lead + 1,
                    ),
                  ),
                  const SizedBox(height: 10),
                  Text(label, style: Hz.label),
                ],
              ),
            ),
            Expanded(
              child: ListView(
                // A new step opens at its top, not where the last one was
                // scrolled.
                key: ValueKey('plan-scroll-$index'),
                padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
                keyboardDismissBehavior:
                    ScrollViewKeyboardDismissBehavior.onDrag,
                children: [
                  AnimatedSwitcher(
                    duration: Motion.base,
                    switchInCurve: Motion.enter,
                    switchOutCurve: Motion.enter,
                    child: body,
                  ),
                ],
              ),
            ),
            Padding(
              padding: EdgeInsets.fromLTRB(
                20,
                8,
                20,
                16 + MediaQuery.paddingOf(context).bottom,
              ),
              child: HzSignupButton(
                buttonKey: const Key('plan-continue'),
                label: cta,
                onPressed: _saving ? null : () => unawaited(_continue()),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _field(RegistrationField field) {
    return KeyedSubtree(key: _anchor(field.key), child: _fieldBody(field));
  }

  Widget _fieldBody(RegistrationField field) {
    return Column(
      key: Key('plan-field-${field.key}'),
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        switch (field.input) {
          'select' => _select(field),
          'multi_select' => _multi(field),
          'money' => _number(field, money: true),
          'number' => _number(field, money: false),
          'rating' => _rating(field),
          'toggle' || 'consent' => _toggle(field),
          'date' => _date(field),
          'city' => _city(field),
          'city_multi' || 'locality_multi' => _places(field),
          'textarea' => _text(field, lines: 4),
          'time' => _time(field),
          'phone' => _phone(field),
          'email' => _text(field, lines: 1),
          'place' => _place(field),
          'kyc' => _later(field, 'Verify later'),
          'photo' => _photo(field),
          _ => _text(field, lines: 1),
        },
        if (_errors[field.key] != null)
          Padding(
            padding: const EdgeInsets.only(top: 4),
            child: Text(
              _errors[field.key]!,
              key: Key('plan-error-${field.key}'),
              style: const TextStyle(color: HomiziColors.error, fontSize: 12),
            ),
          ),
      ],
    );
  }

  /// Canvas pictures for a short choice whose every answer has one, such
  /// as room type, bathroom or furnishing. Null keeps the tile grid.
  List<String>? _optionPhotos(RegistrationField field) {
    if (field.options.length < 2 || field.options.length > 12) {
      return null;
    }
    final photos = <String>[];
    for (final option in field.options) {
      final photo = choicePhotoAsset(option.label, group: field.label);
      if (photo == null) {
        return null;
      }
      photos.add(photo);
    }
    return photos;
  }

  Widget _select(RegistrationField field) {
    final shown = _shown(field)?.toString();
    final selected = field.options.any((option) => option.value == shown)
        ? shown
        : null;
    final photos = _optionPhotos(field);
    if (photos != null) {
      return HzArtChoices(
        title: field.label,
        options: [
          for (var i = 0; i < field.options.length; i++)
            HzArtOption(
              key: Key('plan-option-${field.key}-${field.options[i].value}'),
              asset: photos[i],
              label: field.options[i].label,
              selected: field.options[i].value == selected,
              onTap: () => _edit(field, field.options[i].value),
            ),
        ],
      );
    }
    return KitChoiceField<String>(
      label: field.label,
      selected: selected,
      options: [
        for (final option in field.options)
          KitOption(
            value: option.value,
            label: option.label,
            key: Key('plan-option-${field.key}-${option.value}'),
          ),
      ],
      onChanged: (value) => _edit(field, value),
    );
  }

  Widget _multi(RegistrationField field) {
    final shown = _shown(field);
    final selected = shown is List
        ? {for (final item in shown) item.toString()}
        : <String>{};
    final photos = _optionPhotos(field);
    if (photos != null) {
      return HzArtChoices(
        title: field.label,
        options: [
          for (var i = 0; i < field.options.length; i++)
            HzArtOption(
              key: Key('plan-option-${field.key}-${field.options[i].value}'),
              asset: photos[i],
              label: field.options[i].label,
              selected: selected.contains(field.options[i].value),
              onTap: () {
                final value = field.options[i].value;
                final next = {...selected};
                if (!next.remove(value)) {
                  next.add(value);
                }
                _edit(field, next.toList());
              },
            ),
        ],
      );
    }
    return KitMultiChoice(
      label: field.label,
      selected: selected,
      options: [
        for (final option in field.options)
          KitOption(
            value: option.value,
            label: option.label,
            key: Key('plan-option-${field.key}-${option.value}'),
          ),
      ],
      onChanged: (next) => _edit(field, next.toList()),
    );
  }

  Widget _number(RegistrationField field, {required bool money}) {
    final shown = _shown(field);
    final text = shown == null ? '' : shown.toString();
    final controller = _controller(field.key, text);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        KitTextField(
          fieldKey: Key('plan-input-${field.key}'),
          label: field.label,
          controller: controller,
          // A word, not a sample amount that looks like a saved answer.
          hint: money ? 'Enter amount' : null,
          prefixText: money ? '₹ ' : null,
          helper: field.help,
          keyboardType: TextInputType.number,
          onChanged: (value) {
            final parsed = num.tryParse(value.replaceAll(',', '').trim());
            _edit(field, parsed);
          },
        ),
        if (!money)
          Row(
            children: [
              IconButton(
                key: Key('plan-step-down-${field.key}'),
                onPressed: () => _stepNumber(field, -1),
                icon: const Icon(Icons.remove),
              ),
              IconButton(
                key: Key('plan-step-up-${field.key}'),
                onPressed: () => _stepNumber(field, 1),
                icon: const Icon(Icons.add),
              ),
            ],
          ),
      ],
    );
  }

  void _stepNumber(RegistrationField field, int delta) {
    final current = _shown(field);
    final number = current is num
        ? current.toInt()
        : int.tryParse('$current') ?? 0;
    final min = _bound(field, 'min');
    final max = _bound(field, 'max');
    var next = number + delta;
    if (min != null && next < min) {
      next = min;
    }
    if (max != null && next > max) {
      next = max;
    }
    _texts[field.key]?.text = '$next';
    _edit(field, next);
  }

  int? _bound(RegistrationField field, String key) {
    final raw = field.validation[key];
    if (raw is num) {
      return raw.toInt();
    }
    return int.tryParse(raw?.toString() ?? '');
  }

  Widget _rating(RegistrationField field) {
    final shown = _shown(field);
    final selected = shown is num ? shown.toInt() : int.tryParse('$shown');
    final min = _bound(field, 'min') ?? 1;
    final max = _bound(field, 'max') ?? 5;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(homiziText(context, field.label), style: kitFieldLabelStyle),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          children: [
            for (var score = min; score <= max; score++)
              ChoiceChip(
                key: Key('plan-rating-${field.key}-$score'),
                label: Text('$score'),
                selected: selected == score,
                onSelected: (_) => _edit(field, score),
              ),
          ],
        ),
      ],
    );
  }

  /// Sign-up asks for the profile photo here. The picked photo is cropped
  /// round, uploaded to the avatars bucket and its address is saved as this
  /// answer, so account_identity.avatar_path holds it and every avatar in
  /// the app shows it.
  Widget _photo(RegistrationField field) {
    final shown = _shown(field)?.toString().trim() ?? '';
    final has = shown.length >= 2;
    final busy = _photoUploading == field.key;
    return Column(
      key: Key('plan-photo-${field.key}'),
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          homiziText(context, field.label),
          style: const TextStyle(
            fontFamily: 'PlusJakartaSans',
            color: Hz.ink,
            fontSize: 15,
            fontWeight: FontWeight.w700,
          ),
        ),
        if ((field.help ?? '').isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(top: 4),
            child: Text(
              homiziText(context, field.help!),
              style: const TextStyle(color: Hz.muted, height: 1.35),
            ),
          ),
        const SizedBox(height: 12),
        // The canvas main-photo card: the whole card opens the gallery.
        DecoratedBox(
          decoration: Hz.card(),
          child: Material(
            color: Colors.transparent,
            borderRadius: BorderRadius.circular(20),
            clipBehavior: Clip.antiAlias,
            child: InkWell(
              key: Key('plan-photo-choose-${field.key}'),
              onTap: busy
                  ? null
                  : () => unawaited(_pickPhoto(field, ImageSource.gallery)),
              child: SizedBox(
                height: 230,
                child: Stack(
                  children: [
                    Center(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          SizedBox(
                            width: 150,
                            height: 150,
                            child: busy
                                ? const Center(
                                    child: CircularProgressIndicator(),
                                  )
                                : _photoBytes != null
                                ? PersonPhoto(
                                    name: 'You',
                                    bytes: _photoBytes,
                                    diameter: 150,
                                  )
                                : has
                                ? HostAvatar(
                                    name: 'You',
                                    photoRef: displayAvatarRef(shown),
                                    radius: 75,
                                  )
                                : const HzArt('step_photo', size: 150),
                          ),
                          const SizedBox(height: 12),
                          Text(
                            homiziText(
                              context,
                              has
                                  ? 'Change photo'
                                  : 'Tap to add your real photo',
                            ),
                            style: const TextStyle(
                              color: Hz.muted,
                              fontSize: 12.5,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ],
                      ),
                    ),
                    Positioned(
                      left: 14,
                      top: 14,
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(999),
                          boxShadow: const [
                            BoxShadow(color: Color(0x14172033), blurRadius: 8),
                          ],
                        ),
                        child: Text(
                          homiziText(context, 'Main photo'),
                          style: const TextStyle(
                            color: Hz.ink,
                            fontSize: 11.5,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ),
                    if (!kIsWeb)
                      Positioned(
                        right: 12,
                        top: 12,
                        child: Semantics(
                          button: true,
                          label: homiziText(context, 'Camera'),
                          child: GestureDetector(
                            key: Key('plan-photo-camera-${field.key}'),
                            onTap: busy
                                ? null
                                : () => unawaited(
                                    _pickPhoto(field, ImageSource.camera),
                                  ),
                            child: Container(
                              width: 38,
                              height: 38,
                              decoration: const BoxDecoration(
                                color: Hz.accent,
                                shape: BoxShape.circle,
                              ),
                              child: const Icon(
                                Icons.photo_camera_outlined,
                                color: Colors.white,
                                size: 19,
                              ),
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ),
        ),
        const SizedBox(height: 12),
        Wrap(
          spacing: 14,
          runSpacing: 6,
          children: [
            for (final line in const [
              'Face clearly visible',
              'Just you, no group',
              'Taken this year',
            ])
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(
                    Icons.check_rounded,
                    size: 15,
                    color: Color(0xFF1E6B3A),
                  ),
                  const SizedBox(width: 5),
                  Text(
                    homiziText(context, line),
                    style: const TextStyle(
                      color: Hz.ink,
                      fontSize: 12.5,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ],
              ),
          ],
        ),
        if (_offersTestPhoto())
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: TextButton.icon(
              key: Key('plan-photo-test-${field.key}'),
              onPressed: busy ? null : () => unawaited(_useTestPhoto(field)),
              icon: const Icon(Icons.science_outlined, size: 18),
              label: Text(homiziText(context, 'Use test photo')),
            ),
          ),
        // The photo is optional: Skip moves on without one.
        if (!has && !field.required && !widget.standaloneEdit)
          TextButton(
            key: Key('plan-photo-skip-${field.key}'),
            style: TextButton.styleFrom(
              foregroundColor: Hz.muted,
              padding: EdgeInsets.zero,
              minimumSize: const Size(0, 40),
            ),
            onPressed: busy || _saving ? null : () => unawaited(_continue()),
            child: Text(homiziText(context, 'Skip for now')),
          ),
      ],
    );
  }

  /// Staging test mailboxes only. See [offersTestPhoto].
  bool _offersTestPhoto() {
    String? email;
    try {
      email = Supabase.instance.client.auth.currentUser?.email;
    } on Object {
      email = null;
    }
    return offersTestPhoto(AppConfig.fromDefines(), email);
  }

  Future<void> _useTestPhoto(RegistrationField field) async {
    final bytes = await testProfilePhotoPng();
    if (!mounted) {
      return;
    }
    await _savePhoto(field, bytes);
  }

  String? _photoUploading;
  Uint8List? _photoBytes;

  Future<void> _pickPhoto(RegistrationField field, ImageSource source) async {
    final bytes = await pickSquareAvatar(context, source: source);
    if (bytes == null || !mounted) {
      return;
    }
    await _savePhoto(field, bytes);
  }

  Future<void> _savePhoto(RegistrationField field, Uint8List bytes) async {
    setState(() {
      _photoUploading = field.key;
      _errors.remove(field.key);
    });
    final container = ProviderScope.containerOf(context);
    try {
      final url = await container
          .read(accountGatewayProvider)
          .saveProfilePhoto(bytes);
      if (!mounted) {
        return;
      }
      publishSavedAvatar(context, url, bytes: bytes);
      setState(() {
        _photoUploading = null;
        _photoBytes = bytes;
      });
      _edit(field, url);
    } on Object catch (error) {
      if (!mounted) {
        return;
      }
      setState(() {
        _photoUploading = null;
        _errors[field.key] = error is AccountFailure
            ? error.message
            : 'That photo could not be saved. Try again.';
      });
    }
  }

  Widget _later(RegistrationField field, String label) {
    final chosen = _shown(field)?.toString() == 'pending';
    return Column(
      key: Key('plan-later-${field.key}'),
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(homiziText(context, field.label), style: kitFieldLabelStyle),
        if ((field.help ?? '').isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(top: 4),
            child: Text(
              homiziText(context, field.help!),
              style: const TextStyle(color: HomiziColors.inkSoft, height: 1.35),
            ),
          ),
        if (field.input == 'kyc') ...[
          const SizedBox(height: 8),
          OutlinedButton(
            key: Key('plan-kyc-later-${field.key}'),
            onPressed: () => _edit(field, 'pending'),
            child: Text(homiziText(context, chosen ? 'Verify later' : label)),
          ),
        ],
      ],
    );
  }

  (String, String)? _legalPage(RegistrationField field) {
    if (field.input != 'consent') return null;
    return switch (field.key) {
      'terms' || 'consent_terms' => ('Read the Terms', RoutePaths.terms),
      'privacy' ||
      'consent_privacy' => ('Read the Privacy Policy', RoutePaths.privacy),
      _ => null,
    };
  }

  Widget _toggle(RegistrationField field) {
    final shown = _toggleBool(_shown(field));
    // Yes / No chips instead of a switch. An off switch on this page was
    // barely visible, and a switch cannot show "not answered yet" apart
    // from "No", so required toggle questions looked unanswerable.
    final answered = shown is bool;
    return Column(
      key: Key('plan-toggle-${field.key}'),
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(homiziText(context, field.label), style: kitFieldLabelStyle),
        // The hint keeps its space after an answer, so the page does not
        // jump and the next tap lands where the person aimed.
        Padding(
          padding: const EdgeInsets.only(top: 4),
          child: Opacity(
            opacity: answered ? 0 : 1,
            child: Text(
              homiziText(context, 'Not answered yet'),
              style: const TextStyle(color: HomiziColors.inkSoft, fontSize: 12),
            ),
          ),
        ),
        // A consent to the Terms or Privacy Policy links to the text, so
        // people can read what they agree to before they tap Yes.
        if (_legalPage(field) case final page?)
          TextButton(
            key: Key('plan-read-${field.key}'),
            style: TextButton.styleFrom(
              padding: EdgeInsets.zero,
              minimumSize: const Size(0, 32),
              foregroundColor: HomiziColors.primary,
            ),
            onPressed: () => context.push(page.$2),
            child: Text(homiziText(context, page.$1)),
          ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          children: [
            for (final option in const [true, false])
              ChoiceChip(
                showCheckmark: false,
                key: Key('plan-toggle-${field.key}-${option ? 'yes' : 'no'}'),
                label: Text(homiziText(context, option ? 'Yes' : 'No')),
                selected: answered && shown == option,
                onSelected: (_) => _edit(field, option),
              ),
          ],
        ),
      ],
    );
  }

  Widget _date(RegistrationField field) {
    final shown = _shown(field)?.toString() ?? '';
    final parsed = parseHomiziDay(shown);
    final text = parsed == null ? '' : formatHomiziDay(parsed);
    final controller = _controller(field.key, text);
    final key = field.key.toLowerCase();
    final birth = key.contains('birth') || key.contains('dob');
    // Move-in and availability dates start today, not at a birth year.
    final today = DateTime.now();
    final start = DateTime(today.year, today.month, today.day);
    return HomiziDateField(
      fieldKey: Key('plan-date-${field.key}'),
      label: field.label,
      controller: controller,
      firstDate: birth ? null : start,
      lastDate: birth ? start : DateTime(today.year + 2, 12, 31),
      onChanged: (value) => _edit(field, value),
    );
  }

  Widget _city(RegistrationField field) {
    final shown = _shown(field)?.toString() ?? '';
    final controller = _controller(field.key, shown);
    return PlaceAutocompleteField(
      fieldKey: Key('plan-city-${field.key}'),
      controller: controller,
      labelText: field.label,
      hintText: 'City',
      stackedLabel: true,
      // Only cities, never an airport, bus depot or station.
      includedPrimaryTypes: const ['(cities)'],
      nearbyLocalities: catalogCitySuggestions(),
      // "ahmedabad" is stored as "Ahmedabad" so area search and filters match.
      onChanged: (value) => _edit(field, catalogCityName(value)),
      onSelected: (place) {
        // "Pune City, Maharashtra" is stored as the canonical city "Pune".
        final name = catalogCityName(pickedCityName(place));
        controller.text = name;
        _edit(field, name);
      },
    );
  }

  String _cityForAreas() {
    const keys = ['search_city', 'city'];
    for (final key in keys) {
      final field = _plan?.fieldByKey(key);
      if (field == null) {
        continue;
      }
      final value = _shown(field)?.toString().trim() ?? '';
      if (value.isNotEmpty) {
        return catalogCityName(value);
      }
    }
    final plan = _plan;
    if (plan != null) {
      for (final step in plan.steps) {
        for (final field in step.fields) {
          if (field.input != 'city') {
            continue;
          }
          final value = _shown(field)?.toString().trim() ?? '';
          if (value.isNotEmpty) {
            return catalogCityName(value);
          }
        }
      }
    }
    final located = widget.areaCity?.trim() ?? '';
    return located.isEmpty ? '' : catalogCityName(located);
  }

  Widget _places(RegistrationField field) {
    final shown = _shown(field);
    final selected = shown is List
        ? [for (final item in shown) item.toString()]
        : <String>[];
    final controller = _controller('${field.key}-query', '');
    final areas = field.input == 'locality_multi';
    final city = areas ? _cityForAreas() : '';
    final atCap = selected.length >= 10;
    // Cities you cover start with the city your location named.
    final located = widget.areaCity?.trim() ?? '';
    if (!areas &&
        selected.isEmpty &&
        located.isNotEmpty &&
        _autoCities.add(field.key)) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) {
          _edit(field, [catalogCityName(located)]);
        }
      });
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (areas && city.isEmpty)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Text(
              homiziText(context, 'Choose a city first, then add areas.'),
              style: const TextStyle(color: HomiziColors.inkSoft, fontSize: 12),
            ),
          ),
        if (!atCap)
          PlaceAutocompleteField(
            fieldKey: Key('plan-places-${field.key}'),
            controller: controller,
            labelText: field.label,
            hintText: field.input == 'city_multi'
                ? 'Add a city'
                : (city.isEmpty ? 'Add an area' : 'Search inside $city'),
            stackedLabel: true,
            helperText: field.help,
            pickOnly: areas,
            allowTyped: areas,
            commitLabel: false,
            includedPrimaryTypes: areas
                ? const ['sublocality', 'neighborhood']
                : const <String>[],
            nearbyLocalities: areas
                ? catalogLocalitySuggestions(city)
                : (field.input == 'city_multi'
                      ? catalogCitySuggestions()
                      : const []),
            biasPoint: areas ? cityCentreFor(city) : null,
            restrictToCity: areas ? city : null,
            onSelected: (place) {
              if (selected.length >= 10) {
                controller.clear();
                return;
              }
              final name = areas
                  ? pickedLocalityName(place, city)
                  : place.label;
              if (name.isEmpty) {
                controller.clear();
                return;
              }
              if (selected.any((item) => samePlaceName(item, name))) {
                controller.clear();
                return;
              }
              controller.clear();
              _edit(field, [...selected, name]);
            },
          ),
        if (areas && city.isNotEmpty && !atCap)
          Align(
            alignment: Alignment.centerLeft,
            child: TextButton.icon(
              key: Key('plan-places-locate-${field.key}'),
              style: TextButton.styleFrom(
                foregroundColor: HomiziColors.primary,
                padding: const EdgeInsets.symmetric(horizontal: 4),
              ),
              onPressed: _locating == field.key
                  ? null
                  : () => unawaited(_addCurrentArea(field, city)),
              icon: _locating == field.key
                  ? const SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.my_location_rounded, size: 18),
              label: Text(homiziText(context, 'Use my current area')),
            ),
          ),
        Wrap(
          spacing: 8,
          children: [
            for (final place in selected)
              InputChip(
                key: Key('plan-chip-${field.key}-$place'),
                label: Text(place),
                onDeleted: () {
                  _edit(field, [
                    for (final item in selected)
                      if (item != place) item,
                  ]);
                },
              ),
          ],
        ),
      ],
    );
  }

  /// Adds the area the device is in now, named by Google from the location.
  /// The point itself is not saved, only the area's name.
  Future<void> _addCurrentArea(RegistrationField field, String city) async {
    setState(() => _locating = field.key);
    var message = '';
    try {
      final service = ProviderScope.containerOf(
        context,
        listen: false,
      ).read(locationServiceProvider);
      final fix = await service.currentPosition();
      final place = fix == null ? null : await service.reverseGeocode(fix);
      if (!mounted) {
        return;
      }
      final placeCity = place?.city?.trim() ?? '';
      final name = place == null ? '' : pickedLocalityName(place, city);
      final shown = _shown(field);
      final selected = shown is List
          ? [for (final item in shown) item.toString()]
          : <String>[];
      if (fix == null) {
        message = 'Your location could not be read. Type your area instead.';
      } else if (name.isEmpty) {
        message = 'Your area could not be named. Type it instead.';
      } else if (placeCity.isNotEmpty &&
          catalogCityName(placeCity).toLowerCase() !=
              catalogCityName(city).toLowerCase()) {
        message = 'You are not in $city right now. Type your area instead.';
      } else if (!selected.any((item) => samePlaceName(item, name))) {
        _edit(field, [...selected, name]);
      }
    } on Object {
      message = 'Your location could not be read. Type your area instead.';
    } finally {
      if (mounted) {
        setState(() => _locating = null);
      }
    }
    if (message.isNotEmpty && mounted) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(homiziText(context, message))));
    }
  }

  /// Office or college place: Google suggestions (India). A pick sends the
  /// place id and coordinates with the name, so commute can be measured from
  /// the first card. Typed text is still accepted when nothing matches.
  Widget _place(RegistrationField field) {
    final shown = _shown(field);
    final text = shown is Map
        ? (shown['area']?.toString() ?? '')
        : (shown?.toString() ?? '');
    final controller = _controller(field.key, text);
    final city = _cityForAreas();
    return PlaceAutocompleteField(
      fieldKey: Key('plan-place-${field.key}'),
      controller: controller,
      labelText: field.label,
      hintText: 'Search your office or college',
      helperText: field.help,
      stackedLabel: true,
      prefixIcon: const Icon(Icons.work_outline_rounded),
      biasPoint: city.isEmpty ? null : cityCentreFor(city),
      textCapitalization: TextCapitalization.words,
      onChanged: (value) => _edit(field, value),
      onSelected: (place) {
        final label = place.label.trim();
        if (place.manual || !place.hasCoordinates) {
          _edit(field, label);
          return;
        }
        _edit(field, <String, Object?>{
          'area': label,
          'place_id': place.placeId,
          'latitude': place.latitude,
          'longitude': place.longitude,
        });
      },
    );
  }

  Widget _text(RegistrationField field, {required int lines}) {
    final shown = _shown(field)?.toString() ?? '';
    final controller = _controller(field.key, shown);
    return KitTextField(
      fieldKey: Key('plan-input-${field.key}'),
      label: field.label,
      controller: controller,
      helper: field.help,
      maxLines: lines,
      onChanged: (value) => _edit(field, value),
      keyboardType: lines > 1 ? TextInputType.multiline : TextInputType.text,
      textCapitalization: TextCapitalization.sentences,
    );
  }

  /// "Your mobile": the typed number plus real OTP by SMS or WhatsApp.
  Widget _phone(RegistrationField field) {
    final typed = _shown(field)?.toString() ?? '';
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _text(field, lines: 1),
        RegistrationMobileOtp(typed: typed),
      ],
    );
  }

  Widget _time(RegistrationField field) {
    final shown = _shown(field)?.toString() ?? '';
    return ListTile(
      contentPadding: EdgeInsets.zero,
      title: Text(homiziText(context, field.label)),
      subtitle: Text(shown.isEmpty ? 'Choose a time' : shown),
      trailing: const Icon(Icons.schedule),
      onTap: () => unawaited(_pickTime(field)),
    );
  }

  Future<void> _pickTime(RegistrationField field) async {
    final picked = await showTimePicker(
      context: context,
      initialTime: const TimeOfDay(hour: 22, minute: 0),
    );
    if (picked == null) {
      return;
    }
    final hour = picked.hour.toString().padLeft(2, '0');
    final minute = picked.minute.toString().padLeft(2, '0');
    _edit(field, '$hour:$minute:00');
  }
}

/// Loads the live plan for [role] and finishes on the existing confirmation.
class RegistrationPlanScreen extends ConsumerWidget {
  const RegistrationPlanScreen({required this.role, super.key});

  final String role;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final wire = RegistrationCodec.registrationRole(role) ?? role;
    final query = GoRouterState.of(context).uri.queryParameters;
    final afterPost = query['after'] == 'post';
    final focus = query['focus'];
    // Profile edits (a tapped row or after switching role), the
    // "Search for flats too" follow-up and the questions after posting are
    // standalone edits, not sign-up.
    final standaloneEdit =
        query['after'] == 'profile' ||
        query['after'] == 'flats' ||
        query['after'] == 'post';
    void leaveEdit() {
      if (!context.mounted) {
        return;
      }
      if (context.canPop()) {
        context.pop();
      } else {
        context.go(switch (query['after']) {
          'flats' => RoutePaths.roommate,
          'post' => RoutePaths.postOwnerDone,
          _ => RoutePaths.profile,
        });
      }
    }

    // Looking at a profile row or finishing a listing is not a new sign-up.
    final needsLocation = (query['after'] ?? '').isEmpty && focus == null;
    final roommate = ref.read(currentRoleProvider) == HomiziRole.roommate;
    Widget stepper(String? city) => PlanStepper(
      areaCity: city,
      focusLabel: focus,
      standaloneEdit: standaloneEdit,
      onLeaveEdit: leaveEdit,
      key: ValueKey('registration-plan-$wire-$afterPost-${focus ?? ''}'),
      load: () async {
        final raw = await RegistrationRepository.plan(
          wire,
          refresh: true,
          afterPost: afterPost,
        );
        if (raw == null) {
          throw RegistrationSaveException(
            RegistrationRepository.lastPlanError ??
                'The questions could not be loaded.',
          );
        }
        final first = registrationPlanFromJson(raw);
        // The Roommate card is the person's own answer to "I am looking
        // for": a flatmate. It is saved once, so the flat questions never
        // appear for them. Someone who already answered keeps their answer.
        if (roommate && wire == 'tenant' && !afterPost) {
          final looking = first.fieldByKey('looking_for');
          if (looking != null && looking.state != 'answered') {
            try {
              final saved = await RegistrationRepository.saveAnswer(
                role: wire,
                fieldKey: 'looking_for',
                value: const ['flatmate'],
              );
              return registrationPlanFromJson(saved);
            } on Object {
              return first;
            }
          }
        }
        return first;
      },
      save: (key, value, accepted) async {
        final raw = await RegistrationRepository.saveAnswer(
          role: wire,
          fieldKey: key,
          value: value,
          acceptedDefault: accepted,
        );
        return registrationPlanFromJson(raw);
      },
      submit: () => RegistrationRepository.submitRegistration(wire),
      onConfirmed: (plan) {
        // submit_role_registration returned ok, so the server now says this
        // account is registered. Drop the gate's earlier "needs finish".
        ref.read(registrationBypassProvider.notifier).markDone();
        ref.invalidate(registrationGateProvider);
        ref
          ..invalidate(ownLookingForProvider)
          ..invalidate(flatmateSearchAnswerProvider);
        // The bypass above skips the gate, and the gate is what loads the
        // saved role. Without this a new owner, broker or PG owner landed
        // on the seeker Home and footer until Profile was opened.
        final appWire = homiziWireForRegistrationRole(wire);
        if (appWire != null) {
          ref.read(sessionProvider.notifier).noteSavedRole(appWire);
        }
        if (wire == 'tenant' &&
            plan.fieldByKey('discoverable_as_flatmate')?.shown == true) {
          // A yes to "find me as a flatmate" makes the card visible.
          unawaited(RegistrationRepository.setRoommateSeeker(true));
        }
        final after = GoRouterState.of(context).uri.queryParameters['after'];
        if (after == 'post' && wire == 'owner') {
          final answer = plan.fieldByKey('owner_accurate_matching')?.shown;
          final yes = answer == true;
          if (!yes) {
            ref.read(publishedNoticeProvider.notifier).mark();
          }
          context.go(
            specEndLocation(
              wire: 'owner',
              accurateMatching: yes,
              afterPost: true,
            ),
          );
          return;
        }
        if (after == 'profile') {
          // Back to the profile that opened this, so it reloads its rows.
          if (context.canPop()) {
            context.pop();
          } else {
            context.go(RoutePaths.profile);
          }
          return;
        }
        context.go('${RoutePaths.registerFinish}?ready=1');
      },
    );
    // Profile > City: the city is no longer a sign-up question (it comes
    // from the location), so the same location page reads it again and saves
    // it. Back or a saved city returns to Profile.
    if (query['after'] == 'profile' &&
        (focus ?? '').trim().toLowerCase() == 'city') {
      return ProfileCityEdit(
        readCity: () => readCityFromLocation(ref.read(locationServiceProvider)),
        saveCity: (city) => RegistrationRepository.saveLocationCity(city, wire),
        onLeave: leaveEdit,
        locationSupported: kIsWeb,
      );
    }
    if (!needsLocation) {
      return stepper(null);
    }
    // A city saved on an earlier visit counts: location is asked once per
    // account, not once per app session.
    final serverCity = ref.watch(ownCityProvider);
    if (serverCity.isLoading &&
        RegistrationRepository.locationCityThisSession == null) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }
    final savedCity =
        RegistrationRepository.locationCityThisSession ??
        ((serverCity.value ?? '').trim().isEmpty ? null : serverCity.value);
    return SignupLocationGate(
      key: ValueKey('registration-location-$wire-${savedCity ?? ''}'),
      savedCity: savedCity,
      locationSupported: kIsWeb,
      readCity: () => readCityFromLocation(ref.read(locationServiceProvider)),
      saveCity: (city) => RegistrationRepository.saveLocationCity(city, wire),
      onBack: () {
        if (context.canPop()) {
          context.pop();
        } else {
          context.go(RoutePaths.registerFinish);
        }
      },
      builder: (context, city) => stepper(city),
    );
  }
}

/// A Yes / No answer as a bool.
///
/// The plan sends a JSON bool. A value that arrives as text ("true", "yes")
/// still shows the saved choice instead of falling back to "not answered".
bool? _toggleBool(Object? value) {
  if (value is bool) {
    return value;
  }
  if (value is num) {
    return value != 0;
  }
  final text = value?.toString().trim().toLowerCase() ?? '';
  if (const {'true', 't', 'yes', 'y', '1'}.contains(text)) {
    return true;
  }
  if (const {'false', 'f', 'no', 'n', '0'}.contains(text)) {
    return false;
  }
  return null;
}

/// Profile > City. The city comes from the device location (it is not a
/// sign-up question any more), so this reuses the sign-up location page to
/// read and save it again. Back returns to Profile; a saved city returns to
/// Profile too, which then shows the new city.
class ProfileCityEdit extends StatefulWidget {
  const ProfileCityEdit({
    required this.readCity,
    required this.saveCity,
    required this.onLeave,
    this.locationSupported = true,
    super.key,
  });

  final Future<CityFromLocation> Function() readCity;
  final Future<void> Function(String city) saveCity;
  final VoidCallback onLeave;
  final bool locationSupported;

  @override
  State<ProfileCityEdit> createState() => _ProfileCityEditState();
}

class _ProfileCityEditState extends State<ProfileCityEdit> {
  var _left = false;

  void _leave() {
    if (_left) {
      return;
    }
    _left = true;
    widget.onLeave();
  }

  @override
  Widget build(BuildContext context) {
    return SignupLocationGate(
      key: const Key('profile-city-edit'),
      locationSupported: widget.locationSupported,
      readCity: widget.readCity,
      saveCity: widget.saveCity,
      onBack: _leave,
      builder: (context, city) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) {
            _leave();
          }
        });
        return const Scaffold(body: Center(child: CircularProgressIndicator()));
      },
    );
  }
}
