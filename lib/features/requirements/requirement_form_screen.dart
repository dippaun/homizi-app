import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:homizi/core/format/inr.dart';
import 'package:homizi/core/format/ordered_range.dart';
import 'package:homizi/core/l10n/translate.dart';
import 'package:homizi/core/location/city_locality_field.dart';
import 'package:homizi/core/routing/route_paths.dart';
import 'package:homizi/core/theme/homizi_colors.dart';
import 'package:homizi/core/widgets/homizi_back.dart';
import 'package:homizi/core/widgets/homizi_date_field.dart';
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
import 'package:homizi/ui/design/hz_final_req.dart';
import 'package:homizi/ui/design/hz_signup.dart';
import 'package:homizi/ui/design/hz_wizard.dart';

/// The home brief for a tenant or a roommate, as one scrolling page
/// (Requirement.dc.html): the live brief on top, each question as a
/// section, then Save draft and Send to owners.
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

  /// Whole flat is picked; its sizes show below the tiles.
  var _flatOpen = false;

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
    _flatOpen = _rooms.any(_flatSizes.contains);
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
    );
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
    final roommate = _kind == 'roommate';
    final tenant = _kind == 'tenant';
    final otherErrors = [
      for (final error in _errors)
        if (!_errorHasSection(error)) error,
    ];
    return MinTouchScope(
      child: Scaffold(
        backgroundColor: HomiziColors.white,
        body: SafeArea(
          bottom: false,
          child: ListView(
            key: const Key('requirement-page'),
            padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
            children: [
              _header(context, roommate: roommate),
              const SizedBox(height: 16),
              HzReqLiveBrief(
                parts: _briefParts(context),
                strength: _strength(),
              ),
              if (widget.firstSearch) ...[
                const SizedBox(height: 16),
                Text(
                  homiziText(
                    context,
                    'Before your first search: tell us what you want and how you live, so every match % is accurate. We ask this once.',
                  ),
                  key: const Key('requirement-setup-intro'),
                  style: const TextStyle(
                    color: Hz.muted,
                    fontSize: 13,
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
              _place(context),
              _need(context),
              _budget(context),
              ..._timing(context),
              _furnishing(context),
              _building(context),
              if (tenant) _amenitiesSection(context),
              _living(context, tenant: tenant),
              _people(context),
              if (!tenant) _workSection(context),
              _guestsSection(context),
              if (!tenant) ...[
                _amenitiesSection(context),
                _aboutSection(context),
              ],
              _discover(context),
              if (roommate) _lifestyle(context),
            ],
          ),
        ),
        bottomNavigationBar: _actions(context, otherErrors: otherErrors),
      ),
    );
  }

  Widget _header(BuildContext context, {required bool roommate}) {
    return Row(
      children: [
        HzBackButton(
          key: roommate ? const Key('flatmate-profile-back') : null,
          onPressed: () {
            ref.read(flatmateReturnProvider.notifier).clear();
            if (roommate) {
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
                        roommate ? 'Roommate ' : 'Your home ',
                      ),
                    ),
                    TextSpan(
                      text: homiziText(context, 'brief'),
                      style: Hz.serif.copyWith(fontSize: 22),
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
                style: const TextStyle(color: Hz.muted, fontSize: 12.5),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _actions(BuildContext context, {required List<String> otherErrors}) {
    return Container(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0x00FFFFFF), Colors.white],
          stops: [0, 0.3],
        ),
      ),
      padding: EdgeInsets.fromLTRB(
        20,
        14,
        20,
        14 + MediaQuery.paddingOf(context).bottom,
      ),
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
            LiveNotice(message: homiziText(context, error), isError: true),
          if (_note != null)
            LiveNotice(
              key: const Key('requirement-note'),
              message: homiziText(context, _note!),
            ),
          if (_errors.isNotEmpty || _note != null) const SizedBox(height: 8),
          Row(
            children: [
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
                      : (_kind == 'roommate' ? 'Publish' : 'Send to owners'),
                  busy: _busy,
                  onPressed: () => unawaited(_write(publish: true)),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  /// The live brief sentence, built only from answers given so far.
  List<HzBriefPart> _briefParts(BuildContext context) {
    String t(String text) => homiziText(context, text);
    final rooms = [
      for (final room in _rooms) t(requirementRoomTypeLabel(room)),
    ];
    final where = _localities.isNotEmpty
        ? (_localities.length <= 2
              ? _localities.join(' ${t('and')} ')
              : '${_localities.take(2).join(', ')} +${_localities.length - 2}')
        : _city;
    return [
      HzBriefPart('${t('Looking for')} '),
      if (rooms.isEmpty)
        HzBriefPart(t('a home'))
      else
        HzBriefPart(rooms.take(2).join(', '), strong: true),
      if (where.isNotEmpty) ...[
        HzBriefPart(' ${t('in')} '),
        HzBriefPart(where, strong: true),
      ],
      const HzBriefPart(', '),
      HzBriefPart(
        '${formatInrCompact(_budgetMin)}–${formatInrCompact(_budgetMax)}',
        strong: true,
      ),
      HzBriefPart(' ${t('a month')}'),
      if (_moveIn != null) ...[
        HzBriefPart(', ${t('moving')} '),
        HzBriefPart(formatHomiziDay(_moveIn!), strong: true),
      ],
      if (_lease > 0) ...[
        HzBriefPart(' ${t('for')} '),
        HzBriefPart(t(_leaseLabel(_lease)), strong: true),
      ],
      const HzBriefPart('.'),
    ];
  }

  /// How much of the brief is filled in: areas, home, budget, date, lease.
  int _strength() {
    var strength = 0;
    if (_city.isNotEmpty || _localities.isNotEmpty) {
      strength += 15;
    }
    if (_localities.isNotEmpty) {
      strength += 15;
    }
    if (_rooms.isNotEmpty) {
      strength += 20;
    }
    if (_budgetMax > _budgetMin) {
      strength += 20;
    }
    if (_moveIn != null) {
      strength += 15;
    }
    if (_lease > 0) {
      strength += 15;
    }
    return strength.clamp(0, 100);
  }

  /// Errors with a section of their own are shown under that section.
  bool _errorHasSection(String error) {
    return error.startsWith('Choose a city') ||
        error.startsWith('Add at least one locality') ||
        error.toLowerCase().contains('budget') ||
        error.startsWith('Move-in') ||
        error.startsWith('Choose a lease');
  }

  String? _shownIssue(bool Function(String error) test) {
    for (final error in _errors) {
      if (test(error)) {
        return homiziText(context, error);
      }
    }
    return null;
  }

  Widget _place(BuildContext context) {
    return HzReqSection(
      art: 'step_areas',
      title: 'Where',
      subtitle: 'Pick one or more areas. No street address needed.',
      error: _shownIssue(
        (error) =>
            error.startsWith('Choose a city') ||
            error.startsWith('Add at least one locality'),
      ),
      errorKey: const Key('requirement-place-error'),
      children: [
        const SizedBox(height: 12),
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
      ],
    );
  }

  /// What you need: picture tiles. Whole flat opens its sizes below.
  Widget _need(BuildContext context) {
    final flat = _flatOpen || _rooms.any(_flatSizes.contains);
    final tiles = <Widget>[
      HzReqTile(
        key: const Key('requirement-type-flat'),
        art: 'home_flat',
        title: 'Whole flat',
        subtitle: '1 RK to 4 BHK',
        selected: flat,
        onTap: () => _edit(() {
          if (flat) {
            _flatOpen = false;
            _rooms.removeWhere(_flatSizes.contains);
          } else {
            _flatOpen = true;
          }
        }),
      ),
      HzReqTile(
        key: const Key('requirement-type-private_room'),
        art: 'home_room',
        title: 'Private room',
        subtitle: 'In a shared flat',
        selected: _rooms.contains('private_room'),
        onTap: () => _edit(
          () => _toggle(_rooms, 'private_room', requirementRoomTypes),
        ),
      ),
      HzReqTile(
        key: const Key('requirement-type-shared'),
        art: 'home_shared_room',
        title: 'Shared room',
        subtitle: 'Split with one',
        selected: _rooms.contains('shared'),
        onTap: () =>
            _edit(() => _toggle(_rooms, 'shared', requirementRoomTypes)),
      ),
    ];
    return HzReqSection(
      title: 'What you need',
      subtitle: 'Tap what suits you. You can change it any time.',
      children: [
        const SizedBox(height: 12),
        for (var row = 0; row < tiles.length; row += 2)
          Padding(
            padding: EdgeInsets.only(top: row == 0 ? 0 : 10),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(child: tiles[row]),
                const SizedBox(width: 10),
                Expanded(
                  child: row + 1 < tiles.length
                      ? tiles[row + 1]
                      : const SizedBox.shrink(),
                ),
              ],
            ),
          ),
        if (flat) ...[
          const HzReqSub('Flat size'),
          HzReqWrap(
            children: [
              for (final size in _flatSizes)
                HzReqChip(
                  key: Key('requirement-room-$size'),
                  label: requirementRoomTypeLabel(size),
                  selected: _rooms.contains(size),
                  onTap: () => _edit(
                    () => _toggle(_rooms, size, requirementRoomTypes),
                  ),
                ),
            ],
          ),
        ],
      ],
    );
  }

  Widget _budget(BuildContext context) {
    final lo = _budgetMin.clamp(InrRangeScale.min, InrRangeScale.max);
    final hi = _budgetMax.clamp(lo, InrRangeScale.max);
    const valueStyle = TextStyle(
      fontFamily: 'PlusJakartaSans',
      color: Hz.ink,
      fontSize: 28,
      fontWeight: FontWeight.w800,
      letterSpacing: -0.56,
    );
    return HzReqSection(
      art: 'paid_tenant',
      title: 'Monthly budget',
      subtitle: 'Slide to set your range.',
      error: _shownIssue((error) => error.toLowerCase().contains('budget')),
      errorKey: const Key('requirement-budget-error'),
      children: [
        const SizedBox(height: 26),
        Semantics(
          key: const Key('requirement-budget-value'),
          label: '${formatInr(lo)} – ${formatInr(hi)}',
          child: ExcludeSemantics(
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.baseline,
              textBaseline: TextBaseline.alphabetic,
              children: [
                Text(formatInrCompact(lo), style: valueStyle),
                const SizedBox(width: 10),
                Text(
                  homiziText(context, 'to'),
                  style: const TextStyle(
                    color: Hz.muted,
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(width: 10),
                Text(formatInrCompact(hi), style: valueStyle),
              ],
            ),
          ),
        ),
        const SizedBox(height: 6),
        SliderTheme(
          data: SliderTheme.of(context).copyWith(
            trackHeight: 4,
            activeTrackColor: Hz.accent,
            inactiveTrackColor: const Color(0xFFF0E2DA),
            thumbColor: Colors.white,
            overlayColor: Hz.accent.withValues(alpha: 0.12),
            rangeThumbShape: const _RingThumb(),
            showValueIndicator: ShowValueIndicator.never,
            activeTickMarkColor: Colors.transparent,
            inactiveTickMarkColor: Colors.transparent,
            rangeTrackShape: const RoundedRectRangeSliderTrackShape(),
          ),
          child: RangeSlider(
            key: const Key('requirement-budget-slider'),
            min: InrRangeScale.min.toDouble(),
            max: InrRangeScale.max.toDouble(),
            divisions:
                (InrRangeScale.max - InrRangeScale.min) ~/ InrRangeScale.step,
            values: RangeValues(lo.toDouble(), hi.toDouble()),
            semanticFormatterCallback: (value) => formatInr(value.round()),
            onChanged: (values) {
              final a = values.start.round();
              final b = values.end.round();
              _edit(() {
                _budgetMin = a <= b ? a : b;
                _budgetMax = a <= b ? b : a;
              });
            },
          ),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 4),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                formatInrCompact(InrRangeScale.min),
                style: const TextStyle(
                  color: Color(0xFF9AA1AE),
                  fontSize: 11,
                  fontWeight: FontWeight.w600,
                ),
              ),
              Text(
                formatInrCompact(InrRangeScale.max),
                style: const TextStyle(
                  color: Color(0xFF9AA1AE),
                  fontSize: 11,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
        ),
      ],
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

  /// When you move, then the lease length: two canvas sections.
  List<Widget> _timing(BuildContext context) {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final next = DateTime(now.year, now.month + 1);
    final after = DateTime(now.year, now.month + 2);
    bool same(DateTime? a, DateTime b) =>
        a != null && a.year == b.year && a.month == b.month && a.day == b.day;
    final move = _moveIn;
    final thisMonth =
        move != null &&
        move.year == today.year &&
        move.month == today.month &&
        !move.isBefore(today);
    final custom =
        move != null && !thisMonth && !same(move, next) && !same(move, after);
    String first(DateTime day) =>
        '1 ${homiziText(context, homiziMonthLabels[day.month - 1])}';
    return [
      HzReqSection(
        art: 'fee_one_month',
        title: 'When you move',
        subtitle: 'Owners plan visits around this.',
        error: _shownIssue((error) => error.startsWith('Move-in')),
        errorKey: const Key('requirement-move-error'),
        children: [
          HzReqWrap(
            children: [
              HzReqPill(
                key: const Key('requirement-move-this-month'),
                label: 'This month',
                selected: thisMonth,
                onTap: () => _edit(() => _moveIn = today),
              ),
              HzReqPill(
                key: const Key('requirement-move-next'),
                label: first(next),
                selected: same(move, next),
                onTap: () => _edit(() => _moveIn = next),
              ),
              HzReqPill(
                key: const Key('requirement-move-after'),
                label: first(after),
                selected: same(move, after),
                onTap: () => _edit(() => _moveIn = after),
              ),
              HzReqPill(
                key: const Key('requirement-move-flexible'),
                label: 'Flexible',
                selected: move == null,
                onTap: () => _edit(() => _moveIn = null),
              ),
              HzReqPill(
                key: const Key('requirement-move-in'),
                label: custom ? formatHomiziDay(move!) : 'Pick a date',
                selected: custom,
                onTap: () => unawaited(_pickDate()),
              ),
            ],
          ),
        ],
      ),
      HzReqSection(
        title: 'Lease length',
        subtitle: '11 months is the usual.',
        error: _shownIssue((error) => error.startsWith('Choose a lease')),
        errorKey: const Key('requirement-lease-error'),
        children: [
          HzReqWrap(
            children: [
              for (final months in requirementLeaseMonths)
                HzReqPill(
                  key: Key('requirement-lease-$months'),
                  label: _leaseLabel(months),
                  selected: _lease == months,
                  onTap: () => _edit(() => _lease = months),
                ),
            ],
          ),
        ],
      ),
    ];
  }

  Widget _furnishing(BuildContext context) {
    return HzReqSection(
      art: 'furnished',
      title: 'Furnishing',
      subtitle: 'Pick every kind that works for you.',
      children: [
        _chips(
          keyPrefix: 'requirement-furnishing',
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
    return HzReqSection(
      art: 'park_car',
      title: 'Building',
      subtitle: 'Parking you need.',
      children: [
        _chips(
          keyPrefix: 'requirement-parking',
          options: requirementParkingNeeds,
          labelOf: requirementParkingLabel,
          selected: _parking,
          onToggled: (value) =>
              _edit(() => _toggle(_parking, value, requirementParkingNeeds)),
        ),
        const HzReqSub('Preferred floor'),
        _chips(
          keyPrefix: 'requirement-floor',
          options: requirementFloors,
          labelOf: requirementFloorLabel,
          selected: _floors,
          onToggled: (value) =>
              _edit(() => _toggle(_floors, value, requirementFloors)),
        ),
        HzReqToggle(
          switchKey: const Key('requirement-lift'),
          label: 'Lift required',
          value: _lift,
          onChanged: (value) => _edit(() => _lift = value),
        ),
      ],
    );
  }

  Widget _amenitiesSection(BuildContext context) {
    return HzReqSection(
      art: 'am_wifi',
      title: 'Amenities',
      subtitle: 'Pick what the home should have.',
      children: [
        HzReqWrap(
          children: [
            for (final item in requirementAmenities)
              HzReqChip(
                key: Key('requirement-amenity-$item'),
                label: requirementAmenityLabel(item),
                selected: _amenities.contains(item),
                onTap: () => _edit(() {
                  if (!_amenities.remove(item)) {
                    _amenities.add(item);
                  }
                }),
              ),
          ],
        ),
      ],
    );
  }

  Widget _living(BuildContext context, {required bool tenant}) {
    return HzReqSection(
      art: 'food_veg',
      title: 'How you live',
      subtitle: 'Pets, food and habits.',
      children: [
        const HzReqSub('Pets'),
        _chips(
          keyPrefix: 'requirement-pet',
          options: requirementPets,
          labelOf: requirementPetLabel,
          selected: _pets,
          onToggled: (value) =>
              _edit(() => _toggle(_pets, value, requirementPets)),
        ),
        const HzReqSub('Food'),
        _chips(
          keyPrefix: 'requirement-food',
          options: requirementFoodHabits,
          labelOf: requirementFoodLabel,
          selected: _foods,
          onToggled: (value) =>
              _edit(() => _toggle(_foods, value, requirementFoodHabits)),
        ),
        const HzReqSub('Smoking'),
        _chips(
          keyPrefix: 'requirement-smoking',
          options: requirementHabits,
          labelOf: requirementHabitLabel,
          selected: _smoking,
          onToggled: (value) =>
              _edit(() => _toggle(_smoking, value, requirementHabits)),
        ),
        const HzReqSub('Drinking'),
        _chips(
          keyPrefix: 'requirement-drinking',
          options: requirementHabits,
          labelOf: requirementHabitLabel,
          selected: _drinking,
          onToggled: (value) =>
              _edit(() => _toggle(_drinking, value, requirementHabits)),
        ),
        if (tenant) ..._cleanlinessPicker(context),
      ],
    );
  }

  /// Cleanliness 1 to 5 as canvas pills; 0 means not answered.
  List<Widget> _cleanlinessPicker(BuildContext context) {
    return [
      Padding(
        padding: const EdgeInsets.only(top: 16),
        child: Text(
          homiziText(
            context,
            _cleanliness < 1 ? 'Cleanliness' : 'Cleanliness $_cleanliness of 5',
          ),
          key: const Key('requirement-cleanliness'),
          style: const TextStyle(
            color: Hz.ink,
            fontSize: 13,
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
      HzReqWrap(
        children: [
          for (var level = 1; level <= 5; level++)
            HzReqPill(
              key: Key('requirement-cleanliness-$level'),
              label: '$level',
              selected: _cleanliness == level,
              onTap: () => _edit(() => _cleanliness = level),
            ),
        ],
      ),
    ];
  }

  Widget _people(BuildContext context) {
    return HzReqSection(
      art: 'glass_flatmates',
      title: 'Who you live with',
      subtitle:
          'Gender preference for flatmates. This is not used in the match score.',
      children: [
        _pills(
          keyPrefix: 'requirement-gender',
          options: requirementGenders,
          labelOf: requirementGenderLabel,
          selected: _gender,
          onPicked: (value) => _edit(() => _gender = value),
        ),
        const HzReqSub('Occupancy'),
        _pills(
          keyPrefix: 'requirement-occupancy',
          options: requirementOccupancyPreferences,
          labelOf: requirementOccupancyPreferenceLabel,
          selected: _occupancyPreference,
          onPicked: (value) => _edit(() => _occupancyPreference = value),
        ),
        Padding(
          padding: const EdgeInsets.only(top: 12),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  homiziText(context, 'People in the home'),
                  style: const TextStyle(
                    color: Hz.ink,
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              IconButton(
                key: const Key('requirement-people-less'),
                tooltip: homiziText(context, 'Fewer people'),
                onPressed: _occupancy > 1
                    ? () => _edit(() => _occupancy -= 1)
                    : null,
                icon: const Icon(Icons.remove_rounded),
              ),
              Text(
                '$_occupancy',
                key: const Key('requirement-people-count'),
                style: const TextStyle(
                  fontFamily: 'PlusJakartaSans',
                  color: Hz.ink,
                  fontSize: 16,
                  fontWeight: FontWeight.w800,
                ),
              ),
              IconButton(
                key: const Key('requirement-people-more'),
                tooltip: homiziText(context, 'More people'),
                onPressed: _occupancy < 20
                    ? () => _edit(() => _occupancy += 1)
                    : null,
                icon: const Icon(Icons.add_rounded),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _workSection(BuildContext context) {
    return HzReqSection(
      art: 'work_office',
      title: 'Work and commute',
      subtitle: 'Student or working.',
      children: [
        _chips(
          keyPrefix: 'requirement-profession',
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

  Widget _guestsSection(BuildContext context) {
    return HzReqSection(
      art: 'guests_sometimes',
      title: 'Guests',
      subtitle: 'How often can people stay over?',
      children: [
        _chips(
          keyPrefix: 'requirement-guests',
          options: requirementGuests,
          labelOf: requirementGuestLabel,
          selected: _guests,
          onToggled: (value) =>
              _edit(() => _toggle(_guests, value, requirementGuests)),
        ),
      ],
    );
  }

  Widget _aboutSection(BuildContext context) {
    return HzReqSection(
      art: 'scene_chat',
      title: 'About you',
      subtitle:
          'A short note hosts can read. Leave out your phone number and email.',
      children: [
        const SizedBox(height: 12),
        TextField(
          key: const Key('requirement-about'),
          controller: _about,
          minLines: 4,
          maxLines: 6,
          maxLength: 500,
          decoration: _fieldDecoration(context, 'About me'),
        ),
      ],
    );
  }

  Widget _discover(BuildContext context) {
    return HzReqSection(
      art: 'scene_verified',
      title: 'Who can find you',
      subtitle:
          'Your phone stays hidden until you both match and you choose to share it.',
      children: [
        HzReqToggle(
          switchKey: const Key('requirement-discoverable'),
          label: 'Let verified hosts and brokers contact me',
          value: _discoverable,
          onChanged: (value) => _edit(() => _discoverable = value),
        ),
      ],
    );
  }

  Widget _lifestyle(BuildContext context) {
    return HzReqSection(
      art: 'sleep_night',
      title: 'Flatmate fit',
      subtitle: 'How you live day to day.',
      children: [
        const HzReqSub('Sleep schedule'),
        _chips(
          keyPrefix: 'requirement-sleep',
          options: requirementSleep,
          labelOf: requirementSleepLabel,
          selected: _sleeps,
          onToggled: (value) =>
              _edit(() => _toggle(_sleeps, value, requirementSleep)),
        ),
        ..._cleanlinessPicker(context),
        const HzReqSub('Home style'),
        _chips(
          keyPrefix: 'requirement-social',
          options: requirementSocial,
          labelOf: requirementSocialLabel,
          selected: _socials,
          onToggled: (value) =>
              _edit(() => _toggle(_socials, value, requirementSocial)),
        ),
        HzReqToggle(
          switchKey: const Key('requirement-wfh'),
          label: 'I work from home',
          value: _wfh,
          onChanged: (value) => _edit(() {
            _wfh = value;
            _wfhChosen = true;
          }),
        ),
        const HzReqSub('Cooking'),
        _chips(
          keyPrefix: 'requirement-cooking',
          options: requirementCooking,
          labelOf: requirementCookingLabel,
          selected: _cooking,
          onToggled: (value) =>
              _edit(() => _toggle(_cooking, value, requirementCooking)),
        ),
        const HzReqSub('Languages'),
        HzReqWrap(
          children: [
            for (final item in requirementLanguages)
              HzReqChip(
                key: Key('requirement-language-$item'),
                label: item,
                selected: _languages.contains(item),
                onTap: () => _edit(() {
                  if (!_languages.remove(item)) {
                    _languages.add(item);
                  }
                }),
              ),
          ],
        ),
        const HzReqSub('Hobbies'),
        HzReqWrap(
          children: [
            for (final item in requirementHobbies)
              HzReqChip(
                key: Key('requirement-hobby-$item'),
                label: item,
                selected: _hobbies.contains(item),
                onTap: () => _edit(() {
                  if (!_hobbies.remove(item)) {
                    _hobbies.add(item);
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
          decoration: _fieldDecoration(
            context,
            "What I'm looking for in a flatmate",
          ),
        ),
      ],
    );
  }

  /// `.inp`: the canvas text field.
  InputDecoration _fieldDecoration(BuildContext context, String label) {
    const border = OutlineInputBorder(
      borderRadius: BorderRadius.all(Radius.circular(14)),
      borderSide: BorderSide(color: Color(0xFFE2DCD6), width: 1.5),
    );
    return InputDecoration(
      labelText: homiziText(context, label),
      filled: true,
      fillColor: Colors.white,
      border: border,
      enabledBorder: border,
      focusedBorder: border.copyWith(
        borderSide: const BorderSide(color: Hz.accent, width: 1.5),
      ),
    );
  }

  /// `.achs`: many-of-many chips.
  Widget _chips({
    required String keyPrefix,
    required List<String> options,
    required String Function(String value) labelOf,
    required List<String> selected,
    required ValueChanged<String> onToggled,
  }) {
    return HzReqWrap(
      children: [
        for (final option in options)
          HzReqChip(
            key: Key('$keyPrefix-$option'),
            label: labelOf(option),
            selected: selected.contains(option),
            onTap: () => onToggled(option),
          ),
      ],
    );
  }

  /// `.pcs`: one-of-many pills.
  Widget _pills({
    required String keyPrefix,
    required List<String> options,
    required String Function(String value) labelOf,
    required String selected,
    required ValueChanged<String> onPicked,
  }) {
    return HzReqWrap(
      children: [
        for (final option in options)
          HzReqPill(
            key: Key('$keyPrefix-$option'),
            label: labelOf(option),
            selected: selected == option,
            onTap: () => onPicked(option),
          ),
      ],
    );
  }
}

/// Room types that make a whole flat.
const _flatSizes = <String>['1rk', '1bhk', '2bhk', '3bhk', '4bhk'];

String _leaseLabel(int months) => switch (months) {
  1 => '1 month',
  24 => '2 years',
  _ => '$months months',
};

/// The canvas budget thumb: white with an orange ring.
class _RingThumb extends RangeSliderThumbShape {
  const _RingThumb();

  @override
  Size getPreferredSize(bool isEnabled, bool isDiscrete) =>
      const Size(24, 24);

  @override
  void paint(
    PaintingContext context,
    Offset center, {
    required Animation<double> activationAnimation,
    required Animation<double> enableAnimation,
    bool? isDiscrete,
    bool? isEnabled,
    bool? isOnTop,
    TextDirection? textDirection,
    required SliderThemeData sliderTheme,
    Thumb? thumb,
    bool? isPressed,
  }) {
    final canvas = context.canvas;
    canvas
      ..drawCircle(
        center.translate(0, 3),
        12,
        Paint()
          ..color = const Color(0x4DD63E12)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 4),
      )
      ..drawCircle(center, 12, Paint()..color = Hz.accent)
      ..drawCircle(center, 9, Paint()..color = Colors.white);
  }
}
