import 'package:flutter/material.dart';
import 'package:homizi/core/l10n/translate.dart';
import 'package:homizi/core/theme/homizi_colors.dart';
import 'package:homizi/core/widgets/listing_widgets.dart';
import 'package:homizi/features/discovery/homizi_portrait.dart';
import 'package:homizi/shared/widgets/homizi_match_card.dart';
import 'package:homizi/ui/kit/choice_photos.dart';
import 'package:homizi/ui/kit/handoff_widgets.dart';
import 'package:homizi/ui/kit/homizi_page_dots.dart';

enum HomiziPropertyCardVariant { full, compact }

enum HomiziDetailIcon { room, bhk, area, floor, person, work, calendar }

class HomiziPropertyPhoto {
  const HomiziPropertyPhoto({required this.ref, required this.caption});

  final String ref;
  final String caption;
}

class HomiziPropertyDetail {
  const HomiziPropertyDetail({required this.icon, required this.label});

  final HomiziDetailIcon icon;
  final String label;
}

class HomiziNearbyPlace {
  const HomiziNearbyPlace({
    required this.kind,
    required this.label,
    required this.distanceLabel,
  });

  final String kind;
  final String label;
  final String distanceLabel;
}

/// Data for the one property card used on the swipe deck and in lists.
class HomiziPropertyCardData {
  const HomiziPropertyCardData({
    required this.id,
    required this.title,
    required this.place,
    required this.rentLabel,
    required this.photos,
    required this.details,
    required this.amenities,
    required this.topReasons,
    required this.hostName,
    required this.nearby,
    this.matchPercent,
    this.verifiedListing = false,
    this.saved = false,
    this.hostAvatarRef,
    this.hostVerified = false,
    this.hostIdentityVerified = false,
    this.hostRole = '',
    this.responseLabel,
    this.commuteLabel,
    this.placesTitle = 'Nearby Places',
    this.person = false,
    this.badge,
    this.cityNote,
  });

  final String id;
  final String title;
  final String place;
  final String rentLabel;
  final int? matchPercent;
  final bool verifiedListing;
  final bool saved;
  final List<HomiziPropertyPhoto> photos;
  final List<HomiziPropertyDetail> details;
  final List<String> amenities;
  final List<String> topReasons;
  final String hostName;
  final String? hostAvatarRef;
  final bool hostVerified;

  /// Aadhaar and face confirmed by Digio (server badges only).
  final bool hostIdentityVerified;
  final String hostRole;
  final String? responseLabel;
  final List<HomiziNearbyPlace> nearby;

  /// A line from the maps provider. Null hides the commute row.
  final String? commuteLabel;

  /// Title above [nearby]. Roommate cards use this for lifestyle icons.
  final String placesTitle;

  /// A roommate seeker, not a home. The photo is a portrait, not a listing.
  final bool person;

  /// Short label such as Shared room. Null hides the chip.
  final String? badge;

  /// Unused. Other cities are left out of the feed, so no city label is shown.
  final String? cityNote;
}

/// Full swipe card, or the shorter card lists reuse.
class HomiziPropertyCard extends StatefulWidget {
  const HomiziPropertyCard({
    required this.data,
    super.key,
    this.variant = HomiziPropertyCardVariant.full,
    this.onTap,
    this.onSave,
    this.onContact,
    this.onSkip,
    this.onInterested,
    this.onWhy,
    this.matchBadge,
    this.onNearby,
    this.scrollController,
    this.busy = false,
    this.photoAlignment = Alignment.center,
    this.cornerBadge,
    this.radius = 24,
    this.topInset = 0,
    this.overlay,
    this.storyTop,
    this.showMatchesRow = false,
  });

  final HomiziPropertyCardData data;
  final HomiziPropertyCardVariant variant;
  final VoidCallback? onTap;
  final VoidCallback? onSave;
  final VoidCallback? onContact;
  final VoidCallback? onSkip;
  final VoidCallback? onInterested;
  final VoidCallback? onWhy;

