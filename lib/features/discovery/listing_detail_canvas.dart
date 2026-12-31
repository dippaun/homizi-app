import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:homizi/core/format/place_label.dart';
import 'package:homizi/core/l10n/translate.dart';
import 'package:homizi/core/widgets/listing_widgets.dart';
import 'package:homizi/features/activity/activity_chip.dart';
import 'package:homizi/features/discovery/contact_gate_panel.dart';
import 'package:homizi/features/discovery/domain/contact_gate.dart';
import 'package:homizi/features/discovery/domain/listing.dart';
import 'package:homizi/features/discovery/host_public_profile.dart';
import 'package:homizi/features/discovery/host_public_profile_page.dart';
import 'package:homizi/features/discovery/listing_detail_sections.dart';
import 'package:homizi/features/fit/fit_reason.dart';
import 'package:homizi/features/fit/fit_result.dart';
import 'package:homizi/features/fit/why_this_match_sheet.dart';
import 'package:homizi/features/ranking/deck_rank.dart';
import 'package:homizi/features/registration/engine_asked_fields.dart';
import 'package:homizi/ui/design/hz.dart';

// The canvas listing detail (Listing, ListingPlaces and ListingMore boards).
// Every part reads the real listing or the one server fit (flat_fit) and
// hides itself when that data is missing.

const _lineSoft = Color(0xFFEEE9E4);
const _green = Color(0xFF14632F);

/// Splits a title for the canvas heading: the plain part, then the italic
/// orange part after the first comma or before "near". No split: one part.
(String, String) listingTitleParts(String title) {
  final text = title.trim();
  final comma = text.indexOf(', ');
  if (comma > 0 && comma < text.length - 2) {
    return (text.substring(0, comma + 1), text.substring(comma + 2).trim());
  }
  final near = text.toLowerCase().indexOf(' near ');
  if (near > 0) {
    return (text.substring(0, near), text.substring(near + 1).trim());
  }
  return (text, '');
}

/// "2 BHK in Kharadi, *near EON IT Park*" in Fraunces.
class ListingCanvasTitle extends StatelessWidget {
  const ListingCanvasTitle({required this.title, super.key});

  final String title;

  @override
  Widget build(BuildContext context) {
    final (head, tail) = listingTitleParts(homiziText(context, title));
    final base = Hz.serifName.copyWith(
      fontSize: 27,
      height: 1.15,
      letterSpacing: -0.27,
      fontWeight: FontWeight.w700,
      fontVariations: const [FontVariation('wght', 700)],
    );
    return Text.rich(
      key: const Key('listing-title'),
      TextSpan(
        children: [
          TextSpan(text: head, style: base),
          if (tail.isNotEmpty)
            TextSpan(
              text: ' $tail',
              style: base.copyWith(
                fontStyle: FontStyle.italic,
                color: Hz.accent,
              ),
            ),
        ],
      ),
    );
  }
}

/// The pin and the place line under the title.
class ListingCanvasPlace extends StatelessWidget {
  const ListingCanvasPlace({required this.listing, super.key});

  final Listing listing;

  @override
  Widget build(BuildContext context) {
    final place = listingPlaceLine(listing.locality, listing.city).trim();
    if (place.isEmpty) {
      return const SizedBox.shrink();
    }
    return Padding(
      padding: const EdgeInsets.only(top: 6),
      child: Row(
        children: [
          const Icon(Icons.location_on_outlined, color: Hz.muted, size: 15),
          const SizedBox(width: 4),
          Expanded(
            child: Text(
              homiziText(context, place),
              key: const Key('listing-detail-place'),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontSize: 13, color: Hz.muted),
            ),
          ),
        ],
      ),
    );
  }
}

/// "Verified owner" and "Posted 2 days ago · ₹78,000 deposit".
class ListingCanvasMetaRow extends StatelessWidget {
  const ListingCanvasMetaRow({
    required this.verifiedOwner,
    required this.line,
    super.key,
  });

