import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:homizi/core/format/inr.dart';
import 'package:homizi/core/format/place_label.dart';
import 'package:homizi/core/l10n/translate.dart';
import 'package:homizi/core/routing/route_paths.dart';
import 'package:homizi/core/widgets/listing_widgets.dart';
import 'package:homizi/features/discovery/discovery_controller.dart';
import 'package:homizi/features/discovery/domain/listing.dart';
import 'package:homizi/features/discovery/domain/listing_filters.dart';
import 'package:homizi/features/fit/fit_providers.dart';
import 'package:homizi/features/fit/fit_result.dart';
import 'package:homizi/features/home/home_kit.dart';
import 'package:homizi/shared/widgets/homizi_match_card.dart';
import 'package:homizi/ui/design/hz.dart';

/// Short chips for the filters a person applied, in the canvas order:
/// bedrooms, budget, furnishing, then the yes/no rules.
List<String> appliedFilterChips(ListingFilters f) {
  final chips = <String>[];
  if (f.bedrooms != null && f.bedrooms! > 0) {
    chips.add('${f.bedrooms} BHK');
  }
  final max = f.budgetMaxInr;
  final min = f.budgetMinInr;
  if (max != null && min != null && min > 0) {
    chips.add('${formatInrCompact(min)}–${formatInrCompact(max)}');
  } else if (max != null) {
    chips.add('Under ${formatInrCompact(max)}');
  } else if (min != null && min > 0) {
    chips.add('From ${formatInrCompact(min)}');
  }
  switch (f.furnishing) {
    case 'furnished':
      chips.add('Furnished');
    case 'semi_furnished':
      chips.add('Semi-furnished');
    case 'unfurnished':
      chips.add('Unfurnished');
  }
  if (f.petsAllowed ?? false) {
    chips.add('Pets OK');
  }
  if (f.nonVegAllowed ?? false) {
    chips.add('Non-veg OK');
  }
  if (f.parking ?? false) {
    chips.add('Parking');
  }
  if (f.gatedSociety ?? false) {
    chips.add('Gated');
  }
  if (f.verifiedHostsOnly) {
    chips.add('Verified owners');
  }
  if (f.photosOnly) {
    chips.add('With photos');
  }
  return chips;
}

String _metaLine(Listing l) {
  final parts = <String>[];
  if (l.bedroomsGiven && l.bedrooms > 0 && l.pg == null) {
    parts.add('${l.bedrooms} bed');
  }
  if (l.areaSqft != null && l.areaSqft! > 0) {
    parts.add('${formatIndianDigits(l.areaSqft!)} sq ft');
  }
  parts.addAll(kitListingFacts(l).where((f) => !f.endsWith(' bed')).take(2));
  return parts.join(' · ');
}

/// Canvas Results card: photo on the left with a photo count, match pill,
/// save heart, title, place, facts, price and the verified owner line, and
/// a "Matches you" strip with the server's matched factors.
class ResultsListCard extends ConsumerWidget {
  const ResultsListCard({required this.listing, super.key});