  /// Rules-engine badge. When set, it replaces the percent on [data].
  final Widget? matchBadge;

  /// Opens the full nearby list. The icon row stays in this card.
  final VoidCallback? onNearby;
  final ScrollController? scrollController;
  final bool busy;

  /// Cover crop for the photo. People use `(0, -0.3)` so the face stays visible.
  final Alignment photoAlignment;

  /// Sits alone in the top right corner of a full card, such as a
  /// [MatchRing]. Leaves the save button out of that corner.
  final Widget? cornerBadge;

  /// Corner radius of a full card. Zero for a full-screen card.
  final double radius;

  /// Space kept clear at the top of a full card for chrome drawn over it.
  final double topInset;

  /// Drawn over the whole photo and ignores touches, such as a
  /// [MatchGlowEdge].
  final Widget? overlay;

  /// Height of story-style photo bars. Null keeps the page dots.
  final double? storyTop;

  /// A row of pictures for what fits, left of a short label, under the rent.
  final bool showMatchesRow;

  @override
  State<HomiziPropertyCard> createState() => _HomiziPropertyCardState();
}

class _HomiziPropertyCardState extends State<HomiziPropertyCard> {
  @override
  Widget build(BuildContext context) => PressScale(child: _card(context));

  Widget _card(BuildContext context) {
    final compact = widget.variant == HomiziPropertyCardVariant.compact;
    if (compact) {
      return _compact(context);
    }
    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(widget.radius),
        boxShadow: widget.radius == 0
            ? null
            : const [
                BoxShadow(
                  color: HomiziColors.shadow,
                  blurRadius: 18,
                  offset: Offset(0, 8),
                ),
              ],
      ),
      child: Material(
        key: Key('property-card-${widget.data.id}'),
        color: HomiziColors.white,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(widget.radius),
        ),
        clipBehavior: Clip.antiAlias,
        child: _full(context),
      ),
    );
  }

  Widget _full(BuildContext context) {
    return _photos(context, height: double.infinity);
  }

  Widget _compact(BuildContext context) {
    final data = widget.data;
    final frames = _frames();
    return HomiziMatchCard(
      cardKey: Key('property-card-${data.id}'),
      titleKey: const Key('property-card-title'),
      priceKey: const Key('property-card-rent'),
      placeKey: const Key('property-card-place'),
      title: data.title,
      price: data.rentLabel,
      locality: data.place,
      photos: [for (final photo in frames) photo.ref],
      photoSeed: data.id,
      verified: data.verifiedListing || data.hostVerified,
      matchPercent: widget.matchBadge == null ? data.matchPercent : null,
      matchBadge: widget.matchBadge,
      matchKey: data.matchPercent == null
          ? null
          : Key('property-match-${data.matchPercent}'),
      onMatchTap: widget.onWhy,
      onTap: widget.onTap,
      chips: [
        if (data.cityNote != null)
          HomiziCardChip(
            data.cityNote!,
            icon: Icons.location_city_outlined,
            chipKey: Key('different-city-${data.id}'),
          ),
        if (data.verifiedListing)
          const HomiziCardChip('Verified Listing', verified: true),
        for (final detail in data.details.take(2)) HomiziCardChip(detail.label),
        for (final name in data.amenities.take(1)) HomiziCardChip(name),
      ],
      actions: [
        if (widget.onSave != null)
          HomiziCardAction(
            actionKey: const Key('property-save'),
            tooltip: data.saved ? 'Remove save' : 'Save',
            icon: data.saved ? Icons.favorite : Icons.favorite_border,
            filled: data.saved,
            onPressed: widget.busy ? null : widget.onSave,
          ),
        if (widget.onContact != null)
          HomiziCardAction(
            actionKey: const Key('property-card-contact'),
            tooltip: 'Contact',
            icon: Icons.chat_bubble_outline,
            onPressed: widget.busy ? null : widget.onContact,
          ),
      ],
    );
  }

  List<HomiziPropertyPhoto> _frames() {
    final supplied = [
      for (final photo in widget.data.photos)
        if (photo.ref.trim().isNotEmpty) photo,
    ];
    if (supplied.isNotEmpty) {
      if (widget.data.person) {
        return supplied;
      }
      final homes = [
        for (final photo in supplied)
          if (!_isFace(photo.ref)) photo,
      ];
      if (homes.isNotEmpty) {
        return homes;
      }
    }
    return [
      HomiziPropertyPhoto(
        ref: homiziFallbackPhoto(widget.data.id),
        caption: 'Home',
      ),
    ];
  }

  bool _isFace(String ref) {
    final lower = ref.toLowerCase();
    return lower.contains('/avatars/') || lower.contains('avatar_');
  }

  Widget _photos(BuildContext context, {required double height}) {
    final photos = _frames();
    final full = widget.variant == HomiziPropertyCardVariant.full;
    final badges = Wrap(
      spacing: 6,
      runSpacing: 6,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        if (widget.matchBadge != null)
          widget.matchBadge!
        else if (widget.data.matchPercent != null)
          _MatchBadge(percent: widget.data.matchPercent!, onTap: widget.onWhy),
        if (widget.data.verifiedListing && !widget.data.person)
          const _VerifiedListing(),
      ],
    );
    if (widget.data.person) {
      final photo = (widget.data.hostAvatarRef ?? photos.first.ref).trim();
      return ColoredBox(
        color: const Color(0xFFFFF6EE),
        child: Center(
          child: HomiziPortrait(
            photo: photo,
            verified: widget.data.hostIdentityVerified,
            semanticLabel: widget.data.title,
          ),
        ),
      );
    }
    final stack = Stack(
      fit: StackFit.expand,
      children: [
        HomiziDotsPageView(
          key: Key('property-photos-${widget.data.id}'),
          storyTop: full ? widget.storyTop : null,
          itemCount: photos.length,
          itemBuilder: (context, i) {
            return GestureDetector(
              onTap: widget.onTap,
              child: ListingPhoto(
                asset: photos[i].ref,
                heroTag: i == 0 ? 'listing-photo-${widget.data.id}' : null,
                fallbackAsset: homiziFallbackPhoto(widget.data.id),
                semanticLabel: photos[i].caption,
                alignment: widget.photoAlignment,
              ),
            );
          },
        ),
        if (full)
          const Positioned(
            left: 0,
            right: 0,
            bottom: 0,
            height: 200,
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [Color(0x00000000), Color(0xEB171A21)],
                ),
              ),
            ),
          ),
        if (full)
          Positioned(
            left: 12,
            top: 12 + widget.topInset,
            right: widget.cornerBadge == null ? 64 : 92,
            child: badges,
          )
        else
          Positioned(left: 12, right: 12, bottom: 12, child: badges),
        if (full && widget.overlay != null)
          Positioned.fill(child: IgnorePointer(child: widget.overlay)),
        if (full && widget.cornerBadge != null)
          Positioned(
            top: 12 + widget.topInset,
            right: 14,
            child: widget.cornerBadge!,
          )
        else if (full && widget.onSave != null)
          Positioned(
            top: 8 + widget.topInset,
            right: 8,
            child: _SaveButton(
              saved: widget.data.saved,
              busy: widget.busy,
              onPressed: widget.onSave,
            ),
          ),
        if (full)
          Positioned(
            left: 16,
            right: 16,
            bottom: 16,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (widget.data.hostVerified ||
                    widget.data.hostIdentityVerified)
                  Container(
                    key: const Key('property-verified-owner'),
                    margin: const EdgeInsets.only(bottom: 8),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 9,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: const Color(0xFF1F7A4D),
                      borderRadius: BorderRadius.circular(99),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(
                          Icons.verified_user_outlined,
                          size: 13,
                          color: HomiziColors.white,
                        ),
                        const SizedBox(width: 5),
                        Text(
                          homiziText(
                            context,
                            widget.data.hostRole.trim().isEmpty
                                ? 'Verified owner'
                                : 'Verified ${widget.data.hostRole.trim().toLowerCase()}',
                          ),
                          style: const TextStyle(
                            color: HomiziColors.white,
                            fontWeight: FontWeight.w700,
                            fontSize: 12,
                          ),
                        ),
                      ],
                    ),
                  ),
                Text(
                  widget.data.title,
                  key: const Key('property-card-title'),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontFamily: 'PlusJakartaSans',
                    color: HomiziColors.white,
                    fontSize: 26,
                    height: 1.15,
                    letterSpacing: -0.5,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 6),
                Row(
                  children: [
                    const Icon(
                      Icons.location_on_outlined,
                      size: 15,
                      color: Color(0xE6FFFFFF),
                    ),
                    const SizedBox(width: 5),
                    Expanded(
                      child: Text(
                        [
                          widget.data.place,
                          if (widget.data.commuteLabel != null)
                            homiziText(context, widget.data.commuteLabel!),
                        ].join(' · '),
                        key: const Key('property-card-place'),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: Color(0xE6FFFFFF),
                          fontWeight: FontWeight.w500,
                          fontSize: 13.5,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                _RentLine(
                  label: widget.data.rentLabel,
                  rentKey: const Key('property-card-rent'),
                ),
                if (widget.data.commuteLabel != null)
                  Offstage(
                    child: Text(
                      homiziText(context, widget.data.commuteLabel!),
                      key: const Key('property-commute'),
                    ),
                  ),
                if (widget.data.cityNote != null)
                  Text(
                    homiziText(context, widget.data.cityNote!),
                    key: Key('different-city-${widget.data.id}'),
                  ),
                if (widget.showMatchesRow) _MatchesRow(data: widget.data),
              ],
            ),
          ),
        if (widget.onContact != null)
          Positioned(
            top: 56,
            right: 8,
            child: Material(
              color: HomiziColors.white,
              shape: const CircleBorder(),
              child: IconButton(
                key: const Key('property-card-contact'),
                tooltip: homiziText(context, 'Contact'),
                onPressed: widget.busy ? null : widget.onContact,
                icon: const Icon(
                  Icons.chat_bubble_outline,
                  color: HomiziColors.ink,
                ),
              ),
            ),
          ),
      ],
    );
    if (!height.isFinite) {
      return stack;
    }
    return SizedBox(height: height, child: stack);
  }
}

