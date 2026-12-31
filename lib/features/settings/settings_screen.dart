import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:homizi/core/brand/homizi_mark.dart';
import 'package:homizi/core/l10n/translate.dart';
import 'package:homizi/core/layout/homizi_frame.dart';
import 'package:homizi/core/routing/route_paths.dart';
import 'package:homizi/features/account/delete_account_flow.dart';
import 'package:homizi/features/moderation/moderation_providers.dart';
import 'package:homizi/features/notifications/domain/notification_preferences.dart';
import 'package:homizi/features/notifications/notification_providers.dart';
import 'package:homizi/features/session/log_out.dart';
import 'package:homizi/features/session/session_controller.dart';
import 'package:homizi/features/shell/min_touch.dart';
import 'package:homizi/ui/design/hz.dart';
import 'package:homizi/ui/kit/kit.dart';

/// The app version shown under the logo, as pubspec.yaml. Builds can pass
/// `--dart-define=APP_VERSION=x.y.z`.
const appVersion = String.fromEnvironment(
  'APP_VERSION',
  defaultValue: '1.0.0',
);

class SettingsScreen extends ConsumerStatefulWidget {
  const SettingsScreen({super.key});

  @override
  ConsumerState<SettingsScreen> createState() => _SettingsScreenState();
}

/// The phone number or email the account signs in with, middle hidden.
String maskedContact(String contact) {
  final value = contact.trim();
  final digits = value.replaceAll(RegExp(r'\D'), '');
  if (!value.contains('@') && digits.length >= 10) {
    final local = digits.substring(digits.length - 10);
    return '+91 ${local.substring(0, 5)} ••${local.substring(7)}';
  }
  final at = value.indexOf('@');
  if (at > 2) {
    return '${value.substring(0, 2)}••${value.substring(at)}';
  }
  return value;
}

class _SettingsScreenState extends ConsumerState<SettingsScreen> {
  var _deleting = false;
  NotificationPreferences _prefs = NotificationPreferences.standard;

  @override
  void initState() {
    super.initState();
    unawaited(_loadPrefs());
  }

  Future<void> _loadPrefs() async {
    try {
      final prefs = await ref
          .read(notificationGatewayProvider)
          .loadPreferences();
      if (mounted) {
        setState(() => _prefs = prefs);
      }
    } on Object {
      // Keep the defaults; the switches still save.
    }
  }

  Future<void> _savePrefs(NotificationPreferences next) async {
    final before = _prefs;
    setState(() => _prefs = next);
    try {
      final saved = await ref
          .read(notificationGatewayProvider)
          .savePreferences(next);
      if (mounted) {
        setState(() => _prefs = saved);
      }
    } on Object {
      if (!mounted) {
        return;
      }
      setState(() => _prefs = before);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(homiziText(context, 'That did not save. Try again.')),
        ),
      );
    }
  }

  Future<void> _deleteAccount() async {
    await confirmAndDeleteAccount(
      context,
      ref,
      onWorking: (working) {
        if (mounted) {
          setState(() => _deleting = working);
        }
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final session = ref.watch(sessionProvider);
    final staff = ref.watch(staffStatusProvider).asData?.value ?? false;
    final contact = session.contact.trim();
    return MinTouchScope(
      child: Scaffold(
        key: const Key('settings-screen'),
        backgroundColor: Colors.white,
        body: SafeArea(
          bottom: false,
          child: HomiziFrame(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(20, 12, 20, 40),
              children: [
                Row(
                  children: [
                    HzBackButton(onPressed: () => handoffLeave(context)),
                    const SizedBox(width: 14),
                    Text(
                      homiziText(context, 'Settings'),
                      style: Hz.serif.copyWith(fontSize: 24, height: 1.1),
                    ),
                  ],
                ),
                const HzSectionLabel('Account'),
                HzCardList(
                  children: [
                    HzRow(
                      rowKey: const Key('open-profile-hub'),
                      art: 'step_photo',
                      title: 'Name and photo',
                      onTap: () => context.push(RoutePaths.profile),
                    ),
                    if (contact.isNotEmpty)
                      HzRow(
                        art: 'scene_chat',
                        title: contact.contains('@')
                            ? 'Email'
                            : 'Mobile number',
                        subtitle: maskedContact(contact),
                      ),
                  ],
                ),
                const HzSectionLabel('Alerts'),
                HzCardList(
                  children: [
                    HzRow(
                      art: 'bhk_2',
                      title: 'New homes that fit',
                      trailing: HzSwitch(
                        key: const Key('settings-alert-homes'),
                        value: _prefs.listings,
                        onChanged: (value) =>
                            _savePrefs(_prefs.copyWith(listings: value)),
                      ),
                    ),
                    HzRow(
                      art: 'glass_flatmates',
                      title: 'Chat messages',
                      trailing: HzSwitch(
                        key: const Key('settings-alert-chat'),
                        value: _prefs.chat,
                        onChanged: (value) =>
                            _savePrefs(_prefs.copyWith(chat: value)),
                      ),
                    ),
                  ],
                ),
                const HzSectionLabel('Help and legal'),
                HzCardList(
                  children: [
                    HzRow(
                      rowKey: const Key('settings-help'),
                      art: 'scene_verified',
                      title: 'Support and safety',
                      onTap: () => context.push(RoutePaths.help),
                    ),
                    HzRow(
                      art: 'visit_no',
                      title: 'Privacy Policy',
                      onTap: () => context.push(RoutePaths.privacy),
                    ),
                    HzRow(
                      art: 'step_rules',
                      title: 'Terms of Use',
                      onTap: () => context.push(RoutePaths.terms),
                    ),
                    if (staff)
                      HzRow(
                        rowKey: const Key('open-moderation'),
                        art: 'scene_verified',
                        title: 'Review reports',
                        onTap: () => context.push(RoutePaths.moderation),
                      ),
                  ],
                ),
                const SizedBox(height: 22),
                HzCardList(
                  children: [
                    HzRow(
                      art: 'visit_yes',
                      title: 'Log out',
                      onTap: () => unawaited(confirmLogOut(context, ref)),
                    ),
                    HzRow(
                      rowKey: const Key('delete-account'),
                      leading: Container(
                        width: 44,
                        height: 44,
                        decoration: BoxDecoration(
                          color: Hz.dangerWash,
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: const Icon(
                          Icons.delete_outline_rounded,
                          color: Hz.danger,
                        ),
                      ),
                      title: 'Delete account',
                      titleColor: Hz.danger,
                      onTap: _deleting
                          ? null
                          : () => unawaited(_deleteAccount()),
                    ),
                  ],
                ),
                const SizedBox(height: 28),
                Center(
                  child: Column(
                    children: [
                      const HomiziMark(size: 40),
                      const SizedBox(height: 8),
                      Text(
                        'HOMIZI',
                        style: Hz.display.copyWith(
                          fontSize: 15,
                          letterSpacing: 2,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        homiziText(
                          context,
                          'Homes and flatmates matched to how you live.',
                        ),
                        textAlign: TextAlign.center,
                        style: const TextStyle(fontSize: 13, color: Hz.muted),
                      ),
                      const SizedBox(height: 10),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: const Color(0xFFF0EBE6),
                          borderRadius: BorderRadius.circular(999),
                        ),
                        child: const Text(
                          'Version $appVersion',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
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
        ),
      ),
    );
  }
}
