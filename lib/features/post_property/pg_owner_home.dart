import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:homizi/core/l10n/translate.dart';
import 'package:homizi/core/routing/route_paths.dart';
import 'package:homizi/core/theme/homizi_colors.dart';
import 'package:homizi/features/discovery/poster_badge.dart';
import 'package:homizi/features/listings/domain/poster_kind.dart';
import 'package:homizi/features/owner/owner_dashboard_screen.dart';
import 'package:homizi/features/owner/owner_gateway.dart';
import 'package:homizi/features/owner/owner_models.dart';
import 'package:homizi/features/post_property/post_property_chrome.dart';
import 'package:homizi/ui/kit/kit.dart';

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

/// PG owner's "My PG" tab: their PGs from `list_my_listings`, with the same
/// Edit, Pause and Delete actions as an owner, and links to enquiries and to
/// people looking for a PG.
class PgOwnerHome extends ConsumerWidget {
  const PgOwnerHome({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final listings = ref.watch(ownerListingsProvider);
    void addPg() => context.push('${RoutePaths.postPg}?list=1');
    return HandoffScaffold(
      scaffoldKey: const Key('pg-owner-home'),
      bar: HandoffBar(
        title: 'My PG',
        trailing: HandoffPill(
          pillKey: const Key('pg-add-top'),
          label: 'Add a PG',
          icon: Icons.add,
          tone: HandoffTone.accent,
          onTap: addPg,
        ),
      ),
      body: RefreshIndicator(
        onRefresh: () async => ref.invalidate(ownerListingsProvider),
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
          children: [
            const PosterKindBadge(kind: posterPg),
            const SizedBox(height: 10),
            Text(
              homiziText(context, 'Your PGs'),
              style: const TextStyle(
                fontFamily: 'PlusJakartaSans',
                fontSize: 26,
                fontWeight: FontWeight.w800,
                color: HomiziColors.ink,
              ),
            ),
            const SizedBox(height: 12),
            listings.when(
              loading: () => const Padding(
                padding: EdgeInsets.symmetric(vertical: 24),
                child: Center(child: CircularProgressIndicator()),
              ),
              error: (error, stack) => _PgNote(
                noteKey: const Key('pg-owner-error'),
                icon: Icons.wifi_off,
                title: 'Your PGs did not load',
                detail: error is OwnerFailure
                    ? error.message
                    : 'Check the connection and try again.',
                action: 'Try again',
                onAction: () => ref.invalidate(ownerListingsProvider),
              ),
              data: (rows) {
                final pgs = pgListingsOnly(rows);
                if (pgs.isEmpty) {
                  return const _PgNote(
                    noteKey: Key('pg-owner-empty'),
                    icon: Icons.night_shelter,
                    title: 'No PG listed yet',
                    detail:
                        'Start with the address, then the rooms that are free. Photos come on the next page.',
                  );
                }
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    for (final listing in pgs) ...[
                      OwnerListingCard(listing: listing),
                      const SizedBox(height: 8),
                      HandoffSecondaryCta(
                        buttonKey: Key('pg-manage-open-${listing.id}'),
                        label: homiziText(context, 'Rooms, beds and rent'),
                        onPressed: () => context.push(
                          Uri(
                            path: RoutePaths.pgManage,
                            queryParameters: {
                              'id': listing.id,
                              'title': listing.title,
                            },
                          ).toString(),
                        ),
                      ),
                      const SizedBox(height: 14),
                    ],
                  ],
                );
              },
            ),
            const SizedBox(height: 12),
            PostGradientButton(
              buttonKey: const Key('pg-add'),
              label: 'Add a PG',
              showArrow: false,
              onPressed: addPg,
            ),
            const SizedBox(height: 18),
            _PgLink(
              linkKey: const Key('pg-owner-enquiries-link'),
              icon: Icons.mark_chat_unread_outlined,
              title: 'Enquiries',
              detail: 'Tenants who asked about your PGs. Reply opens the chat.',
              onTap: () => context.go(RoutePaths.pgEnquiries),
            ),
            const SizedBox(height: 10),
            _PgLink(
              linkKey: const Key('pg-owner-seekers-link'),
              icon: Icons.person_search,
              title: 'People looking for a PG',
              detail:
                  'Seekers whose preferences include a PG or a shared room.',
              onTap: () => context.push(RoutePaths.pgSeekers),
            ),
          ],
        ),
      ),
    );
  }
}

class _PgNote extends StatelessWidget {
  const _PgNote({
    required this.noteKey,
    required this.icon,
    required this.title,
    required this.detail,
    this.action,
    this.onAction,
  });

  final Key noteKey;
  final IconData icon;
  final String title;
  final String detail;
  final String? action;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    return Container(
      key: noteKey,
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(24),
        color: HomiziColors.primaryTint,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, color: HomiziColors.caution, size: 36),
          const SizedBox(height: 8),
          Text(
            homiziText(context, title),
            style: const TextStyle(
              fontFamily: 'PlusJakartaSans',
              fontSize: 20,
              fontWeight: FontWeight.w800,
              color: HomiziColors.ink,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            homiziText(context, detail),
            style: const TextStyle(color: HomiziColors.inkSoft, height: 1.35),
          ),
          if (action != null && onAction != null) ...[
            const SizedBox(height: 12),
            FilledButton(
              onPressed: onAction,
              child: Text(homiziText(context, action!)),
            ),
          ],
        ],
      ),
    );
  }
}

class _PgLink extends StatelessWidget {
  const _PgLink({
    required this.linkKey,
    required this.icon,
    required this.title,
    required this.detail,
    required this.onTap,
  });

  final Key linkKey;
  final IconData icon;
  final String title;
  final String detail;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: HomiziColors.white,
      borderRadius: BorderRadius.circular(20),
      child: InkWell(
        key: linkKey,
        onTap: onTap,
        borderRadius: BorderRadius.circular(20),
        child: Ink(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: HomiziColors.line),
          ),
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Row(
              children: [
                Icon(icon, color: HomiziColors.logoOrange),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        homiziText(context, title),
                        style: const TextStyle(
                          fontWeight: FontWeight.w800,
                          color: HomiziColors.ink,
                        ),
                      ),
                      Text(
                        homiziText(context, detail),
                        style: const TextStyle(
                          color: HomiziColors.inkSoft,
                          height: 1.3,
                        ),
                      ),
                    ],
                  ),
                ),
                const Icon(Icons.chevron_right, color: HomiziColors.muted),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