class _MatchBadge extends StatelessWidget {
  const _MatchBadge({required this.percent, this.onTap});

  final int percent;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final badge = Container(
      key: Key('property-match-$percent'),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: HomiziColors.success,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(
        homiziText(context, '$percent% Match'),
        style: const TextStyle(
          color: HomiziColors.onSuccess,
          fontWeight: FontWeight.w800,
          fontSize: 13,
        ),
      ),
    );
    final tap = onTap;
    if (tap == null) {
      return badge;
    }
    return GestureDetector(
      onTap: tap,
      behavior: HitTestBehavior.opaque,
      child: badge,
    );
  }
}

class _VerifiedListing extends StatelessWidget {
  const _VerifiedListing();

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
      decoration: BoxDecoration(
        color: HomiziColors.white,
        borderRadius: BorderRadius.circular(20),
      ),
      child: const Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.verified, size: 16, color: HomiziColors.success),
          SizedBox(width: 4),
          Flexible(
            child: Text(
              'Verified Listing',
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: HomiziColors.ink,
                fontWeight: FontWeight.w700,
                fontSize: 12,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _SaveButton extends StatelessWidget {
  const _SaveButton({
    required this.saved,
    required this.busy,
    required this.onPressed,
  });

  final bool saved;
  final bool busy;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: HomiziColors.white,
      shape: const CircleBorder(),
      child: IconButton(
        key: const Key('property-save'),
        tooltip: homiziText(context, saved ? 'Remove save' : 'Save'),
        onPressed: busy ? null : onPressed,
        icon: Icon(
          saved ? Icons.favorite : Icons.favorite_border,
          color: HomiziColors.logoOrange,
        ),
      ),
    );
  }
}

