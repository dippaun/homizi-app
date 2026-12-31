import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:homizi/core/config/app_config_provider.dart';
import 'package:homizi/core/format/inr.dart';
import 'package:homizi/core/l10n/translate.dart';
import 'package:homizi/core/media/photo_source.dart';
import 'package:homizi/core/routing/route_paths.dart';
import 'package:homizi/core/widgets/homizi_back.dart';
import 'package:homizi/core/widgets/state_views.dart';
import 'package:homizi/features/discovery/discovery_controller.dart';
import 'package:homizi/features/discovery/domain/listing.dart';
import 'package:homizi/features/discovery/feed_controller.dart';
import 'package:homizi/features/fit/fit_providers.dart';
import 'package:homizi/ui/design/hz.dart';
import 'package:homizi/ui/design/hz_audit_tenant.dart';
import 'package:homizi/ui/design/hz_social.dart';
import 'package:homizi/ui/kit/choice_photos.dart';
import 'package:homizi/ui/kit/kit.dart';

String _typeOf(Listing listing) => switch (listing.propertyType) {
  'private_room' || 'shared_room' || 'shared' || 'pg' => 'Rooms',
  'villa' || 'independent_house' => 'Villas',
  _ => 'Flats',
};

class SavedScreen extends ConsumerStatefulWidget {
  const SavedScreen({super.key});

  @override
  ConsumerState<SavedScreen> createState() => _SavedScreenState();
}

class _SavedScreenState extends ConsumerState<SavedScreen> {
  var _filter = 'All';

  @override
  Widget build(BuildContext context) {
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
    const kinds = ['All', 'Flats', 'Rooms', 'Villas'];
    final counts = {
      for (final kind in kinds)
        kind: kind == 'All'
            ? listings.length
            : listings.where((home) => _typeOf(home) == kind).length,
    };
    final shown = [
      for (final home in listings)
        if (_filter == 'All' || _typeOf(home) == _filter) home,
    ];
    final cities = {
      for (final home in listings)
        if (home.city.trim().isNotEmpty) home.city.trim(),
    };
    return Scaffold(
      backgroundColor: Colors.white,
      body: SafeArea(
        bottom: false,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            HzPlainTitleBar(
              title: 'Saved homes',
              titleStyle: listings.isEmpty
                  ? null
                  : Hz.serifName.copyWith(
                      fontSize: 25,
                      fontWeight: FontWeight.w600,
                    ),
              subtitle: listings.isEmpty
                  ? ''
                  : '${listings.length} home${listings.length == 1 ? '' : 's'}'
                        '${cities.length == 1 ? ' · ${cities.first}' : ''}',
              onBack: () => HomiziBackButton.leave(context),
            ),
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
              child: status == ViewStatus.empty
                  ? ListView(
                      padding: const EdgeInsets.fromLTRB(20, 10, 20, 110),
                      children: [
                        HzEmptyPage(
                          key: const Key('saved-empty'),
                          art: 'splash_homes',
                          badge: 'Saved homes stay here',
                          title: 'Nothing saved',
                          italic: 'yet',
                          body:
                              "Save homes you want to think about. We'll "
                              'tell you if the rent drops or the home gets '
                              'rented.',
                          steps: const [
                            ('glass_2bhk', 'Browse homes', 'Matched to you'),
                            ('step_rules', 'Tap save', 'On any home'),
                            ('scene_chat', 'Get alerts', 'Rent drops'),
                          ],
                          cta: 'Browse homes',
                          ctaKey: const Key('saved-empty-find'),
                          onCta: () => context.go(RoutePaths.explore),
                          footnote: 'Only you can see your saved homes',
                        ),
                      ],
                    )
                  : AsyncStateBody(
                      status: status,
                      loadingMessage: 'Loading saved homes…',
                      emptyTitle: 'No saved homes',
                      emptyAnimation: HomiziAnim.emptyListings,
                      emptyMessage: '',
                      errorTitle: 'Saved homes did not load',
                      errorMessage:
                          discovery.error ?? 'Retry to load saved homes.',
                      onRetry: () {
                        ref
                            .read(viewPreviewProvider('saved').notifier)
                            .setStatus(ViewStatus.ready);
                        if (ref.read(discoveryProvider).error != null) {
                          unawaited(
                            ref.read(discoveryProvider.notifier).refresh(),
                          );
                        }
                      },
                      child: ListView(
                        padding: const EdgeInsets.fromLTRB(20, 12, 20, 110),
                        children: [
                          SizedBox(
                            height: 38,
                            child: ListView(
                              scrollDirection: Axis.horizontal,
                              children: [
                                for (final kind in kinds)
                                  if (kind == 'All' || counts[kind]! > 0)
                                    Padding(
                                      padding: const EdgeInsets.only(right: 8),
                                      child: _KindPill(
                                        label: kind,
                                        count: counts[kind]!,
                                        selected: _filter == kind,
                                        onTap: () =>
                                            setState(() => _filter = kind),
                                      ),
                                    ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 14),
                          for (final listing in shown)
                            Padding(
                              padding: const EdgeInsets.only(bottom: 14),
                              child: _SavedCard(listing: listing),
                            ),
                        ],
                      ),
                    ),
            ),
          ],
        ),
      ),
    );
  }
}

