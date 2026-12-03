import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:homizi/core/config/app_config_provider.dart';
import 'package:homizi/core/l10n/locale_controller.dart';
import 'package:homizi/core/l10n/translate.dart';
import 'package:homizi/core/layout/homizi_frame.dart';
import 'package:homizi/core/routing/route_paths.dart';
import 'package:homizi/core/storage/device_string_store.dart';
import 'package:homizi/core/theme/homizi_colors.dart';
import 'package:homizi/features/account/account_gateway.dart';
import 'package:homizi/features/account/account_providers.dart';
import 'package:homizi/features/account/live_account_sync.dart';
import 'package:homizi/features/analytics/analytics_providers.dart';
import 'package:homizi/features/demo/demo_success.dart';
import 'package:homizi/features/moderation/moderation_providers.dart';
import 'package:homizi/features/personalize/personalization.dart';
import 'package:homizi/features/push/push_providers.dart';
import 'package:homizi/features/roommates/finder/finder_controller.dart';
import 'package:homizi/features/roommates/finder/roommate_finder_screen.dart';
import 'package:homizi/features/session/log_out.dart';
import 'package:homizi/features/session/session_controller.dart';
import 'package:homizi/features/session/session_state.dart';
import 'package:homizi/features/shell/min_touch.dart';
import 'package:homizi/l10n/app_localizations.dart';
import 'package:homizi/ui/kit/kit.dart';

class SettingsScreen extends ConsumerStatefulWidget {
  const SettingsScreen({super.key});

