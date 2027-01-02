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
import 'package:homizi/features/browse/viewer_city.dart';
import 'package:homizi/features/inventory/inventory_gateway.dart';
import 'package:homizi/features/inventory/inventory_providers.dart';
import 'package:homizi/features/office/office_repository.dart';
import 'package:homizi/features/publish/publish_gate.dart';
import 'package:homizi/features/requirements/brief_reach.dart';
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
import 'package:homizi/ui/kit/homizi_loader.dart';

/// The home brief, exactly as the canvas (Requirement.dc.html): the live
/// brief, Where, What you need, Monthly budget, When you move and Lease
/// length on one page, then Save draft and Send to owners.
///
/// Answers the page does not ask (how you live, flatmate notes and the
/// rest) are kept from the saved brief and written back unchanged.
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

/// The four kinds of home on the canvas.
enum _Need { flat, privateRoom, sharedRoom, pg }

/// The canvas budget slider: ₹5k to ₹60k in ₹1k steps.
const _budgetFloor = 5000;
const _budgetCeiling = 60000;

/// Lease choices on the canvas.
const _leaseChoices = <int>[6, 11, 24];

/// Room types that make a whole flat; "1–3 BHK" when none is saved yet.
const _flatSizes = <String>['1rk', '1bhk', '2bhk', '3bhk', '4bhk'];
const _flatDefault = <String>['1bhk', '2bhk', '3bhk'];

class _RequirementFormScreenState extends ConsumerState<RequirementFormScreen> {
  /// The saved brief, so answers this page does not ask are kept.
  RequirementDraft _base = const RequirementDraft();
  String? _id;
  String _city = '';
  final _localities = <String>[];
  _Need? _need;
  final _rooms = <String>[];
  int _budgetMin = InrRangeScale.presetMin;
  int _budgetMax = InrRangeScale.presetMax;
  DateTime? _moveIn;
  int _lease = 0;
  String _kind = 'tenant';
  List<String> _errors = const [];
  String? _note;
  var _loading = true;
  var _busy = false;

