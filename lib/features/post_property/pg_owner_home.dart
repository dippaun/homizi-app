import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:homizi/core/l10n/translate.dart';
import 'package:homizi/core/routing/route_paths.dart';
import 'package:homizi/core/widgets/water_score.dart';
import 'package:homizi/features/listings/domain/poster_kind.dart';
import 'package:homizi/features/owner/owner_dashboard_screen.dart';
import 'package:homizi/features/owner/owner_gateway.dart';
import 'package:homizi/features/owner/owner_models.dart';
import 'package:homizi/features/pg_manage/pg_manage_models.dart';
import 'package:homizi/features/pg_manage/pg_manage_providers.dart';
import 'package:homizi/features/pg_manage/pg_plan.dart';
import 'package:homizi/ui/design/hz.dart';
import 'package:homizi/ui/design/hz_owner.dart';
import 'package:homizi/ui/design/hz_social.dart';
import 'package:homizi/ui/kit/homizi_skeleton.dart';

/// The PG rows of the owner's own listings, drafts included. Only when no
/// row carries a type at all (the server sent none) are all rows kept, since a
/// PG owner's listings are then assumed to be their PGs.
List<OwnerListing> pgListingsOnly(List<OwnerListing> rows) {
  final anyTyped = rows.any((row) => row.propertyType.trim().isNotEmpty);
  if (!anyTyped) {
    return rows;
  }
  return [
    for (final row in rows)
      if (row.propertyType.trim() == 'pg' ||
          row.propertyType.trim() == posterPg)
        row,
  ];
}

/// Rooms of one PG, for the occupancy card on the PG home.
final pgHomeRoomsProvider = FutureProvider.autoDispose
    .family<List<PgRoom>, String>((ref, propertyId) {
      return ref.watch(pgManageGatewayProvider).rooms(propertyId);
    });

String _manageUri(OwnerListing listing) => Uri(
  path: RoutePaths.pgManage,
  queryParameters: {'id': listing.id, 'title': listing.title},
).toString();

