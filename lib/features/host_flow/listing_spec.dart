import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:homizi/core/format/inr.dart';
import 'package:homizi/core/l10n/translate.dart';
import 'package:homizi/core/theme/homizi_colors.dart';
import 'package:homizi/features/host_flow/host_flow_chrome.dart';
import 'package:homizi/features/inventory/inventory_providers.dart';
import 'package:homizi/features/listings/domain/listing_draft.dart';
import 'package:homizi/features/listings/domain/listing_wizard.dart';

/// Spec page 4 numbers location and nearby both as 2/8, then living as 4/8.
const listingFlowBadges = <String>[
  '1/8',
  '2/8',
  '3/8',
  '4/8',
  '5/8',
  '6/8',
  '7/8',
  '8/8',
];

const listingFlowTitles = <String>[
  'Start Listing Your Property',
  'Add Property Location',
  'Nearby Places (Auto-detected)',
  'Property & Living Details',
  'House Rules & Tenant Preference',
  'Services, Flatmates & Availability',
  'Rent & Charges',
  'Upload Property Photos',
];

const listingFlowSubtitles = <String>[
  'Choose what you want to list',
  'Enter the locality and building. Allow location if you want this device to help. Nearby places are filled only when maps returns them.',
  'Approximate distance and time. Edit any place maps found, or the estimate.',
  'Add important details about your property.',
  'Set your preferences to find the right tenants.',
  'Add more details about services and availability.',
  'Be transparent about all costs.',
  'Minimum 3 photos required. Follow the sequence.',
];

const listingFlowSection = <String>[
  'I want to list',
  'Location Details',
  'Nearby places',
  'Property Details',
  'House Rules & Preferences',
  'Additional Details',
  'Rent & Charges',
  'Property Photos',
];

class ListingIntroPage extends StatelessWidget {
  const ListingIntroPage({
    required this.onBack,
    required this.onContinue,
    super.key,
  });

  final VoidCallback onBack;
  final VoidCallback onContinue;

  @override
  Widget build(BuildContext context) {
    const points = <(IconData, Color, String, String)>[
      (
        Icons.verified_outlined,
        HomiziColors.accent,
        'Build Trust',
        'Verified listings get more inquiries.',
      ),
      (
        Icons.groups_outlined,
        HomiziColors.success,
        'Find the Right Tenants',
        'Clear details help you get matched quickly.',
      ),
      (
        Icons.schedule_outlined,
        HomiziColors.ink,
        'Faster Renting',
        'Well-detailed listings get matched quickly.',
      ),
      (
        Icons.shield_outlined,
        HomiziColors.accent,
        'Safe & Transparent',
        'Everyone knows what to expect.',
      ),
    ];
    return FlowPage(
      pageKey: const Key('listing-intro'),
      backKey: const Key('listing-flow-back'),
      onBack: onBack,
      title: 'List Your Property in Just a Few Steps',
      subtitle: 'Add complete details and photos to attract the right tenants.',
      footer: FlowContinueButton(
        buttonKey: const Key('listing-intro-continue'),
        label: 'Continue',
        onPressed: onContinue,
      ),
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  children: [
                    for (final point in points)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 12),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Icon(point.$1, color: point.$2, size: 22),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    homiziText(context, point.$3),
                                    style: const TextStyle(
                                      fontFamily: 'PlusJakartaSans',
                                      fontWeight: FontWeight.w800,
                                      color: HomiziColors.ink,
                                    ),
                                  ),
                                  Text(
                                    homiziText(context, point.$4),
                                    style: const TextStyle(
                                      fontFamily: 'Inter',
                                      fontSize: 12,
                                      color: HomiziColors.inkSoft,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              ClipRRect(
                borderRadius: BorderRadius.circular(18),
                child: Image.asset(
                  'assets/images/real/apartment.webp',
                  width: 116,
                  height: 168,
                  fit: BoxFit.cover,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          const FlowBanner(lines: ['List with Confidence', 'Rent Faster']),
        ],
      ),
    );
  }
}

/// First page after Post Your Property or Become Host. Spec page 7.
class ListingTransparencyPage extends StatelessWidget {
  const ListingTransparencyPage({
    required this.onBack,
    required this.onContinue,
    super.key,
  });

  final VoidCallback onBack;
  final VoidCallback onContinue;

