import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:homizi/core/format/inr.dart';
import 'package:homizi/core/l10n/translate.dart';
import 'package:homizi/core/routing/route_paths.dart';
import 'package:homizi/core/theme/homizi_colors.dart';
import 'package:homizi/core/widgets/current_user_avatar.dart';
import 'package:homizi/core/widgets/water_score.dart';
import 'package:homizi/features/auth/registration_gate.dart';
import 'package:homizi/features/browse/browse_place.dart';
import 'package:homizi/features/discovery/domain/listing.dart';
import 'package:homizi/features/fit/fit_providers.dart';
import 'package:homizi/features/homi_house/homi_house_routes.dart';
import 'package:homizi/features/post_property/pg_owner_mode.dart';
import 'package:homizi/features/post_property/post_listing_path.dart';
import 'package:homizi/features/post_property/post_resume.dart';
import 'package:homizi/features/profile_create/profile_create_draft.dart';
import 'package:homizi/features/profile_create/profile_create_store.dart';
import 'package:homizi/features/profile_create/profile_role_select.dart';
import 'package:homizi/features/ranking/deck_rank.dart';
import 'package:homizi/features/registration/registration_plan.dart';
import 'package:homizi/features/roles/role_provider.dart';
import 'package:homizi/features/seekers/host_seeker_demand_provider.dart';
import 'package:homizi/features/session/log_out.dart';
import 'package:homizi/features/session/session_controller.dart';
import 'package:homizi/ui/design/hz.dart';
import 'package:homizi/ui/design/hz_audit_flatmate.dart';
import 'package:homizi/ui/design/hz_signup.dart';
import 'package:homizi/ui/kit/homizi_loader.dart';

enum _FinishPage { roles, done }

/// Role page first, then the original profile wizard, then "You're all set".
///
/// The role step is [ProfileRoleSelect]. The wizard is Create Your Profile.
/// A finished account is sent home and does not see this again.
class RegistrationFinishScreen extends ConsumerStatefulWidget {
  const RegistrationFinishScreen({this.ready = false, super.key});

  /// Opened after the profile wizard so the closing page can show.
  final bool ready;

  @override
  ConsumerState<RegistrationFinishScreen> createState() =>
      _RegistrationFinishScreenState();
}