/// PG owner's "My PG" tab on the canvas: their PGs from `list_my_listings`,
/// beds filled, room actions, the same Edit, Pause and Delete actions as an
/// owner, and links to enquiries and to people looking for a PG.
class PgOwnerHome extends ConsumerWidget {
  const PgOwnerHome({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final listings = ref.watch(ownerListingsProvider);
    void addPg() => context.push('${RoutePaths.postPg}?list=1');
    final pgs = pgListingsOnly(listings.asData?.value ?? const []);
    final first = pgs.isEmpty ? null : pgs.first;
    return Scaffold(
      key: const Key('pg-owner-home'),
      backgroundColor: Colors.white,
      body: SafeArea(
        bottom: false,
        child: RefreshIndicator(
          onRefresh: () async => ref.invalidate(ownerListingsProvider),
          child: ListView(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 110),
            children: [
              Row(
                children: [
                  const HzArt('home_pg', size: 48),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Text(
                              homiziText(context, 'PG owner'),
                              style: const TextStyle(
                                fontSize: 12.5,
                                color: Hz.muted,
                              ),
                            ),
                            if (first != null && first.chip == 'live') ...[
                              const SizedBox(width: 8),
                              const HzStatusPill(label: 'Live', tone: 'live'),
                            ],
                          ],
                        ),
                        Text(
                          first?.title ?? homiziText(context, 'Your PG'),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: Hz.display.copyWith(fontSize: 21),
                        ),
                      ],
                    ),
                  ),
                  HzIconButton(
                    buttonKey: const Key('pg-add-top'),
                    icon: Icons.add,
                    label: 'Add a PG',
                    onPressed: addPg,
                  ),
                  const SizedBox(width: 8),
                  HzIconButton(
                    icon: Icons.notifications_none,
                    label: 'Notifications',
                    onPressed: () => context.push(RoutePaths.notifications),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              listings.when(
                loading: () => const ListingListSkeleton(
                  count: 2,
                  padding: EdgeInsets.zero,
                ),
                error: (error, stack) => Column(
                  key: const Key('pg-owner-error'),
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    HzEmptyLine(
                      error is OwnerFailure
                          ? error.message
                          : 'Check the connection and try again.',
                      art: 'home_pg',
                      title: 'Your PGs did not load',
                    ),
                    const SizedBox(height: 12),
                    HzCta(
                      label: 'Try again',
                      onPressed: () => ref.invalidate(ownerListingsProvider),
                    ),
                  ],
                ),
                data: (_) {
                  if (pgs.isEmpty) {
                    return HzEmptyPage(
                      key: const Key('pg-owner-empty'),
                      art: 'home_pg',
                      badge: 'Seekers looking near you',
                      title: 'Add your first',
                      italic: 'PG',
                      body:
                          'Start with the address, then the rooms that are free. Your beds, tenants and rent all show up here.',
                      steps: const [
                        ('home_pg', 'Add your PG', 'Address and rules'),
                        ('share_double', 'Add rooms', 'Beds and sharing'),
                        ('fee_fixed', 'Set rent', 'Per bed'),
                      ],
                      cta: 'Add a PG',
                      ctaKey: const Key('pg-add'),
                      onCta: addPg,
                      footnote: 'Free to list · verified seekers only',
                    );
                  }
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      for (final listing in pgs) ...[
                        _PgOccupancyCard(listing: listing),
                        const SizedBox(height: 14),
                        _ManageRooms(listing: listing),
                        const SizedBox(height: 14),
                        OwnerListingCard(listing: listing, compact: true),
                        const SizedBox(height: 22),
                      ],
                      _WashLink(
                        linkKey: const Key('pg-add'),
                        art: 'home_pg',
                        title: 'Add another PG',
                        onTap: () => context.push(RoutePaths.pgAdd),
                      ),
                    ],
                  );
                },
              ),
              const SizedBox(height: 14),
              HzCardList(
                children: [
                  HzRow(
                    rowKey: const Key('pg-owner-enquiries-link'),
                    art: 'scene_chat',
                    title: 'Enquiries',
                    subtitle:
                        'Tenants who asked about your PGs. Reply opens the chat.',
                    onTap: () => context.go(RoutePaths.pgEnquiries),
                  ),
                  HzRow(
                    rowKey: const Key('pg-owner-seekers-link'),
                    art: 'live_any',
                    title: 'People looking for a PG',
                    subtitle:
                        'Seekers whose preferences include a PG or a shared room.',
                    onTap: () => context.push(RoutePaths.pgSeekers),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _PgOccupancyCard extends ConsumerWidget {
  const _PgOccupancyCard({required this.listing});

  final OwnerListing listing;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final rooms = ref.watch(pgHomeRoomsProvider(listing.id)).asData?.value;
    final occupancy = rooms == null ? null : PgOccupancy.of(rooms);
    // No tracked beds yet but the listing says how many: say that, never
    // "filled". Rooms & beds offers to set them up.
    final plan = rooms != null && rooms.isEmpty
        ? ref.watch(pgPlanProvider(listing.id)).asData?.value
        : null;
    final place = listing.place.trim();
    return Container(
      key: Key('pg-occupancy-${listing.id}'),
      padding: const EdgeInsets.all(16),
      decoration: Hz.card(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              HomiziWaterScore(percent: occupancy?.percent, size: 96),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      plan != null
                          ? homiziText(
                              context,
                              '${plan.beds} beds listed, not set up yet',
                            )
                          : occupancy == null || occupancy.beds == 0
                          ? homiziText(context, 'No beds added yet')
                          : homiziText(
                              context,
                              '${occupancy.occupied} of ${occupancy.beds} beds filled',
                            ),
                      style: Hz.display.copyWith(
                        fontSize: 18,
                        letterSpacing: 0,
                      ),
                    ),
                    if (place.isNotEmpty && place != ',')
                      Text(
                        place,
                        style: const TextStyle(fontSize: 12.5, color: Hz.muted),
                      ),
                    if (rooms != null && rooms.isNotEmpty)
                      Text(
                        homiziText(
                          context,
                          rooms.length == 1
                              ? '1 room'
                              : '${rooms.length} rooms',
                        ),
                        style: const TextStyle(fontSize: 12.5, color: Hz.muted),
                      ),
                  ],
                ),
              ),
            ],
          ),
          if (occupancy != null && occupancy.beds > 0) ...[
            const SizedBox(height: 14),
            Row(
              children: [
                _Count(
                  value: occupancy.open,
                  label: 'Free',
                  color: const Color(0xFF1E7A43),
                  art: 'share_single',
                ),
                _Count(
                  value: occupancy.occupied,
                  label: 'Taken',
                  color: Hz.ink,
                  art: 'share_double',
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

class _Count extends StatelessWidget {
  const _Count({
    required this.value,
    required this.label,
    required this.color,
    required this.art,
  });

  final int value;
  final String label;
  final Color color;
  final String art;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Row(
        children: [
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                '$value',
                style: Hz.display.copyWith(fontSize: 20, color: color),
              ),
              Text(
                homiziText(context, label),
                style: const TextStyle(fontSize: 12, color: Hz.muted),
              ),
            ],
          ),
          const SizedBox(width: 8),
          HzArt(art, size: 36),
        ],
      ),
    );
  }
}

class _ManageRooms extends StatelessWidget {
  const _ManageRooms({required this.listing});

