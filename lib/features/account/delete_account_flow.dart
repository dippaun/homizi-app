import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:homizi/core/l10n/translate.dart';
import 'package:homizi/features/account/account_gateway.dart';
import 'package:homizi/features/account/account_providers.dart';
import 'package:homizi/features/demo/demo_success.dart';
import 'package:homizi/features/session/session_controller.dart';
import 'package:homizi/features/shell/min_touch.dart';

/// Confirms, deletes the signed-in account, then signs out.
///
/// Settings and Profile both use this. Cancel closes the dialog and stays
/// on the screen that opened it. A successful delete signs the session out
/// so the router returns to home.
Future<void> confirmAndDeleteAccount(
  BuildContext context,
  WidgetRef ref, {
  void Function(bool working)? onWorking,
}) async {
  var understood = false;
  final accepted = await showDialog<bool>(
    context: context,
    builder: (context) {
      return StatefulBuilder(
        builder: (context, setDialogState) {
          return MinTouchScope(
            child: AlertDialog(
              title: Text(homiziText(context, 'Delete this account?')),
              content: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    homiziText(
                      context,
                      'This removes the profile, listings, photos, messages, and contact row on this device, or on the connected local server. It does not call a payment provider, an identity provider, or a production backup.',
                    ),
                  ),
                  CheckboxListTile(
                    contentPadding: EdgeInsets.zero,
                    value: understood,
                    onChanged: (value) =>
                        setDialogState(() => understood = value ?? false),
                    title: Text(
                      homiziText(
                        context,
                        'I understand this cannot be undone here.',
                      ),
                    ),
                    controlAffinity: ListTileControlAffinity.leading,
                  ),
                ],
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(context, false),
                  child: Text(homiziText(context, 'Cancel')),
                ),
                FilledButton(
                  key: const Key('delete-account-confirm'),
                  onPressed: understood
                      ? () => Navigator.pop(context, true)
                      : null,
                  child: Text(homiziText(context, 'Delete account')),
                ),
              ],
            ),
          );
        },
      );
    },
  );
  if (accepted != true || !context.mounted) {
    return;
  }
  if (demoModeOn(ref)) {
    openDemoSuccess(
      context,
      title: 'Profile saved',
      detail: 'This demo account stays signed in.',
    );
    return;
  }
  onWorking?.call(true);
  try {
    final message = await ref.read(accountGatewayProvider).deleteAccount();
    if (context.mounted) {
      await showDialog<void>(
        context: context,
        builder: (context) => AlertDialog(
          content: Text(
            homiziText(context, message),
            key: const Key('account-deletion-note'),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: Text(homiziText(context, 'OK')),
            ),
          ],
        ),
      );
    }
    if (!context.mounted) {
      return;
    }
    ref.read(sessionProvider.notifier).completeAccountDeletion();
  } on AccountFailure catch (error) {
    if (!context.mounted) {
      return;
    }
    await showDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        content: Text(homiziText(context, error.message)),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text(homiziText(context, 'OK')),
          ),
        ],
      ),
    );
  } finally {
    onWorking?.call(false);
  }
}
