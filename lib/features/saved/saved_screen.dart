import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:homizi/core/config/app_config_provider.dart';
import 'package:homizi/core/format/inr.dart';
import 'package:homizi/core/media/photo_source.dart';
import 'package:homizi/core/routing/route_paths.dart';
import 'package:homizi/core/widgets/homizi_back.dart';
import 'package:homizi/core/widgets/notifications_button.dart';
import 'package:homizi/core/widgets/settings_button.dart';
import 'package:homizi/core/widgets/state_views.dart';
import 'package:homizi/features/discovery/discovery_controller.dart';
import 'package:homizi/features/discovery/domain/listing.dart';
import 'package:homizi/features/discovery/feed_controller.dart';
import 'package:homizi/features/discovery/listing_match_providers.dart';
import 'package:homizi/ui/kit/kit.dart';

class SavedScreen extends ConsumerWidget {
  const SavedScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final preview = ref.watch(viewPreviewProvider('saved'));
    final discovery = ref.watch(discoveryProvider);
    final listings = [
      for (final listing in discovery.listings)
        if (discovery.savedIds.contains(listing.id)) listing,
    ];
    final status = preview != ViewStatus.ready
        ? preview
        : discovery.loading
        ? ViewStatus.loading
        : discovery.error != null
        ? ViewStatus.error
        : listings.isEmpty
        ? ViewStatus.empty
        : ViewStatus.ready;

    return HandoffScaffold(
      bar: HandoffBar(
        title: 'Saved',
        leading: const HomiziBackButton(),
        trailing: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (listings.isNotEmpty)
              Text(
                '${listings.length} homes',
                style: handoffLabel.copyWith(fontWeight: FontWeight.w600),
              ),
            const NotificationsButton(),
            const SettingsButton(),
          ],
        ),
      ),
      body: Column(
        children: [
          if (ref.watch(showStatePreviewProvider))
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
              child: StatePreviewBar(
                status: preview,
                onChanged: ref
                    .read(viewPreviewProvider('saved').notifier)
                    .setStatus,
              ),
            ),
          Expanded(
            child: AsyncStateBody(
              status: status,
              loadingMessage: 'Loading saved homes…',
              emptyTitle: 'No saved homes',
              emptyAnimation: HomiziAnim.emptyListings,
              emptyMessage:
                  'Bookmark a listing from Explore. In demo mode the bookmark stays on this device. A server save cannot be deleted from this build.',
              errorTitle: 'Saved homes did not load',
              errorMessage: discovery.error ?? 'Retry to load saved homes.',
              onRetry: () {
                ref
                    .read(viewPreviewProvider('saved').notifier)
                    .setStatus(ViewStatus.ready);
                if (ref.read(discoveryProvider).error != null) {
                  unawaited(ref.read(discoveryProvider.notifier).refresh());
                }
              },
              child: HandoffPage(
                children: [
                  GridView.builder(
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    itemCount: listings.length,
                    gridDelegate:
                        const SliverGridDelegateWithFixedCrossAxisCount(
                          crossAxisCount: 2,
                          mainAxisSpacing: 10,
                          crossAxisSpacing: 10,
                          childAspectRatio: 0.78,
                        ),
                    itemBuilder: (context, index) {
                      final listing = listings[index];
                      final match = ref.watch(listingScorerProvider)(listing);
                      final place = [
                        listing.locality,
                        formatInr(listing.rentInr),
                      ].where((part) => part.trim().isNotEmpty).join(' · ');
                      return HandoffPhotoCard(
                        cardKey: Key('listing-card-${listing.id}'),
                        title: listing.title,
                        subtitle: place,
                        image: _thumb(listing),
                        saved: true,
                        onTap: () =>
                            context.push(RoutePaths.listing(listing.id)),
                        onSave: () => unawaited(
                          ref
                              .read(discoveryProvider.notifier)
                              .toggleSave(listing.id),
                        ),
                        badge: match.showBadge
                            ? HandoffPill(
                                label: '${match.score}% Fit',
                                tone: HandoffTone.caution,
                              )
                            : null,
                      );
                    },
                  ),
                  const HandoffBanner(
                    text:
                        "We'll tell you if a saved home changes price or gets taken.",
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

Widget? _thumb(Listing listing) {
  if (listing.photoAssets.isEmpty) {
    return null;
  }
  final ref = listing.photoAssets.first;
  final child = switch (photoKind(ref)) {
    PhotoKind.asset => Image.asset(ref, fit: BoxFit.cover),
    PhotoKind.network => Image.network(ref, fit: BoxFit.cover),
    PhotoKind.dataUrl => () {
      final bytes = dataUrlBytes(ref);
      if (bytes == null) {
        return null;
      }
      return Image.memory(bytes, fit: BoxFit.cover);
    }(),
    PhotoKind.empty => null,
  };
  return child;
}
