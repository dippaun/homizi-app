import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:homizi/core/l10n/translate.dart';
import 'package:homizi/core/routing/route_paths.dart';
import 'package:homizi/core/theme/homizi_colors.dart';
import 'package:homizi/features/host/host_onboarding_store.dart';
import 'package:homizi/features/owner/owner_dashboard_screen.dart';
import 'package:homizi/features/owner/owner_models.dart';
import 'package:homizi/features/owner/owner_rules.dart';
import 'package:homizi/features/roles/role_switch_bar.dart';
import 'package:homizi/ui/kit/kit.dart';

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
          _HostCard(
            tileKey: 'host-post-property',
            icon: Icons.add_home_outlined,
            title: 'Post your listing',
            benefit: 'Add a home you can rent out.',
            onTap: () => context.push(RoutePaths.postProperty),
          ),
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
                      label: ownerStatusLabel(
                        rows[i].status,
                        chip: rows[i].chip,
                      ),
                      tone:
                          rows[i].chip == 'live' ||
                              rows[i].status == 'published'
                          ? HandoffTone.success
                          : rows[i].chip == 'draft' || rows[i].status == 'draft'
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
        ],
      ),
    );
  }
}

String _listingLine(OwnerListing listing) {
  final status = ownerStatusLabel(listing.status, chip: listing.chip);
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