  final bool verifiedOwner;
  final String line;

  @override
  Widget build(BuildContext context) {
    if (!verifiedOwner && line.isEmpty) {
      return const SizedBox.shrink();
    }
    return Row(
      children: [
        if (verifiedOwner)
          Container(
            key: const Key('listing-verified-owner'),
            padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
            decoration: BoxDecoration(
              color: const Color(0xFFE8F5EC),
              borderRadius: BorderRadius.circular(99),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(
                  Icons.verified_user_outlined,
                  size: 13,
                  color: _green,
                ),
                const SizedBox(width: 5),
                Text(
                  homiziText(context, 'Verified owner'),
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: _green,
                  ),
                ),
              ],
            ),
          ),
        if (verifiedOwner && line.isNotEmpty) const SizedBox(width: 8),
        if (line.isNotEmpty)
          Flexible(
            child: Text(
              line,
              key: const Key('listing-posted-line'),
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: Hz.muted,
              ),
            ),
          ),
      ],
    );
  }
}

/// One chip in "Your priorities": a picture, a short word, and whether the
/// home missed it.
typedef ListingPriorityChip = ({String art, String text, bool miss});

/// The home-side factors of the viewer's flat_fit, as the canvas chips:
/// what fits first, then what the home misses. Budget, commute, area and
/// move-in live in "Why it fits you", so they are not repeated here.
List<ListingPriorityChip> listingPriorityChips(
  Listing listing,
  FitResult? fit,
) {
  if (fit == null || !fit.hasScore) {
    return const [];
  }
  final hits = <ListingPriorityChip>[];
  final misses = <ListingPriorityChip>[];
  for (final factor in fit.factors) {
    if (factor.state == 'gap') {
      continue;
    }
    final miss = factor.state == 'miss';
    final chip = _priorityChip(listing, factor, miss);
    if (chip == null) {
      continue;
    }
    (miss ? misses : hits).add(chip);
  }
  final keep = misses.isEmpty ? 5 : 4;
  return [...hits.take(keep), ...misses].take(5).toList();
}

ListingPriorityChip? _priorityChip(
  Listing listing,
  FitFactor factor,
  bool miss,
) {
  ListingPriorityChip chip(String art, String text, String missWord) =>
      (art: art, text: miss ? '$missWord: miss' : text, miss: miss);
  switch (factor.key) {
    case 'bhk':
      final rooms = listing.bedrooms;
      if (rooms <= 0) {
        return null;
      }
      return chip('bhk_${rooms.clamp(1, 4)}', '$rooms BHK', 'Size');
    case 'property_type':
      final type = listing.propertyType.toLowerCase();
      final art = type.contains('pg')
          ? 'home_pg'
          : type.contains('flatmate')
          ? 'home_flatmate'
          : type.contains('room')
          ? 'home_room'
          : type.contains('house') || type.contains('villa')
          ? 'home_house'
          : 'home_flat';
      final theirs = factor.theirs.trim();
      if (theirs.isEmpty || theirs.length > 12) {
        return null;
      }
      return chip(art, theirs, 'Type');
    case 'furnishing':
      final furnishing = listing.furnishing.trim().toLowerCase();
      if (furnishing.isEmpty) {
        return null;
      }
      if (furnishing.startsWith('semi')) {
        return chip('semi_furnished', 'Semi', 'Furnish');
      }
      if (furnishing.startsWith('un')) {
        return chip('unfurnished', 'Unfurnished', 'Furnish');
      }
      return chip('furnished', 'Furnished', 'Furnish');
    case 'food':
      return listing.nonVegAllowed
          ? chip('food_non_veg', 'Non-veg OK', 'Food')
          : chip('food_veg', 'Veg OK', 'Food');
    case 'pets':
      return listing.petsAllowed
          ? chip('pets_ok', 'Pets OK', 'Pets')
          : chip('pets_none', 'No pets', 'Pets');
    case 'household':
      return chip('who_family', 'Open to you', 'Tenants');
    case 'amenities':
      if (listing.amenities.isEmpty) {
        return null;
      }
      return chip(amenityArt(listing.amenities.first), 'Amenities', 'Amenity');
    case 'parking':
      return listing.parking
          ? chip('park_car', 'Parking', 'Parking')
          : chip('park_none', 'Parking', 'Parking');
  }
  return null;
}

