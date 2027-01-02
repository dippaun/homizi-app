import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:homizi/core/format/inr.dart';
import 'package:homizi/core/l10n/translate.dart';
import 'package:homizi/core/widgets/homizi_back.dart';
import 'package:homizi/core/widgets/listing_widgets.dart';
import 'package:homizi/features/browse/browse_place.dart';
import 'package:homizi/features/discovery/discovery_controller.dart';
import 'package:homizi/features/discovery/domain/listing.dart';
import 'package:homizi/features/discovery/domain/listing_match.dart';
import 'package:homizi/features/fit/fit_providers.dart';
import 'package:homizi/features/homi_house/homi_house_routes.dart';
import 'package:homizi/features/shared_home/domain/occupancy.dart';
import 'package:homizi/features/shared_home/occupancy_search_screen.dart';
import 'package:homizi/features/shared_home/shared_home_paths.dart';
import 'package:homizi/features/shared_home/shared_home_providers.dart';
import 'package:homizi/features/shell/min_touch.dart';
import 'package:homizi/ui/design/hz.dart';
import 'package:homizi/ui/design/hz_audit_flatmate.dart';
import 'package:homizi/ui/design/hz_social.dart';
import 'package:homizi/ui/kit/homizi_loader.dart';

bool isSharedRoomListing(Listing listing) => isSharedHomeListing(listing);

/// The quick filters under the title.
enum _Quick { private, shared, women, veg }

bool _womenOnly(Listing listing) {
  final words = [
    ...listing.preferredTenants,
    ...listing.suitability,
    ...listing.restrictions,
  ].map((w) => w.toLowerCase());
  return words.any(
    (w) =>
        w.contains('women') ||
        w.contains('female') ||
        w.contains('girls') ||
        w.contains('ladies'),
  );
}

bool _vegHome(Listing listing) => !listing.nonVegAllowed;

/// Shared homes ranked by actual room availability ("Rooms with
/// flatmates"). The match % on every card is the rules engine's score
/// (flat_fit), the same one the detail screen uses.
class SharedRoomsScreen extends ConsumerStatefulWidget {
  const SharedRoomsScreen({super.key, this.entry = OccupancyEntry.roomie});

  final OccupancyEntry entry;

  @override
  ConsumerState<SharedRoomsScreen> createState() => _SharedRoomsScreenState();
}

class _SharedRoomsScreenState extends ConsumerState<SharedRoomsScreen> {
  final _quick = <_Quick>{};

  bool _keep(SharedHome home) {
    final listing = home.listing;
    final twin = home.occupancy.type == HostOccupancy.double;
    if (_quick.contains(_Quick.private) && twin) {
      return false;
    }
    if (_quick.contains(_Quick.shared) && !twin) {
      return false;
    }
    if (_quick.contains(_Quick.women) && !_womenOnly(listing)) {
      return false;
    }
    if (_quick.contains(_Quick.veg) && !_vegHome(listing)) {
      return false;
    }
    return true;
  }

  void _flip(_Quick quick) => setState(() {
    if (!_quick.remove(quick)) {
      _quick.add(quick);
    }
  });