  final Listing listing;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final frames = homiziCardPhotos(listing.photoAssets, seed: listing.id);
    final saved = ref.watch(
      discoveryProvider.select((s) => s.savedIds.contains(listing.id)),
    );
    final fit = watchListingFit(ref, listing.id);
    final matched = [
      for (final f in fit?.factors ?? const <FitFactor>[])
        if (f.state == 'full' && f.label.trim().isNotEmpty) f.label.trim(),
    ].take(5).toList();
    final meta = _metaLine(listing);
    final pg = listing.pg?.lowest;
    return DecoratedBox(
      decoration: Hz.card(),
      child: Material(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(20),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          key: Key('results-card-${listing.id}'),
          onTap: () => unawaited(context.push(RoutePaths.listing(listing.id))),
          child: Padding(
            padding: const EdgeInsets.all(10),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    ClipRRect(
                      borderRadius: BorderRadius.circular(14),
                      child: SizedBox(
                        width: 118,
                        height: 128,
                        child: Stack(
                          fit: StackFit.expand,
                          children: [
                            ListingPhoto(
                              asset: frames.isEmpty ? null : frames.first,
                              fallbackAsset: homiziFallbackPhoto(
                                '${listing.id}-stand-in',
                              ),
                              semanticLabel: listing.title,
                            ),
                            if (frames.length > 1)
                              Positioned(
                                left: 6,
                                bottom: 6,
                                child: Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 7,
                                    vertical: 3,
                                  ),
                                  decoration: BoxDecoration(
                                    color: const Color(0xB3172033),
                                    borderRadius: BorderRadius.circular(99),
                                  ),
                                  child: Text(
                                    '1/${frames.length}',
                                    style: const TextStyle(
                                      fontSize: 11,
                                      fontWeight: FontWeight.w700,
                                      color: Colors.white,
                                    ),
                                  ),
                                ),
                              ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: SizedBox(
                        height: 128,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                if (fit?.score != null)
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 8,
                                      vertical: 3,
                                    ),
                                    decoration: BoxDecoration(
                                      color: const Color(0xFFFFF1EB),
                                      borderRadius: BorderRadius.circular(99),
                                    ),
                                    child: Text(
                                      homiziText(
                                        context,
                                        '${fit!.score}% match',
                                      ),
                                      style: const TextStyle(
                                        fontSize: 12,
                                        fontWeight: FontWeight.w700,
                                        color: Color(0xFFCC3015),
                                      ),
                                    ),
                                  ),
                                const Spacer(),
                                Semantics(
                                  button: true,
                                  label: homiziText(
                                    context,
                                    saved ? 'Saved' : 'Save',
                                  ),
                                  excludeSemantics: true,
                                  child: GestureDetector(
                                    key: Key('results-save-${listing.id}'),
                                    behavior: HitTestBehavior.opaque,
                                    onTap: () => unawaited(
                                      ref
                                          .read(discoveryProvider.notifier)
                                          .toggleSave(listing.id),
                                    ),
                                    child: Padding(
                                      padding: const EdgeInsets.all(2),
                                      child: Icon(
                                        saved
                                            ? Icons.favorite
                                            : Icons.favorite_border,
                                        size: 20,
                                        color: saved ? Hz.orange : Hz.ink,
                                      ),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 4),
                            Text(
                              listing.title,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontFamily: 'PlusJakartaSans',
                                fontSize: 15.5,
                                fontWeight: FontWeight.w700,
                                color: Hz.ink,
                              ),
                            ),
                            const SizedBox(height: 3),
                            Text(
                              listingCardPlaceLine(
                                listing.locality,
                                listing.city,
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontSize: 12.5,
                                color: Hz.muted,
                              ),
                            ),
                            if (meta.isNotEmpty) ...[
                              const SizedBox(height: 3),
                              Text(
                                homiziText(context, meta),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontSize: 12.5,
                                  color: Hz.muted,
                                ),
                              ),
                            ],
                            const Spacer(),
                            Row(
                              crossAxisAlignment: CrossAxisAlignment.end,
                              children: [
                                Flexible(
                                  child: Text.rich(
                                    TextSpan(
                                      text: formatInr(pg ?? listing.rentInr),
                                      style: const TextStyle(
                                        fontFamily: 'PlusJakartaSans',
                                        fontSize: 17,
                                        fontWeight: FontWeight.w800,
                                        color: Hz.ink,
                                      ),
                                      children: [
                                        TextSpan(
                                          text: homiziText(
                                            context,
                                            pg == null ? '/mo' : '/bed',
                                          ),
                                          style: const TextStyle(
                                            fontFamily: 'Inter',
                                            fontSize: 12,
                                            fontWeight: FontWeight.w400,
                                            color: Hz.muted,
                                          ),
                                        ),
                                      ],
                                    ),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ),
                                if (listing.hostVerified) ...[
                                  const SizedBox(width: 6),
                                  const Icon(
                                    Icons.verified_user_outlined,
                                    size: 13,
                                    color: Hz.muted,
                                  ),
                                  const SizedBox(width: 4),
                                  Text(
                                    homiziText(context, 'Verified owner'),
                                    style: const TextStyle(
                                      fontSize: 11.5,
                                      fontWeight: FontWeight.w600,
                                      color: Hz.muted,
                                    ),
                                  ),
                                ],
                              ],
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
                if (matched.isNotEmpty) ...[
                  const SizedBox(height: 12),
                  _MatchesYou(labels: matched),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// `.mfit`: a warm strip with the MATCHES YOU label and ticked factors.
class _MatchesYou extends StatelessWidget {
  const _MatchesYou({required this.labels});

  final List<String> labels;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(10, 8, 10, 10),
      decoration: BoxDecoration(
        color: const Color(0xFFFFF4EE),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
            decoration: BoxDecoration(
              color: Hz.orange,
              borderRadius: BorderRadius.circular(99),
            ),
            child: Text(
              '★ ${homiziText(context, 'MATCHES YOU')}',
              style: const TextStyle(
                fontSize: 10.5,
                letterSpacing: 0.8,
                fontWeight: FontWeight.w800,
                color: Colors.white,
              ),
            ),
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              for (final label in labels)
                Container(
                  height: 26,
                  padding: const EdgeInsets.only(left: 4, right: 9),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(99),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Container(
                        width: 16,
                        height: 16,
                        decoration: const BoxDecoration(
                          color: Hz.orange,
                          shape: BoxShape.circle,
                        ),
                        child: const Icon(
                          Icons.check_rounded,
                          size: 11,
                          color: Colors.white,
                        ),
                      ),
                      const SizedBox(width: 5),
                      Text(
                        homiziText(context, label),
                        style: const TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w700,
                          color: Hz.ink,
                        ),
                      ),
                    ],
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }
}