/// The canvas "YOUR PRIORITIES" card with ring chips. Nothing when the
/// server fit has no home-side factor for this viewer.
class ListingPrioritiesCard extends StatelessWidget {
  const ListingPrioritiesCard({required this.chips, this.onTap, super.key});

  final List<ListingPriorityChip> chips;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    if (chips.isEmpty) {
      return const SizedBox.shrink();
    }
    return Padding(
      padding: const EdgeInsets.only(top: 14),
      child: GestureDetector(
        key: const Key('listing-priorities'),
        onTap: onTap,
        child: Container(
          width: double.infinity,
          padding: const EdgeInsets.fromLTRB(14, 14, 14, 12),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(22),
            gradient: const LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [Color(0xFFFFF6F1), Colors.white],
            ),
            border: Border.all(color: const Color(0xFFF6DDD1)),
            boxShadow: const [
              BoxShadow(
                color: Color(0x14D63E12),
                blurRadius: 24,
                offset: Offset(0, 10),
              ),
            ],
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                height: 24,
                padding: const EdgeInsets.symmetric(horizontal: 10),
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: const Color(0xEBF75620),
                  borderRadius: BorderRadius.circular(99),
                ),
                child: Text(
                  homiziText(context, 'YOUR PRIORITIES'),
                  style: const TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 0.66,
                    color: Colors.white,
                  ),
                ),
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 6,
                runSpacing: 8,
                children: [
                  for (var i = 0; i < chips.length; i++)
                    _RingChip(key: Key('listing-priority-$i'), chip: chips[i]),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _RingChip extends StatelessWidget {
  const _RingChip({required this.chip, super.key});

  final ListingPriorityChip chip;

  @override
  Widget build(BuildContext context) {
    final miss = chip.miss;
    final art = Image.asset(
      'assets/images/choice/${chip.art}.webp',
      width: 38,
      height: 36,
      fit: BoxFit.contain,
      errorBuilder: (_, _, _) => const SizedBox.shrink(),
    );
    return SizedBox(
      width: 58,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 6),
        child: Column(
          children: [
            SizedBox(
              width: 52,
              height: 52,
              child: CustomPaint(
                painter: miss ? const _DashedRing() : null,
                child: Container(
                  alignment: Alignment.center,
                  decoration: miss
                      ? const BoxDecoration(
                          shape: BoxShape.circle,
                          color: Color(0xFFFAF7F4),
                        )
                      : BoxDecoration(
                          shape: BoxShape.circle,
                          color: Colors.white,
                          border: Border.all(
                            color: const Color(0xFFF3D3C4),
                            width: 1.5,
                          ),
                          boxShadow: const [
                            BoxShadow(
                              color: Color(0x14172033),
                              blurRadius: 12,
                              offset: Offset(0, 4),
                            ),
                          ],
                        ),
                  child: miss
                      ? Opacity(
                          opacity: 0.45,
                          child: ColorFiltered(
                            colorFilter: const ColorFilter.matrix(_greyscale),
                            child: art,
                          ),
                        )
                      : art,
                ),
              ),
            ),
            const SizedBox(height: 4),
            FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                homiziText(context, chip.text),
                maxLines: 1,
                style: TextStyle(
                  fontSize: 10.5,
                  fontWeight: FontWeight.w700,
                  color: Hz.ink.withValues(alpha: miss ? 0.6 : 0.92),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

const _greyscale = <double>[
  0.2126, 0.7152, 0.0722, 0, 0, //
  0.2126, 0.7152, 0.0722, 0, 0, //
  0.2126, 0.7152, 0.0722, 0, 0, //
  0, 0, 0, 1, 0, //
];

class _DashedRing extends CustomPainter {
  const _DashedRing();

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = const Color(0xFFD8D1CA)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.5;
    final rect = Offset.zero & size;
    const dashes = 18;
    const sweep = 2 * math.pi / dashes;
    for (var i = 0; i < dashes; i++) {
      canvas.drawArc(rect.deflate(0.75), i * sweep, sweep * 0.55, false, paint);
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

/// One house rule for the flip grid.
typedef ListingRuleTile = ({
  String art,
  String title,
  String subtitle,
  String? state,
  String? why,
});

/// The canvas house rules: a heading with "2 of 3 fit you", then a grid
/// of three cards. A card the server fit scored turns over on a tap to say
/// whether the rule fits the viewer.
class ListingRulesGrid extends StatelessWidget {
  const ListingRulesGrid({required this.rules, this.fitLine, super.key});

  final List<ListingRuleTile> rules;
  final String? fitLine;

  @override
  Widget build(BuildContext context) {
    if (rules.isEmpty) {
      return const SizedBox.shrink();
    }
    final summary = fitLine;
    return Column(
      key: const Key('listing-house-rules'),
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(top: 4, bottom: 10),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  homiziText(context, 'House rules'),
                  style: Hz.display.copyWith(
                    fontSize: 17,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              if (summary != null)
                Container(
                  key: const Key('listing-rules-fit'),
                  height: 24,
                  padding: const EdgeInsets.symmetric(horizontal: 10),
                  decoration: BoxDecoration(
                    color: const Color(0xFFFFF1EB),
                    borderRadius: BorderRadius.circular(99),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Container(
                        width: 7,
                        height: 7,
                        decoration: const BoxDecoration(
                          color: Hz.orange,
                          shape: BoxShape.circle,
                        ),
                      ),
                      const SizedBox(width: 6),
                      Text(
                        homiziText(context, summary),
                        style: const TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w700,
                          color: Color(0xFFB3330F),
                        ),
                      ),
                    ],
                  ),
                ),
            ],
          ),
        ),
        LayoutBuilder(
          builder: (context, constraints) {
            final width = (constraints.maxWidth - 16) / 3;
            // "Tap to check" sits at the foot only when the fit scored one.
            final height = rules.any((rule) => rule.state != null)
                ? 158.0
                : 132.0;
            return Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (var i = 0; i < rules.length; i++)
                  SizedBox(
                    width: width,
                    height: height,
                    child: _RuleFlipCard(
                      key: Key('listing-rule-$i'),
                      rule: rules[i],
                    ),
                  ),
              ],
            );
          },
        ),
      ],
    );
  }
}

class _RuleFlipCard extends StatefulWidget {
  const _RuleFlipCard({required this.rule, super.key});

  final ListingRuleTile rule;

  @override
  State<_RuleFlipCard> createState() => _RuleFlipCardState();
}

class _RuleFlipCardState extends State<_RuleFlipCard> {
  var _back = false;

  @override
  Widget build(BuildContext context) {
    final rule = widget.rule;
    final state = rule.state;
    return Semantics(
      button: state != null,
      label: state == null ? null : '${rule.title}: how it fits you',
      child: GestureDetector(
        onTap: state == null ? null : () => setState(() => _back = !_back),
        child: AnimatedSwitcher(
          duration: const Duration(milliseconds: 260),
          child: _back && state != null
              ? _reverse(context, rule, state)
              : _front(context, rule, state != null),
        ),
      ),
    );
  }

  Widget _front(BuildContext context, ListingRuleTile rule, bool scored) {
    return Container(
      key: const ValueKey('front'),
      padding: const EdgeInsets.fromLTRB(8, 10, 8, 10),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: const Color(0xFFF0EBE6)),
        boxShadow: const [
          BoxShadow(
            color: Color(0x0D172033),
            blurRadius: 2,
            offset: Offset(0, 1),
          ),
          BoxShadow(
            color: Color(0x12172033),
            blurRadius: 18,
            offset: Offset(0, 8),
          ),
        ],
      ),
      child: Column(
        children: [
          SizedBox(
            height: 54,
            width: double.infinity,
            child: Image.asset(
              'assets/images/choice/${rule.art}.webp',
              fit: BoxFit.contain,
              errorBuilder: (_, _, _) => const SizedBox.shrink(),
            ),
          ),
          const SizedBox(height: 6),
          Text(
            homiziText(context, rule.title),
            textAlign: TextAlign.center,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: Hz.display.copyWith(
              fontSize: 12,
              height: 1.25,
              letterSpacing: -0.1,
            ),
          ),
          const SizedBox(height: 3),
          Text(
            homiziText(context, rule.subtitle),
            textAlign: TextAlign.center,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(fontSize: 10.5, color: Hz.muted),
          ),
          const Spacer(),
          if (scored)
            Text(
              homiziText(context, 'TAP TO CHECK'),
              style: const TextStyle(
                fontSize: 9.5,
                fontWeight: FontWeight.w700,
                letterSpacing: 0.38,
                color: Hz.accent,
              ),
            ),
        ],
      ),
    );
  }