  /// The answers the reach count was last asked for, set after a pause so
  /// a slider drag asks once.
  String _reachKey = '';
  Timer? _reachTimer;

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
    unawaited(_load());
  }

  @override
  void dispose() {
    _reachTimer?.cancel();
    super.dispose();
  }

  /// An answer changed, so old error and notice lines no longer apply.
  void _edit(VoidCallback change) {
    setState(() {
      change();
      _errors = const [];
      _note = null;
    });
    _askReachSoon();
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
      setState(() {
        _loading = false;
        _reachKey = _currentReachKey();
      });
    }
  }

  void _apply(RequirementDraft loaded) {
    _base = loaded;
    _id = loaded.id;
    _city = loaded.city.trim();
    _localities
      ..clear()
      ..addAll(loaded.localityList);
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
    if (widget.seekerKind == null) {
      _kind = loaded.seekerKind;
    }
    _lease = loaded.leaseMonths;
    _rooms
      ..clear()
      ..addAll(loaded.roomTypes);
    _need = _needOf(loaded);
  }

  static _Need? _needOf(RequirementDraft draft) {
    final rooms = draft.roomTypes;
    if (rooms.isEmpty) {
      return switch (draft.propertyType) {
        'pg' => _Need.pg,
        'private_room' => _Need.privateRoom,
        'shared_room' => _Need.sharedRoom,
        'apartment' || 'studio' || 'independent_house' || 'villa' => _Need.flat,
        _ => null,
      };
    }
    if (rooms.any(_flatSizes.contains)) {
      return _Need.flat;
    }
    if (rooms.contains('private_room')) {
      return _Need.privateRoom;
    }
    if (rooms.contains('shared')) {
      return _Need.sharedRoom;
    }
    return null;
  }

  void _pickNeed(_Need need) {
    _edit(() {
      _need = need;
      final flats = [
        for (final room in _rooms)
          if (_flatSizes.contains(room)) room,
      ];
      _rooms
        ..clear()
        ..addAll(switch (need) {
          _Need.flat => flats.isEmpty ? _flatDefault : flats,
          _Need.privateRoom => const ['private_room'],
          _Need.sharedRoom => const ['shared'],
          _Need.pg => const <String>[],
        });
    });
  }

  /// The city the brief is for: the saved brief's, else the member's.
  String get _briefCity {
    if (_city.isNotEmpty) {
      return _city;
    }
    return ref.read(viewerCityProvider).trim();
  }

  String get _propertyType => switch (_need) {
    _Need.pg => 'pg',
    null => _base.propertyType,
    _ => _rooms.isEmpty ? '' : propertyTypeForRoom(_rooms.first),
  };

  String _currentReachKey() {
    final draft = _draft(publish: false);
    return briefReachKey(
      city: draft.city,
      localities: draft.localityList,
      propertyTypes: propertyTypesForRooms(draft),
      budgetMin: _budgetMin,
      budgetMax: _budgetMax,
    );
  }

  void _askReachSoon() {
    _reachTimer?.cancel();
    _reachTimer = Timer(const Duration(milliseconds: 450), () {
      if (!mounted) {
        return;
      }
      final next = _currentReachKey();
      if (next != _reachKey) {
        setState(() => _reachKey = next);
      }
    });
  }

  RequirementDraft _draft({required bool publish}) {
    final rooms = _need == _Need.pg ? const <String>[] : _rooms;
    final moveIn = _moveIn;
    return _base.copyWith(
      id: _id,
      budgetMinInr: _budgetMin,
      budgetMaxInr: _budgetMax,
      city: _briefCity,
      locality: _localities.isEmpty ? '' : _localities.first,
      localities: List<String>.from(_localities),
      moveInDate: moveIn,
      clearMoveInDate: moveIn == null,
      occupancy: _base.occupancy < 1 ? 1 : _base.occupancy,
      propertyType: _propertyType,
      seekerKind: _kind,
      leaseMonths: _lease,
      roomTypes: List<String>.from(rooms),
      workLocation:
          ref.read(officeRepositoryProvider).primary?.label ??
          _base.workLocation,
      // "Owners and brokers see this": sending makes the brief findable.
      discoverable: publish || _base.discoverable,
    );
  }

  Future<void> _write({required bool publish}) async {
    if (publish && !await requireSignedInToPublish(context, ref)) {
      return;
    }
    if (!mounted) {
      return;
    }
    final draft = _draft(publish: publish);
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
        _base = result.draft;
        _id = result.draft.id;
        _city = result.draft.city.trim();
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
        body: Center(child: HomiziLoader(key: Key('requirement-loading'))),
      );
    }
    // The member's city fills in once it loads.
    ref.watch(viewerCityProvider);
    final city = _briefCity;
    // Before any edit the key waits for the member's city to load.
    final reachKey = _reachKey.isEmpty ? _currentReachKey() : _reachKey;
    final reach = reachKey.isEmpty
        ? null
        : ref.watch(briefReachProvider(reachKey)).asData?.value;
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
              _header(context),
              const SizedBox(height: 16),
              HzReqLiveBrief(
                parts: _briefParts(context, city),
                matching: reach?.matching,
                percent: reach?.percent,
              ),
              if (widget.firstSearch) ...[
                const SizedBox(height: 16),
                Text(
                  homiziText(
                    context,
                    'Before your first search: tell us what you want, so every match % is accurate. We ask this once.',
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
              _where(context, city),
              _whatYouNeed(context),
              _budget(context),
              _when(context),
              _leaseSection(context, city),
            ],
          ),
        ),
        bottomNavigationBar: _actions(context, otherErrors: otherErrors),
      ),
    );
  }

  Widget _header(BuildContext context) {
    final roommate = _kind == 'roommate';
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
              Semantics(
                header: true,
                child: Text.rich(
                  TextSpan(
                    children: [
                      TextSpan(text: homiziText(context, 'Your home ')),
                      TextSpan(
                        text: homiziText(context, 'brief'),
                        style: Hz.serif.copyWith(
                          fontSize: 22,
                          fontWeight: FontWeight.w700,
                          fontVariations: const [FontVariation('wght', 700)],
                        ),
                      ),
                    ],
                  ),
                  style: const TextStyle(
                    fontFamily: 'PlusJakartaSans',
                    color: Hz.ink,
                    fontSize: 21,
                    fontWeight: FontWeight.w800,
                    height: 1.2,
                    letterSpacing: -0.3,
                  ),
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
                  label: _busy ? 'Sending…' : 'Send to owners',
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

  /// "Looking for a whole flat in Kharadi and Viman Nagar, ₹20k–₹50k a
  /// month, moving on 1 Feb for 11 months." Only answers given so far.
  List<HzBriefPart> _briefParts(BuildContext context, String city) {
    String t(String text) => homiziText(context, text);
    final type = switch (_need) {
      _Need.flat => t('whole flat'),
      _Need.privateRoom => t('private room'),
      _Need.sharedRoom => t('shared room'),
      _Need.pg => t('PG bed'),
      null => '',
    };
    final picked = _localities;
    final where = picked.isEmpty
        ? (city.isEmpty ? t('any area') : briefCityName(city))
        : picked.length <= 2
        ? picked.join(' ${t('and')} ')
        : '${picked.take(2).join(', ')} +${picked.length - 2}';
    return [
      if (type.isEmpty)
        HzBriefPart('${t('Looking for a home')} ')
      else ...[
        HzBriefPart('${t('Looking for a')} '),
        HzBriefPart(type, strong: true),
        const HzBriefPart(' '),
      ],
      HzBriefPart('${t('in')} '),
      HzBriefPart(where, strong: true),
      const HzBriefPart(', '),
      HzBriefPart(
        '${formatInrCompact(_budgetMin)}–${formatInrCompact(_budgetMax)}',
        strong: true,
      ),
      HzBriefPart(' ${t('a month')}, ${t('moving')} '),
      HzBriefPart(_moveText(context), strong: true),
      if (_leaseChoices.contains(_lease)) ...[
        HzBriefPart(' ${t('for')} '),
        HzBriefPart(
          t(_lease == 24 ? '2 years or more' : '$_lease months'),
          strong: true,
        ),
      ],
      const HzBriefPart('.'),
    ];
  }

  String _moveText(BuildContext context) {
    final move = _moveIn;
    if (move == null) {
      return homiziText(context, 'when it suits');
    }
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    if (move.year == today.year &&
        move.month == today.month &&
        !move.isBefore(today)) {
      return homiziText(context, 'this month');
    }
    return '${homiziText(context, 'on')} ${_dayMonth(context, move)}';
  }

  String _dayMonth(BuildContext context, DateTime day) =>
      '${day.day} ${homiziText(context, homiziMonthLabels[day.month - 1])}';

  /// Errors with a section of their own are shown under that section.
  bool _errorHasSection(String error) {
    return error.startsWith('Choose a city') ||
        error.startsWith('Add at least one locality') ||
        error.startsWith('Choose a property type') ||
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

  /// Where: the city's real localities as chips with a round tick.
  Widget _where(BuildContext context, String city) {
    final areas = city.isEmpty
        ? const AsyncValue<List<String>>.data([])
        : ref.watch(briefAreasProvider(city));
    final names = <String>[
      ...?areas.asData?.value,
      for (final picked in _localities)
        if (!(areas.asData?.value.contains(picked) ?? false)) picked,
    ];
    // No city known yet: the cities with localities on file come first.
    final cities = city.isEmpty
        ? ref.watch(briefCitiesProvider)
        : const AsyncValue<List<String>>.data([]);
    final cityNames = cities.asData?.value ?? const <String>[];
    final waiting =
        (areas.isLoading && names.isEmpty) ||
        (cities.isLoading && cityNames.isEmpty);
    return HzReqSection(
      art: 'step_areas',
      title: 'Where',
      subtitle: city.isEmpty && cityNames.isNotEmpty
          ? 'Pick your city, then one or more areas.'
          : 'Pick one or more areas. No street address needed.',
      error: _shownIssue(
        (error) =>
            error.startsWith('Choose a city') ||
            error.startsWith('Add at least one locality'),
      ),
      errorKey: const Key('requirement-place-error'),
      children: [
        if (waiting)
          const SizedBox(height: 50)
        else if (city.isEmpty && cityNames.isNotEmpty)
          HzReqWrap(
            key: const Key('requirement-cities'),
            children: [
              for (final name in cityNames)
                HzReqPill(
                  key: Key('requirement-city-$name'),
                  label: name,
                  selected: false,
                  onTap: () => _edit(() => _city = name),
                ),
            ],
          )
        else if (names.isEmpty) ...[
          // No city or no localities on file: the place search instead.
          const SizedBox(height: 12),
          CityLocalityField(
            cityKey: const Key('requirement-city'),
            localityKey: const Key('requirement-locality'),
            addKey: const Key('requirement-add-locality'),
            city: _city.isEmpty ? city : _city,
            localitiesOnly: city.isNotEmpty,
            localities: [
              for (final name in _localities) PickedPlace(label: name),
            ],
            onChanged: (selection) => _edit(() {
              _city = selection.city;
              _localities
                ..clear()
                ..addAll([
                  for (final place in selection.localities) place.label,
                ]);
            }),
          ),
        ] else
          HzReqWrap(
            key: const Key('requirement-areas'),
            children: [
              for (final name in names)
                HzReqChip(
                  key: Key('requirement-area-$name'),
                  label: name,
                  selected: _localities.contains(name),
                  onTap: () => _edit(() {
                    if (_city.isEmpty) {
                      _city = city;
                    }
                    if (!_localities.remove(name)) {
                      _localities.add(name);
                    }
                  }),
                ),
            ],
          ),
      ],
    );
  }

  /// What you need: four picture tiles, one picked.
  Widget _whatYouNeed(BuildContext context) {
    Widget tile(_Need need, String key, String art, String title, String sub) {
      return HzReqTile(
        key: Key('requirement-type-$key'),
        art: art,
        title: title,
        subtitle: sub,
        selected: _need == need,
        onTap: () => _pickNeed(need),
      );
    }

    final tiles = <Widget>[
      tile(_Need.flat, 'flat', 'home_flat', 'Whole flat', '1–3 BHK'),
      tile(
        _Need.privateRoom,
        'private_room',
        'home_room',
        'Private room',
        'In a shared flat',
      ),
      tile(
        _Need.sharedRoom,
        'shared',
        'home_shared_room',
        'Shared room',
        'Split with one',
      ),
      tile(_Need.pg, 'pg', 'home_pg', 'PG bed', 'Meals included'),
    ];
    return HzReqSection(
      title: 'What you need',
      subtitle: 'Tap one. You can change it any time.',
      error: _shownIssue((error) => error.startsWith('Choose a property type')),
      errorKey: const Key('requirement-type-error'),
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
                Expanded(child: tiles[row + 1]),
              ],
            ),
          ),
      ],
    );
  }

  Widget _budget(BuildContext context) {
    final lo = _budgetMin.clamp(_budgetFloor, _budgetCeiling);
    final hi = _budgetMax.clamp(lo, _budgetCeiling);
    const valueStyle = TextStyle(
      fontFamily: 'PlusJakartaSans',
      color: Hz.ink,
      fontSize: 28,
      fontWeight: FontWeight.w800,
      letterSpacing: -0.56,
    );
    const endStyle = TextStyle(
      color: Color(0xFF9AA1AE),
      fontSize: 11,
      fontWeight: FontWeight.w600,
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
          label: '${formatInr(_budgetMin)} – ${formatInr(_budgetMax)}',
          child: ExcludeSemantics(
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.baseline,
              textBaseline: TextBaseline.alphabetic,
              children: [
                Text(formatInrCompact(_budgetMin), style: valueStyle),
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
                Text(formatInrCompact(_budgetMax), style: valueStyle),
              ],
            ),
          ),
        ),
        const SizedBox(height: 6),
        SliderTheme(
          data: SliderTheme.of(context).copyWith(
            trackHeight: 4,
            // Edge to edge, as the canvas track.
            padding: EdgeInsets.zero,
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
            min: _budgetFloor.toDouble(),
            max: _budgetCeiling.toDouble(),
            divisions: (_budgetCeiling - _budgetFloor) ~/ InrRangeScale.step,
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
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(formatInrCompact(_budgetFloor), style: endStyle),
            Text(formatInrCompact(_budgetCeiling), style: endStyle),
          ],
        ),
      ],
    );
  }

  /// When you move: this month, the 1st of the next two months, flexible.
  Widget _when(BuildContext context) {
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
    return HzReqSection(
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
              label: _dayMonth(context, next),
              selected: same(move, next),
              onTap: () => _edit(() => _moveIn = next),
            ),
            HzReqPill(
              key: const Key('requirement-move-after'),
              label: _dayMonth(context, after),
              selected: same(move, after),
              onTap: () => _edit(() => _moveIn = after),
            ),
            HzReqPill(
              key: const Key('requirement-move-flexible'),
              label: 'Flexible',
              selected: move == null,
              onTap: () => _edit(() => _moveIn = null),
            ),
          ],
        ),
      ],
    );
  }

  Widget _leaseSection(BuildContext context, String city) {
    final place = briefCityName(city);
    return HzReqSection(
      title: 'Lease length',
      subtitle: place.isEmpty
          ? '11 months is the usual.'
          : '11 months is the usual in $place.',
      error: _shownIssue((error) => error.startsWith('Choose a lease')),
      errorKey: const Key('requirement-lease-error'),
      children: [
        HzReqWrap(
          children: [
            for (final months in _leaseChoices)
              HzReqPill(
                key: Key('requirement-lease-$months'),
                label: months == 24 ? '2 years+' : '$months months',
                selected: _lease == months,
                onTap: () => _edit(() => _lease = months),
              ),
          ],
        ),
      ],
    );
  }
}

/// The canvas budget thumb: white with an orange ring.
class _RingThumb extends RangeSliderThumbShape {
  const _RingThumb();

  @override
  Size getPreferredSize(bool isEnabled, bool isDiscrete) => const Size(24, 24);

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
