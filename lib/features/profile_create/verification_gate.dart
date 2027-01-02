import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:homizi/core/config/app_config_provider.dart';
import 'package:homizi/core/l10n/translate.dart';
import 'package:homizi/core/routing/route_paths.dart';
import 'package:homizi/core/routing/sign_in_gate.dart';
import 'package:homizi/core/theme/homizi_colors.dart';
import 'package:homizi/features/profile_create/own_verification.dart';
import 'package:homizi/features/session/session_controller.dart';
import 'package:homizi/features/session/sign_in_source.dart';
import 'package:homizi/ui/design/hz.dart';
import 'package:homizi/ui/design/hz_signup.dart';
import 'package:homizi/ui/kit/homizi_sheet.dart';

/// True when this person can message, chat, or show interest.
///
/// A signed-in phone or email (OTP, including the staging test mobile) is
/// enough. Aadhaar and the selfie stay optional badges unless
/// requireIdentityForContact is on.
bool contactActionsOpen(WidgetRef ref) {
  final profile = ref.read(ownVerificationProvider);
  if (ref.read(appConfigProvider).requireIdentityForContact) {
    return profile.isVerified;
  }
  if (profile.contactSatisfied) {
    return true;
  }
  final session = ref.read(sessionProvider);
  return session.hasAccount && (session.phoneVerified || session.emailVerified);
}

/// Runs [action] when this person can contact someone.
///
/// Browsing and publishing stay open. When the strict identity flag is on,
/// contact, chat, and interest still ask for the create-profile flow, then
/// come back to the same action.
Future<void> guardVerifiedAction(
  BuildContext context,
  WidgetRef ref, {
  required VerifiedAction action,
}) async {
  if (contactActionsOpen(ref)) {
    await action();
    return;
  }
  if (!context.mounted) {
    return;
  }
  // A guest has no account to verify: sign in first, then come back here.
  if (!ref.read(signedInProvider)) {
    final router = GoRouter.maybeOf(context);
    if (router != null) {
      final here = router.routeInformationProvider.value.uri.toString();
      ref.read(signInReturnPathProvider.notifier).remember(here);
      await router.push(signInGateLogin(returnTo: here, signup: false));
    }
    return;
  }
  final proceed = await showHomiziSheet<bool>(
    context: context,
    isScrollControlled: true,
    backgroundColor: HomiziColors.white,
    builder: (sheetContext) => const _VerifySheet(),
  );
  if (proceed != true || !context.mounted) {
    return;
  }
  ref.read(pendingVerifiedActionProvider.notifier).arm(action);
  final router = GoRouter.maybeOf(context);
  if (router != null) {
    await router.push('${RoutePaths.registerPlan}?role=tenant');
    return;
  }
}

/// Canvas sheet (Sheet boards): the verified picture, "Verify to
/// *continue*", one line, then "Verify now" and a quiet "Not now".
class _VerifySheet extends StatelessWidget {
  const _VerifySheet();

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: SingleChildScrollView(
        key: const Key('verify-to-continue-sheet'),
        padding: const EdgeInsets.fromLTRB(22, 0, 22, 16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Center(child: HzArt('scene_verified', size: 96)),
            const SizedBox(height: 12),
            Text.rich(
              TextSpan(
                children: [
                  TextSpan(text: '${homiziText(context, 'Verify to')} '),
                  TextSpan(
                    text: homiziText(context, 'continue'),
                    style: Hz.serif.copyWith(fontSize: 23),
                  ),
                ],
              ),
              semanticsLabel: homiziText(context, 'Verify to continue'),
              textAlign: TextAlign.center,
              style: Hz.display.copyWith(fontSize: 21),
            ),
            const SizedBox(height: 8),
            Text(
              homiziText(
                context,
                'Anyone can browse homes and publish a brief or a home. Contacting someone, chatting, or showing interest needs a verified profile.',
              ),
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontSize: 14.5,
                height: 1.4,
                color: Hz.muted,
              ),
            ),
            const SizedBox(height: 20),
            HzSignupButton(
              buttonKey: const Key('verify-now'),
              label: 'Verify now',
              onPressed: () => Navigator.pop(context, true),
            ),
            const SizedBox(height: 4),
            SizedBox(
              height: 46,
              child: TextButton(
                key: const Key('verify-later'),
                style: TextButton.styleFrom(
                  foregroundColor: Hz.ink,
                  textStyle: const TextStyle(
                    fontFamily: 'PlusJakartaSans',
                    fontWeight: FontWeight.w700,
                    fontSize: 16,
                  ),
                ),
                onPressed: () => Navigator.pop(context, false),
                child: Text(homiziText(context, 'Not now')),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
