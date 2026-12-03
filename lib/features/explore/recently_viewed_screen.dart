import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:homizi/core/format/inr.dart';
import 'package:homizi/core/l10n/translate.dart';
import 'package:homizi/core/media/photo_source.dart';
import 'package:homizi/core/routing/route_paths.dart';
import 'package:homizi/core/widgets/homizi_back.dart';
import 'package:homizi/core/widgets/state_views.dart';
import 'package:homizi/features/discovery/domain/listing.dart';
import 'package:homizi/features/discovery/listing_match_providers.dart';
import 'package:homizi/features/explore/explore_gateway.dart';
import 'package:homizi/features/explore/explore_providers.dart';
import 'package:homizi/ui/kit/kit.dart';

class RecentlyViewedScreen extends ConsumerWidget {
  const RecentlyViewedScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final recent = ref.watch(recentlyViewedProvider);
    final hasHomes = recent.asData?.value.isNotEmpty ?? false;
    return HandoffScaffold(
      bar: HandoffBar(
        title: homiziText(context, 'Recent'),
        leading: const HomiziBackButton(),
        trailing: hasHomes
            ? TextButton(
                key: const Key('clear-recently-viewed'),
                style: TextButton.styleFrom(minimumSize: const Size(48, 48)),
                onPressed: () => unawaited(_clear(context, ref)),
                child: Text(homiziText(context, 'Clear')),
              )
            : null,
      ),
      body: recent.when(
        loading: () => const LoadingState(message: 'Opening viewed homes…'),
        error: (error, stackTrace) => ErrorState(
          title: 'Could not load viewed homes',
          message: '$error',
          onRetry: () => ref.invalidate(recentlyViewedProvider),
        ),
        data: (listings) {
          if (listings.isEmpty) {
            return const EmptyState(
              title: 'No homes viewed yet',
              message: 'Open a listing and it will show up here.',
            );
          }
          return HandoffPage(
            children: [
              for (final listing in listings) _RecentRow(listing: listing),
            ],
          );
        },
      ),
    );
  }

  Future<void> _clear(BuildContext context, WidgetRef ref) async {
    try {
      await ref.read(exploreGatewayProvider).clearRecentlyViewed();
      ref.invalidate(recentlyViewedProvider);
    } on ExploreFailure catch (error) {
      if (!context.mounted) {
        return;
      }
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(homiziText(context, error.message))),
      );
    }
  }
}

class _RecentRow extends ConsumerWidget {
  const _RecentRow({required this.listing});

  final Listing listing;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final match = ref.watch(listingScorerProvider)(listing);
    final place = [
      listing.locality,
      formatInr(listing.rentInr),
    ].where((part) => part.trim().isNotEmpty).join(' · ');
    return HandoffSection(
      sectionKey: Key('listing-card-${listing.id}'),
      onTap: () => context.push(RoutePaths.listing(listing.id)),
      child: Row(
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(12),
            child: SizedBox(
              width: 84,
              height: 72,
              child:
                  _photo(listing) ??
                  const ColoredBox(
                    color: Color(0xFFF6F5F3),
                    child: Icon(Icons.home_outlined),
                  ),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  listing.title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: handoffBody.copyWith(fontWeight: FontWeight.w700),
                ),
                Text(place, style: handoffLabel),
              ],
            ),
          ),
          if (match.showBadge)
            HandoffPill(
              label: '${match.score}% Fit',
              tone: HandoffTone.caution,
            ),
        ],
      ),
    );
  }
}

Widget? _photo(Listing listing) {
  if (listing.photoAssets.isEmpty) {
    return null;
  }
  final ref = listing.photoAssets.first;
  return switch (photoKind(ref)) {
    PhotoKind.asset => Image.asset(ref, fit: BoxFit.cover),
    PhotoKind.network => Image.network(ref, fit: BoxFit.cover),
    PhotoKind.dataUrl => () {
      final bytes = dataUrlBytes(ref);
      return bytes == null ? null : Image.memory(bytes, fit: BoxFit.cover);
    }(),
    PhotoKind.empty => null,
  };
}
