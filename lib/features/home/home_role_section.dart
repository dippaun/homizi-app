import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:homizi/core/format/inr.dart';
import 'package:homizi/core/l10n/translate.dart';
import 'package:homizi/core/routing/route_paths.dart';
import 'package:homizi/core/theme/homizi_colors.dart';
import 'package:homizi/features/browse/browse_place.dart';
import 'package:homizi/features/discovery/discovery_controller.dart';
import 'package:homizi/features/discovery/domain/listing_sort.dart';
import 'package:homizi/features/fit/fit_providers.dart';
import 'package:homizi/features/owner/owner_dashboard_screen.dart';
import 'package:homizi/features/owner/owner_models.dart';
import 'package:homizi/features/owner/owner_rules.dart';
import 'package:homizi/features/post_property/pg_owner_mode.dart';
import 'package:homizi/features/roles/role_provider.dart';
import 'package:homizi/ui/kit/kit.dart';

/// Role block at the top of the signed-in Home.
///
/// Owners, PG owners and brokers see their own listings. Tenants see a short
/// feed of homes. Kept in its own widget so other Home work does not collide.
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

/// Short homes feed for tenants, shown under the Home tiles.
///
/// A fixed, contained block: at most three rows and a link to all homes, so
/// the tiles above never move.
class HomeTenantFeed extends ConsumerWidget {
  const HomeTenantFeed({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final role = ref.watch(currentRoleProvider);
    final pgOwner = pgOwnerActive(ref.watch(pgOwnerModeProvider));
    if (pgOwner || role == HomiziRole.host || role == HomiziRole.broker) {
      return const SizedBox.shrink();
    }
    final located = ref.watch(locatedListingsProvider);
    // Highest server match first. A home with no score yet goes last.
    final scores = watchListingScores(ref, [for (final row in located) row.id]);
    final rows = sortListings(
      located,
      ListingSort.bestMatch,
      matchScores: scores,
    ).take(3).toList();
    if (rows.isEmpty) {
      // Homes you already liked, saved or skipped leave the feed. When every
      // home in the city is one of those, say so instead of "no homes yet".
      final seenAll = orderListingsByCity(
        ref.watch(discoveryProvider).listings,
        ref.watch(feedCityProvider),
      ).isNotEmpty;
      // Nothing in the person's city yet: say so and offer the next step.
      return Padding(
        key: const Key('home-tenant-feed-empty'),
        padding: const EdgeInsets.only(top: 12),
        child: HandoffSection(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                homiziText(
                  context,
                  seenAll
                      ? 'You have seen every home in your city'
                      : 'No homes in your city yet',
                ),
                style: handoffSectionTitle,
              ),
              const SizedBox(height: 6),
              Text(
                homiziText(
                  context,
                  seenAll
                      ? 'Homes you liked or saved are in Likes. New homes in your city show up here with your match %.'
                      : 'New homes in your city show up here with your match %. Post what you are looking for so owners and brokers can find you.',
                ),
                style: handoffLabel.copyWith(fontSize: 14, height: 1.4),
              ),
              const SizedBox(height: 10),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  OutlinedButton(
                    key: const Key('home-feed-empty-post'),
                    onPressed: () =>
                        context.push('${RoutePaths.requirement}?kind=tenant'),
                    child: Text(homiziText(context, 'Post what I need')),
                  ),
                  if (seenAll)
                    TextButton(
                      key: const Key('home-feed-empty-likes'),
                      onPressed: () => context.go(RoutePaths.likes),
                      child: Text(homiziText(context, 'Open Likes')),
                    )
                  else
                    TextButton(
                      key: const Key('home-feed-empty-browse'),
                      onPressed: () => context.go(RoutePaths.explore),
                      child: Text(homiziText(context, 'Browse homes')),
                    ),
                ],
              ),
            ],
          ),
        ),
      );
    }
    return Padding(
      key: const Key('home-tenant-feed'),
      padding: const EdgeInsets.only(top: 12),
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
                      homiziText(context, 'Homes for you'),
                      style: handoffSectionTitle,
                    ),
                  ),
                  TextButton(
                    key: const Key('home-feed-see-all'),
                    onPressed: () => context.go(RoutePaths.explore),
                    child: Text(homiziText(context, 'See all')),
                  ),
                ],
              ),
            ),
            for (final row in rows)
              HandoffRow(
                title: row.title,
                subtitle: [
                  row.bhkLabel,
                  if (row.locality.trim().isNotEmpty) row.locality.trim(),
                  if (row.pg?.lowest != null)
                    'From ${formatInr(row.pg!.lowest!)}/bed'
                  else if (row.rentInr > 0)
                    '${formatInr(row.rentInr)}/mo',
                ].join(' · '),
                trailing: _HomeFitPill(listingId: row.id),
                onTap: () => context.push(RoutePaths.listing(row.id)),
              ),
            const SizedBox(height: 8),
          ],
        ),
      ),
    );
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
                  onTap: () => context.push(RoutePaths.listing(row.id)),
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

/// The server's flat_fit percent for one home row, 0% included.
/// Nothing shows while it loads, so no number is guessed.
class _HomeFitPill extends ConsumerWidget {
  const _HomeFitPill({required this.listingId});

  final String listingId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final score = watchListingFit(ref, listingId)?.score;
    if (score == null) {
      return const SizedBox.shrink();
    }
    return HandoffPill(
      pillKey: Key('home-feed-fit-$listingId'),
      label: homiziText(context, '$score% match'),
      tone: HandoffTone.caution,
    );
  }
}