  @override
  Widget build(BuildContext context) {
    const checklist = <(IconData, String, String)>[
      (
        Icons.article_outlined,
        'Basic Details',
        'Title, category, property type, rent, deposit, location etc.',
      ),
      (
        Icons.home_work_outlined,
        'Property Details',
        'Size, floor, furnishing, availability and more',
      ),
      (Icons.star_outline, 'Amenities', 'Facilities and features'),
      (Icons.rule_outlined, 'House Rules', 'Visitors, rules, pets, etc.'),
      (
        Icons.photo_library_outlined,
        'Photos & Video',
        'Minimum 3 photos (Room → Kitchen → WC → Hall → Balcony → Building)',
      ),
      (
        Icons.info_outline,
        'Additional Info',
        'Nearby places, views, contact visibility',
      ),
    ];
    const groups = <(String, List<String>)>[
      (
        'Basic Information',
        [
          'Listing title',
          'Flat category (Owner / Broker / Paying Guest / Owner)',
          'Property type (Flat / Room / PG / Shared space / Whole flat)',
          'Rent (per month)',
          'Security deposit',
          'Preferred tenant type',
          'Availability / Move-in date',
        ],
      ),
      (
        'Amenities & Features',
        [
          'Wi-Fi',
          'AC',
          'Geyser',
          'Parking (Car / Bike)',
          'Lift',
          'Power backup',
          'Modular kitchen',
          'Wardrobe',
          'Beds / Mattress',
          'Washing machine',
          'Refrigerator',
          'Other amenities (free text)',
        ],
      ),
      (
        'Location & Nearby',
        [
          'Landmark / nearby places',
          'Distance from metro station',
          'Distance from bus station',
          'Distance from office / college',
          'Nearby facilities (market, hospital, gym, etc.)',
        ],
      ),
      (
        'Photos & Video (Mandatory)',
        [
          'Minimum 3 photos',
          'Follow the correct sequence (Room → Kitchen → WC → Hall → Balcony → Building exterior)',
          'Short video optional (likely visit request)',
          'Show the entire space clearly',
        ],
      ),
      (
        'Property Details',
        [
          'Address & locality',
          'City',
          'Floor number',
          'Total floors',
          'Built-up / Carpet area (sq. ft.)',
          'Number of bedrooms',
          'Number of bathrooms',
          'Property age',
          'Furnishing (Furnished / Semi / Unfurnished)',
          'Facing (East / West / North / South)',
          'Suitable for (Single / Couple / Family / Shared)',
        ],
      ),
      (
        'House Rules',
        [
          'Smoking (Allowed / Not allowed)',
          'Drinking (Allowed / Not allowed)',
          'Cooking (Allowed / Not allowed)',
          'Pets (Allowed / Not allowed)',
          'Visitors (Allowed / Not allowed)',
          'Party (Allowed / Not allowed)',
          'Other rules (free text)',
        ],
      ),
      (
        'Additional Information',
        [
          'Short description / highlights',
          'Ideal for (working professional / student / any)',
          'Contact availability',
          'Preferred contact time',
          'Listing visibility (public / private)',
        ],
      ),
    ];
    const shots = <(String, String, String, String)>[
      ('1', 'Primary Photo', 'Room', 'assets/images/real/bedroom_b.webp'),
      ('2', 'Kitchen', '', 'assets/images/real/kitchen.webp'),
      ('3', 'WC / Bathroom', '', 'assets/images/real/bath.webp'),
      ('4', 'Hall / Living Area', '', 'assets/images/real/living.webp'),
      ('5', 'Balcony', 'if available', 'assets/images/real/balcony.webp'),
      (
        '6',
        'Building Exterior / Street View',
        '',
        'assets/images/real/apartment.webp',
      ),
    ];
    const wrong = <String>[
      'Wrong photo: incomplete, close-up, or a partial view',
      'Wrong photo: dark or unclear',
      'Wrong photo: blurry or a partial view',
      'Wrong photo: messy or unfinished',
      'Wrong photo: dark or unclear',
      'Wrong photo: too far, incomplete, or not the building',
    ];
    const benefits = <(IconData, Color, String, String)>[
      (
        Icons.verified_outlined,
        HomiziColors.accent,
        'Build Trust',
        'Clear photos and details build confidence.',
      ),
      (
        Icons.groups_outlined,
        HomiziColors.success,
        'Attract Right Tenants',
        'Get relevant inquiries and save time.',
      ),
      (
        Icons.schedule_outlined,
        HomiziColors.ink,
        'Faster Renting',
        'Well-detailed listings get matched quickly.',
      ),
      (
        Icons.shield_outlined,
        HomiziColors.accent,
        'Safer & Transparent',
        'Everyone knows what to expect before visiting.',
      ),
    ];
    return FlowPage(
      pageKey: const Key('listing-start'),
      backKey: const Key('listing-flow-back'),
      onBack: onBack,
      title: 'List Your Property with Full Transparency',
      subtitle:
          'Add all the details and photos so the right tenants can find your property easily.',
      footer: FlowContinueButton(
        buttonKey: const Key('listing-start-continue'),
        label: 'Continue',
        onPressed: onContinue,
      ),
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const FlowBanner(lines: ['Trusted Listings', 'Happier Tenants']),
          const SizedBox(height: 16),
          Text(
            homiziText(context, 'All Key Details in One Listing'),
            style: const TextStyle(
              fontFamily: 'PlusJakartaSans',
              fontWeight: FontWeight.w800,
              fontSize: 18,
              color: HomiziColors.ink,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            homiziText(
              context,
              'Provide complete information (almost 30 items) to attract the right tenants.',
            ),
            style: const TextStyle(
              fontFamily: 'Inter',
              color: HomiziColors.inkSoft,
              fontSize: 13,
            ),
          ),
          const SizedBox(height: 12),
          for (final item in checklist)
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(item.$1, color: HomiziColors.accent, size: 22),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          homiziText(context, item.$2),
                          style: const TextStyle(
                            fontFamily: 'PlusJakartaSans',
                            fontWeight: FontWeight.w800,
                            color: HomiziColors.ink,
                          ),
                        ),
                        Text(
                          homiziText(context, item.$3),
                          style: const TextStyle(
                            fontFamily: 'Inter',
                            fontSize: 12,
                            color: HomiziColors.inkSoft,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          for (final group in groups) ...[
            const SizedBox(height: 8),
            Text(
              homiziText(context, group.$1),
              style: const TextStyle(
                fontFamily: 'PlusJakartaSans',
                fontWeight: FontWeight.w800,
                color: HomiziColors.ink,
              ),
            ),
            const SizedBox(height: 4),
            for (final line in group.$2)
              Padding(
                padding: const EdgeInsets.only(bottom: 2),
                child: Text(
                  homiziText(context, '• $line'),
                  style: const TextStyle(
                    fontFamily: 'Inter',
                    fontSize: 12,
                    color: HomiziColors.inkSoft,
                  ),
                ),
              ),
          ],
          const SizedBox(height: 16),
          Text(
            homiziText(context, 'Photo Upload Rules (Mandatory)'),
            style: const TextStyle(
              fontFamily: 'PlusJakartaSans',
              fontWeight: FontWeight.w800,
              fontSize: 18,
              color: HomiziColors.ink,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            homiziText(
              context,
              'Minimum 3 photos required to publish. Follow the correct sequence for better trust and faster matching.',
            ),
            style: const TextStyle(
              fontFamily: 'Inter',
              fontSize: 12,
              color: HomiziColors.inkSoft,
            ),
          ),
          const SizedBox(height: 10),
          for (var index = 0; index < shots.length; index++) ...[
            ClipRRect(
              borderRadius: BorderRadius.circular(16),
              child: AspectRatio(
                aspectRatio: 1.6,
                child: Image.asset(shots[index].$4, fit: BoxFit.cover),
              ),
            ),
            const SizedBox(height: 6),
            Text(
              homiziText(
                context,
                '${shots[index].$1}. ${shots[index].$2}${shots[index].$3.isEmpty ? '' : ' (${shots[index].$3})'}',
              ),
              style: const TextStyle(
                fontFamily: 'PlusJakartaSans',
                fontWeight: FontWeight.w700,
                color: HomiziColors.ink,
              ),
            ),
            Text(
              homiziText(context, wrong[index]),
              style: const TextStyle(
                fontFamily: 'Inter',
                fontSize: 12,
                color: HomiziColors.error,
              ),
            ),
            const SizedBox(height: 12),
          ],
          for (final benefit in benefits)
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(benefit.$1, color: benefit.$2, size: 22),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          homiziText(context, benefit.$3),
                          style: const TextStyle(
                            fontFamily: 'PlusJakartaSans',
                            fontWeight: FontWeight.w800,
                            color: HomiziColors.ink,
                          ),
                        ),
                        Text(
                          homiziText(context, benefit.$4),
                          style: const TextStyle(
                            fontFamily: 'Inter',
                            fontSize: 12,
                            color: HomiziColors.inkSoft,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

/// Owner photos, room by room. Each room in [photoSequence] gets its own
/// section with every photo taken of it, an Add tile, remove on each photo
/// and, for Room, Kitchen, WC and Hall photos, a star that makes that photo
/// the listing cover. A PG needs Room and WC; other listings also a Kitchen.
class ListingPhotoBoard extends StatelessWidget {
  const ListingPhotoBoard({
    required this.draft,
    this.onPick,
    this.onRemove,
    this.onCover,
    super.key,
  });

  final ListingDraft draft;
  final ValueChanged<String>? onPick;
  final ValueChanged<PhotoSlot>? onRemove;
  final ValueChanged<PhotoSlot>? onCover;

  @override
  Widget build(BuildContext context) {
    final photos = [
      for (final photo in draft.photos)
        if (photo.hasImage) photo,
    ];
    final required = requiredPhotoRooms(pg: isPgDraft(draft));
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (var index = 0; index < photoSequence.length; index++) ...[
          if (index > 0) const SizedBox(height: 12),
          _RoomSection(
            index: index + 1,
            label: photoSequence[index],
            photos: [
              for (final photo in photos)
                if (photo.label == photoSequence[index]) photo,
            ],
            cover: photos.isEmpty ? null : photos.first,
            needed: required.contains(photoSequence[index]),
            onPick: onPick,
            onRemove: onRemove,
            onCover: onCover,
          ),
        ],
      ],
    );
  }
}

class _RoomSection extends StatelessWidget {
  const _RoomSection({
    required this.index,
    required this.label,
    required this.photos,
    required this.cover,
    required this.needed,
    this.onPick,
    this.onRemove,
    this.onCover,
  });

  final int index;
  final String label;
  final List<PhotoSlot> photos;
  final PhotoSlot? cover;
  final bool needed;
  final ValueChanged<String>? onPick;
  final ValueChanged<PhotoSlot>? onRemove;
  final ValueChanged<PhotoSlot>? onCover;

  @override
  Widget build(BuildContext context) {
    final full = photos.length >= maxPhotosPerRoom;
    final done = photos.isNotEmpty;
    final open = !done && needed;
    return Container(
      key: Key('listing-photo-room-$label'),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: open ? const Color(0xFFFFF6F1) : HomiziColors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: open ? const Color(0xFFF5B69C) : const Color(0xFFE2DCD6),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 28,
                height: 28,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: done
                      ? const Color(0xFF1E6B3A)
                      : open
                      ? const Color(0xFFF75620)
                      : HomiziColors.white,
                  border: done || open
                      ? null
                      : Border.all(color: const Color(0xFFE2DCD6), width: 1.5),
                ),
                child: done
                    ? const Icon(Icons.check, size: 16, color: Colors.white)
                    : Text(
                        '$index',
                        style: TextStyle(
                          color: open
                              ? Colors.white
                              : const Color(0xFF5B6475),
                          fontWeight: FontWeight.w800,
                          fontSize: 13,
                        ),
                      ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  homiziText(context, photoSlotTitle(label)),
                  style: const TextStyle(
                    color: Color(0xFF172033),
                    fontWeight: FontWeight.w700,
                    fontSize: 15,
                  ),
                ),
              ),
              Text(
                homiziText(
                  context,
                  photos.isEmpty
                      ? (needed ? 'Needed' : 'Optional')
                      : '${photos.length} of $maxPhotosPerRoom',
                ),
                style: TextStyle(
                  color: photos.isEmpty && needed
                      ? const Color(0xFFD63E12)
                      : const Color(0xFF5B6475),
                  fontWeight: FontWeight.w700,
                  fontSize: 12.5,
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final photo in photos)
                _RoomPhoto(
                  photo: photo,
                  isCover: identical(photo, cover),
                  canCover: canBeCoverPhoto(label),
                  onRemove: onRemove,
                  onCover: onCover,
                ),
              if (!full)
                _AddRoomPhoto(
                  label: label,
                  first: photos.isEmpty,
                  onPick: onPick,
                ),
            ],
          ),
        ],
      ),
    );
  }
}

const _thumbWidth = 100.0;
const _thumbHeight = 80.0;

class _AddRoomPhoto extends StatelessWidget {
  const _AddRoomPhoto({required this.label, required this.first, this.onPick});

