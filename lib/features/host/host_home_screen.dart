import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:homizi/core/l10n/translate.dart';
import 'package:homizi/core/routing/route_paths.dart';
import 'package:homizi/core/theme/homizi_colors.dart';
import 'package:homizi/features/host/host_navigation.dart';
import 'package:homizi/features/host/host_onboarding_store.dart';
import 'package:homizi/features/owner/owner_dashboard_screen.dart';
import 'package:homizi/features/owner/owner_models.dart';
import 'package:homizi/features/owner/owner_rules.dart';
import 'package:homizi/features/roles/role_switch_bar.dart';
import 'package:homizi/ui/kit/kit.dart';

class _Tile {
  const _Tile({
    required this.tileKey,
    required this.icon,
    required this.title,
    required this.benefit,
    required this.path,
    this.shell = false,
  });

  final String tileKey;
  final IconData icon;
  final String title;
  final String benefit;
  final String path;
  final bool shell;
}

const _tiles = <_Tile>[
  _Tile(
    tileKey: 'host-see-seekers',
    icon: Icons.groups_outlined,
    title: 'See what seekers need',
    benefit: 'Browse tenant and roommate briefs with a match %.',
    path: RoutePaths.hostSeekers,
  ),
  _Tile(
    tileKey: 'host-post-property',
    icon: Icons.add_home_outlined,
    title: 'Post your property',
    benefit: 'Open the listing wizard for a home you can rent out.',
    path: RoutePaths.postProperty,
  ),
  _Tile(
    tileKey: 'host-tile-dashboard',
    icon: Icons.dashboard_outlined,
    title: 'Owner dashboard',
    benefit: 'Views, saves, and the status of each home.',
    path: RoutePaths.ownerOverview,
  ),
  _Tile(
    tileKey: 'host-tile-listings',
    icon: Icons.home_work_outlined,
    title: 'My listings',
    benefit: 'Drafts and live homes you already posted.',
    path: RoutePaths.listings,
    shell: true,
  ),
  _Tile(
    tileKey: 'host-tile-leads',
    icon: Icons.inbox_outlined,
    title: 'Lead inbox',
    benefit: 'Interests and visit requests, with no phone number.',
    path: RoutePaths.hostLeads,
  ),
  _Tile(
    tileKey: 'host-tile-photos',
    icon: Icons.photo_library_outlined,
    title: 'Photo manager',
    benefit: 'Living room, bedroom, kitchen, and the exterior.',
    path: RoutePaths.photoManager,
  ),
  _Tile(
    tileKey: 'host-tile-visits',
    icon: Icons.event_outlined,
    title: 'Visits',
    benefit: 'Times people asked to see a home.',
    path: RoutePaths.hostVisits,
  ),
  _Tile(
    tileKey: 'host-tile-chats',
    icon: Icons.chat_bubble_outline,
    title: 'Chats',
    benefit: 'Messages with people you have matched.',
    path: RoutePaths.matches,
    shell: true,
  ),
  _Tile(
    tileKey: 'host-tile-verify',
    icon: Icons.verified_user_outlined,
    title: 'Verification status',
    benefit: 'Aadhaar and face checks, when verification is open.',
    path: RoutePaths.verifyIdentity,
  ),
  _Tile(
    tileKey: 'host-tile-profile',
    icon: Icons.person_outline,
    title: 'Profile',
    benefit: 'Your name, photo, and account settings.',
    path: RoutePaths.profile,
    shell: true,
  ),
  _Tile(
    tileKey: 'host-tile-options',
    icon: Icons.home_outlined,
    title: 'Your home',
    benefit: 'Listings, seekers, and messages.',
    path: RoutePaths.hostHome,
    shell: true,
  ),
  _Tile(
    tileKey: 'host-tile-owners',
    icon: Icons.key_outlined,
    title: 'List your home free',
    benefit: 'The three steps, with zero brokerage.',
    path: RoutePaths.forOwners,
  ),
  _Tile(
    tileKey: 'host-tile-seekers',
    icon: Icons.travel_explore_outlined,
    title: 'Seekers',
    benefit: 'People looking for a home or a flatmate.',
    path: RoutePaths.seekers,
    shell: true,
  ),
  _Tile(
    tileKey: 'host-tile-swipe',
    icon: Icons.style_outlined,
    title: 'Swipe',
    benefit: 'Review people who fit a home you listed.',
    path: RoutePaths.matchSwipe,
  ),
  _Tile(
    tileKey: 'host-tile-settings',
    icon: Icons.settings_outlined,
    title: 'Settings',
    benefit: 'Account, privacy, payments, and help.',
    path: RoutePaths.settings,
  ),
  _Tile(
    tileKey: 'host-tile-notifications',
    icon: Icons.notifications_outlined,
    title: 'Notifications',
    benefit: 'Matches, visits, and listing alerts.',
    path: RoutePaths.notifications,
  ),
  _Tile(
    tileKey: 'host-tile-help',
    icon: Icons.help_outline,
    title: 'Help',
    benefit: 'Guides for listing, visits, and safety.',
    path: RoutePaths.help,
  ),
];

String _hostGreeting(String name) {
  final hour = DateTime.now().hour;
  final hello = hour < 12
      ? 'Good morning'
      : hour < 17
      ? 'Good afternoon'
      : 'Good evening';
  final trimmed = name.trim();
  if (trimmed.length < 2) {
    return hello;
  }
  return '$hello, $trimmed';
}