  @override
  ConsumerState<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends ConsumerState<SettingsScreen> {
  var _deleting = false;
  var _matchAlerts = true;

  Future<void> _deleteAccount() async {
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
    if (accepted != true || !mounted) {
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
    setState(() => _deleting = true);
    try {
      final message = await ref.read(accountGatewayProvider).deleteAccount();
      if (!mounted) {
        return;
      }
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
      ref.read(sessionProvider.notifier).completeAccountDeletion();
    } on AccountFailure catch (error) {
      if (!mounted) {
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
      if (mounted) {
        setState(() => _deleting = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final config = ref.watch(appConfigProvider);
    final session = ref.watch(sessionProvider);
    final locale = ref.watch(localeProvider);
    final copy = AppLocalizations.of(context);
    final staff = ref.watch(staffStatusProvider).asData?.value ?? false;
    final role = switch (session.role) {
      AccountRole.tenant => 'Tenant',
      AccountRole.host => 'Host',
      AccountRole.both => 'Tenant and host',
      null => 'Not chosen',
    };
    final dark = ref.watch(personalizationProvider).theme == 'dark';
    return MinTouchScope(
      child: HandoffScaffold(
        bar: HandoffBar(
          title: homiziText(context, 'Settings'),
          onBack: () => handoffLeave(context),
        ),
        body: ColoredBox(
          color: HomiziColors.soft,
          child: HomiziFrame(
            child: Theme(
              data: Theme.of(context).copyWith(
                listTileTheme: const ListTileThemeData(
                  tileColor: HomiziColors.white,
                  iconColor: HomiziColors.ink,
                  textColor: HomiziColors.ink,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.all(Radius.circular(16)),
                    side: BorderSide(color: HomiziColors.line),
                  ),
                ),
              ),
              child: ListView(
                padding: const EdgeInsets.fromLTRB(16, 4, 16, 28),
                children: [
                  const _SettingsHeading('ACCOUNT'),
                  if (session.contact.trim().isNotEmpty)
                    ListTile(
                      leading: const IconTile(
                        icon: Icons.badge_outlined,
                        meaning: IconTileMeaning.people,
                        label: 'Signed in as',
                      ),
                      title: Text(homiziText(context, 'Signed in as')),
                      subtitle: Text(
                        homiziText(context, session.contact.trim()),
                      ),
                    ),
                  ListTile(
                    leading: const IconTile(
                      icon: Icons.swap_horiz,
                      meaning: IconTileMeaning.people,
                      label: 'Role',
                    ),
                    title: Text(homiziText(context, 'Role')),
                    subtitle: Text(homiziText(context, role)),
                  ),
                  ListTile(
                    leading: const IconTile(
                      icon: Icons.person_outline,
                      meaning: IconTileMeaning.people,
                      label: 'Profile',
                    ),
                    key: const Key('open-profile-hub'),
                    title: Text(homiziText(context, 'Profile')),
                    subtitle: Text(
                      homiziText(context, 'Activity, role, and language.'),
                    ),
                    onTap: () => context.push(RoutePaths.profile),
                  ),
                  ListTile(
                    leading: const IconTile(
                      icon: Icons.home_outlined,
                      meaning: IconTileMeaning.home,
                      label: 'Tenant profile',
                    ),
                    title: Text(homiziText(context, 'Tenant profile')),
                    onTap: () => context.push(RoutePaths.tenantProfile),
                  ),
                  ListTile(
                    leading: const IconTile(
                      icon: Icons.apartment_outlined,
                      meaning: IconTileMeaning.home,
                      label: 'Host profile',
                    ),
                    title: Text(homiziText(context, 'Host profile')),
                    onTap: () => context.push(RoutePaths.hostProfile),
                  ),
                  ListTile(
                    leading: const IconTile(
                      icon: Icons.star_outline,
                      meaning: IconTileMeaning.alerts,
                      label: 'Your requirement',
                    ),
                    title: Text(homiziText(context, 'Your requirement')),
                    onTap: () => context.push(RoutePaths.personalize),
                  ),
                  ListTile(
                    leading: const IconTile(
                      icon: Icons.search,
                      meaning: IconTileMeaning.location,
                      label: 'Find a home',
                    ),
                    key: const Key('settings-find-home'),
                    title: Text(homiziText(context, 'Find a home')),
                    onTap: () => context.go(RoutePaths.explore),
                  ),
                  ListTile(
                    leading: const IconTile(
                      icon: Icons.add_home_outlined,
                      meaning: IconTileMeaning.home,
                      label: 'List your home',
                    ),
                    key: const Key('settings-list-home'),
                    title: Text(homiziText(context, 'List your home')),
                    onTap: () => context.push(RoutePaths.listStart),
                  ),
                  if (session.role == AccountRole.host ||
                      session.role == AccountRole.both) ...[
                    ListTile(
                      leading: const IconTile(
                        icon: Icons.domain_outlined,
                        meaning: IconTileMeaning.home,
                        label: 'For owners',
                      ),
                      key: const Key('for-owners-entry'),
                      title: Text(homiziText(context, 'For owners')),
                      subtitle: Text(
                        homiziText(
                          context,
                          'List your home free. Zero brokerage.',
                        ),
                      ),
                      onTap: () => context.push(RoutePaths.forOwners),
                    ),
                    ListTile(
                      leading: const IconTile(
                        icon: Icons.list_alt,
                        meaning: IconTileMeaning.home,
                        label: 'My listings',
                      ),
                      key: const Key('owner-dashboard-entry'),
                      title: Text(homiziText(context, 'My listings')),
                      subtitle: Text(
                        homiziText(
                          context,
                          'Drafts, live homes, pauses, and rented listings.',
                        ),
                      ),
                      onTap: () => context.push(RoutePaths.ownerDashboard),
                    ),
                  ],
                  ListTile(
                    leading: const IconTile(
                      icon: Icons.add_box_outlined,
                      meaning: IconTileMeaning.home,
                      label: 'Create a listing',
                    ),
                    title: Text(homiziText(context, 'Create a listing')),
                    onTap: () => context.push(RoutePaths.listStart),
                  ),
                  ListTile(
                    leading: const IconTile(
                      icon: Icons.favorite_border,
                      meaning: IconTileMeaning.likes,
                      label: 'Swipe to match',
                    ),
                    key: const Key('settings-swipe'),
                    title: Text(homiziText(context, 'Swipe to match')),
                    onTap: () => context.push(RoutePaths.matchSwipe),
                  ),
                  ListTile(
                    leading: const IconTile(
                      icon: Icons.favorite,
                      meaning: IconTileMeaning.likes,
                      label: 'Matches',
                    ),
                    key: const Key('settings-matches'),
                    title: Text(homiziText(context, 'Matches')),
                    onTap: () => context.go(RoutePaths.matches),
                  ),
                  ListTile(
                    leading: const IconTile(
                      icon: Icons.bookmark_border,
                      meaning: IconTileMeaning.likes,
                      label: 'Saved',
                    ),
                    key: const Key('settings-saved'),
                    title: Text(homiziText(context, 'Saved')),
                    onTap: () => context.go(RoutePaths.saved),
                  ),
                  ListTile(
                    leading: const IconTile(
                      icon: Icons.language,
                      meaning: IconTileMeaning.chat,
                      label: 'Language',
                    ),
                    title: Text(
                      homiziText(context, copy?.languageTitle ?? 'Language'),
                    ),
                    subtitle: Text(
                      homiziText(
                        context,
                        copy?.languageHint ??
                            'English and Hindi cover the buttons, help, and messages in this app. Demo home titles follow the same language.',
                      ),
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
                    child: OptionGrid(
                      children: [
                        OptionTile(
                          label: homiziText(
                            context,
                            copy?.languageEnglish ?? 'English',
                          ),
                          icon: RealLifeIcons.language,
                          selected: locale.languageCode == 'en',
                          onTap: () =>
                              ref.read(localeProvider.notifier).setCode('en'),
                        ),
                        OptionTile(
                          label: homiziText(
                            context,
                            copy?.languageHindi ?? 'Hindi',
                          ),
                          icon: RealLifeIcons.language,
                          selected: locale.languageCode == 'hi',
                          onTap: () =>
                              ref.read(localeProvider.notifier).setCode('hi'),
                        ),
                      ],
                    ),
                  ),
                  ListTile(
                    leading: const IconTile(
                      icon: Icons.dark_mode_outlined,
                      meaning: IconTileMeaning.alerts,
                      label: 'Appearance',
                    ),
                    title: Text(homiziText(context, 'Appearance')),
                    subtitle: Text(
                      homiziText(context, 'Light or dark, on this device.'),
                    ),
                  ),
                  SwitchListTile(
                    secondary: const IconTile(
                      icon: Icons.dark_mode_outlined,
                      meaning: IconTileMeaning.alerts,
                      label: 'Dark mode',
                    ),
                    title: Text(homiziText(context, 'Dark mode')),
                    subtitle: Text(
                      homiziText(context, 'Light or dark, on this device.'),
                    ),
                    value: dark,
                    onChanged: (value) => ref
                        .read(personalizationProvider.notifier)
                        .setTheme(value ? 'dark' : 'light'),
                  ),
                  Padding(
                    key: const Key('settings-appearance'),
                    padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
                    child: OptionGrid(
                      children: [
                        OptionTile(
                          label: homiziText(context, 'Light'),
                          icon: Icons.light_mode_outlined,
                          selected:
                              ref.watch(personalizationProvider).theme !=
                              'dark',
                          onTap: () => ref
                              .read(personalizationProvider.notifier)
                              .setTheme('light'),
                        ),
                        OptionTile(
                          label: homiziText(context, 'Dark'),
                          icon: Icons.dark_mode_outlined,
                          selected:
                              ref.watch(personalizationProvider).theme ==
                              'dark',
                          onTap: () => ref
                              .read(personalizationProvider.notifier)
                              .setTheme('dark'),
                        ),
                      ],
                    ),
                  ),
                  ListTile(
                    leading: const IconTile(
                      icon: Icons.delete_outline,
                      meaning: IconTileMeaning.alerts,
                      label: 'Delete account',
                    ),
                    key: const Key('delete-account'),
                    title: Text(homiziText(context, 'Delete account')),
                    subtitle: Text(
                      homiziText(
                        context,
                        'Removes listing photos, calls delete_own_account, then signs out. Production backups are not included.',
                      ),
                    ),
                    enabled: !_deleting,
                    onTap: _deleting ? null : () => unawaited(_deleteAccount()),
                  ),
                  const _SettingsHeading('PRIVACY'),
                  ListTile(
                    leading: const IconTile(
                      icon: Icons.verified_outlined,
                      meaning: IconTileMeaning.safety,
                      label: 'Verify identity',
                    ),
                    key: const Key('open-verify'),
                    title: Text(homiziText(context, 'Verify identity')),
                    onTap: () => context.push(RoutePaths.verifyIdentity),
                  ),
                  const _SettingsHeading('APP'),
                  ListTile(
                    leading: const IconTile(
                      icon: Icons.notifications_outlined,
                      meaning: IconTileMeaning.alerts,
                      label: 'Notifications',
                    ),
                    title: Text(homiziText(context, 'Notifications')),
                    subtitle: Text(
                      homiziText(
                        context,
                        'Matches, messages, and visits. No phone, email, or street address.',
                      ),
                    ),
                    onTap: () => context.push(RoutePaths.notifications),
                  ),
                  SwitchListTile(
                    secondary: const IconTile(
                      icon: Icons.notifications_active_outlined,
                      meaning: IconTileMeaning.alerts,
                      label: 'Match alerts on this device',
                    ),
                    title: Text(
                      homiziText(context, 'Match alerts on this device'),
                    ),
                    subtitle: Text(
                      homiziText(
                        context,
                        ref.watch(pushGatewayProvider).configured
                            ? 'Match, chat, and visit alerts on this device.'
                            : 'Push stays off until a Firebase project is compiled into this build. The in-app inbox still works.',
                      ),
                    ),
                    value: _matchAlerts,
                    onChanged: (value) {
                      setState(() => _matchAlerts = value);
                      unawaited(
                        ref.read(pushGatewayProvider).setEnabled(value),
                      );
                    },
                  ),
                  const _SettingsHeading('PRIVACY'),
                  if (ref.watch(finderProvider).ask.postAsked)
                    SwitchListTile(
                      secondary: const IconTile(
                        icon: Icons.groups_outlined,
                        meaning: IconTileMeaning.people,
                        label: 'Post as a roommate finder',
                      ),
                      key: const Key('settings-roommate-post'),
                      title: Text(
                        homiziText(context, 'Post as a roommate finder'),
                      ),
                      subtitle: Text(
                        homiziText(
                          context,
                          'Other people can see your profile in Find Roomie. Turn this off to stay hidden.',
                        ),
                      ),
                      value: ref.watch(finderProvider).ask.profilePosted,
                      onChanged: (value) {
                        unawaited(
                          writeDeviceString(
                            roommatePostChoiceKey,
                            value ? 'allow' : 'decline',
                          ),
                        );
                        final ask = ref
                            .read(finderProvider)
                            .ask
                            .copyWith(profilePosted: value, postAsked: true);
                        ref.read(finderProvider.notifier).saveAsk(ask);
                        unawaited(LiveAccountSync.roommateBrief(ask.toJson()));
                      },
                    ),
                  const _SettingsHeading('PRIVACY'),
                  SwitchListTile(
                    secondary: const IconTile(
                      icon: Icons.insights_outlined,
                      meaning: IconTileMeaning.chat,
                      label: 'Product analytics',
                    ),
                    key: const Key('analytics-sharing'),
                    title: Text(homiziText(context, 'Product analytics')),
                    subtitle: Text(
                      homiziText(
                        context,
                        'Counts of screens and actions stay in this database. Phone numbers, email addresses, and names are not included. Turn this off to stop new events.',
                      ),
                    ),
                    value: !ref.watch(analyticsOptOutProvider),
                    onChanged: (value) => ref
                        .read(analyticsOptOutProvider.notifier)
                        .setOptedOut(!value),
                  ),
                  ListTile(
                    leading: const IconTile(
                      icon: Icons.health_and_safety_outlined,
                      meaning: IconTileMeaning.safety,
                      label: 'Help and safety',
                    ),
                    title: Text(homiziText(context, 'Help and safety')),
                    onTap: () => context.push(RoutePaths.help),
                  ),
                  const _SettingsHeading('ACCOUNT'),
                  ListTile(
                    leading: const IconTile(
                      icon: Icons.payments_outlined,
                      meaning: IconTileMeaning.money,
                      label: 'Pay rent (test mode)',
                    ),
                    key: const Key('open-payments'),
                    title: Text(homiziText(context, 'Pay rent (test mode)')),
                    onTap: () => context.push(RoutePaths.payments),
                  ),
                  ListTile(
                    leading: const IconTile(
                      icon: Icons.description_outlined,
                      meaning: IconTileMeaning.chat,
                      label: 'Rent agreement',
                    ),
                    title: Text(homiziText(context, 'Rent agreement')),
                    onTap: () => context.push(RoutePaths.agreements),
                  ),
                  const _SettingsHeading('ACCOUNT'),
                  ListTile(
                    leading: const IconTile(
                      icon: Icons.help_outline,
                      meaning: IconTileMeaning.safety,
                      label: 'Help',
                    ),
                    key: const Key('settings-help'),
                    title: Text(homiziText(context, 'Help')),
                    onTap: () => context.push(RoutePaths.help),
                  ),
                  ListTile(
                    leading: const IconTile(
                      icon: Icons.lock_outline,
                      meaning: IconTileMeaning.safety,
                      label: 'Privacy',
                    ),
                    title: Text(homiziText(context, 'Privacy')),
                    onTap: () => context.push(RoutePaths.privacy),
                  ),
                  ListTile(
                    leading: const IconTile(
                      icon: Icons.gavel,
                      meaning: IconTileMeaning.chat,
                      label: 'Terms',
                    ),
                    title: Text(homiziText(context, 'Terms')),
                    onTap: () => context.push(RoutePaths.terms),
                  ),
                  ListTile(
                    leading: const IconTile(
                      icon: Icons.support_agent_outlined,
                      meaning: IconTileMeaning.people,
                      label: 'Support',
                    ),
                    title: Text(homiziText(context, 'Support')),
                    onTap: () => context.push(RoutePaths.support),
                  ),
                  const _SettingsHeading('ACCOUNT'),
                  HandoffRow(
                    title: homiziText(context, 'Sign out'),
                    leading: const IconTile(
                      icon: Icons.logout,
                      meaning: IconTileMeaning.people,
                      label: 'Sign out',
                    ),
                    onTap: () => unawaited(confirmLogOut(context, ref)),
                  ),
                  ListTile(
                    leading: const IconTile(
                      icon: Icons.dns_outlined,
                      meaning: IconTileMeaning.location,
                      label: 'Environment',
                    ),
                    title: Text(homiziText(context, 'Environment')),
                    subtitle: Text(
                      homiziText(
                        context,
                        '${config.environment.name} · ${config.connectsToSupabase ? 'Supabase configured' : 'demo mode, no project connected'}',
                      ),
                    ),
                  ),
                  ListTile(
                    leading: const IconTile(
                      icon: Icons.policy_outlined,
                      meaning: IconTileMeaning.safety,
                      label: 'Policy version',
                    ),
                    title: Text(homiziText(context, 'Policy version')),
                    subtitle: Text(
                      homiziText(
                        context,
                        session.policyVersion ?? 'Not accepted',
                      ),
                    ),
                  ),
                  ListTile(
                    leading: const IconTile(
                      icon: Icons.handyman_outlined,
                      meaning: IconTileMeaning.home,
                      label: 'Tools',
                    ),
                    key: const Key('open-tools'),
                    title: Text(homiziText(context, 'Tools')),
                    subtitle: Text(
                      homiziText(
                        context,
                        'Receipts, agreement draft, split, checklist, and deposit.',
                      ),
                    ),
                    onTap: () => context.push(RoutePaths.tools),
                  ),
                  ListTile(
                    leading: const IconTile(
                      icon: Icons.home_repair_service_outlined,
                      meaning: IconTileMeaning.home,
                      label: 'Home services',
                    ),
                    key: const Key('settings-services'),
                    title: Text(homiziText(context, 'Home services')),
                    subtitle: Text(
                      homiziText(
                        context,
                        'Packers, cleaning, repairs. A HOMIZI partner contacts you.',
                      ),
                    ),
                    onTap: () => context.push(RoutePaths.services),
                  ),
                  if (staff)
                    ListTile(
                      leading: const IconTile(
                        icon: Icons.flag_outlined,
                        meaning: IconTileMeaning.alerts,
                        label: 'Review reports',
                      ),
                      key: const Key('open-moderation'),
                      title: Text(homiziText(context, 'Review reports')),
                      subtitle: Text(
                        homiziText(
                          context,
                          'Staff accounts can hide a listing or suspend an account. No phone number or email is shown.',
                        ),
                      ),
                      onTap: () => context.push(RoutePaths.moderation),
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _SettingsHeading extends StatelessWidget {
  const _SettingsHeading(this.title);

  final String title;

  @override
  Widget build(BuildContext context) {
    return HandoffHeading(homiziText(context, title).toUpperCase());
  }
}