  final String label;
  final bool first;
  final ValueChanged<String>? onPick;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: HomiziColors.mist,
      borderRadius: BorderRadius.circular(12),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        key: Key('listing-photo-slot-$label'),
        onTap: onPick == null ? null : () => onPick!(label),
        child: SizedBox(
          width: _thumbWidth,
          height: _thumbHeight,
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Icon(
                Icons.add_a_photo_outlined,
                color: HomiziColors.primary,
              ),
              const SizedBox(height: 4),
              Text(
                homiziText(context, first ? 'Add photo' : 'Add more'),
                style: const TextStyle(
                  fontFamily: 'PlusJakartaSans',
                  color: HomiziColors.ink,
                  fontWeight: FontWeight.w700,
                  fontSize: 12,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _RoomPhoto extends StatelessWidget {
  const _RoomPhoto({
    required this.photo,
    required this.isCover,
    required this.canCover,
    this.onRemove,
    this.onCover,
  });

  final PhotoSlot photo;
  final bool isCover;
  final bool canCover;
  final ValueChanged<PhotoSlot>? onRemove;
  final ValueChanged<PhotoSlot>? onCover;

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(12),
      child: SizedBox(
        width: _thumbWidth,
        height: _thumbHeight,
        child: Stack(
          fit: StackFit.expand,
          children: [
            ListingSlotImage(photo: photo),
            if (isCover)
              Positioned(
                left: 0,
                right: 0,
                bottom: 0,
                child: ColoredBox(
                  color: HomiziColors.night,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 3),
                    child: Text(
                      homiziText(context, 'Cover photo'),
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        fontFamily: 'PlusJakartaSans',
                        color: HomiziColors.nightInk,
                        fontWeight: FontWeight.w700,
                        fontSize: 11,
                      ),
                    ),
                  ),
                ),
              )
            else if (canCover && onCover != null)
              Positioned(
                left: 4,
                top: 4,
                child: _ThumbButton(
                  key: const Key('listing-photo-make-cover'),
                  icon: Icons.star_border,
                  tooltip: 'Make this the cover photo',
                  onTap: () => onCover!(photo),
                ),
              ),
            if (onRemove != null)
              Positioned(
                right: 4,
                top: 4,
                child: _ThumbButton(
                  key: const Key('listing-photo-remove'),
                  icon: Icons.close,
                  tooltip: 'Remove this photo',
                  onTap: () => onRemove!(photo),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _ThumbButton extends StatelessWidget {
  const _ThumbButton({
    required this.icon,
    required this.tooltip,
    required this.onTap,
    super.key,
  });

  final IconData icon;
  final String tooltip;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: homiziText(context, tooltip),
      child: Material(
        color: HomiziColors.night,
        shape: const CircleBorder(),
        child: InkWell(
          customBorder: const CircleBorder(),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.all(4),
            child: Icon(icon, size: 16, color: HomiziColors.nightInk),
          ),
        ),
      ),
    );
  }
}

/// Renders the real chosen photo. Sample assets are only used when the slot
/// actually has one; uploaded photos use bytes or a downloaded storage file.
class ListingSlotImage extends ConsumerStatefulWidget {
  const ListingSlotImage({required this.photo, super.key});

  final PhotoSlot photo;

  @override
  ConsumerState<ListingSlotImage> createState() => _ListingSlotImageState();
}

class _ListingSlotImageState extends ConsumerState<ListingSlotImage> {
  Uint8List? _downloaded;
  var _loading = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void didUpdateWidget(covariant ListingSlotImage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.photo.bytes != widget.photo.bytes ||
        oldWidget.photo.storagePath != widget.photo.storagePath ||
        oldWidget.photo.sampleAsset != widget.photo.sampleAsset) {
      _downloaded = null;
      _load();
    }
  }

  Future<void> _load() async {
    if (widget.photo.bytes != null && widget.photo.bytes!.isNotEmpty) {
      return;
    }
    final sample = widget.photo.sampleAsset ?? '';
    if (sample.isNotEmpty) {
      return;
    }
    final path = widget.photo.storagePath ?? '';
    if (path.isEmpty) {
      return;
    }
    setState(() => _loading = true);
    final data = await ref
        .read(inventoryGatewayProvider)
        .downloadOwnedPhoto(path);
    if (!mounted) {
      return;
    }
    setState(() {
      _downloaded = data;
      _loading = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    final bytes = widget.photo.bytes ?? _downloaded;
    if (bytes != null && bytes.isNotEmpty) {
      return Image.memory(
        bytes,
        fit: BoxFit.cover,
        gaplessPlayback: true,
        errorBuilder: (context, error, stack) => const _PhotoMissing(),
      );
    }
    final sample = widget.photo.sampleAsset ?? '';
    if (sample.isNotEmpty) {
      return Image.asset(
        sample,
        fit: BoxFit.cover,
        errorBuilder: (context, error, stack) => const _PhotoMissing(),
      );
    }
    if (_loading) {
      return const ColoredBox(
        color: HomiziColors.mist,
        child: Center(
          child: SizedBox(
            width: 22,
            height: 22,
            child: CircularProgressIndicator(strokeWidth: 2),
          ),
        ),
      );
    }
    return const _PhotoMissing();
  }
}

class _PhotoMissing extends StatelessWidget {
  const _PhotoMissing();

  @override
  Widget build(BuildContext context) {
    return const ColoredBox(
      color: HomiziColors.mist,
      child: Icon(Icons.broken_image_outlined, color: HomiziColors.muted),
    );
  }
}

class ListingReviewPage extends StatelessWidget {
  const ListingReviewPage({
    required this.draft,
    required this.gaps,
    required this.busy,
    required this.note,
    required this.onBack,
    required this.onDraft,
    required this.onPreview,
    required this.onPublish,
    super.key,
  });

  final ListingDraft draft;
  final List<String> gaps;
  final bool busy;
  final String? note;
  final VoidCallback onBack;
  final VoidCallback onDraft;
  final VoidCallback onPreview;
  final VoidCallback onPublish;

  @override
  Widget build(BuildContext context) {
    final rent = draft.rentInr;
    final photo = draft.photos.isEmpty ? null : draft.photos.first;
    final place = [
      draft.locality.trim(),
      draft.city.trim(),
    ].where((part) => part.isNotEmpty).join(', ');
    final title = draft.title.trim().isEmpty
        ? 'Your listing'
        : draft.title.trim();
    return FlowPage(
      pageKey: const Key('listing-review'),
      backKey: const Key('listing-flow-back'),
      onBack: onBack,
      title: 'Review & Publish',
      subtitle: 'Check all details before publishing.',
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(20),
            child: AspectRatio(
              aspectRatio: 1.7,
              child: photo == null
                  ? const ColoredBox(
                      color: HomiziColors.white,
                      child: Icon(
                        Icons.photo_outlined,
                        color: HomiziColors.muted,
                      ),
                    )
                  : ListingSlotImage(photo: photo),
            ),
          ),
          const SizedBox(height: 12),
          Text(
            rent == null
                ? homiziText(context, 'Add a rent')
                : '₹ ${formatIndianDigits(rent)}',
            style: const TextStyle(
              fontFamily: 'PlusJakartaSans',
              fontSize: 28,
              fontWeight: FontWeight.w800,
              color: HomiziColors.ink,
            ),
          ),
          Text(
            homiziText(context, '/ month'),
            style: const TextStyle(
              fontFamily: 'Inter',
              color: HomiziColors.muted,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            homiziText(context, title),
            style: const TextStyle(
              fontFamily: 'PlusJakartaSans',
              fontWeight: FontWeight.w700,
              color: HomiziColors.ink,
              fontSize: 16,
            ),
          ),
          if (place.isNotEmpty)
            Text(
              homiziText(context, place),
              style: const TextStyle(
                fontFamily: 'Inter',
                color: HomiziColors.inkSoft,
              ),
            ),
          if (gaps.isNotEmpty) ...[
            const SizedBox(height: 12),
            Text(
              homiziText(context, 'Publish stays off until these are filled:'),
              key: const Key('listing-missing'),
            ),
            for (final gap in gaps) Text(homiziText(context, '• $gap')),
          ],
          if (note != null) ...[
            const SizedBox(height: 8),
            Text(
              homiziText(context, note!),
              key: const Key('listing-save-note'),
            ),
          ],
        ],
      ),
      footer: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          FlowContinueButton(
            buttonKey: const Key('listing-publish'),
            label: 'Publish Listing',
            busy: busy,
            onPressed: busy || gaps.isNotEmpty ? null : onPublish,
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: TextButton(
                  key: const Key('listing-draft'),
                  onPressed: busy ? null : onDraft,
                  child: Text(homiziText(context, 'Draft')),
                ),
              ),
              Expanded(
                child: TextButton(
                  key: const Key('listing-preview'),
                  onPressed: onPreview,
                  child: Text(homiziText(context, 'Preview')),
                ),
              ),
              Expanded(
                child: TextButton(
                  key: const Key('listing-review-publish'),
                  onPressed: busy || gaps.isNotEmpty ? null : onPublish,
                  child: Text(homiziText(context, 'Publish')),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