  Widget _reverse(BuildContext context, ListingRuleTile rule, String state) {
    final (label, colors, mark) = switch (state) {
      'full' => (
        'Fits you',
        const [Color(0xFF1E9E55), _green],
        Icons.check_rounded,
      ),
      'partial' => (
        'Partly fits',
        const [Color(0xFFE0A33A), Color(0xFFB7791F)],
        Icons.remove_rounded,
      ),
      _ => (
        'Clashes',
        const [Color(0xFFF04438), Hz.danger],
        Icons.priority_high_rounded,
      ),
    };
    final why = rule.why?.trim() ?? '';
    return Container(
      key: const ValueKey('back'),
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 10),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(18),
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: colors,
        ),
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Container(
            width: 30,
            height: 30,
            decoration: const BoxDecoration(
              color: Color(0x38FFFFFF),
              shape: BoxShape.circle,
            ),
            child: Icon(mark, size: 18, color: Colors.white),
          ),
          const SizedBox(height: 6),
          Text(
            homiziText(context, label),
            style: Hz.display.copyWith(fontSize: 14, color: Colors.white),
          ),
          if (why.isNotEmpty) ...[
            const SizedBox(height: 3),
            Text(
              homiziText(context, why),
              textAlign: TextAlign.center,
              maxLines: 4,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                fontSize: 11,
                height: 1.35,
                color: Color(0xEBFFFFFF),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

/// The canvas owner card: photo, name with the verified shield, "Owner ·
/// Active today · replies in about 1 hour", and a Message chip (Profile on
/// the owner's own home). The card opens the host's public profile.
class ListingOwnerCard extends ConsumerWidget {
  const ListingOwnerCard({
    required this.listing,
    required this.verifiedHost,
    required this.replyLabel,
    this.onMessage,
    super.key,
  });

  final Listing listing;
  final bool verifiedHost;
  final String? replyLabel;

  /// Null on the owner's own home: the chip opens the profile instead.
  final VoidCallback? onMessage;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final name = listing.hostDisplayName.trim();
    if (name.isEmpty && listing.hostUserId.isEmpty) {
      return const SizedBox.shrink();
    }
    final kind = listing.hostKind.trim();
    final active = activityText(
      listing.hostUserId.isEmpty
          ? null
          : ref.watch(personActivityProvider(listing.hostUserId)).value,
    );
    final business = engineShowsDetail(EngineDetail.hostBusinessDetails);
    final reply = business ? replyLabel : null;
    const metaStyle = TextStyle(fontSize: 12.5, color: Hz.muted);
    final parts = <InlineSpan>[
      if (kind.isNotEmpty && kind != 'Host')
        TextSpan(text: homiziText(context, kind)),
      if (active != null)
        TextSpan(
          text: homiziText(context, active),
          style: const TextStyle(fontWeight: FontWeight.w700, color: _green),
        ),
      if (reply != null) TextSpan(text: homiziText(context, reply)),
    ];
    final meta = <InlineSpan>[
      for (var i = 0; i < parts.length; i++) ...[
        if (i > 0) const TextSpan(text: ' · '),
        parts[i],
      ],
    ];
    final message = onMessage;
    return Material(
      color: Colors.transparent,
      child: InkWell(
        key: const Key('listing-view-profile'),
        borderRadius: BorderRadius.circular(20),
        onTap: () => openHostPublicProfile(context, listing),
        child: Ink(
          key: const Key('listing-host'),
          padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
          decoration: Hz.card(),
          child: Row(
            children: [
              Hero(
                tag: hostAvatarHeroTag(listing.hostUserId),
                child: HostAvatar(
                  name: listing.hostDisplayName,
                  photoRef: listing.hostAvatarUrl,
                  radius: 23,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Flexible(
                          child: Text(
                            homiziText(context, name),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.w700,
                              color: Hz.ink,
                            ),
                          ),
                        ),
                        if (verifiedHost) ...[
                          const SizedBox(width: 6),
                          Tooltip(
                            key: const Key('listing-verified-host'),
                            message: homiziText(context, 'Verified Host'),
                            child: const Icon(
                              Icons.verified_user_outlined,
                              size: 16,
                              color: Hz.orange,
                            ),
                          ),
                        ],
                      ],
                    ),
                    if (meta.isNotEmpty) ...[
                      const SizedBox(height: 2),
                      Text.rich(
                        TextSpan(children: meta, style: metaStyle),
                        key: const Key('listing-host-meta'),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(width: 8),
              _Chip(
                key: Key(
                  message == null
                      ? 'listing-owner-profile'
                      : 'listing-owner-message',
                ),
                label: message == null ? 'Profile' : 'Message',
                onTap: message ?? () => openHostPublicProfile(context, listing),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Chip extends StatelessWidget {
  const _Chip({required this.label, required this.onTap, super.key});

  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.white,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(99),
        side: const BorderSide(color: Hz.line),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Container(
          height: 36,
          padding: const EdgeInsets.symmetric(horizontal: 14),
          alignment: Alignment.center,
          child: Text(
            homiziText(context, label),
            style: const TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w600,
              color: Hz.ink,
              decoration: TextDecoration.underline,
            ),
          ),
        ),
      ),
    );
  }
}

/// The canvas "HOMIZI AI brief": a plain reading of the viewer's server
/// fit. The pill counts what fits; it opens the full breakdown.
class ListingAiBrief extends StatelessWidget {
  const ListingAiBrief({
    required this.fit,
    required this.homeWord,
    this.onAsk,
    super.key,
  });

  final FitResult? fit;

  /// "2 BHK in Kharadi" or the like, from the title.
  final String homeWord;

  /// Message the owner about the missed need. Null hides the button.
  final VoidCallback? onAsk;

  @override
  Widget build(BuildContext context) {
    final result = fit;
    if (result == null || !result.hasScore) {
      return const SizedBox.shrink();
    }
    final scored = [
      for (final factor in result.factors)
        if (factor.state != 'gap') factor,
    ];
    if (scored.isEmpty) {
      return const SizedBox.shrink();
    }
    final hits = [
      for (final factor in scored)
        if (factor.state == 'full') factor,
    ];
    FitFactor? miss;
    for (final factor in scored) {
      if (factor.state == 'miss' && (miss == null || factor.must)) {
        miss = factor;
      }
    }
    final reasons = [
      for (final factor in hits)
        if ((friendlyReason(factor) ?? '').trim().isNotEmpty)
          friendlyReason(factor)!.trim(),
    ].take(3).toList();
    final missWhy = miss == null ? '' : (friendlyReason(miss) ?? '').trim();
    final home = homeWord.trim().isEmpty ? 'This home' : 'This $homeWord';
    final lead =
        '$home meets ${hits.length} of the ${scored.length} things you told us.';
    final body = reasons.isEmpty ? '' : ' ${reasons.join('. ')}.';
    final score = result.percentLabel;
    return Container(
      key: const Key('listing-why-match'),
      padding: const EdgeInsets.all(16),
      decoration: Hz.card(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 38,
                height: 38,
                decoration: const BoxDecoration(
                  color: Hz.orange,
                  shape: BoxShape.circle,
                  boxShadow: [
                    BoxShadow(
                      color: Color(0x4DF75620),
                      blurRadius: 14,
                      offset: Offset(0, 6),
                    ),
                  ],
                ),
                child: const Icon(
                  Icons.auto_awesome,
                  size: 19,
                  color: Colors.white,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      homiziText(context, 'HOMIZI AI brief'),
                      style: Hz.display.copyWith(fontSize: 16.5),
                    ),
                    Text(
                      homiziText(
                        context,
                        "From the owner's listing and your sign-up answers",
                      ),
                      style: const TextStyle(
                        fontSize: 12,
                        height: 1.3,
                        color: Hz.muted,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 6),
              InkWell(
                key: const Key('why-match-icons'),
                borderRadius: BorderRadius.circular(99),
                onTap: () => unawaited(showWhyThisMatch(context, result)),
                child: SizedBox(
                  height: 44,
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        '${hits.length} of ${scored.length}',
                        style: const TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w600,
                          color: Hz.ink,
                        ),
                      ),
                      const Icon(
                        Icons.keyboard_arrow_down_rounded,
                        size: 18,
                        color: Hz.ink,
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Text.rich(
            key: const Key('why-match-summary'),
            TextSpan(
              style: const TextStyle(fontSize: 14, height: 1.55, color: Hz.ink),
              children: [
                TextSpan(text: homiziText(context, '$lead$body')),
                if (missWhy.isNotEmpty) ...[
                  TextSpan(
                    text: ' ${homiziText(context, 'But it misses one need:')}',
                    style: const TextStyle(
                      fontWeight: FontWeight.w700,
                      color: Color(0xFFB3261E),
                    ),
                  ),
                  TextSpan(text: ' ${homiziText(context, missWhy)}.'),
                ],
                if (score.isNotEmpty)
                  TextSpan(
                    text:
                        ' ${homiziText(context, 'Your fit with this home is $score.')}',
                  ),
              ],
            ),
          ),
          if (miss != null && onAsk != null) ...[
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: _OutlineButton(
                    key: const Key('listing-ai-ask'),
                    label: 'Ask the owner',
                    onTap: onAsk!,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: TextButton(
                    key: const Key('listing-ai-why'),
                    onPressed: () =>
                        unawaited(showWhyThisMatch(context, result)),
                    style: TextButton.styleFrom(
                      foregroundColor: Hz.ink,
                      minimumSize: const Size.fromHeight(46),
                      textStyle: const TextStyle(
                        fontFamily: 'PlusJakartaSans',
                        fontSize: 14.5,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    child: Text(homiziText(context, 'See every check')),
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

class _OutlineButton extends StatelessWidget {
  const _OutlineButton({required this.label, required this.onTap, super.key});

  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.white,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: const BorderSide(color: Hz.line, width: 1.5),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Container(
          height: 46,
          alignment: Alignment.center,
          child: Text(
            homiziText(context, label),
            style: Hz.display.copyWith(
              fontSize: 14.5,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
      ),
    );
  }
}

/// The street address and the owner's contact, once they are unlocked (a
/// visit agreed, a match with consent). Nothing while both stay private.
class ListingUnlockedCard extends StatelessWidget {
  const ListingUnlockedCard({
    required this.addressShown,
    required this.addressLine,
    required this.landmark,
    required this.gate,
    required this.matchId,
    super.key,
  });

  final bool addressShown;
  final String? addressLine;
  final String? landmark;
  final ContactGate gate;
  final String? matchId;

  @override
  Widget build(BuildContext context) {
    final line = addressShown ? (addressLine ?? '').trim() : '';
    final mark = (landmark ?? '').trim();
    if (line.isEmpty && !gate.showsContact) {
      return const SizedBox.shrink();
    }
    return Container(
      key: const Key('listing-unlocked'),
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: Hz.card(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (line.isNotEmpty) ...[
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Icon(Icons.location_on_outlined, size: 18, color: Hz.ink),
                const SizedBox(width: 8),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        homiziText(context, line),
                        key: const Key('listing-address-gate'),
                        style: const TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w600,
                          color: Hz.ink,
                        ),
                      ),
                      if (mark.isNotEmpty)
                        Text(
                          homiziText(context, mark),
                          style: const TextStyle(
                            fontSize: 12.5,
                            color: Hz.muted,
                          ),
                        ),
                    ],
                  ),
                ),
              ],
            ),
          ],
          if (line.isNotEmpty && gate.showsContact) const SizedBox(height: 10),
          if (gate.showsContact) ContactGatePanel(gate: gate, matchId: matchId),
        ],
      ),
    );
  }
}

/// The white bar the canvas shows once the photo scrolls away: back, the
/// short title with the rent, and the heart.
class ListingCompactHeader extends StatelessWidget {
  const ListingCompactHeader({
    required this.title,
    required this.price,
    required this.onBack,
    this.liked = false,
    this.onHeart,
    this.showHeart = true,
    super.key,
  });

  final String title;
  final String? price;
  final VoidCallback onBack;
  final bool liked;
  final VoidCallback? onHeart;
  final bool showHeart;

  @override
  Widget build(BuildContext context) {
    final (head, _) = listingTitleParts(homiziText(context, title));
    final short = head.endsWith(',')
        ? head.substring(0, head.length - 1)
        : head;
    final rent = (price ?? '').trim();
    return DecoratedBox(
      key: const Key('listing-compact-header'),
      decoration: const BoxDecoration(
        color: Colors.white,
        border: Border(bottom: BorderSide(color: _lineSoft)),
      ),
      child: SafeArea(
        bottom: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 6, 20, 10),
          child: Row(
            children: [
              _RoundLine(
                tooltip: 'Back',
                icon: Icons.chevron_left_rounded,
                iconSize: 24,
                onTap: onBack,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      short,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: Hz.display.copyWith(
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    if (rent.isNotEmpty)
                      Text(
                        '$rent/month',
                        style: const TextStyle(fontSize: 12, color: Hz.muted),
                      ),
                  ],
                ),
              ),
              if (showHeart) ...[
                const SizedBox(width: 12),
                _RoundLine(
                  tooltip: liked ? 'Interest sent' : "I'm interested",
                  icon: liked
                      ? Icons.favorite_rounded
                      : Icons.favorite_border_rounded,
                  iconColor: Hz.accent,
                  onTap: liked ? null : onHeart,
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _RoundLine extends StatelessWidget {
  const _RoundLine({
    required this.tooltip,
    required this.icon,
    required this.onTap,
    this.iconSize = 20,
    this.iconColor = Hz.ink,
  });

  final String tooltip;
  final IconData icon;
  final VoidCallback? onTap;
  final double iconSize;
  final Color iconColor;

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: homiziText(context, tooltip),
      child: Material(
        color: Colors.white,
        shape: const CircleBorder(side: BorderSide(color: Color(0xFFECE6E0))),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: SizedBox(
            width: 44,
            height: 44,
            child: Icon(icon, size: iconSize, color: iconColor),
          ),
        ),
      ),
    );
  }
}