class _RegistrationFinishScreenState
    extends ConsumerState<RegistrationFinishScreen> {
  final _roles = <String>{};
  String? _error;
  var _busy = false;
  var _done = false;
  var _lockedIn = false;
  var _page = _FinishPage.roles;
  var _place = '';
  var _resumedSavedRole = false;
  // Set when the person comes back from the questions with Back, so the
  // role picker shows instead of resuming straight into the questions.
  var _backFromPlan = false;

  /// Gives up on resuming straight into the questions when they never
  /// opened, so a reload on a tab never leaves an endless spinner.
  Timer? _resumeGuard;

  @override
  void dispose() {
    _resumeGuard?.cancel();
    super.dispose();
  }

  @override
  void initState() {
    super.initState();
    _seedRoles();
    if (widget.ready) {
      _done = true;
      _lockedIn = true;
      _page = _FinishPage.done;
      final draft = ref.read(profileCreateStoreProvider).draft;
      _place = draft.city.trim();
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) {
          return;
        }
        ref.read(registrationBypassProvider.notifier).markDone();
      });
    }
  }

  /// `go('/register/finish?ready=1')` after sign-up reuses this state, so
  /// [initState] does not run again. Show the closing page here too.
  @override
  void didUpdateWidget(covariant RegistrationFinishScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.ready && !oldWidget.ready) {
      _done = true;
      _lockedIn = true;
      _busy = false;
      _page = _FinishPage.done;
      _place = ref.read(profileCreateStoreProvider).draft.city.trim();
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) {
          return;
        }
        ref.read(registrationBypassProvider.notifier).markDone();
      });
    }
  }

  /// One role is picked here ("Pick one to start"). The current app role
  /// wins over older device answers, so a second role never outranks it.
  void _seedRoles() {
    final mapped = wizardRoleForWire(ref.read(sessionProvider).homiziWire);
    if (mapped != null) {
      _roles.add(mapped);
    }
  }

  Future<void> _continueRoles() async {
    final stored = rolesForGoals(_roles);
    final message = validateWizardRoles(stored);
    if (message != null) {
      setState(() {
        _error = message;
        // Show the role page instead of the resume spinner.
        _backFromPlan = true;
      });
      return;
    }
    setState(() {
      _busy = true;
      _lockedIn = true;
      _error = null;
    });
    final store = ref.read(profileCreateStoreProvider);
    final nextStep = store.draft.step < profileStepBasic
        ? profileStepBasic
        : store.draft.step;
    final tags = [
      for (final tag in store.draft.tags)
        if (tag != roommateGoalTag &&
            tag != tenantGoalTag &&
            tag != sharerGoalTag &&
            tag != hostGoalTag)
          tag,
      ...goalTagsFor(_roles),
    ];
    await store.save(
      store.draft.copyWith(roles: stored, tags: tags, step: nextStep),
    );
    if (!mounted) {
      return;
    }
    setState(() => _busy = false);
    // "I run a PG" is stored as `host`, so read the picked goal too.
    // Without it a PG owner was registered as a plain owner.
    final runsPg = _roles.contains('pg');
    if (runsPg) {
      unawaited(ref.read(pgOwnerModeProvider.notifier).enable());
    }
    final role = registrationRoleForGoals({
      ..._roles,
      ...stored,
    }, pg: runsPg || ref.read(pgOwnerModeProvider).value == true);
    await context.push('${RoutePaths.registerPlan}?role=$role');
    if (mounted && !_done) {
      setState(() => _backFromPlan = true);
    }
  }

  void _home({bool justFinished = false, String? target}) {
    // The name and city were just saved, so the avatar initial re-reads them.
    ref
      ..invalidate(ownPublicNameProvider)
      ..invalidate(ownCityProvider);
    ref.read(registrationBypassProvider.notifier).markDone();
    ref.read(registrationHomePassProvider.notifier).allow();
    final next = ref.read(postResumeProvider.notifier).take();
    if (next != null) {
      context.go(next);
      return;
    }
    if (target != null) {
      context.go(target);
      return;
    }
    // "Show my matches" opens the swipe deck for a person looking for a
    // home or a room, so the button does what it says. Hosts and brokers,
    // and a role page left without finishing, open Home.
    final seeker = switch (ref.read(currentRoleProvider)) {
      HomiziRole.tenant || HomiziRole.roommate => true,
      _ => false,
    };
    context.go(justFinished && seeker ? RoutePaths.explore : RoutePaths.home);
  }

  @override
  Widget build(BuildContext context) {
    final gate = ref.watch(registrationGateProvider);
    final needsFinish = gate.isLoading ? null : gate.asData?.value;
    final session = ref.watch(sessionProvider);
    if (needsFinish == false && !_done) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted || _done) {
          return;
        }
        _home();
      });
      return const Scaffold(
        key: Key('registration-skip-complete'),
        backgroundColor: HomiziColors.white,
        body: Center(child: HomiziLoader()),
      );
    }
    final savedRole = wizardRoleForWire(session.homiziWire);
    if (needsFinish == true &&
        !_done &&
        !widget.ready &&
        savedRole != null &&
        !_backFromPlan) {
      if (!_resumedSavedRole) {
        _resumedSavedRole = true;
        _roles
          ..clear()
          ..add(savedRole);
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (!mounted || _done) {
            return;
          }
          unawaited(_continueRoles());
        });
        // The questions open on top of this page. If they have not opened
        // after a while (a bounced push or a failed save), show the role
        // page instead of spinning forever.
        _resumeGuard = Timer(const Duration(seconds: 6), () {
          if (!mounted || _done || _backFromPlan) {
            return;
          }
          if (ModalRoute.of(context)?.isCurrent ?? true) {
            setState(() {
              _busy = false;
              _backFromPlan = true;
            });
          }
        });
      }
      return const Scaffold(
        key: Key('registration-resume'),
        backgroundColor: HomiziColors.white,
        body: Center(child: HomiziLoader()),
      );
    }
    if (needsFinish == true && !widget.ready) {
      _lockedIn = true;
    }
    // A failed account read must not leave a page that never fills in.
    if (gate.hasError && !gate.isLoading) {
      _lockedIn = true;
    }
    if (!_done && !_lockedIn && needsFinish != true) {
      if (needsFinish == false) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (!mounted || _lockedIn || _done) {
            return;
          }
          context.go(RoutePaths.home);
        });
      }
      return const Scaffold(
        backgroundColor: HomiziColors.white,
        body: Center(child: HomiziLoader()),
      );
    }
    return Scaffold(
      key: const Key('registration-finish-screen'),
      backgroundColor: Colors.white,
      body: SafeArea(
        bottom: false,
        child: Align(
          alignment: Alignment.topCenter,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 520),
            child: switch (_page) {
              _FinishPage.roles => _rolesPage(),
              _FinishPage.done => _success(),
            },
          ),
        ),
      ),
    );
  }

  Widget _rolesPage() {
    const rows = <(String, String, String, String)>[
      (
        'tenant',
        'Find a home',
        'Flats, rooms and PGs that fit you',
        'assets/images/choice/role_home.webp',
      ),
      (
        'finder',
        'Find a flatmate',
        'People who live the way you do',
        'assets/images/choice/role_flatmate.webp',
      ),
      (
        'host',
        'List my property',
        'Owners: post free, meet verified tenants',
        'assets/images/choice/role_owner.webp',
      ),
      (
        'pg',
        'Run a PG',
        'Fill beds and manage enquiries',
        'assets/images/choice/role_pg.webp',
      ),
      (
        'partner',
        "I'm a broker",
        'Briefs and leads in your area',
        'assets/images/choice/role_broker.webp',
      ),
    ];
    final bottom = MediaQuery.paddingOf(context).bottom;
    return Column(
      children: [
        Expanded(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(20, 10, 20, 24),
            children: [
              Align(
                alignment: Alignment.centerLeft,
                // Signed in but not registered, the router sends /login
                // straight back here, so Back offers to log out so another
                // account can be used.
                child: HzOutlineBack(
                  buttonKey: const Key('registration-role-back'),
                  onPressed: () => unawaited(confirmLogOut(context, ref)),
                ),
              ),
              const SizedBox(height: 14),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 4),
                child: Text(
                  homiziText(context, 'What brings you to HOMIZI?'),
                  style: Hz.display.copyWith(fontSize: 28, height: 1.15),
                ),
              ),
              const SizedBox(height: 8),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 4),
                child: Text(
                  homiziText(
                    context,
                    'You can switch any time from your profile.',
                  ),
                  style: const TextStyle(fontSize: 14.5, color: Hz.muted),
                ),
              ),
              const SizedBox(height: 22),
              for (final row in rows)
                Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: _RolePhotoRow(
                    roleId: row.$1,
                    title: row.$2,
                    subtitle: row.$3,
                    photo: row.$4,
                    selected: _roles.contains(row.$1),
                    onTap: () => setState(() {
                      _lockedIn = true;
                      _roles
                        ..clear()
                        ..add(row.$1);
                      _error = null;
                    }),
                  ),
                ),
              if (_error != null)
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 4),
                  child: Text(
                    homiziText(context, _error!),
                    key: const Key('registration-error'),
                    style: const TextStyle(color: Hz.danger),
                  ),
                ),
            ],
          ),
        ),
        Padding(
          padding: EdgeInsets.fromLTRB(24, 8, 24, 16 + bottom),
          child: HzSignupButton(
            buttonKey: const Key('registration-role-continue'),
            label: 'Continue',
            busy: _busy,
            onPressed: _busy ? null : () => unawaited(_continueRoles()),
          ),
        ),
      ],
    );
  }

  Widget _success() {
    final wire =
        profilePrimaryWire(ProfileCreateDraft(roles: rolesForGoals(_roles))) ??
        'tenant';
    final draft = ref.watch(profileCreateStoreProvider).draft;
    final place = _place.isEmpty ? 'your city' : _place;
    final runsPg =
        wire == 'host' &&
        (_roles.contains('pg') || ref.watch(pgOwnerModeProvider).value == true);
    final kind = switch (wire) {
      'broker' => _DoneKind.broker,
      'roommate' => _DoneKind.flatmate,
      'host' when runsPg => _DoneKind.pg,
      'host' => _DoneKind.owner,
      _ => _DoneKind.tenant,
    };
    final name = draft.nickname.trim().isNotEmpty
        ? draft.nickname.trim()
        : draft.firstName.trim();
    final areas = [
      for (final area in draft.localities)
        if (area.trim().isNotEmpty) area.trim(),
    ];
    final chips = [
      ...areas.take(3),
      if (areas.isEmpty && _place.isNotEmpty) _place,
    ];
    final budget = _budgetLine(draft.budgetMin, draft.budgetMax);
    // Canvas SignupDone: the live homes in the city that fit the budget and
    // areas just saved, in the server's deck order. None: the plain page.
    final homes = kind == _DoneKind.tenant
        ? _tenantHomes(draft.budgetMax, areas)
        : const <Listing>[];
    // Real counts from the server (host_seeker_demand); none in demo mode or
    // before the function exists, then the plain line shows.
    final demand =
        kind == _DoneKind.broker ||
            kind == _DoneKind.pg ||
            kind == _DoneKind.owner
        ? ref.watch(hostSeekerDemandProvider).asData?.value
        : null;
    final seekers = demand?.seekers ?? 0;
    final pgSeekers = demand?.pgSeekers ?? 0;
    final (pill, emphasis, rest, body) = switch (kind) {
      _DoneKind.broker when seekers > 0 => (
        'Broker profile live',
        seekers == 1 ? '1 tenant' : '$seekers tenants',
        seekers == 1
            ? ' needs a home in your areas.'
            : ' need a home in your areas.',
        'Briefs from people who opted in. Their numbers stay hidden until they reply to you.',
      ),
      _DoneKind.pg when pgSeekers > 0 => (
        'PG profile live',
        pgSeekers == 1 ? '1 seeker' : '$pgSeekers seekers',
        pgSeekers == 1 ? ' is looking for a PG.' : ' are looking for a PG.',
        'Students and working people looking for a bed in $place.',
      ),
      _DoneKind.owner when seekers > 0 => (
        'Home ready to list',
        seekers == 1 ? '1 verified tenant' : '$seekers verified tenants',
        seekers == 1 ? ' is looking in $place.' : ' are looking in $place.',
        'List a home in $place whenever you are ready.',
      ),
      _DoneKind.broker => (
        'Broker profile live',
        'Tenant briefs',
        ' for your areas.',
        'Briefs from people who opted in. Their numbers stay hidden until they reply to you.',
      ),
      _DoneKind.flatmate => (
        'Profile live',
        'Flatmates',
        name.isEmpty ? ' who fit you.' : ' who fit you, $name.',
        'People who match your budget, your areas and the way you live.',
      ),
      _DoneKind.pg => (
        'PG profile live',
        'Seekers',
        ' are looking for a PG.',
        'Students and working people looking for a bed in $place.',
      ),
      _DoneKind.owner => (
        'Home ready to list',
        'Verified tenants',
        ' are looking in $place.',
        'List a home in $place whenever you are ready.',
      ),
      _DoneKind.tenant when homes.isNotEmpty => (
        'Profile complete',
        homes.length == 1 ? '1 home' : '${homes.length} homes',
        name.isEmpty
            ? (homes.length == 1 ? ' matches you.' : ' match you.')
            : (homes.length == 1
                  ? ' matches you, $name.'
                  : ' match you, $name.'),
        'Picked for your budget, area and the way you live.',
      ),
      _DoneKind.tenant => (
        'Profile complete',
        'Homes',
        ' in $place are ready.',
        'Your answers are saved once and used across HOMIZI, so nobody asks twice.',
      ),
    };
    final bottom = MediaQuery.paddingOf(context).bottom;
    return ListView(
      padding: EdgeInsets.fromLTRB(24, 14, 24, 30 + bottom),
      children: [
        Row(
          children: [
            Text(
              'HOMIZI',
              style: Hz.label.copyWith(
                color: Hz.accent,
                fontSize: 14,
                letterSpacing: 3,
                fontWeight: FontWeight.w800,
              ),
            ),
            const Spacer(),
            _Pill(text: homiziText(context, pill)),
          ],
        ),
        const SizedBox(height: 22),
        if (kind == _DoneKind.tenant)
          Align(
            alignment: Alignment.centerLeft,
            child: Container(
              key: const Key('registration-success'),
              padding: const EdgeInsets.fromLTRB(6, 5, 12, 5),
              decoration: BoxDecoration(
                color: const Color(0xFFE8F6EE),
                borderRadius: BorderRadius.circular(999),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(
                    Icons.check_circle_rounded,
                    size: 18,
                    color: Color(0xFF1E9E55),
                  ),
                  const SizedBox(width: 6),
                  Text(
                    homiziText(context, "You're signed up. Profile saved."),
                    style: const TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w700,
                      color: Color(0xFF15673A),
                    ),
                  ),
                ],
              ),
            ),
          )
        else if (kind == _DoneKind.flatmate)
          const SizedBox.shrink(key: Key('registration-success'))
        else ...[
          Text(
            homiziText(context, "You're all set"),
            key: const Key('registration-success'),
            style: Hz.serif.copyWith(fontSize: 18),
          ),
          const SizedBox(height: 6),
        ],
        Text.rich(
          TextSpan(
            children: [
              TextSpan(
                text: homiziText(context, emphasis),
                style: Hz.serif.copyWith(
                  fontSize: 30,
                  height: 1.12,
                  decoration: TextDecoration.underline,
                  decorationColor: const Color(0xFFFFD3C2),
                  decorationThickness: 3,
                ),
              ),
              TextSpan(text: homiziText(context, rest)),
            ],
          ),
          style: Hz.display.copyWith(fontSize: 30, height: 1.12),
        ),
        const SizedBox(height: 8),
        Text(
          homiziText(context, body),
          style: const TextStyle(fontSize: 14.5, height: 1.45, color: Hz.muted),
        ),
        if ((chips.isNotEmpty && kind != _DoneKind.flatmate) ||
            (kind == _DoneKind.tenant && draft.budgetMax != null))
          Padding(
            padding: const EdgeInsets.only(top: 16),
            child: Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                if (kind == _DoneKind.tenant && draft.budgetMax != null)
                  _AreaChip(
                    text:
                        '${homiziText(context, 'Up to')} '
                        '${formatInrCompact(draft.budgetMax!)}',
                  ),
                for (final chip in chips) _AreaChip(text: chip),
              ],
            ),
          ),
        const SizedBox(height: 20),
        if (kind == _DoneKind.flatmate)
          _HomiHouseCard(onStart: () => _home(target: HomiHouseRoutes.create))
        else if (homes.isNotEmpty)
          _TenantMatchCards(homes: homes)
        else
          _DoneCard(
            art: switch (kind) {
              _DoneKind.broker => 'role_broker',
              _DoneKind.flatmate => 'glass_flatmates',
              _DoneKind.pg => 'glass_pg',
              _DoneKind.owner => 'role_owner',
              _DoneKind.tenant => 'role_home',
            },
            badge: switch (kind) {
              _DoneKind.broker => 'Broker desk',
              _DoneKind.flatmate => 'Flatmates',
              _DoneKind.pg => 'Your PG',
              _DoneKind.owner => 'Your home',
              _DoneKind.tenant => 'Your feed',
            },
            title: switch (kind) {
              _DoneKind.broker => 'Finding deals in your areas',
              _DoneKind.flatmate => 'Matching you with flatmates',
              _DoneKind.pg => 'Finding people for your beds',
              _DoneKind.owner => 'Meet verified tenants',
              _DoneKind.tenant => 'Homes that fit you',
            },
            lines: [
              if (kind == _DoneKind.flatmate && budget != null)
                'Your share · $budget a month',
              if (kind == _DoneKind.tenant && budget != null)
                'Budget · $budget a month',
              if (areas.isNotEmpty)
                areas.length > 2
                    ? '${areas.take(2).join(', ')} and ${areas.length - 2} more'
                    : areas.join(' and ')
              else if (_place.isNotEmpty)
                _place,
              if (kind == _DoneKind.broker) 'Your fee shown upfront',
              if (kind == _DoneKind.pg) 'Seekers who fit your rules',
              if (kind == _DoneKind.owner) 'Free to list, no brokerage',
            ],
          ),
        const SizedBox(height: 24),
        if (kind == _DoneKind.tenant)
          _matchQuestion()
        else
          ..._doneButtons(kind),
      ],
    );
  }

  List<Listing> _tenantHomes(int? budgetMax, List<String> areas) {
    final all = [
      for (final home in ref.watch(locatedListingsProvider))
        if (budgetMax == null || home.rentInr <= budgetMax) home,
    ];
    final wanted = {for (final area in areas) area.toLowerCase()};
    final inAreas = [
      for (final home in all)
        if (wanted.contains(home.locality.trim().toLowerCase())) home,
    ];
    final picked = inAreas.isEmpty ? all : inAreas;
    return applyDeckOrder(
      picked,
      (home) => home.id,
      watchListingOrder(ref, [for (final home in picked) home.id]),
    );
  }

  static String? _budgetLine(int? min, int? max) {
    if (min == null && max == null) {
      return null;
    }
    if (min != null && max != null) {
      final low = formatInrCompact(min);
      final high = formatInrCompact(max).replaceFirst('₹', '');
      return '$low–$high';
    }
    return formatInrCompact((min ?? max)!);
  }

  List<Widget> _doneButtons(_DoneKind kind) {
    final (kicker, label, target) = switch (kind) {
      _DoneKind.broker => (
        'Fresh leads, ready now',
        'See tenant briefs',
        RoutePaths.brokerBriefs,
      ),
      _DoneKind.flatmate => (
        'Say hello first',
        'Meet my flatmate matches',
        null,
      ),
      _DoneKind.pg => (
        'Fill your empty beds',
        'List my PG',
        '${RoutePaths.postPg}?list=1',
      ),
      _ => (
        'Free, no brokerage',
        'List my home',
        postListingPath(HomiziRole.owner),
      ),
    };
    final (secondary, secondaryTarget) = switch (kind) {
      _DoneKind.broker => ('Go to my broker dashboard', RoutePaths.brokerHome),
      _DoneKind.flatmate => ('Go to my home', RoutePaths.home),
      _DoneKind.pg => ('Go to my PG', RoutePaths.home),
      _ => ('Go to my home', RoutePaths.home),
    };
    return [
      _TwoLineCta(
        buttonKey: const Key('registration-home'),
        kicker: kicker,
        label: label,
        onPressed: () => _home(justFinished: true, target: target),
      ),
      const SizedBox(height: 10),
      _OutlineArrowButton(
        buttonKey: const Key('registration-secondary'),
        label: secondary,
        onPressed: () => _home(target: secondaryTarget),
      ),
    ];
  }
}