  @override
  Widget build(BuildContext context) {
    final roomie = widget.entry == OccupancyEntry.roomie;
    final state = ref.watch(sharedHomesProvider);
    final need = ref.watch(occupancyNeedProvider);
    final city = ref.watch(feedCityProvider).trim();
    // Order by the rules engine's own score (flat_fit). A home without a
    // server score ranks after the ones that have one and shows no ring.
    final scores = watchListingScores(ref, [
      for (final home in state.homes) home.listing.id,
    ]);
    final ranked = rankSharedHomes(
      state.homes,
      need,
      (home) =>
          ListingMatch(score: scores[home.listing.id] ?? -1, factors: const []),
    );
    // A fit is only checked against a need the seeker saved.
    final rows = [
      for (final row in ranked)
        if ((!need.saved || row.fit.fits) && _keep(row.home)) row,
    ];
    final empty = rows.isEmpty && !state.loading && state.error == null;
    return MinTouchScope(
      child: Scaffold(
        key: const Key('flatmate-rooms-screen'),
        backgroundColor: Colors.white,
        body: SafeArea(
          bottom: false,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 9, 20, 12),
                child: Row(
                  children: [
                    _RoundButton(
                      icon: Icons.chevron_left_rounded,
                      label: 'Back',
                      onTap: () => HomiziBackButton.leave(context),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: empty && _quick.isEmpty
                          ? Text(
                              homiziText(context, 'Rooms with flatmates'),
                              style: Hz.display.copyWith(fontSize: 21),
                            )
                          : Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                const FmHeadline(
                                  plain: 'Rooms with',
                                  italic: 'flatmates',
                                  size: 21,
                                  maxLines: 1,
                                ),
                                Text(
                                  homiziText(
                                    context,
                                    'Join a home that already has people',
                                  ),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    fontSize: 12.5,
                                    color: Hz.muted,
                                  ),
                                ),
                              ],
                            ),
                    ),
                    if (!(empty && _quick.isEmpty))
                      _RoundButton(
                        buttonKey: const Key('flatmate-rooms-filter'),
                        icon: Icons.tune_rounded,
                        label: 'Find a shared home with filters',
                        peach: true,
                        onTap: () => context.push(
                          roomie
                              ? SharedHomePaths.roomie
                              : SharedHomePaths.search,
                        ),
                      ),
                  ],
                ),
              ),
              Expanded(
                child: empty && _quick.isEmpty
                    ? const _Empty()
                    : ListView(
                        key: const Key('flatmate-rooms-list'),
                        padding: const EdgeInsets.only(bottom: 110),
                        children: [
                          SingleChildScrollView(
                            key: const Key('shared-quick'),
                            scrollDirection: Axis.horizontal,
                            padding: const EdgeInsets.fromLTRB(20, 0, 20, 14),
                            child: Row(
                              children: [
                                if (city.isNotEmpty) ...[
                                  FmChip(
                                    label: city,
                                    selected: true,
                                    onTap: () {},
                                  ),
                                  const SizedBox(width: 8),
                                ],
                                for (final (quick, label, art) in const [
                                  (_Quick.private, 'Private room', null),
                                  (_Quick.shared, 'Shared room', null),
                                  (_Quick.women, 'Women only', 'live_women'),
                                  (_Quick.veg, 'Veg home', 'food_veg'),
                                ]) ...[
                                  FmChip(
                                    chipKey: Key('shared-quick-${quick.name}'),
                                    label: label,
                                    art: art,
                                    selected: _quick.contains(quick),
                                    onTap: () => _flip(quick),
                                  ),
                                  const SizedBox(width: 8),
                                ],
                              ],
                            ),
                          ),
                          if (state.loading)
                            const Padding(
                              padding: EdgeInsets.fromLTRB(20, 0, 20, 10),
                              child: Center(
                                child: HomiziLoader(
                                  key: Key('shared-loading'),
                                  size: 28,
                                ),
                              ),
                            ),
                          if (state.error != null)
                            _LoadError(
                              onRetry: () => unawaited(
                                ref.read(discoveryProvider.notifier).refresh(),
                              ),
                            ),
                          if (!state.loading && state.error == null)
                            Padding(
                              padding: const EdgeInsets.fromLTRB(20, 0, 20, 10),
                              child: Text.rich(
                                TextSpan(
                                  children: [
                                    TextSpan(
                                      text: rows.length == 1
                                          ? homiziText(context, '1 home')
                                          : '${rows.length} ${homiziText(context, 'homes')}',
                                      style: const TextStyle(
                                        color: Hz.ink,
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                    TextSpan(
                                      text: city.isEmpty
                                          ? ' ${homiziText(context, 'with a bed open now')}'
                                          : ' ${homiziText(context, 'in')} $city ${homiziText(context, 'with a bed open now')}',
                                    ),
                                  ],
                                ),
                                key: const Key('shared-count'),
                                style: const TextStyle(
                                  fontSize: 13,
                                  color: Hz.muted,
                                ),
                              ),
                            ),
                          for (final row in rows)
                            Padding(
                              padding: const EdgeInsets.fromLTRB(20, 0, 20, 12),
                              child: SharedHomeCard(
                                row: row,
                                need: need,
                                score: scores[row.home.id],
                              ),
                            ),
                        ],
                      ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// `.ib`: a 44px round button; [peach] is the filter button.
class _RoundButton extends StatelessWidget {
  const _RoundButton({
    required this.icon,
    required this.label,
    required this.onTap,
    this.peach = false,
    this.buttonKey,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final bool peach;
  final Key? buttonKey;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: homiziText(context, label),
      excludeSemantics: true,
      child: GestureDetector(
        key: buttonKey,
        onTap: onTap,
        child: Container(
          width: 44,
          height: 44,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: peach ? const Color(0xFFFFF1EB) : Colors.white,
            border: Border.all(
              color: peach ? const Color(0xFFF2B79F) : const Color(0xFFECE6E0),
            ),
          ),
          child: Icon(
            icon,
            size: peach ? 20 : 24,
            color: peach ? const Color(0xFFB3330F) : Hz.ink,
          ),
        ),
      ),
    );
  }
}

class _LoadError extends StatelessWidget {
  const _LoadError({required this.onRetry});

  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 0, 20, 12),
      child: DecoratedBox(
        key: const Key('shared-error'),
        decoration: BoxDecoration(
          color: Hz.dangerWash,
          borderRadius: BorderRadius.circular(16),
        ),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(14, 10, 6, 10),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  homiziText(context, 'Listed homes did not load'),
                  style: const TextStyle(
                    color: Hz.ink,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              TextButton(
                key: const Key('shared-retry'),
                onPressed: onRetry,
                child: Text(
                  homiziText(context, 'Retry'),
                  style: const TextStyle(
                    color: Hz.danger,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Canvas "Rooms with flatmates: empty".
class _Empty extends StatelessWidget {
  const _Empty();

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 110),
      child: HzEmptyPage(
        key: const Key('shared-empty'),
        art: 'glass_room',
        badge: 'Rooms in your city',
        title: 'No rooms open',
        italic: 'yet',
        body:
            'No shared flat in your city has a room that fits you right now. Start your own HOMI house, or check back soon.',
        steps: const [
          ('glass_flatmates', 'Start a house', 'Find flatmates'),
          ('paid_tenant', 'Budget', 'Room and rent'),
          ('step_areas', 'Areas', "Where you'd live"),
        ],
        cta: 'Start a HOMI house',
        onCta: () => context.push(HomiHouseRoutes.create),
        footnote: "We'll tell you when a room opens up",
      ),
    );
  }
}

/// One shared home, as the canvas card: the room on a warm panel with its
/// tag and layout, then the title, the fit ring, who lives there, the open
/// beds and the rent.
class SharedHomeCard extends StatelessWidget {
  const SharedHomeCard({
    required this.row,
    required this.need,
    this.score,
    super.key,
  });

  final RankedHome row;
  final OccupancyNeed need;

  /// The rules engine's score for this home, when it has one.
  final int? score;

  @override
  Widget build(BuildContext context) {
    final home = row.home;
    final listing = home.listing;
    final free = home.occupancy.freePlaces;
    final photo = listing.photoAssets.isEmpty
        ? null
        : listing.photoAssets.first;
    final title = listing.title.trim().isEmpty
        ? home.tag
        : listing.title.trim();
    final living = home.occupancy.currentlyLiving;
    final counts = [
      if (living != null && living > 0) '$living living',
      if (free != null && free > 0)
        free == 1 ? '1 bed open' : '$free beds open',
    ].join(' · ');
    // "Veg home" is not shown as a tag: a listing that never said whether
    // non-veg is allowed reads the same as a veg-only one.
    final tag = _womenOnly(listing) ? 'Women only' : home.tag;
    final layout = switch (listing.bedrooms) {
      <= 1 => 'glass_1bhk',
      2 => 'glass_2bhk',
      _ => 'glass_3bhk',
    };
    final jobs = [
      for (final m in home.occupancy.housemates)
        if (m.occupation.trim().isNotEmpty) m.occupation.trim(),
    ];
    final who = jobs.isEmpty
        ? ''
        : jobs.length == 1
        ? 'with 1 ${jobs.first.toLowerCase()}'
        : jobs.toSet().length == 1
        ? 'with ${jobs.length} ${jobs.first.toLowerCase()}s'
        : 'with ${jobs.length} people';
    return Material(
      color: Colors.white,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(22),
        side: const BorderSide(color: Color(0xFFEFE6DF)),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        key: Key('shared-room-${home.id}'),
        onTap: () => context.push(SharedHomePaths.home(home.id)),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SizedBox(
              height: 170,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  const DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: [Color(0xFFFBF8F5), Color(0xFFF4EFEA)],
                      ),
                    ),
                  ),
                  if (photo != null)
                    ListingPhoto(
                      asset: photo,
                      semanticLabel: title,
                      fallbackAsset: 'assets/images/choice/glass_room.webp',
                    )
                  else
                    const Padding(
                      padding: EdgeInsets.fromLTRB(0, 8, 0, 4),
                      child: FmArt('glass_room', size: 390, height: 158),
                    ),
                  Positioned(left: 12, top: 12, child: _Tag(tag)),
                  Positioned(
                    right: 10,
                    bottom: 10,
                    child: Container(
                      height: 50,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 6,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: const Color(0xF0FFFFFF),
                        borderRadius: BorderRadius.circular(14),
                        boxShadow: const [
                          BoxShadow(
                            color: Color(0x29172033),
                            blurRadius: 12,
                            offset: Offset(0, 4),
                          ),
                        ],
                      ),
                      child: FmArt(layout, size: 34, height: 42),
                    ),
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(14, 10, 14, 14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: Hz.display.copyWith(
                            fontSize: 15.5,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                      if (score != null && score! >= 0) ...[
                        const SizedBox(width: 10),
                        FitRing(
                          key: Key('shared-match-${home.id}'),
                          percent: score!,
                        ),
                      ],
                    ],
                  ),
                  const SizedBox(height: 1),
                  Text(
                    [
                      listing.locality,
                      if (who.isNotEmpty) who,
                    ].where((part) => part.trim().isNotEmpty).join(' · '),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 12.5, color: Hz.muted),
                  ),
                  if (counts.isNotEmpty) ...[
                    const SizedBox(height: 10),
                    _LivingHere(
                      key: Key('shared-occupancy-${home.id}'),
                      mates: home.occupancy.housemates,
                      open: free != null && free > 0,
                      counts: counts,
                    ),
                  ],
                  const SizedBox(height: 8),
                  Text.rich(
                    TextSpan(
                      children: [
                        TextSpan(text: formatInr(home.placeInr)),
                        TextSpan(
                          text: ' /${homiziText(context, 'month')}',
                          style: const TextStyle(
                            fontFamily: 'Inter',
                            fontSize: 11.5,
                            fontWeight: FontWeight.w500,
                            color: Hz.muted,
                          ),
                        ),
                      ],
                    ),
                    style: Hz.display.copyWith(fontSize: 17),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// `.frc-m`: a 38px green ring filled to the fit, with the % inside.
class FitRing extends StatelessWidget {
  const FitRing({required this.percent, this.size = 38, super.key});

  final int percent;
  final double size;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: '$percent% match',
      excludeSemantics: true,
      child: SizedBox(
        width: size,
        height: size,
        child: CustomPaint(
          painter: _RingPainter(percent.clamp(0, 100) / 100),
          child: Center(
            child: Text(
              '$percent%',
              style: Hz.display.copyWith(
                fontSize: size * 0.28,
                color: const Color(0xFF14632F),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _RingPainter extends CustomPainter {
  const _RingPainter(this.value);

  final double value;

  @override
  void paint(Canvas canvas, Size size) {
    final stroke = size.width * 0.09;
    final rect = Offset.zero & size;
    final arc = rect.deflate(stroke / 2);
    canvas.drawArc(
      arc,
      0,
      math.pi * 2,
      false,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = stroke
        ..color = const Color(0xFFEEF0EC),
    );
    canvas.drawArc(
      arc,
      -math.pi / 2,
      math.pi * 2 * value,
      false,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = stroke
        ..color = const Color(0xFF1E9E55),
    );
  }

  @override
  bool shouldRepaint(_RingPainter old) => old.value != value;
}

class _Tag extends StatelessWidget {
  const _Tag(this.label);

  final String label;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 24,
      padding: const EdgeInsets.symmetric(horizontal: 9),
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(99),
        border: Border.all(color: const Color(0xFFF1E3D8)),
      ),
      child: Text(
        homiziText(context, label),
        style: const TextStyle(
          fontSize: 11,
          fontWeight: FontWeight.w700,
          color: Color(0xFFB3330F),
        ),
      ),
    );
  }
}

/// Initials of the people who live there, a dashed open bed, then
/// "2 living · 1 bed open".
class _LivingHere extends StatelessWidget {
  const _LivingHere({
    required this.mates,
    required this.open,
    required this.counts,
    super.key,
  });

  final List<Housemate> mates;
  final bool open;
  final String counts;

  @override
  Widget build(BuildContext context) {
    final faces = mates.take(3).toList();
    final circles = <Widget>[
      for (var i = 0; i < faces.length; i++)
        Container(
          width: 28,
          height: 28,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: i.isOdd ? const Color(0xFFFFF1EB) : const Color(0xFFE8EEF9),
            border: Border.all(color: Colors.white, width: 2),
          ),
          child: Text(
            faces[i].initial,
            style: Hz.display.copyWith(
              fontSize: 10,
              color: i.isOdd
                  ? const Color(0xFFB3330F)
                  : const Color(0xFF24408E),
            ),
          ),
        ),
      if (open)
        Container(
          width: 28,
          height: 28,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: const Color(0xFFFFFBF8),
            border: Border.all(color: const Color(0xFFF2B79F), width: 1.5),
          ),
        ),
    ];
    return Row(
      children: [
        if (circles.isNotEmpty) ...[
          SizedBox(
            width: 21.0 * (circles.length - 1) + 28,
            height: 28,
            child: Stack(
              children: [
                for (var i = 0; i < circles.length; i++)
                  Positioned(left: 21.0 * i, child: circles[i]),
              ],
            ),
          ),
          const SizedBox(width: 8),
        ],
        Expanded(
          child: Text(
            homiziText(context, counts),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: Color(0xFF4A5262),
            ),
          ),
        ),
      ],
    );
  }
}