class _KindPill extends StatelessWidget {
  const _KindPill({
    required this.label,
    required this.count,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final int count;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      key: Key('saved-filter-${label.toLowerCase()}'),
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        padding: const EdgeInsets.symmetric(horizontal: 14),
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: selected ? Hz.wash : Colors.white,
          borderRadius: BorderRadius.circular(99),
          border: Border.all(
            color: selected ? Hz.orange : Hz.line,
            width: selected ? 1.5 : 1,
          ),
        ),
        child: Text.rich(
          TextSpan(
            children: [
              TextSpan(text: '${homiziText(context, label)}  '),
              TextSpan(
                text: '$count',
                style: TextStyle(
                  fontWeight: FontWeight.w800,
                  color: selected ? Hz.accent : Hz.muted,
                ),
              ),
            ],
          ),
          style: TextStyle(
            fontSize: 13.5,
            fontWeight: FontWeight.w600,
            color: selected ? Hz.accent : Hz.ink,
          ),
        ),
      ),
    );
  }
}

class _SavedCard extends ConsumerWidget {
  const _SavedCard({required this.listing});

  final Listing listing;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // The one server score (flat_fit), the same % as every other screen.
    final score = watchListingFit(ref, listing.id)?.score;
    final photo = _thumb(listing);
    final line = [
      if (listing.locality.trim().isNotEmpty) listing.locality.trim(),
      if (listing.furnishing.trim().isNotEmpty)
        listing.furnishing.trim().replaceAll('_', '-'),
    ].join(' · ');
    final tags = <String>[
      if (listing.bedrooms > 0) '${listing.bedrooms} BHK',
      ...listing.amenities,
      ...listing.friendlyTags,
    ];
    final arts = <(String, String)>[];
    for (final tag in tags) {
      final asset = choicePhotoAsset(tag);
      if (asset != null && !arts.any((row) => row.$1 == asset)) {
        arts.add((asset, tag));
      }
      if (arts.length == 4) {
        break;
      }
    }
    return Material(
      key: Key('listing-card-${listing.id}'),
      color: Colors.white,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(22),
        side: const BorderSide(color: Color(0xFFF0EAE4)),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => context.push(RoutePaths.listing(listing.id)),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SizedBox(
              height: 176,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  photo ??
                      const ColoredBox(
                        color: Hz.wash,
                        child: Center(child: HzArt('glass_2bhk', size: 120)),
                      ),
                  if (score != null)
                    Positioned(
                      left: 12,
                      top: 12,
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 9,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(99),
                        ),
                        child: Text(
                          '$score% Fit',
                          style: const TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w800,
                            color: Hz.accent,
                          ),
                        ),
                      ),
                    ),
                  Positioned(
                    right: 10,
                    top: 10,
                    child: Material(
                      color: Colors.white,
                      shape: const CircleBorder(),
                      child: IconButton(
                        key: Key('saved-heart-${listing.id}'),
                        tooltip: homiziText(context, 'Remove save'),
                        onPressed: () => unawaited(
                          ref
                              .read(discoveryProvider.notifier)
                              .toggleSave(listing.id),
                        ),
                        icon: const Icon(
                          Icons.favorite_rounded,
                          color: Hz.orange,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(14, 12, 14, 14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    homiziText(context, listing.title),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: Hz.serifName.copyWith(fontSize: 18),
                  ),
                  if (line.isNotEmpty)
                    Text(
                      line,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontSize: 12.5, color: Hz.muted),
                    ),
                  const SizedBox(height: 4),
                  Text.rich(
                    TextSpan(
                      children: [
                        TextSpan(
                          text: formatInr(listing.rentInr),
                          style: Hz.display.copyWith(fontSize: 16),
                        ),
                        const TextSpan(
                          text: ' /month',
                          style: TextStyle(
                            fontSize: 12,
                            color: Hz.muted,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (arts.isNotEmpty) ...[
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        for (final row in arts)
                          Padding(
                            padding: const EdgeInsets.only(right: 14),
                            child: Column(
                              children: [
                                Container(
                                  width: 36,
                                  height: 36,
                                  padding: const EdgeInsets.all(4),
                                  decoration: BoxDecoration(
                                    shape: BoxShape.circle,
                                    border: Border.all(color: Hz.line),
                                  ),
                                  child: Image.asset(
                                    row.$1,
                                    fit: BoxFit.contain,
                                    excludeFromSemantics: true,
                                    errorBuilder: (_, _, _) => const SizedBox(),
                                  ),
                                ),
                                const SizedBox(height: 3),
                                Text(
                                  homiziText(context, row.$2),
                                  style: const TextStyle(
                                    fontSize: 10.5,
                                    fontWeight: FontWeight.w600,
                                    color: Hz.ink,
                                  ),
                                ),
                              ],
                            ),
                          ),
                      ],
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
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
    PhotoKind.network => Image.network(
      ref,
      fit: BoxFit.cover,
      frameBuilder: homiziPhotoFade,
    ),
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