extension on _RegistrationFinishScreenState {
  /// Seekers are asked straight away whether they want a match %. Yes opens
  /// Priorities; No goes to their matches as before.
  Widget _matchQuestion() {
    return Column(
      key: const Key('registration-match-question'),
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _TwoLineCta(
          buttonKey: const Key('registration-priorities-yes'),
          kicker: 'Want matches like these?',
          label: 'Set my priorities first',
          onPressed: () => _home(target: RoutePaths.priorities),
        ),
        const SizedBox(height: 12),
        Material(
          color: Colors.white,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
            side: const BorderSide(color: Hz.line, width: 1.5),
          ),
          child: InkWell(
            key: const Key('registration-home'),
            borderRadius: BorderRadius.circular(16),
            onTap: () => _home(justFinished: true),
            child: SizedBox(
              height: 54,
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Flexible(
                    child: Text(
                      homiziText(
                        context,
                        'See homes without accurate HOMI matching',
                      ),
                      style: const TextStyle(
                        fontFamily: 'PlusJakartaSans',
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                        color: Hz.ink,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  const Icon(
                    Icons.arrow_forward_rounded,
                    size: 18,
                    color: Hz.ink,
                  ),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }
}

/// Canvas SignupDone cards: the best match large, with its fit circle,
/// then the next two side by side. Prices, sizes and fit are live.
class _TenantMatchCards extends ConsumerWidget {
  const _TenantMatchCards({required this.homes});

  final List<Listing> homes;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final best = homes.first;
    final rest = homes.skip(1).take(2).toList();
    return Column(
      key: const Key('registration-tenant-matches'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _MatchCard(home: best, big: true, badge: 'Best match'),
        if (rest.isNotEmpty) ...[
          const SizedBox(height: 12),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              for (var i = 0; i < rest.length; i++) ...[
                if (i > 0) const SizedBox(width: 12),
                Expanded(child: _MatchCard(home: rest[i])),
              ],
              if (rest.length == 1) const Expanded(child: SizedBox()),
            ],
          ),
        ],
      ],
    );
  }
}

class _MatchCard extends ConsumerWidget {
  const _MatchCard({required this.home, this.big = false, this.badge});

  final Listing home;
  final bool big;
  final String? badge;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final fit = watchListingFit(ref, home.id);
    final score = fit != null && fit.hasScore ? fit.score : null;
    final size = home.bedroomsGiven && home.bedrooms > 0
        ? '${home.bedrooms} BHK'
        : '';
    final line = [
      size,
      home.locality.trim(),
    ].where((part) => part.isNotEmpty).join(' · ');
    final art = 'bhk_${home.bedrooms.clamp(1, 3)}';
    return GestureDetector(
      onTap: () => context.push(RoutePaths.listing(home.id)),
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: Hz.card(),
        child: big
            ? Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        if (badge != null) _Badge(text: badge!),
                        if (score != null) ...[
                          const SizedBox(height: 10),
                          HomiziWaterScore(percent: score, size: 44),
                        ],
                        const SizedBox(height: 10),
                        Text.rich(
                          TextSpan(
                            children: [
                              TextSpan(
                                text: formatInr(home.rentInr),
                                style: Hz.display.copyWith(fontSize: 22),
                              ),
                              TextSpan(
                                text: ' ${homiziText(context, '/month')}',
                                style: const TextStyle(
                                  fontSize: 12,
                                  color: Hz.muted,
                                ),
                              ),
                            ],
                          ),
                        ),
                        if (line.isNotEmpty)
                          Text(
                            line,
                            style: const TextStyle(
                              fontSize: 13,
                              color: Hz.muted,
                            ),
                          ),
                      ],
                    ),
                  ),
                  HzArt(art, size: 120),
                ],
              )
            : Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (score != null)
                    Align(
                      alignment: Alignment.centerRight,
                      child: Text(
                        '$score%',
                        style: const TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w800,
                          color: Color(0xFF1E9E55),
                        ),
                      ),
                    ),
                  Center(child: HzArt(art, size: 70)),
                  const SizedBox(height: 8),
                  Text(
                    formatInr(home.rentInr),
                    style: Hz.display.copyWith(fontSize: 17),
                  ),
                  if (line.isNotEmpty)
                    Text(
                      line,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontSize: 12, color: Hz.muted),
                    ),
                ],
              ),
      ),
    );
  }
}