  final OwnerListing listing;

  @override
  Widget build(BuildContext context) {
    void open() => context.push(_manageUri(listing));
    return Container(
      padding: const EdgeInsets.fromLTRB(4, 14, 4, 14),
      decoration: Hz.card(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12),
            child: Text(
              homiziText(context, 'Manage rooms'),
              style: Hz.display.copyWith(fontSize: 17, letterSpacing: 0),
            ),
          ),
          HzDeskStops(
            selected: -1,
            stops: [
              HzDeskStop(
                key: Key('pg-manage-open-${listing.id}'),
                art: 'share_double',
                label: 'Add room',
                onTap: open,
              ),
              HzDeskStop(art: 'fee_fixed', label: 'Update rent', onTap: open),
              HzDeskStop(
                art: 'share_single',
                label: 'Allocate bed',
                onTap: open,
              ),
              HzDeskStop(art: 'visit_no', label: 'Vacate bed', onTap: open),
            ],
          ),
          const SizedBox(height: 8),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12),
            child: _WashLink(
              art: 'fee_days',
              title: 'Open rent book',
              subtitle: 'Rent paid and due, issues raised',
              onTap: open,
            ),
          ),
        ],
      ),
    );
  }
}

class _WashLink extends StatelessWidget {
  const _WashLink({
    required this.art,
    required this.title,
    required this.onTap,
    this.subtitle,
    this.linkKey,
  });

  final String art;
  final String title;
  final String? subtitle;
  final VoidCallback onTap;
  final Key? linkKey;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: const Color(0xFFFFEDE4),
      borderRadius: BorderRadius.circular(16),
      child: InkWell(
        key: linkKey,
        borderRadius: BorderRadius.circular(16),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(12, 10, 10, 10),
          child: Row(
            children: [
              HzArt(art, size: 40),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      homiziText(context, title),
                      style: Hz.display.copyWith(
                        fontSize: 14.5,
                        letterSpacing: 0,
                        color: subtitle == null ? Hz.accent : Hz.ink,
                      ),
                    ),
                    if (subtitle != null)
                      Text(
                        homiziText(context, subtitle!),
                        style: const TextStyle(fontSize: 12, color: Hz.muted),
                      ),
                  ],
                ),
              ),
              const Icon(Icons.chevron_right, color: Hz.accent),
            ],
          ),
        ),
      ),
    );
  }
}
