import 'dart:async';

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:homizi/core/routing/route_paths.dart';
import 'package:homizi/features/session/session_state.dart';
import 'package:homizi/ui/kit/homizi_confirm_dialog.dart';

/// Sign-in URL that returns to [next] after the session is ready.
String signInReturn(String next) {
  return Uri(
    path: RoutePaths.login,
    queryParameters: {'next': next},
  ).toString();
}

bool sessionIsReady(SessionState session) =>
    session.phase == SessionPhase.ready;

/// Opens [path] when the session is ready. Otherwise asks, then opens sign-in
/// and comes back to [path].
Future<void> openAccountPath(
  BuildContext context,
  SessionState session,
  String path,
) async {
  if (sessionIsReady(session)) {
    unawaited(context.push(path));
    return;
  }
  final proceed = await showDialog<bool>(
    context: context,
    barrierColor: homiziDialogBarrier,
    builder: (dialogContext) => const HomiziConfirmDialog(
      key: Key('sign-in-prompt'),
      icon: Icons.login_rounded,
      art: 'role_home',
      title: 'Sign in to continue',
      italic: 'continue',
      body:
          'This stays on your account. After sign-in you come back to this step.',
      confirmLabel: 'Sign in',
      cancelLabel: 'Not now',
      confirmKey: Key('sign-in-prompt-continue'),
    ),
  );
  if (proceed == true && context.mounted) {
    unawaited(context.push(signInReturn(path)));
  }
}