/// The big rent with a quiet "/month" after it, as the canvas.
class _RentLine extends StatelessWidget {
  const _RentLine({required this.label, required this.rentKey});

  final String label;
  final Key rentKey;

  @override
  Widget build(BuildContext context) {
    final cut = label.indexOf('/');
    final amount = cut < 0 ? label.trim() : label.substring(0, cut).trim();
    final per = cut < 0 ? '' : label.substring(cut).replaceAll(' ', '');
    return Text.rich(
      TextSpan(
        children: [
          TextSpan(
            text: amount,
            style: const TextStyle(
              fontFamily: 'PlusJakartaSans',
              fontSize: 24,
              fontWeight: FontWeight.w800,
            ),
          ),
          if (per.isNotEmpty)
            TextSpan(
              text: ' $per',
              style: const TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w500,
                color: Color(0xD9FFFFFF),
              ),
            ),
        ],
      ),
      key: rentKey,
      semanticsLabel: label,
      style: const TextStyle(color: HomiziColors.white),
    );
  }
}

/// "Matches you": ticked picture circles with a word under each, from the
/// match reasons that have pictures, or the home's own details.
class _MatchesRow extends StatelessWidget {
  const _MatchesRow({required this.data});

  final HomiziPropertyCardData data;

  @override
  Widget build(BuildContext context) {
    List<(String, String)> pictures(Iterable<String> labels) {
      final out = <(String, String)>[];
      for (final label in labels) {
        final asset = choicePhotoAsset(label);
        if (asset != null && !out.any((row) => row.$1 == asset)) {
          out.add((asset, label));
        }
      }
      return out;
    }

    final reasons = pictures(data.topReasons);
    final fits = reasons.length >= 2;
    final shown = fits
        ? reasons
        : pictures([
            for (final detail in data.details) detail.label,
            ...data.amenities,
          ]);
    if (shown.isEmpty) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(top: 12),
      child: Column(
        key: const Key('property-matches-row'),
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            height: 1,
            margin: const EdgeInsets.only(bottom: 12),
            color: const Color(0x33FFFFFF),
          ),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
            decoration: BoxDecoration(
              color: HomiziColors.logoOrange,
              borderRadius: BorderRadius.circular(99),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(
                  Icons.star_rounded,
                  size: 13,
                  color: HomiziColors.white,
                ),
                const SizedBox(width: 4),
                Text(
                  homiziText(context, fits ? 'MATCHES YOU' : 'HIGHLIGHTS'),
                  style: const TextStyle(
                    fontSize: 10.5,
                    letterSpacing: 0.8,
                    fontWeight: FontWeight.w800,
                    color: HomiziColors.white,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              for (final row in shown.take(5))
                Expanded(
                  child: Column(
                    children: [
                      Stack(
                        clipBehavior: Clip.none,
                        children: [
                          Container(
                            width: 50,
                            height: 50,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              color: const Color(0x1FFFFFFF),
                              border: Border.all(
                                color: const Color(0x4DFFFFFF),
                              ),
                            ),
                            padding: const EdgeInsets.all(6),
                            child: Image.asset(
                              row.$1,
                              fit: BoxFit.contain,
                              excludeFromSemantics: true,
                              errorBuilder: (_, _, _) => const SizedBox(),
                            ),
                          ),
                          if (fits)
                            Positioned(
                              right: -2,
                              top: -2,
                              child: Container(
                                width: 17,
                                height: 17,
                                decoration: BoxDecoration(
                                  color: HomiziColors.logoOrange,
                                  shape: BoxShape.circle,
                                  border: Border.all(
                                    color: HomiziColors.white,
                                    width: 1.5,
                                  ),
                                ),
                                child: const Icon(
                                  Icons.check_rounded,
                                  size: 11,
                                  color: HomiziColors.white,
                                ),
                              ),
                            ),
                        ],
                      ),
                      const SizedBox(height: 5),
                      Text(
                        homiziText(context, row.$2),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                          color: HomiziColors.white,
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
