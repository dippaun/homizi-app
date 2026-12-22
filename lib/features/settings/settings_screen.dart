import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:homizi/core/brand/homizi_mark.dart';
import 'package:homizi/core/config/app_config_provider.dart';
import 'package:homizi/core/l10n/locale_controller.dart';
import 'package:homizi/core/l10n/translate.dart';
import 'package:homizi/core/layout/homizi_frame.dart';
import 'package:homizi/core/routing/route_paths.dart';
import 'package:homizi/core/storage/device_string_store.dart';
import 'package:homizi/features/account/delete_account_flow.dart';
import 'package:homizi/features/account/live_account_sync.dart';
import 'package:homizi/features/analytics/analytics_providers.dart';
import 'package:homizi/features/moderation/moderation_providers.dart';
import 'package:homizi/features/notifications/domain/notification_preferences.dart';
import 'package:homizi/features/notifications/notification_providers.dart';
import 'package:homizi/features/personalize/personalization.dart';
import 'package:homizi/features/push/push_providers.dart';
import 'package:homizi/features/roommates/finder/finder_controller.dart';
import 'package:homizi/features/roommates/finder/roommate_finder_screen.dart';
import 'package:homizi/features/session/log_out.dart';
import 'package:homizi/features/session/session_controller.dart';
import 'package:homizi/features/session/session_state.dart';
import 'package:homizi/features/shell/min_touch.dart';
import 'package:homizi/l10n/app_localizations.dart';
import 'package:homizi/ui/design/hz.dart';
import 'package:homizi/ui/kit/kit.dart';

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
  var _matchAlerts = true;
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
    final config = ref.watch(appConfigProvider);
    final session = ref.watch(sessionProvider);
    final locale = ref.watch(localeProvider);
    final copy = AppLocalizations.of(context);
    final staff = ref.watch(staffStatusProvider).asData?.value ?? false;
    final host =
        session.role == AccountRole.host || session.role == AccountRole.both;
    final role = switch (session.role) {
      AccountRole.tenant => 'Tenant',
      AccountRole.host => 'Host',
      AccountRole.both => 'Tenant and host',
      null => 'Not chosen',
    };
    final dark = ref.watch(personalizationProvider).theme == 'dark';
    final contact = session.contact.trim();
    final finderAsk = ref.watch(finderProvider).ask;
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
                      style: Hz.serif.copyWith(fontSize: 30, height: 1.1),
                    ),
                  ],
                ),
                const HzSectionLabel('Account'),
                HzCardList(
                  children: [
                    HzRow(
                      rowKey: const Key('open-profile-hub'),
                      art: 'step_photo',
                      title: 'Profile',
                      subtitle: 'Name and photo, activity and language',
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
                    HzRow(
                      art: 'role_home',
                      title: 'Role',
                      subtitle: role,
                      onTap: () => context.push(RoutePaths.profileRole),
                    ),
                    HzRow(
                      rowKey: const Key('open-verify'),
                      art: 'scene_verified',
                      title: 'Verify identity',
                      subtitle: 'A blue tick that owners trust',
                      onTap: () => context.push(RoutePaths.verifyIdentity),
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
                    HzRow(
                      art: 'visit_yes',
                      title: 'Alerts on this phone',
                      subtitle: ref.watch(pushGatewayProvider).configured
                          ? 'Match, chat and visit alerts'
                          : 'Your inbox still shows every alert',
                      trailing: HzSwitch(
                        value: _matchAlerts,
                        onChanged: (value) {
                          setState(() => _matchAlerts = value);
                          unawaited(
                            ref.read(pushGatewayProvider).setEnabled(value),
                          );
                        },
                      ),
                    ),
                    HzRow(
                      art: 'scene_chat',
                      title: 'Notifications',
                      subtitle: 'Matches, messages and visits',
                      onTap: () => context.push(RoutePaths.notifications),
                    ),
                  ],
                ),
                const HzSectionLabel('Your homes'),
                HzCardList(
                  children: [
                    HzRow(
                      rowKey: const Key('settings-find-home'),
                      art: 'step_areas',
                      title: 'Find a home',
                      onTap: () => context.go(RoutePaths.explore),
                    ),
                    HzRow(
                      rowKey: const Key('settings-list-home'),
                      art: 'role_owner',
                      title: 'List your home',
                      subtitle: 'Free, zero brokerage',
                      onTap: () => context.push(RoutePaths.listStart),
                    ),
                    if (host) ...[
                      HzRow(
                        rowKey: const Key('owner-dashboard-entry'),
                        art: 'bhk_3',
                        title: 'My listings',
                        subtitle: 'Drafts, live homes and rented ones',
                        onTap: () => context.push(RoutePaths.ownerDashboard),
                      ),
                      HzRow(
                        rowKey: const Key('for-owners-entry'),
                        art: 'paid_owner',
                        title: 'For owners',
                        onTap: () => context.push(RoutePaths.forOwners),
                      ),
                    ],
                    HzRow(
                      rowKey: const Key('settings-swipe'),
                      art: 'who_couple',
                      title: 'Swipe to match',
                      onTap: () => context.push(RoutePaths.matchSwipe),
                    ),
                    HzRow(
                      rowKey: const Key('settings-matches'),
                      art: 'glass_flatmates',
                      title: 'Matches',
                      onTap: () => context.go(RoutePaths.matches),
                    ),
                    HzRow(
                      rowKey: const Key('settings-saved'),
                      art: 'home_flat',
                      title: 'Saved',
                      onTap: () => context.go(RoutePaths.saved),
                    ),
                  ],
                ),
                const HzSectionLabel('App'),
                HzCardList(
                  children: [
                    HzRow(
                      art: 'lang_english',
                      title: copy?.languageTitle ?? 'Language',
                      trailing: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          _LanguageChip(
                            label: copy?.languageEnglish ?? 'English',
                            selected: locale.languageCode == 'en',
                            onTap: () =>
                                ref.read(localeProvider.notifier).setCode('en'),
                          ),
                          const SizedBox(width: 6),
                          _LanguageChip(
                            label: copy?.languageHindi ?? 'Hindi',
                            selected: locale.languageCode == 'hi',
                            onTap: () =>
                                ref.read(localeProvider.notifier).setCode('hi'),
                          ),
                        ],
                      ),
                    ),
                    HzRow(
                      art: 'sleep_night',
                      title: 'Dark mode',
                      trailing: HzSwitch(
                        value: dark,
                        onChanged: (value) => ref
                            .read(personalizationProvider.notifier)
                            .setTheme(value ? 'dark' : 'light'),
                      ),
                    ),
                    if (finderAsk.postAsked)
                      HzRow(
                        art: 'home_flatmate',
                        title: 'Post as a roommate finder',
                        subtitle: 'Others can see you in Find Roomie',
                        trailing: HzSwitch(
                          key: const Key('settings-roommate-post'),
                          value: finderAsk.profilePosted,
                          onChanged: (value) {
                            unawaited(
                              writeDeviceString(
                                roommatePostChoiceKey,
                                value ? 'allow' : 'decline',
                              ),
                            );
                            final ask = finderAsk.copyWith(
                              profilePosted: value,
                              postAsked: true,
                            );
                            ref.read(finderProvider.notifier).saveAsk(ask);
                            unawaited(
                              LiveAccountSync.roommateBrief(ask.toJson()),
                            );
                          },
                        ),
                      ),
                    HzRow(
                      art: 'step_rules',
                      title: 'Product analytics',
                      subtitle: 'Counts only, never your name or number',
                      trailing: HzSwitch(
                        key: const Key('analytics-sharing'),
                        value: !ref.watch(analyticsOptOutProvider),
                        onChanged: (value) => ref
                            .read(analyticsOptOutProvider.notifier)
                            .setOptedOut(!value),
                      ),
                    ),
                  ],
                ),
                const HzSectionLabel('Money and papers'),
                HzCardList(
                  children: [
                    HzRow(
                      rowKey: const Key('open-payments'),
                      art: 'paid_tenant',
                      title: 'Payments',
                      subtitle: 'Plans, receipts and history',
                      onTap: () => context.push(RoutePaths.payments),
                    ),
                    HzRow(
                      art: 'step_rules',
                      title: 'Rent agreement',
                      onTap: () => context.push(RoutePaths.agreements),
                    ),
                    HzRow(
                      rowKey: const Key('open-tools'),
                      art: 'paid_both',
                      title: 'Tools',
                      subtitle: 'Receipts, split, checklist and deposit',
                      onTap: () => context.push(RoutePaths.tools),
                    ),
                    HzRow(
                      rowKey: const Key('settings-services'),
                      art: 'clean_help',
                      title: 'Home services',
                      subtitle: 'Packers, cleaning and repairs',
                      onTap: () => context.push(RoutePaths.services),
                    ),
                  ],
                ),
                const HzSectionLabel('Help and legal'),
                HzCardList(
                  children: [
                    HzRow(
                      rowKey: const Key('settings-help'),
                      art: 'scene_verified',
                      title: 'Help',
                      subtitle: 'Support and safety',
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
                    HzRow(
                      art: 'scene_chat',
                      title: 'Support',
                      onTap: () => context.push(RoutePaths.support),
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
                      const SizedBox(height: 2),
                      Text(
                        '${config.environment.name} · '
                        '${session.policyVersion ?? 'policy not accepted'}',
                        style: const TextStyle(
                          fontSize: 12,
                          color: Color(0xFF9AA1AD),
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

class _LanguageChip extends StatelessWidget {
  const _LanguageChip({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: selected ? Hz.ink : Colors.white,
      shape: StadiumBorder(
        side: BorderSide(color: selected ? Hz.ink : Hz.line),
      ),
      child: InkWell(
        customBorder: const StadiumBorder(),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          child: Text(
            homiziText(context, label),
            style: TextStyle(
              fontFamily: 'Inter',
              fontSize: 13,
              fontWeight: FontWeight.w600,
              color: selected ? Colors.white : Hz.ink,
            ),
          ),
        ),
      ),
    );
  }
}
