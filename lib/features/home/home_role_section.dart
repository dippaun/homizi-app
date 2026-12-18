import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:homizi/core/format/inr.dart';
import 'package:homizi/core/l10n/translate.dart';
import 'package:homizi/core/routing/route_paths.dart';
import 'package:homizi/core/theme/homizi_colors.dart';
import 'package:homizi/features/home/host_today.dart';
import 'package:homizi/features/owner/owner_dashboard_screen.dart';
import 'package:homizi/features/owner/owner_models.dart';
import 'package:homizi/features/owner/owner_rules.dart';
import 'package:homizi/features/post_property/pg_owner_mode.dart';
import 'package:homizi/features/roles/role_provider.dart';
import 'package:homizi/ui/kit/kit.dart';

/// Role block at the top of the signed-in Home.
///
/// Owners, PG owners and brokers see their own listings. Kept in its own
/// widget so other Home work does not collide.
class HomeRoleSection extends ConsumerWidget {
  const HomeRoleSection({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final role = ref.watch(currentRoleProvider);
    final pgOwner = pgOwnerActive(ref.watch(pgOwnerModeProvider));
    if (pgOwner || role == HomiziRole.host || role == HomiziRole.broker) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          HostTodayCard(broker: role == HomiziRole.broker, pg: pgOwner),
          HomeMyListings(
            broker: role == HomiziRole.broker,
            showLeads: role == HomiziRole.host || role == HomiziRole.broker,
          ),
        ],
      );
    }
    return const SizedBox.shrink();
  }
}

/// Up to three of the person's listings with a link to manage all of them.
class HomeMyListings extends ConsumerWidget {
  const HomeMyListings({
    required this.broker,
    this.showLeads = false,
    super.key,
  });

  final bool broker;

  /// Shows the new-lead badge. Only hosts and brokers can open Leads.
  final bool showLeads;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final listings = ref.watch(ownerListingsProvider);
    final manage = broker
        ? RoutePaths.brokerListings
        : RoutePaths.ownerDashboard;
    final rows = listings.value ?? const <OwnerListing>[];
    final newLeads = showLeads
        ? ref.watch(ownerNewLeadCountProvider).value ?? 0
        : 0;
    return Padding(
      key: const Key('home-my-listings'),
      padding: const EdgeInsets.only(bottom: 12),
      child: HandoffSection(
        padding: EdgeInsets.zero,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(14, 12, 6, 4),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      homiziText(context, 'Your listings'),
                      style: handoffSectionTitle,
                    ),
                  ),
                  if (newLeads > 0)
                    HomeNewLeadsBadge(
                      count: newLeads,
                      onTap: () async {
                        await context.push(
                          broker
                              ? RoutePaths.brokerLeads
                              : RoutePaths.hostLeads,
                        );
                        // Replies made in Leads lower the count on return.
                        if (context.mounted) {
                          ref.invalidate(ownerNewLeadCountProvider);
                        }
                      },
                    ),
                  TextButton(
                    key: const Key('home-manage-listings'),
                    onPressed: () => context.push(manage),
                    child: Text(homiziText(context, 'Manage')),
                  ),
                ],
              ),
            ),
            if (listings.isLoading && rows.isEmpty)
              const SizedBox(height: 150, child: RowListSkeleton(count: 2))
            else if (rows.isEmpty)
              Padding(
                padding: const EdgeInsets.fromLTRB(14, 0, 14, 14),
                child: Text(
                  homiziText(
                    context,
                    listings.hasError
                        ? 'Your listings did not load. Open Manage to retry.'
                        : 'No listings yet. Post one below and it shows here.',
                  ),
                  style: const TextStyle(color: HomiziColors.inkSoft),
                ),
              )
            else
              for (final row in rows.take(3))
                HandoffRow(
                  title: row.title,
                  subtitle: [
                    if (row.place.trim().isNotEmpty && row.place.trim() != ',')
                      row.place.trim(),
                    if (row.rentInr > 0) '${formatInr(row.rentInr)}/mo',
                    // New interest was only visible under Manage → Leads.
                    if (row.interests > 0)
                      row.interests == 1
                          ? '1 interested'
                          : '${row.interests} interested',
                  ].join(' · '),
                  trailing: HandoffPill(
                    pillKey: Key('home-listing-status-${row.id}'),
                    label: ownerChipLabel(row.chip),
                    tone: row.chip == 'live'
                        ? HandoffTone.success
                        : row.chip == 'draft'
                        ? HandoffTone.caution
                        : HandoffTone.neutral,
                  ),
                  // With interest waiting, open the dashboard where the
                  // leads are; otherwise the listing itself.
                  onTap: () => context.push(
                    row.interests > 0 ? manage : RoutePaths.listing(row.id),
                  ),
                ),
            if (broker)
              Padding(
                padding: const EdgeInsets.fromLTRB(14, 4, 14, 12),
                child: HandoffSecondaryCta(
                  buttonKey: const Key('home-partner-workspace'),
                  label: 'Open partner workspace',
                  onPressed: () => context.push(RoutePaths.partnerHome),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// Count of leads not yet replied to. Opens the Leads inbox.
///
/// Brand orange with ink text: white on this orange fails contrast.
class HomeNewLeadsBadge extends StatelessWidget {
  const HomeNewLeadsBadge({
    required this.count,
    required this.onTap,
    super.key,
  });

  final int count;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final label = homiziText(
      context,
      count == 1 ? '1 new lead' : '$count new leads',
    );
    return Semantics(
      button: true,
      label: label,
      // The InkWell's own semantics are excluded, so the tap is declared
      // here; screen readers and assistive taps open Leads too.
      onTap: onTap,
      excludeSemantics: true,
      child: Material(
        color: HomiziColors.logoOrange,
        borderRadius: BorderRadius.circular(999),
        child: InkWell(
          key: const Key('home-new-leads'),
          onTap: onTap,
          borderRadius: BorderRadius.circular(999),
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 32),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(
                    Icons.mark_email_unread_outlined,
                    size: 16,
                    color: HomiziColors.ink,
                  ),
                  const SizedBox(width: 4),
                  Text(
                    label,
                    style: const TextStyle(
                      color: HomiziColors.ink,
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                    ),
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
