import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:homizi/core/format/inr.dart';
import 'package:homizi/core/l10n/translate.dart';
import 'package:homizi/core/theme/homizi_colors.dart';
import 'package:homizi/features/broker/broker_chip.dart';
import 'package:homizi/features/inventory/inventory_gateway.dart';
import 'package:homizi/features/inventory/inventory_providers.dart';
import 'package:homizi/features/listings/domain/listing_draft.dart';
import 'package:homizi/features/listings/domain/listing_wizard.dart';
import 'package:homizi/features/listings/listing_draft_controller.dart';
import 'package:homizi/features/listings/rent_cost_breakdown.dart';
import 'package:homizi/features/nearby/nearby_places_preview.dart';
import 'package:homizi/features/publish/publish_gate.dart';
import 'package:homizi/ui/kit/kit.dart';

class ListingPreviewScreen extends ConsumerStatefulWidget {
  const ListingPreviewScreen({super.key});

  @override
  ConsumerState<ListingPreviewScreen> createState() =>
      _ListingPreviewScreenState();
}

class _ListingPreviewScreenState extends ConsumerState<ListingPreviewScreen> {
  var _busy = false;
  String? _note;

  Future<void> _publish() async {
    if (!await requireSignedInToPublish(context, ref)) {
      return;
    }
    if (!mounted) {
      return;
    }
    setState(() => _busy = true);
    final draft = ref.read(listingDraftProvider);
    try {
      final result = await ref
          .read(inventoryGatewayProvider)
          .publishListing(draft);
      if (!mounted) {
        return;
      }
      ref.read(listingDraftProvider.notifier).update(result.draft);
      final shown = await finishListingPublish(context, ref, result: result);
      if (!mounted) {
        return;
      }
      if (shown) {
        setState(() => _busy = false);
        return;
      }
      setState(() {
        _note = result.message;
        _busy = false;
      });
    } on InventoryFailure catch (error) {
      if (!mounted) {
        return;
      }
      setState(() {
        _note = error.message;
        _busy = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final draft = ref.watch(listingDraftProvider);
    final blockers = releaseGaps(draft);
    final photosVerified = draftPhotosVerified(draft);
    final rent = draft.rentInr;
    final title = draft.title.trim().isEmpty
        ? 'Untitled home'
        : draft.title.trim();
    final place = [
      if (draft.locality.trim().isNotEmpty) draft.locality.trim(),
      if (draft.city.trim().isNotEmpty) draft.city.trim(),
    ].join(' · ');
    final rentLine = rent == null ? '' : '${formatInr(rent)} / month';
    final heroLine = [
      if (place.isNotEmpty) place,
      if (rentLine.isNotEmpty) rentLine,
    ].join(' · ');
    PhotoSlot? cover;
    for (final photo in draft.photos) {
      if (photo.bytes != null && (cover == null || photo.isPrimary)) {
        cover = photo;
      }
    }
    return HandoffScaffold(
      bar: HandoffBar(title: 'Preview', onBack: () => handoffLeave(context)),
      bottom: HandoffBottomBar(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (_note != null) ...[
              Text(
                homiziText(context, _note!),
                key: const Key('listing-publish-note'),
              ),
              const SizedBox(height: 8),
            ],
            Row(
              children: [
                Expanded(
                  child: HandoffSecondaryCta(
                    label: 'Back to edit',
                    onPressed: () => handoffLeave(context),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: HandoffCta(
                    buttonKey: const Key('listing-publish'),
                    label: _busy ? 'Publishing…' : 'Looks good',
                    busy: _busy,
                    onPressed: blockers.isEmpty && !_busy
                        ? () => unawaited(_publish())
                        : null,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
      body: ListView(
        padding: EdgeInsets.zero,
        children: [
          Container(
            height: 44,
            color: HomiziColors.ink,
            alignment: Alignment.center,
            child: const Text(
              'Preview: this is what tenants see',
              style: TextStyle(
                fontFamily: 'Inter',
                color: HomiziColors.white,
                fontWeight: FontWeight.w700,
                fontSize: 13.5,
              ),
            ),
          ),
          SizedBox(
            height: 220,
            child: Stack(
              fit: StackFit.expand,
              children: [
                if (cover?.bytes != null)
                  Image.memory(cover!.bytes!, fit: BoxFit.cover)
                else
                  const DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                        colors: [Color(0xFFFFE7C2), Color(0xFFF6F5F3)],
                      ),
                    ),
                  ),
                const DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [Color(0x00171A21), Color(0xC7171A21)],
                    ),
                  ),
                ),
                Positioned(
                  left: 16,
                  right: 16,
                  bottom: 16,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        homiziText(context, title),
                        style: handoffHeadline.copyWith(
                          color: HomiziColors.white,
                        ),
                      ),
                      if (heroLine.isNotEmpty)
                        Text(
                          heroLine,
                          style: handoffLabel.copyWith(
                            color: HomiziColors.white,
                          ),
                        ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 24),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    const HandoffPill(
                      label: 'Verified owner',
                      icon: Icons.verified_outlined,
                      tone: HandoffTone.success,
                    ),
                    HandoffPill(
                      label: photosVerified
                          ? 'Photos checked'
                          : 'Photos declared',
                      tone: photosVerified
                          ? HandoffTone.neutral
                          : HandoffTone.caution,
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                const HandoffSection(
                  child: Row(
                    children: [
                      IconTile(
                        icon: Icons.donut_large,
                        meaning: IconTileMeaning.alerts,
                        label: 'Fit',
                      ),
                      SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Each tenant sees their own Fit',
                              style: handoffBody,
                            ),
                            Text(
                              'Based on their budget, commute and lifestyle',
                              style: handoffLabel,
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
                NearbyPlacesPreview(
                  cacheKey: 'draft-${draft.city}-${draft.locality}',
                  city: draft.city,
                  locality: draft.locality,
                  latitude: draft.latitude,
                  longitude: draft.longitude,
                ),
                const SizedBox(height: 8),
                const Text(
                  'Exact address hidden · phone number hidden',
                  style: handoffLabel,
                ),
                const SizedBox(height: 8),
                RentCostBreakdown(
                  cost: RentingCost.fromDraft(draft),
                  detailed: draft.listingIntent.isNotEmpty,
                ),
                const SizedBox(height: 8),
                Text(homiziText(context, '${draft.photos.length} photos')),
                const SizedBox(height: 8),
                Text(
                  homiziText(
                    context,
                    'Occupancy ${draft.occupancy} · ${draft.furnishing.replaceAll('_', ' ')}',
                  ),
                ),
                if ((draft.maintenanceInr ?? 0) > 0)
                  Text(
                    homiziText(
                      context,
                      'Maintenance ${formatInr(draft.maintenanceInr!)}',
                    ),
                  ),
                if (draft.listedBy == 'broker') ...[
                  const SizedBox(height: 8),
                  const BrokerChip(),
                  if (draft.brokerageTerms.trim().isNotEmpty)
                    Text(homiziText(context, draft.brokerageTerms.trim())),
                ],
                if ((draft.brokerageInr ?? 0) > 0)
                  Text(
                    homiziText(
                      context,
                      'Other charges ${formatInr(draft.brokerageInr!)}',
                    ),
                  ),
                if (draft.amenities.isNotEmpty)
                  Text(
                    homiziText(
                      context,
                      draft.amenities.map(listingAmenityLabel).join(', '),
                    ),
                  ),
                if (draft.restrictions.isNotEmpty)
                  Text(
                    homiziText(
                      context,
                      draft.restrictions
                          .map(listingRestrictionLabel)
                          .join(', '),
                    ),
                  ),
                if (draft.suitability.isNotEmpty)
                  Text(
                    homiziText(
                      context,
                      draft.suitability.map(listingSuitabilityLabel).join(', '),
                    ),
                  ),
                const SizedBox(height: 16),
                Text(
                  homiziText(
                    context,
                    draft.addressLine.trim().isEmpty
                        ? 'Others would see the locality, not a street address. Contact details are not part of this preview.'
                        : 'A street address is saved on this draft. Others see only the locality until a visit is agreed. Contact details are not part of this preview.',
                  ),
                ),
                const SizedBox(height: 16),
                if (blockers.isEmpty)
                  Text(
                    homiziText(
                      context,
                      'Local checks passed. The server still has to accept publish.',
                    ),
                  )
                else ...[
                  Text(
                    homiziText(
                      context,
                      'Publish stays off until these are fixed:',
                    ),
                  ),
                  const SizedBox(height: 8),
                  for (final blocker in blockers)
                    Text(homiziText(context, '• $blocker')),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}
