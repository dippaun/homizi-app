import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:homizi/core/l10n/translate.dart';
import 'package:homizi/core/routing/route_paths.dart';
import 'package:homizi/core/theme/homizi_colors.dart';
import 'package:homizi/core/widgets/current_user_avatar.dart';
import 'package:homizi/features/auth/registration_gate.dart';
import 'package:homizi/features/post_property/pg_owner_mode.dart';
import 'package:homizi/features/post_property/post_resume.dart';
import 'package:homizi/features/profile_create/profile_create_draft.dart';
import 'package:homizi/features/profile_create/profile_create_store.dart';
import 'package:homizi/features/profile_create/profile_role_select.dart';
import 'package:homizi/features/registration/registration_plan.dart';
import 'package:homizi/features/roles/role_provider.dart';
import 'package:homizi/features/session/log_out.dart';
import 'package:homizi/features/session/session_controller.dart';
import 'package:homizi/features/shared_home/shared_home_widgets.dart';
import 'package:homizi/ui/kit/kit.dart';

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
      setState(() => _error = message);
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
        body: Center(child: CircularProgressIndicator()),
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
      }
      return const Scaffold(
        key: Key('registration-resume'),
        backgroundColor: HomiziColors.white,
        body: Center(child: CircularProgressIndicator()),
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
        body: Center(child: CircularProgressIndicator()),
      );
    }
    return Scaffold(
      key: const Key('registration-finish-screen'),
      backgroundColor: HomiziColors.soft,
      body: ColoredBox(
        color: HomiziColors.soft,
        child: SafeArea(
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
      ),
    );
  }

  Widget _rolesPage() {
    const rows = <(String, String, String, String)>[
      (
        'tenant',
        'Looking for a home',
        'Rent a home, room or PG',
        'assets/images/category/flats.webp',
      ),
      (
        'finder',
        'Looking for a flatmate',
        'Share a flat with someone like you',
        'assets/images/category/flatmates.webp',
      ),
      (
        'host',
        'I own a home',
        'Rent it out to verified tenants',
        'assets/images/category/villas.webp',
      ),
      (
        'pg',
        'I run a PG',
        'List beds, meals and rules',
        'assets/images/category/pgs.webp',
      ),
      (
        'partner',
        'I am a broker',
        'Show listings, get verified leads',
        'assets/images/category/rooms.webp',
      ),
    ];
    return Column(
      children: [
        SizedBox(
          height: 56,
          child: Row(
            children: [
              IconButton(
                key: const Key('registration-role-back'),
                tooltip: 'Back',
                // Signed in but not registered, the router sends /login
                // straight back here, so Back did nothing. Offer to log out
                // so another account can be used.
                onPressed: () => unawaited(confirmLogOut(context, ref)),
                icon: const Icon(Icons.arrow_back, color: HomiziColors.ink),
              ),
              const Expanded(
                child: Text(
                  'Welcome to HOMIZI',
                  style: TextStyle(
                    fontFamily: 'PlusJakartaSans',
                    fontSize: 17,
                    fontWeight: FontWeight.w700,
                    color: HomiziColors.ink,
                  ),
                ),
              ),
              const SizedBox(width: 16),
            ],
          ),
        ),
        Expanded(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 24),
            children: [
              const Text(
                'What brings you to HOMIZI?',
                style: TextStyle(
                  fontFamily: 'PlusJakartaSans',
                  fontSize: 28,
                  height: 1.15,
                  letterSpacing: -0.5,
                  fontWeight: FontWeight.w800,
                  color: HomiziColors.ink,
                ),
              ),
              const SizedBox(height: 8),
              const Text(
                'You can switch any time from your profile.',
                style: TextStyle(color: HomiziColors.muted, height: 1.5),
              ),
              const SizedBox(height: 12),
              for (final row in rows)
                Padding(
                  padding: const EdgeInsets.only(bottom: 12),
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
                Text(
                  homiziText(context, _error!),
                  key: const Key('registration-error'),
                  style: const TextStyle(color: HomiziColors.error),
                ),
            ],
          ),
        ),
        StickyCta(
          child: ShGradientButton(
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
    final place = _place.isEmpty ? 'your city' : _place;
    final seeker = wire != 'host' && wire != 'broker';
    final detail = switch (wire) {
      'host' => 'List a home in $place whenever you are ready.',
      'broker' => 'Seeker briefs and listings for $place are on your desk.',
      'roommate' => 'Flatmate matches around $place are ready.',
      _ => 'Homes in $place are ready on your feed.',
    };
    return Stack(
      fit: StackFit.expand,
      children: [
        Image.asset('assets/photos/living_04.webp', fit: BoxFit.cover),
        const DecoratedBox(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [HomiziColors.shadowNight, HomiziColors.heroScrim],
            ),
          ),
        ),
        Column(
          children: [
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(24, 48, 24, 24),
                child: Column(
                  children: [
                    const HandoffPop(child: DrawnTick(size: 96)),
                    const SizedBox(height: 16),
                    Text(
                      homiziText(context, "You're all set"),
                      key: const Key('registration-success'),
                      textAlign: TextAlign.center,
                      style: handoffHeadline.copyWith(
                        fontSize: 26,
                        color: HomiziColors.white,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      homiziText(
                        context,
                        'Your answers are saved once and used across HOMIZI, so nobody asks twice.',
                      ),
                      textAlign: TextAlign.center,
                      style: handoffLabel.copyWith(
                        fontSize: 15,
                        height: 1.5,
                        color: HomiziColors.white,
                      ),
                    ),
                    const SizedBox(height: 24),
                    HandoffSection(child: Text(detail, style: handoffBody)),
                  ],
                ),
              ),
            ),
            HandoffBottomBar(
              child: seeker
                  ? _matchQuestion()
                  : HandoffCta(
                      buttonKey: const Key('registration-home'),
                      label: homiziText(context, switch (wire) {
                        'host' => 'List my home',
                        'broker' => 'Open my desk',
                        _ => 'Show my matches',
                      }),
                      onPressed: () => _home(
                        justFinished: true,
                        target: wire == 'host' ? RoutePaths.postProperty : null,
                      ),
                    ),
            ),
          ],
        ),
      ],
    );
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
        Text(
          homiziText(context, 'Do you want a match % on every card?'),
          style: const TextStyle(
            fontFamily: 'PlusJakartaSans',
            fontSize: 18,
            fontWeight: FontWeight.w800,
            color: HomiziColors.ink,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          homiziText(
            context,
            'Rank what matters most to you. Every home and flatmate then shows how well they fit, in percent.',
          ),
          style: const TextStyle(color: HomiziColors.muted, height: 1.4),
        ),
        const SizedBox(height: 12),
        HandoffCta(
          buttonKey: const Key('registration-priorities-yes'),
          label: homiziText(context, 'Yes, set my priorities'),
          onPressed: () => _home(target: RoutePaths.priorities),
        ),
        const SizedBox(height: 8),
        OutlinedButton(
          key: const Key('registration-home'),
          onPressed: () => _home(justFinished: true),
          child: Text(homiziText(context, 'Not now, show my matches')),
        ),
      ],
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
    // Redesign 2026-12: a 3D studio tile, title and line, and a round tick.
    return PressScale(
      child: Material(
        color: HomiziColors.white,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
          side: BorderSide(
            color: selected ? HomiziColors.logoOrange : HomiziColors.line,
            width: selected ? 2.5 : 1,
          ),
        ),
        child: InkWell(
          key: Key('profile-role-$roleId'),
          onTap: onTap,
          borderRadius: BorderRadius.circular(20),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(12, 12, 14, 12),
            child: Row(
              children: [
                Container(
                  width: 76,
                  height: 64,
                  decoration: BoxDecoration(
                    color: HomiziColors.primaryTint,
                    borderRadius: BorderRadius.circular(14),
                  ),
                  alignment: Alignment.center,
                  child: Image.asset(
                    photo,
                    width: 70,
                    height: 60,
                    fit: BoxFit.contain,
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title,
                        style: const TextStyle(
                          fontFamily: 'PlusJakartaSans',
                          fontSize: 16.5,
                          fontWeight: FontWeight.w700,
                          color: HomiziColors.ink,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        subtitle,
                        style: const TextStyle(
                          color: HomiziColors.muted,
                          fontSize: 13,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                AnimatedContainer(
                  duration: const Duration(milliseconds: 180),
                  width: 24,
                  height: 24,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: selected ? HomiziColors.logoOrange : null,
                    border: selected
                        ? null
                        : Border.all(color: HomiziColors.line, width: 2),
                  ),
                  child: selected
                      ? const Icon(
                          Icons.check_rounded,
                          size: 16,
                          color: HomiziColors.white,
                        )
                      : null,
                ),
              ],
            ),
          ),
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
