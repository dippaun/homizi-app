import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:homizi/core/format/inr.dart';
import 'package:homizi/core/l10n/translate.dart';
import 'package:homizi/core/routing/route_paths.dart';
import 'package:homizi/core/theme/homizi_colors.dart';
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
      return HomeMyListings(broker: role == HomiziRole.broker);
    }
    return const SizedBox.shrink();
  }
}

/// Up to three of the person's listings with a link to manage all of them.
class HomeMyListings extends ConsumerWidget {
  const HomeMyListings({required this.broker, super.key});

  final bool broker;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final listings = ref.watch(ownerListingsProvider);
    final manage = broker
        ? RoutePaths.postPartnerListings
        : RoutePaths.ownerDashboard;
    final rows = listings.value ?? const <OwnerListing>[];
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
                  TextButton(
                    key: const Key('home-manage-listings'),
                    onPressed: () => context.push(manage),
                    child: Text(homiziText(context, 'Manage')),
                  ),
                ],
              ),
            ),
            if (listings.isLoading && rows.isEmpty)
              const Padding(
                padding: EdgeInsets.all(16),
                child: Center(child: CircularProgressIndicator()),
              )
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
