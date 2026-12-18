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
    showDragHandle: true,
    backgroundColor: HomiziColors.white,
    builder: (sheetContext) {
      return SafeArea(
        child: Padding(
          key: const Key('verify-to-continue-sheet'),
          padding: const EdgeInsets.fromLTRB(24, 8, 24, 24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                homiziText(sheetContext, 'Verify to continue'),
                style: Theme.of(sheetContext).textTheme.headlineSmall?.copyWith(
                  color: HomiziColors.ink,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                homiziText(
                  sheetContext,
                  'Anyone can browse homes and publish a brief or a home. Contacting someone, chatting, or showing interest needs a verified profile.',
                ),
                style: Theme.of(
                  sheetContext,
                ).textTheme.bodyLarge?.copyWith(color: HomiziColors.ink),
              ),
              const SizedBox(height: 16),
              Row(
                children: [
                  TextButton(
                    key: const Key('verify-later'),
                    onPressed: () => Navigator.pop(sheetContext, false),
                    child: Text(homiziText(sheetContext, 'Not now')),
                  ),
                  const SizedBox(width: 8),
                  FilledButton(
                    key: const Key('verify-now'),
                    onPressed: () => Navigator.pop(sheetContext, true),
                    child: Text(homiziText(sheetContext, 'Verify now')),
                  ),
                ],
              ),
            ],
          ),
        ),
      );
    },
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
