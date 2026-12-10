import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:homizi/core/format/inr.dart';
import 'package:homizi/core/format/place_label.dart';
import 'package:homizi/core/l10n/translate.dart';
import 'package:homizi/core/routing/route_paths.dart';
import 'package:homizi/core/theme/homizi_colors.dart';
import 'package:homizi/core/widgets/glass_surface.dart';
import 'package:homizi/core/widgets/listing_widgets.dart';
import 'package:homizi/features/browse/browse_place.dart';
import 'package:homizi/features/discovery/discovery_controller.dart';
import 'package:homizi/features/discovery/domain/listing.dart';
import 'package:homizi/features/fit/match_badge.dart';
import 'package:homizi/shared/widgets/homizi_match_card.dart';

/// What the feed shows. PGs are listings with bed pricing.
enum HomeFeedKind { all, flats, pgs }

/// Full-photo homes under the hub, one tall card each, with a frosted
/// glass panel for the details (approved full-screen design, Dec 2026).
class HomeGlassFeed extends ConsumerStatefulWidget {
  const HomeGlassFeed({super.key});

  @override
  ConsumerState<HomeGlassFeed> createState() => _HomeGlassFeedState();
}

class _HomeGlassFeedState extends ConsumerState<HomeGlassFeed> {
  HomeFeedKind _kind = HomeFeedKind.all;

  @override
  Widget build(BuildContext context) {
    final all = ref.watch(locatedListingsProvider);
    if (all.isEmpty) {
      return const SizedBox.shrink();
    }
    final shown = [
      for (final listing in all)
        if (_kind == HomeFeedKind.all ||
            (_kind == HomeFeedKind.pgs) == (listing.pg != null))
          listing,
    ];
    final height = (MediaQuery.sizeOf(context).height * 0.72).clamp(
      460.0,
      620.0,
    );
    return Column(
      key: const Key('home-glass-feed'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 24, 16, 12),
          child: Text(
            homiziText(context, 'Top matches'),
            style: Theme.of(context).textTheme.titleLarge?.copyWith(
              fontWeight: FontWeight.w800,
              color: HomiziColors.ink,
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: _KindBar(
            kind: _kind,
            onPick: (kind) => setState(() => _kind = kind),
          ),
        ),
        const SizedBox(height: 14),
        if (shown.isEmpty)
          Padding(
            padding: const EdgeInsets.all(24),
            child: Text(
              homiziText(context, 'No homes of this kind here yet.'),
              key: const Key('home-glass-feed-empty'),
              textAlign: TextAlign.center,
            ),
          )
        else
          for (final listing in shown)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
              child: SizedBox(
                height: height,
                child: _FeedCard(listing: listing),
              ),
            ),
      ],
    );
  }
}

class _KindBar extends StatelessWidget {
  const _KindBar({required this.kind, required this.onPick});

  final HomeFeedKind kind;
  final ValueChanged<HomeFeedKind> onPick;

  @override
  Widget build(BuildContext context) {
    const labels = {
      HomeFeedKind.all: 'All homes',
      HomeFeedKind.flats: 'Flats & rooms',
      HomeFeedKind.pgs: 'PGs',
    };
    return GlassSurface(
      radius: 26,
      strength: GlassStrength.medium,
      shadow: false,
      padding: const EdgeInsets.all(4),
      child: Row(
        children: [
          for (final entry in labels.entries)
            Expanded(
              child: Semantics(
                selected: entry.key == kind,
                button: true,
                child: InkWell(
                  key: Key('home-feed-kind-${entry.key.name}'),
                  borderRadius: BorderRadius.circular(22),
                  onTap: () => onPick(entry.key),
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 220),
                    height: 44,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: entry.key == kind
                          ? HomiziColors.ink
                          : HomiziColors.clear,
                      borderRadius: BorderRadius.circular(22),
                    ),
                    child: Text(
                      homiziText(context, entry.value),
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                        color: entry.key == kind
                            ? HomiziColors.white
                            : HomiziColors.ink,
                      ),
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _FeedCard extends ConsumerWidget {
  const _FeedCard({required this.listing});

  final Listing listing;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final saved = ref.watch(discoveryProvider).savedIds.contains(listing.id);
    final busy = ref.watch(discoveryProvider).busy;
    final place = listingPlaceLine(listing.locality, listing.city);
    final frames = homiziCardPhotos(listing.photoAssets, seed: listing.id);
    final pg = listing.pg;
    final price = pg?.lowest != null
        ? 'From ${formatInr(pg!.lowest!)}/bed'
        : '${formatInr(listing.rentInr)}/mo';
    void open() => context.push(RoutePaths.listing(listing.id));
    return ClipRRect(
      key: Key('home-feed-card-${listing.id}'),
      borderRadius: BorderRadius.circular(30),
      child: Stack(
        fit: StackFit.expand,
        children: [
          GestureDetector(
            onTap: open,
            child: ListingPhoto(
              asset: frames.isEmpty ? null : frames.first,
              fallbackAsset: homiziFallbackPhoto('${listing.id}-stand-in'),
              semanticLabel: listing.title,
            ),
          ),
          const IgnorePointer(
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.center,
                  colors: [HomiziColors.inkPressed, HomiziColors.clear],
                ),
              ),
            ),
          ),
          Positioned(
            top: 14,
            left: 14,
            child: ListingFitBadge(
              listingId: listing.id,
              badgeKey: Key('home-feed-fit-${listing.id}'),
            ),
          ),
          Positioned(
            right: 14,
            top: 14,
            child: GlassIconButton(
              key: Key('home-feed-save-${listing.id}'),
              icon: saved ? Icons.favorite : Icons.favorite_border,
              color: saved ? HomiziColors.logoOrange : HomiziColors.ink,
              label: homiziText(context, saved ? 'Remove save' : 'Save'),
              onPressed: busy ? null : () => unawaited(_toggle(context, ref)),
            ),
          ),
          Positioned(
            left: 12,
            right: 12,
            bottom: 12,
            child: GlassSurface(
              padding: const EdgeInsets.fromLTRB(18, 16, 12, 12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    listing.title,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 22,
                      height: 1.15,
                      fontWeight: FontWeight.w800,
                      color: HomiziColors.ink,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Row(
                    children: [
                      const Icon(
                        Icons.location_on_outlined,
                        size: 16,
                        color: HomiziColors.logoOrange,
                      ),
                      const SizedBox(width: 4),
                      Flexible(
                        child: Text(
                          place,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 13,
                            color: HomiziColors.inkSoft,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          price,
                          style: const TextStyle(
                            fontSize: 20,
                            fontWeight: FontWeight.w800,
                            color: HomiziColors.ink,
                          ),
                        ),
                      ),
                      FilledButton.icon(
                        key: Key('home-feed-view-${listing.id}'),
                        onPressed: open,
                        style: FilledButton.styleFrom(
                          backgroundColor: HomiziColors.ink,
                          foregroundColor: HomiziColors.white,
                          minimumSize: const Size(0, 44),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(16),
                          ),
                        ),
                        iconAlignment: IconAlignment.end,
                        icon: const Icon(Icons.arrow_forward, size: 18),
                        label: Text(homiziText(context, 'View')),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _toggle(BuildContext context, WidgetRef ref) async {
    final notice = await ref
        .read(discoveryProvider.notifier)
        .toggleSave(listing.id);
    if (!context.mounted) {
      return;
    }
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(homiziText(context, notice.message))),
    );
  }
}