class HostHomeScreen extends ConsumerWidget {
  const HostHomeScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final name = ref.watch(hostOnboardingProvider).nickname;
    final listings = ref.watch(ownerListingsProvider);
    final rows = listings.asData?.value;
    return HandoffScaffold(
      scaffoldKey: const Key('host-home-screen'),
      bar: HandoffBar(
        title: _hostGreeting(name),
        subtitle: 'Owner',
        titleSize: 21,
        backgroundColor: HomiziColors.soft,
        showDivider: false,
        trailing: HandoffIconButton(
          label: 'Notifications',
          icon: Icons.notifications_none,
          onPressed: () => context.push(RoutePaths.notifications),
        ),
      ),
      body: HandoffPage(
        children: [
          const RoleSwitchBar(),
          if (rows != null) _HostStats(rows: rows),
          _SectionHead(
            title: 'Your listings',
            action: '+ Add',
            onAction: () => context.push(RoutePaths.postProperty),
          ),
          if (rows == null)
            const SizedBox.shrink()
          else if (rows.isEmpty)
            Text(homiziText(context, 'No listings yet.'), style: handoffLabel)
          else
            HandoffRowGroup(
              children: [
                for (var i = 0; i < rows.length; i++)
                  HandoffRow(
                    title: rows[i].title.trim().isEmpty
                        ? 'Untitled home'
                        : rows[i].title.trim(),
                    subtitle: _listingLine(rows[i]),
                    divider: i != rows.length - 1,
                    trailing: HandoffPill(
                      label: ownerChipLabel(rows[i].chip),
                      tone: rows[i].chip == 'live'
                          ? HandoffTone.success
                          : rows[i].chip == 'draft'
                          ? HandoffTone.caution
                          : HandoffTone.neutral,
                    ),
                    onTap: () {
                      if (rows[i].chip == 'draft' ||
                          rows[i].status == 'draft') {
                        context.push(
                          '${RoutePaths.listingEditor}?id=${rows[i].id}',
                        );
                      } else {
                        context.push(RoutePaths.listingStats(rows[i].id));
                      }
                    },
                  ),
              ],
            ),
          const Text('More', style: handoffSectionTitle),
          _HostCard(
            tileKey: 'host-become-a-host',
            icon: Icons.home_work_outlined,
            title: 'Become a Host',
            benefit: 'Choose a category, verify, and list with responsibility.',
            onTap: () => context.push(RoutePaths.listStart),
          ),
          _HostCard(
            tileKey: 'host-create-profile',
            icon: Icons.badge_outlined,
            title: 'Create profile',
            benefit: 'Save your host profile, then come back here.',
            onTap: () => openHostProfile(context, ref),
          ),
          for (final tile in _tiles)
            _HostCard(
              tileKey: tile.tileKey,
              icon: tile.icon,
              title: tile.title,
              benefit: tile.benefit,
              onTap: () {
                if (tile.shell) {
                  context.go(tile.path);
                } else {
                  context.push(tile.path);
                }
              },
            ),
        ],
      ),
    );
  }
}

String _listingLine(OwnerListing listing) {
  final status = ownerChipLabel(listing.chip);
  return '$status · ${listing.views} views';
}

class _HostStats extends StatelessWidget {
  const _HostStats({required this.rows});

  final List<OwnerListing> rows;

  @override
  Widget build(BuildContext context) {
    final views = rows.fold<int>(0, (sum, row) => sum + row.views);
    final interested = rows.fold<int>(0, (sum, row) => sum + row.interests);
    final visits = rows.fold<int>(0, (sum, row) => sum + row.visitRequests);
    return Row(
      children: [
        Expanded(
          child: HandoffStat(
            value: '$views',
            label: 'Views',
            meaning: IconTileMeaning.chat,
            icon: Icons.visibility_outlined,
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: HandoffStat(
            value: '$interested',
            label: 'Interested',
            meaning: IconTileMeaning.likes,
            icon: Icons.favorite_border,
            tone: HandoffTone.roommate,
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: HandoffStat(
            value: '$visits',
            label: 'Visits',
            meaning: IconTileMeaning.safety,
            icon: Icons.calendar_today_outlined,
            tone: HandoffTone.success,
          ),
        ),
      ],
    );
  }
}

class _SectionHead extends StatelessWidget {
  const _SectionHead({required this.title, this.action, this.onAction});

  final String title;
  final String? action;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(child: Text(title, style: handoffSectionTitle)),
        if (action != null)
          TextButton(
            onPressed: onAction,
            child: Text(
              action!,
              style: const TextStyle(
                fontFamily: 'Inter',
                fontWeight: FontWeight.w700,
                color: HomiziColors.accent,
              ),
            ),
          ),
      ],
    );
  }
}

class _HostCard extends StatelessWidget {
  const _HostCard({
    required this.tileKey,
    required this.icon,
    required this.title,
    required this.benefit,
    required this.onTap,
  });

  final String tileKey;
  final IconData icon;
  final String title;
  final String benefit;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return HandoffCard(
      key: Key(tileKey),
      onTap: onTap,
      child: Row(
        children: [
          IconTile(icon: icon, meaning: iconMeaning(icon), label: title),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  homiziText(context, title),
                  style: handoffBody.copyWith(fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 4),
                Text(homiziText(context, benefit), style: handoffLabel),
              ],
            ),
          ),
          const Icon(Icons.chevron_right, color: HomiziColors.ink),
        ],
      ),
    );
  }
}
