import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:homizi/core/format/inr.dart';
import 'package:homizi/core/l10n/translate.dart';
import 'package:homizi/features/broker/broker_chip.dart';
import 'package:homizi/features/discovery/domain/listing.dart'
    show parseListingPg;
import 'package:homizi/features/inventory/inventory_gateway.dart';
import 'package:homizi/features/inventory/inventory_providers.dart';
import 'package:homizi/features/listings/domain/listing_draft.dart';
import 'package:homizi/features/listings/domain/listing_wizard.dart';
import 'package:homizi/features/listings/listing_draft_controller.dart';
import 'package:homizi/features/listings/rent_cost_breakdown.dart';
import 'package:homizi/features/nearby/nearby_places_preview.dart';
import 'package:homizi/features/post_property/post_property_chrome.dart';
import 'package:homizi/features/publish/publish_gate.dart';
import 'package:homizi/ui/design/hz.dart';
import 'package:homizi/ui/design/hz_wizard.dart';
import 'package:homizi/ui/kit/choice_photos.dart';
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
    final deposit = int.tryParse(draft.depositText.trim());
    final title = draft.title.trim().isEmpty
        ? 'Untitled home'
        : draft.title.trim();
    final place = [
      if (draft.locality.trim().isNotEmpty) draft.locality.trim(),
      if (draft.city.trim().isNotEmpty) draft.city.trim(),
    ].join(', ');
    PhotoSlot? cover;
    for (final photo in draft.photos) {
      if (photo.bytes != null && (cover == null || photo.isPrimary)) {
        cover = photo;
      }
    }
    String? configLabel;
    for (final option in configurationOptions) {
      if (option.$1 == draft.configuration) {
        configLabel = option.$2;
      }
    }
    final furnishing = draft.furnishing.replaceAll('_', ' ').trim();
    final tiles = <(String, String)>[
      if (rent != null) (formatInr(rent), 'per month'),
      if (deposit != null && deposit > 0) (formatInr(deposit), 'deposit'),
      if (draft.possessionDate.trim().isNotEmpty)
        (draft.possessionDate.trim(), 'available'),
    ];
    final configArt = switch (draft.configuration) {
      '1rk' => 'bhk_1rk',
      '1bhk' => 'bhk_1',
      '2bhk' => 'bhk_2',
      '3bhk' => 'bhk_3',
      '4bhk' || '4plus' => 'bhk_4',
      _ => null,
    };
    final furnishArt = switch (draft.furnishing) {
      'furnished' || 'semi_furnished' || 'unfurnished' => draft.furnishing,
      _ => null,
    };
    final pg = parseListingPg(draft.pgJson);
    final pgRooms = pg?.rooms;
    final pgBeds = pg?.beds;
    final specs = <(String?, String, String)>[
      if (configLabel != null)
        (
          configArt == null ? null : 'assets/images/choice/$configArt.webp',
          configLabel,
          'Size',
        ),
      if (furnishing.isNotEmpty)
        (
          furnishArt == null ? null : 'assets/images/choice/$furnishArt.webp',
          furnishing,
          'furnishing',
        ),
      if (draft.bathrooms != null && draft.bathrooms! > 0)
        (
          null,
          '${draft.bathrooms}',
          draft.bathrooms == 1 ? 'bathroom' : 'bathrooms',
        ),
      if (pgRooms != null) (null, '$pgRooms', 'rooms'),
      if (pgBeds != null) (null, '$pgBeds', 'beds'),
      if (draft.occupancy > 0) (null, '${draft.occupancy}', 'occupancy'),
    ];
    final rules = [
      ...draft.restrictions.map(listingRestrictionLabel),
      ...draft.suitability.map(listingSuitabilityLabel),
    ];
    return Scaffold(
      backgroundColor: Colors.white,
      bottomNavigationBar: Material(
        color: Colors.white,
        child: SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 12),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (_note != null) ...[
                  Text(
                    homiziText(context, _note!),
                    key: const Key('listing-publish-note'),
                    style: const TextStyle(color: Hz.ink, fontSize: 13.5),
                  ),
                  const SizedBox(height: 8),
                ],
                Row(
                  children: [
                    Expanded(
                      child: HzOutlineButton(
                        label: 'Back to edit',
                        onPressed: () => handoffLeave(context),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: PostGradientButton(
                        buttonKey: const Key('listing-publish'),
                        label: _busy ? 'Publishing…' : 'Looks good',
                        busy: _busy,
                        ready: blockers.isEmpty,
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
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.only(bottom: 24),
        children: [
          SizedBox(
            height: 300,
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
                Positioned(
                  left: 16,
                  right: 16,
                  top: MediaQuery.paddingOf(context).top + 12,
                  child: Row(
                    children: [
                      HzBackButton(onPressed: () => handoffLeave(context)),
                      const Spacer(),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 8,
                        ),
                        decoration: BoxDecoration(
                          color: const Color(0x99172033),
                          borderRadius: BorderRadius.circular(20),
                        ),
                        child: Text(
                          homiziText(context, 'Preview: what tenants see'),
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 12.5,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          Transform.translate(
            offset: const Offset(0, -20),
            child: Container(
              decoration: const BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
              ),
              padding: const EdgeInsets.fromLTRB(20, 18, 20, 0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      const _GreenPill('Verified owner'),
                      Text(
                        homiziText(
                          context,
                          '${draft.photos.length} photos · '
                          '${photosVerified ? 'Photos checked' : 'Photos declared'}',
                        ),
                        style: const TextStyle(
                          color: Hz.muted,
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Text(
                    homiziText(context, title),
                    style: Hz.display.copyWith(fontSize: 26, height: 1.2),
                  ),
                  if (place.isNotEmpty) ...[
                    const SizedBox(height: 6),
                    Row(
                      children: [
                        const Icon(
                          Icons.location_on_outlined,
                          size: 16,
                          color: Hz.muted,
                        ),
                        const SizedBox(width: 4),
                        Expanded(
                          child: Text(
                            place,
                            style: const TextStyle(
                              color: Hz.muted,
                              fontSize: 13.5,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                  if (tiles.isNotEmpty) ...[
                    const SizedBox(height: 16),
                    Row(
                      children: [
                        for (var i = 0; i < tiles.length; i++) ...[
                          if (i > 0) const SizedBox(width: 10),
                          Expanded(child: _PriceTile(tiles[i])),
                        ],
                      ],
                    ),
                  ],
                  if (specs.isNotEmpty) ...[
                    const SizedBox(height: 18),
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        for (final spec in specs)
                          Expanded(child: _SpecTile(spec)),
                      ],
                    ),
                  ],
                  const SizedBox(height: 18),
                  const _FitCard(),
                  if (draft.amenities.isNotEmpty) ...[
                    const SizedBox(height: 24),
                    const _Heading("What's in the home"),
                    const SizedBox(height: 12),
                    _ArtGrid(
                      labels: draft.amenities.map(listingAmenityLabel).toList(),
                    ),
                  ],
                  if (rules.isNotEmpty) ...[
                    const SizedBox(height: 24),
                    const _Heading('House rules'),
                    const SizedBox(height: 12),
                    _ArtGrid(labels: rules),
                  ],
                  const SizedBox(height: 24),
                  NearbyPlacesPreview(
                    cacheKey: 'draft-${draft.city}-${draft.locality}',
                    city: draft.city,
                    locality: draft.locality,
                    latitude: draft.latitude,
                    longitude: draft.longitude,
                  ),
                  const SizedBox(height: 16),
                  RentCostBreakdown(
                    cost: RentingCost.fromDraft(draft),
                    detailed: draft.listingIntent.isNotEmpty,
                  ),
                  if ((draft.maintenanceInr ?? 0) > 0) ...[
                    const SizedBox(height: 8),
                    Text(
                      homiziText(
                        context,
                        'Maintenance ${formatInr(draft.maintenanceInr!)}',
                      ),
                      style: const TextStyle(color: Hz.ink, fontSize: 13.5),
                    ),
                  ],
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
                  const SizedBox(height: 20),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const HzArt('scene_verified', size: 40),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Text(
                          homiziText(
                            context,
                            draft.addressLine.trim().isEmpty
                                ? 'Others would see the locality, not a street address. Contact details are not part of this preview.'
                                : 'A street address is saved on this draft. Others see only the locality until a visit is agreed. Contact details are not part of this preview.',
                          ),
                          style: const TextStyle(
                            color: Hz.muted,
                            fontSize: 13,
                            height: 1.45,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  if (blockers.isEmpty)
                    Text(
                      homiziText(
                        context,
                        'Local checks passed. The server still has to accept publish.',
                      ),
                      style: const TextStyle(color: Hz.muted, fontSize: 13),
                    )
                  else ...[
                    Text(
                      homiziText(
                        context,
                        'Publish stays off until these are fixed:',
                      ),
                      style: const TextStyle(
                        color: Hz.danger,
                        fontSize: 13.5,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 8),
                    for (final blocker in blockers)
                      Text(
                        homiziText(context, '• $blocker'),
                        style: const TextStyle(color: Hz.ink, fontSize: 13),
                      ),
                  ],
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _GreenPill extends StatelessWidget {
  const _GreenPill(this.label);

  final String label;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: const Color(0xFFE6F4EA),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(
            Icons.verified_user_outlined,
            size: 14,
            color: Color(0xFF1E6B3A),
          ),
          const SizedBox(width: 5),
          Text(
            homiziText(context, label),
            style: const TextStyle(
              color: Color(0xFF1E6B3A),
              fontSize: 12.5,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }
}

class _PriceTile extends StatelessWidget {
  const _PriceTile(this.tile);

  final (String, String) tile;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(12, 12, 8, 12),
      decoration: BoxDecoration(
        gradient: hzWizardGradient,
        borderRadius: BorderRadius.circular(16),
        boxShadow: const [
          BoxShadow(
            color: Color(0x33D63E12),
            blurRadius: 14,
            offset: Offset(0, 6),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(
              tile.$1,
              style: const TextStyle(
                color: Colors.white,
                fontSize: 17,
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
          const SizedBox(height: 4),
          Text(
            homiziText(context, tile.$2),
            style: const TextStyle(color: Colors.white, fontSize: 12),
          ),
        ],
      ),
    );
  }
}

class _SpecTile extends StatelessWidget {
  const _SpecTile(this.spec);

  final (String?, String, String) spec;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        if (spec.$1 != null)
          SizedBox(
            width: 52,
            height: 52,
            child: Image.asset(
              spec.$1!,
              fit: BoxFit.contain,
              excludeFromSemantics: true,
              errorBuilder: (_, _, _) => const SizedBox.shrink(),
            ),
          )
        else
          const SizedBox(height: 52),
        const SizedBox(height: 6),
        Text(
          homiziText(context, spec.$2),
          textAlign: TextAlign.center,
          style: const TextStyle(
            color: Hz.ink,
            fontSize: 15,
            fontWeight: FontWeight.w800,
          ),
        ),
        Text(
          homiziText(context, spec.$3),
          textAlign: TextAlign.center,
          style: const TextStyle(color: Hz.muted, fontSize: 12),
        ),
      ],
    );
  }
}

class _FitCard extends StatelessWidget {
  const _FitCard();

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        gradient: hzWizardGradient,
        borderRadius: BorderRadius.circular(20),
        boxShadow: const [
          BoxShadow(
            color: Color(0x40D63E12),
            blurRadius: 22,
            offset: Offset(0, 10),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(20),
            ),
            child: Text(
              homiziText(context, 'THEIR FIT'),
              style: const TextStyle(
                color: Hz.accent,
                fontSize: 11.5,
                fontWeight: FontWeight.w800,
                letterSpacing: 0.8,
              ),
            ),
          ),
          const SizedBox(height: 10),
          Text(
            homiziText(context, 'Each tenant sees their own Fit'),
            style: const TextStyle(
              color: Colors.white,
              fontSize: 16,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            homiziText(context, 'Based on their budget, commute and lifestyle'),
            style: const TextStyle(color: Colors.white, fontSize: 13),
          ),
        ],
      ),
    );
  }
}

class _Heading extends StatelessWidget {
  const _Heading(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    return Text(
      homiziText(context, text),
      style: Hz.display.copyWith(fontSize: 18),
    );
  }
}

/// Four-column grid of HOMIZI pictures with a name under each.
class _ArtGrid extends StatelessWidget {
  const _ArtGrid({required this.labels});

  final List<String> labels;

  @override
  Widget build(BuildContext context) {
    return Wrap(
      runSpacing: 14,
      children: [
        for (final label in labels)
          FractionallySizedBox(
            widthFactor: 0.25,
            child: Column(
              children: [
                SizedBox(
                  width: 40,
                  height: 40,
                  child: switch (choicePhotoAsset(label)) {
                    final String asset => Image.asset(
                      asset,
                      fit: BoxFit.contain,
                      excludeFromSemantics: true,
                      errorBuilder: (_, _, _) => const SizedBox.shrink(),
                    ),
                    null => const Icon(
                      Icons.check_circle_outline,
                      color: Hz.accent,
                    ),
                  },
                ),
                const SizedBox(height: 6),
                Text(
                  homiziText(context, label),
                  textAlign: TextAlign.center,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: Hz.ink,
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }
}
