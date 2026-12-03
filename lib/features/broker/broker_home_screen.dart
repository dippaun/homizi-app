import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:homizi/core/l10n/translate.dart';
import 'package:homizi/core/routing/route_paths.dart';
import 'package:homizi/core/theme/homizi_colors.dart';
import 'package:homizi/features/broker/broker_auth.dart';
import 'package:homizi/features/broker/broker_links.dart';
import 'package:homizi/features/broker/broker_profile.dart';
import 'package:homizi/features/broker/broker_providers.dart';
import 'package:homizi/features/owner/owner_dashboard_screen.dart';
import 'package:homizi/features/roles/role_switch_bar.dart';
import 'package:homizi/features/session/session_controller.dart';
import 'package:homizi/features/session/session_state.dart';
import 'package:homizi/ui/kit/kit.dart';

class BrokerHomeScreen extends ConsumerStatefulWidget {
  const BrokerHomeScreen({super.key});

  @override
  ConsumerState<BrokerHomeScreen> createState() => _BrokerHomeScreenState();
}

class _BrokerHomeScreenState extends ConsumerState<BrokerHomeScreen> {
  BrokerProfileDraft? _profile;
  var _loaded = false;

  @override
  void initState() {
    super.initState();
    unawaited(_load());
  }

  Future<void> _load() async {
    try {
      final loaded = await ref.read(brokerGatewayProvider).load();
      if (!mounted) {
        return;
      }
      setState(() {
        _profile = loaded;
        _loaded = true;
      });
    } on BrokerFailure {
      if (!mounted) {
        return;
      }
      setState(() => _loaded = true);
    }
  }

  void _createProfile() {
    final phase = ref.read(sessionProvider).phase;
    final router = GoRouter.of(context);
    if (phase == SessionPhase.ready || phase == SessionPhase.needsRole) {
      router.push(RoutePaths.brokerRegister);
      return;
    }
    router.go(brokerProfileSignInLocation());
  }

  @override
  Widget build(BuildContext context) {
    reloadWhenUserChanges(ref, () => unawaited(_load()));
    final profile = _profile;
    final name = profile?.fullName.trim() ?? '';
    final saved = _loaded && name.isNotEmpty;
    final agency = profile?.agencyName.trim() ?? '';
    final areas = [
      ...?profile?.localities.where((item) => item.trim().isNotEmpty),
      ...?profile?.cities.where((item) => item.trim().isNotEmpty),
    ];
    final years = profile?.yearsExperience ?? 0;
    final subtitle = [
      if (agency.isNotEmpty) agency,
      if (areas.isNotEmpty) areas.join(', '),
      if (years > 0) '$years years',
    ].join(' · ');
    final listings = ref.watch(ownerListingsProvider);
    return HandoffScaffold(
      scaffoldKey: const Key('broker-home-screen'),
      bar: HandoffBar(
        title: saved ? name : 'Your broker desk',
        subtitle: subtitle.isEmpty ? null : subtitle,
        titleSize: 18,
        backgroundColor: HomiziColors.soft,
        showDivider: false,
        leading: const SizedBox(width: 8),
        trailing: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            IconButton(
              key: const Key('broker-open-notifications'),
              tooltip: homiziText(context, 'Notifications'),
              onPressed: () => context.push(RoutePaths.notifications),
              icon: const Icon(Icons.notifications_outlined),
            ),
            IconButton(
              key: const Key('broker-open-settings'),
              tooltip: homiziText(context, 'Settings'),
              onPressed: () => context.push(RoutePaths.settings),
              icon: const Icon(Icons.settings_outlined),
            ),
            PopupMenuButton<BrokerLink>(
              key: const Key('broker-menu'),
              tooltip: homiziText(context, 'Menu'),
              onSelected: (link) => openBrokerLink(context, link),
              itemBuilder: (context) => [
                for (final link in brokerLinks)
                  PopupMenuItem<BrokerLink>(
                    key: Key('broker-menu-${link.tileKey}'),
                    value: link,
                    child: Text(homiziText(context, link.label)),
                  ),
              ],
            ),
          ],
        ),
      ),
      body: HandoffPage(
        children: [
          const RoleSwitchBar(),
          Text(
            homiziText(context, saved ? 'Hello, $name' : 'Your broker desk'),
            key: const Key('broker-home-title'),
            style: handoffHeadline.copyWith(fontSize: 22),
          ),
          listings.maybeWhen(
            data: (rows) => Row(
              children: [
                Expanded(
                  child: HandoffStat(
                    value: '${rows.length}',
                    label: 'Listings',
                    meaning: IconTileMeaning.home,
                    icon: Icons.home_work_outlined,
                  ),
                ),
              ],
            ),
            orElse: () => const SizedBox.shrink(),
          ),
          if (_loaded && !saved)
            HandoffCta(
              buttonKey: const Key('broker-home-create-profile'),
              label: 'Create profile',
              onPressed: _createProfile,
            ),
          HandoffRowGroup(
            children: [
              for (var i = 0; i < brokerLinks.length; i++)
                HandoffRow(
                  rowKey: Key(brokerLinks[i].tileKey),
                  title: brokerLinks[i].label,
                  leading: IconTile(
                    icon: brokerLinks[i].icon,
                    meaning: iconMeaning(brokerLinks[i].icon),
                    label: brokerLinks[i].label,
                  ),
                  divider: i != brokerLinks.length - 1,
                  trailing: const Icon(
                    Icons.chevron_right,
                    color: HomiziColors.muted,
                  ),
                  onTap: () => openBrokerLink(context, brokerLinks[i]),
                ),
            ],
          ),
        ],
      ),
    );
  }
}