class _Badge extends StatelessWidget {
  const _Badge({required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: Hz.wash,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        homiziText(context, text),
        style: const TextStyle(
          fontSize: 12,
          fontWeight: FontWeight.w700,
          color: Hz.accent,
        ),
      ),
    );
  }
}

class _Pill extends StatelessWidget {
  const _Pill({required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(8, 5, 10, 5),
      decoration: BoxDecoration(
        color: const Color(0xFFE8F5EC),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 8,
            height: 8,
            decoration: const BoxDecoration(
              color: Color(0xFF15803D),
              shape: BoxShape.circle,
            ),
          ),
          const SizedBox(width: 6),
          Text(
            text,
            style: const TextStyle(
              fontSize: 12.5,
              fontWeight: FontWeight.w700,
              color: Color(0xFF166534),
            ),
          ),
        ],
      ),
    );
  }
}

enum _DoneKind { broker, flatmate, pg, owner, tenant }

/// The flatmate canvas card: start a Homi House with your roommate.
class _HomiHouseCard extends StatelessWidget {
  const _HomiHouseCard({required this.onStart});

  final VoidCallback onStart;

  @override
  Widget build(BuildContext context) {
    return Container(
      key: const Key('registration-homi-house'),
      padding: const EdgeInsets.fromLTRB(16, 16, 10, 16),
      decoration: Hz.card(radius: 22).copyWith(color: Hz.wash),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  height: 26,
                  padding: const EdgeInsets.symmetric(horizontal: 10),
                  decoration: BoxDecoration(
                    color: const Color(0xFFE7F5EC),
                    borderRadius: BorderRadius.circular(99),
                  ),
                  alignment: Alignment.center,
                  child: Text(
                    homiziText(context, 'Homi House'),
                    style: const TextStyle(
                      fontFamily: 'PlusJakartaSans',
                      fontSize: 12,
                      fontWeight: FontWeight.w800,
                      color: Color(0xFF14632F),
                    ),
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  homiziText(context, 'Create a Homi House'),
                  style: Hz.display.copyWith(fontSize: 17, height: 1.15),
                ),
                const SizedBox(height: 4),
                Text(
                  homiziText(
                    context,
                    'With your roommate · split rent, pick beds',
                  ),
                  style: const TextStyle(fontSize: 12.5, color: Hz.muted),
                ),
                const SizedBox(height: 10),
                GestureDetector(
                  key: const Key('registration-homi-start'),
                  onTap: onStart,
                  child: Container(
                    height: 34,
                    padding: const EdgeInsets.fromLTRB(4, 0, 12, 0),
                    decoration: BoxDecoration(
                      color: const Color(0xFFFFF1EB),
                      borderRadius: BorderRadius.circular(99),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Container(
                          width: 26,
                          height: 26,
                          decoration: const BoxDecoration(
                            color: Hz.accent,
                            shape: BoxShape.circle,
                          ),
                          child: const Icon(
                            Icons.add_rounded,
                            size: 18,
                            color: Colors.white,
                          ),
                        ),
                        const SizedBox(width: 6),
                        Text(
                          homiziText(context, 'Start one'),
                          style: const TextStyle(
                            fontSize: 13.5,
                            fontWeight: FontWeight.w700,
                            color: Color(0xFFB3330F),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
          const FmArt('role_flatmate', size: 120, height: 110),
        ],
      ),
    );
  }
}

class _AreaChip extends StatelessWidget {
  const _AreaChip({required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 32,
      padding: const EdgeInsets.symmetric(horizontal: 12),
      decoration: BoxDecoration(
        color: const Color(0xFFFFF0EA),
        borderRadius: BorderRadius.circular(99),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            text,
            style: const TextStyle(
              fontSize: 12.5,
              fontWeight: FontWeight.w700,
              color: Color(0xFFB3330F),
            ),
          ),
        ],
      ),
    );
  }
}

/// `.fe.fx2`: text on the left, HOMIZI art on the right, on a warm wash.
class _DoneCard extends StatelessWidget {
  const _DoneCard({
    required this.art,
    required this.badge,
    required this.title,
    required this.lines,
  });

