import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:homizi/core/l10n/translate.dart';
import 'package:homizi/features/account/account_gateway.dart';
import 'package:homizi/features/account/account_providers.dart';
import 'package:homizi/features/demo/demo_success.dart';
import 'package:homizi/features/session/session_controller.dart';
import 'package:homizi/features/shell/min_touch.dart';
import 'package:homizi/ui/design/hz.dart';
import 'package:homizi/ui/design/hz_social.dart';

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
  final accepted = await Navigator.of(context).push<bool>(
    MaterialPageRoute<bool>(
      fullscreenDialog: true,
      builder: (context) => const DeleteAccountScreen(),
    ),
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

/// "Delete my *account*": what goes, one tick, and the red button.
///
/// Pops `true` when the person confirms and `false` or null otherwise.
class DeleteAccountScreen extends StatefulWidget {
  const DeleteAccountScreen({super.key});

  @override
  State<DeleteAccountScreen> createState() => _DeleteAccountScreenState();
}

class _DeleteAccountScreenState extends State<DeleteAccountScreen> {
  var _understood = false;

  static const _removed = <(String, String)>[
    ('step_photo', 'Profile'),
    ('bhk_2', 'Listings'),
    ('glass_flatmates', 'Matches'),
    ('scene_chat', 'Chats'),
    ('share_double', 'HOMI bed'),
  ];

  @override
  Widget build(BuildContext context) {
    final bottom = MediaQuery.paddingOf(context).bottom;
    return MinTouchScope(
      child: Scaffold(
        key: const Key('delete-account-screen'),
        backgroundColor: Colors.white,
        body: SafeArea(
          bottom: false,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              HzTitleBar(
                plain: 'Delete my',
                italic: 'account',
                onBack: () => Navigator.pop(context, false),
              ),
              Expanded(
                child: ListView(
                  padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
                  children: [
                    Container(
                      padding: const EdgeInsets.fromLTRB(18, 16, 18, 16),
                      decoration: BoxDecoration(
                        color: Hz.dangerWash,
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              const Icon(
                                Icons.delete_outline_rounded,
                                color: Hz.danger,
                                size: 22,
                              ),
                              const SizedBox(width: 10),
                              Text(
                                homiziText(context, 'This cannot be undone'),
                                style: const TextStyle(
                                  fontFamily: 'PlusJakartaSans',
                                  fontSize: 17,
                                  fontWeight: FontWeight.w800,
                                  color: Color(0xFF7A1A12),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 8),
                          Text(
                            homiziText(
                              context,
                              'This removes the profile, listings, photos, messages, and contact row on this device, or on the connected local server. It does not call a payment provider, an identity provider, or a production backup.',
                            ),
                            style: const TextStyle(
                              fontSize: 13.5,
                              height: 1.5,
                              color: Color(0xFF8A2419),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 22),
                    Text(
                      homiziText(context, 'What gets removed').toUpperCase(),
                      style: Hz.label,
                    ),
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        for (final item in _removed)
                          Expanded(
                            child: Column(
                              children: [
                                HzArt(item.$1, size: 54),
                                const SizedBox(height: 6),
                                Text(
                                  homiziText(context, item.$2),
                                  textAlign: TextAlign.center,
                                  style: const TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w700,
                                    color: Hz.ink,
                                  ),
                                ),
                              ],
                            ),
                          ),
                      ],
                    ),
                    const SizedBox(height: 18),
                    InkWell(
                      borderRadius: BorderRadius.circular(12),
                      onTap: () => setState(() => _understood = !_understood),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(vertical: 6),
                        child: Row(
                          children: [
                            Checkbox(
                              value: _understood,
                              activeColor: Hz.danger,
                              side: const BorderSide(
                                color: Color(0xFFD8D1CA),
                                width: 2,
                              ),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(6),
                              ),
                              onChanged: (value) =>
                                  setState(() => _understood = value ?? false),
                            ),
                            const SizedBox(width: 4),
                            Expanded(
                              child: Text(
                                homiziText(
                                  context,
                                  'I understand this cannot be undone here.',
                                ),
                                style: const TextStyle(
                                  fontSize: 14.5,
                                  color: Hz.ink,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              Padding(
                padding: EdgeInsets.fromLTRB(20, 8, 20, 16 + bottom),
                child: SizedBox(
                  height: 54,
                  child: FilledButton(
                    key: const Key('delete-account-confirm'),
                    style: FilledButton.styleFrom(
                      backgroundColor: Hz.danger,
                      foregroundColor: Colors.white,
                      disabledBackgroundColor: Hz.danger.withValues(
                        alpha: 0.4,
                      ),
                      disabledForegroundColor: Colors.white,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(16),
                      ),
                      textStyle: const TextStyle(
                        fontFamily: 'PlusJakartaSans',
                        fontSize: 17,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    onPressed: _understood
                        ? () => Navigator.pop(context, true)
                        : null,
                    child: Text(homiziText(context, 'Delete my account')),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
