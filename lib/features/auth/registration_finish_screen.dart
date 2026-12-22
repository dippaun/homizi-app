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
import 'package:homizi/ui/design/hz.dart';
import 'package:homizi/ui/design/hz_signup.dart';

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
    final place = _place.isEmpty ? 'your city' : _place;
    final seeker = wire != 'host' && wire != 'broker';
    final detail = switch (wire) {
      'host' => 'List a home in $place whenever you are ready.',
      'broker' => 'Seeker briefs and listings for $place are on your desk.',
      'roommate' => 'Flatmate matches around $place are ready.',
      _ => 'Homes in $place are ready on your feed.',
    };
    final bottom = MediaQuery.paddingOf(context).bottom;
    return ListView(
      padding: EdgeInsets.fromLTRB(24, 14, 24, 24 + bottom),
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
            _Pill(
              text: homiziText(
                context,
                wire == 'host' ? 'Home ready to list' : 'Profile complete',
              ),
            ),
          ],
        ),
        const SizedBox(height: 14),
        Align(
          alignment: Alignment.centerLeft,
          child: Container(
            padding: const EdgeInsets.fromLTRB(6, 5, 12, 5),
            decoration: BoxDecoration(
              color: const Color(0xFFE8F5EC),
              borderRadius: BorderRadius.circular(999),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(
                  Icons.check_circle_rounded,
                  size: 20,
                  color: Color(0xFF15803D),
                ),
                const SizedBox(width: 8),
                Text(
                  homiziText(context, "You're signed up. Profile saved."),
                  style: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    color: Color(0xFF166534),
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 18),
        Text(
          homiziText(context, "You're all set"),
          key: const Key('registration-success'),
          style: Hz.display.copyWith(fontSize: 30, height: 1.15),
        ),
        const SizedBox(height: 10),
        Text(
          homiziText(
            context,
            'Your answers are saved once and used across HOMIZI, so nobody asks twice.',
          ),
          style: const TextStyle(fontSize: 15, height: 1.45, color: Hz.muted),
        ),
        const SizedBox(height: 18),
        Container(
          padding: const EdgeInsets.all(16),
          decoration: Hz.card(),
          child: Row(
            children: [
              HzArt(switch (wire) {
                'host' => 'role_owner',
                'broker' => 'role_broker',
                'roommate' => 'role_flatmate',
                _ => 'role_home',
              }, size: 72),
              const SizedBox(width: 14),
              Expanded(
                child: Text(
                  homiziText(context, detail),
                  style: const TextStyle(
                    fontFamily: 'PlusJakartaSans',
                    fontSize: 15,
                    height: 1.4,
                    fontWeight: FontWeight.w700,
                    color: Hz.ink,
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 28),
        if (seeker)
          _matchQuestion()
        else
          HzSignupButton(
            buttonKey: const Key('registration-home'),
            label: switch (wire) {
              'host' => 'List my home',
              'broker' => 'Open my desk',
              _ => 'Show my matches',
            },
            onPressed: () => _home(
              justFinished: true,
              target: wire == 'host' ? RoutePaths.postProperty : null,
            ),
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
          style: Hz.display.copyWith(fontSize: 18),
        ),
        const SizedBox(height: 4),
        Text(
          homiziText(
            context,
            'Rank what matters most to you. Every home and flatmate then shows how well they fit, in percent.',
          ),
          style: const TextStyle(color: Hz.muted, height: 1.4),
        ),
        const SizedBox(height: 14),
        HzSignupButton(
          buttonKey: const Key('registration-priorities-yes'),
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