  final String art;
  final String badge;
  final String title;
  final List<String> lines;

  @override
  Widget build(BuildContext context) {
    return Container(
      constraints: const BoxConstraints(minHeight: 170),
      padding: const EdgeInsets.fromLTRB(16, 14, 10, 14),
      decoration: Hz.card(radius: 22).copyWith(color: Hz.wash),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  height: 26,
                  padding: const EdgeInsets.symmetric(horizontal: 10),
                  decoration: BoxDecoration(
                    color: const Color(0xFFE7F5EC),
                    borderRadius: BorderRadius.circular(99),
                  ),
                  alignment: Alignment.center,
                  child: Text(
                    homiziText(context, badge),
                    style: const TextStyle(
                      fontFamily: 'PlusJakartaSans',
                      fontSize: 12,
                      fontWeight: FontWeight.w800,
                      color: Color(0xFF14632F),
                    ),
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  homiziText(context, title),
                  style: const TextStyle(
                    fontFamily: 'PlusJakartaSans',
                    fontSize: 17,
                    height: 1.15,
                    fontWeight: FontWeight.w800,
                    color: Hz.ink,
                  ),
                ),
                for (final line in lines)
                  Padding(
                    padding: const EdgeInsets.only(top: 6),
                    child: Row(
                      children: [
                        Container(
                          width: 18,
                          height: 18,
                          decoration: const BoxDecoration(
                            color: Color(0xFF1E9E55),
                            shape: BoxShape.circle,
                          ),
                          child: const Icon(
                            Icons.check_rounded,
                            size: 12,
                            color: Colors.white,
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            homiziText(context, line),
                            style: const TextStyle(
                              fontSize: 12.5,
                              height: 1.35,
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
          const SizedBox(width: 10),
          HzArt(art, size: 128),
        ],
      ),
    );
  }
}

/// The gradient button with a small line above its label.
class _TwoLineCta extends StatelessWidget {
  const _TwoLineCta({
    required this.buttonKey,
    required this.kicker,
    required this.label,
    required this.onPressed,
  });

  final Key buttonKey;
  final String kicker;
  final String label;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    const radius = BorderRadius.all(Radius.circular(16));
    return Semantics(
      button: true,
      child: GestureDetector(
        key: buttonKey,
        onTap: onPressed,
        child: Container(
          height: 58,
          decoration: const BoxDecoration(
            borderRadius: radius,
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [Color(0xFFE04A1A), Color(0xFFD63E12), Color(0xFFA82F0C)],
              stops: [0, 0.45, 1],
            ),
            boxShadow: [
              BoxShadow(
                color: Color(0x42D63E12),
                blurRadius: 18,
                offset: Offset(0, 8),
              ),
            ],
          ),
          child: DecoratedBox(
            decoration: const BoxDecoration(
              borderRadius: radius,
              gradient: RadialGradient(
                center: Alignment.topLeft,
                radius: 1.2,
                colors: [Color(0x73FFB79C), Color(0x00FFB79C)],
                stops: [0, 0.55],
              ),
            ),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text(
                  homiziText(context, kicker),
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: Color(0xE6FFFFFF),
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  homiziText(context, label),
                  style: const TextStyle(
                    fontFamily: 'PlusJakartaSans',
                    fontSize: 17,
                    fontWeight: FontWeight.w700,
                    color: Colors.white,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _OutlineArrowButton extends StatelessWidget {
  const _OutlineArrowButton({
    required this.buttonKey,
    required this.label,
    required this.onPressed,
  });

  final Key buttonKey;
  final String label;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.white,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: const BorderSide(color: Hz.line, width: 1.5),
      ),
      child: InkWell(
        key: buttonKey,
        borderRadius: BorderRadius.circular(16),
        onTap: onPressed,
        child: SizedBox(
          height: 54,
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Flexible(
                child: Text(
                  homiziText(context, label),
                  style: const TextStyle(
                    fontFamily: 'PlusJakartaSans',
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                    color: Hz.ink,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              const Icon(Icons.arrow_forward_rounded, size: 18, color: Hz.ink),
            ],
          ),
        ),
      ),
    );
  }
}

class _RolePhotoRow extends StatelessWidget {
  const _RolePhotoRow({
    required this.roleId,
    required this.title,
    required this.subtitle,
    required this.photo,
    required this.selected,
    required this.onTap,
  });

  final String roleId;
  final String title;
  final String subtitle;
  final String photo;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      key: Key('profile-role-$roleId'),
      onTap: onTap,
      borderRadius: BorderRadius.circular(20),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(0, 6, 6, 6),
        child: Row(
          children: [
            SizedBox(
              width: 96,
              height: 80,
              child: Center(
                child: HzGlowArt(
                  asset: photo,
                  selected: selected,
                  width: 96,
                  height: 80,
                ),
              ),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    homiziText(context, title),
                    style: const TextStyle(
                      fontFamily: 'PlusJakartaSans',
                      fontSize: 16.5,
                      fontWeight: FontWeight.w700,
                      color: Hz.ink,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    homiziText(context, subtitle),
                    style: const TextStyle(color: Hz.muted, fontSize: 13),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            HzTick(selected: selected),
          ],
        ),
      ),
    );
  }
}

/// The role-page card for roles saved by the profile wizard.
///
/// The wizard stores `tenant`, `host`, `partner`, and `sharer`. The cards use
/// `tenant`, `finder`, `host`, `pg`, and `partner`. Owner and broker come
/// first so a lister is not shown as a tenant.
String? finishRoleForStored(List<String> stored) {
  if (stored.contains('host')) {
    return 'host';
  }
  if (stored.contains('partner')) {
    return 'partner';
  }
  if (stored.contains('sharer')) {
    return 'finder';
  }
  if (stored.contains('tenant')) {
    return 'tenant';
  }
  return null;
}
