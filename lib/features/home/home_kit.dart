import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:homizi/core/format/inr.dart';
import 'package:homizi/core/format/place_label.dart';
import 'package:homizi/core/l10n/translate.dart';
import 'package:homizi/core/media/avatar_ref.dart';
import 'package:homizi/core/routing/account_prompt.dart';
import 'package:homizi/core/routing/route_paths.dart';
import 'package:homizi/core/theme/homizi_colors.dart';
import 'package:homizi/core/widgets/current_user_avatar.dart';
import 'package:homizi/core/widgets/glass_surface.dart';
import 'package:homizi/core/widgets/listing_widgets.dart';
import 'package:homizi/features/browse/browse_place.dart';
import 'package:homizi/features/discovery/discovery_controller.dart';
import 'package:homizi/features/discovery/domain/listing.dart';
import 'package:homizi/features/fit/fit_providers.dart';
import 'package:homizi/features/home/best_pick.dart';
import 'package:homizi/features/home/feed_rank.dart';
import 'package:homizi/features/home/homizi_tagline_banner.dart';
import 'package:homizi/features/homi_house/homi_invites_card.dart';
import 'package:homizi/features/office/office_commute.dart';
import 'package:homizi/features/session/session_controller.dart';
import 'package:homizi/shared/widgets/homizi_match_card.dart';
import 'package:homizi/ui/design/hz.dart';
import 'package:homizi/ui/design/hz_social.dart';

/// What the category buttons on Home show only. [all] shows every home.
enum KitHomeKind { all, rooms, flats, villas, pgs, flatmates }

/// Newest published first. A home with no published date goes last and keeps
/// the order it had.
List<Listing> newestFirst(List<Listing> homes) {
  final indexed = [for (var i = 0; i < homes.length; i++) (i, homes[i])]
    ..sort((a, b) {
      final left = a.$2.publishedAt;
      final right = b.$2.publishedAt;
      if (left == null && right == null) {
        return a.$1.compareTo(b.$1);
      }
      if (left == null) {
        return 1;
      }
      if (right == null) {
        return -1;
      }
      final byDate = right.compareTo(left);
      return byDate != 0 ? byDate : a.$1.compareTo(b.$1);
    });
  return [for (final entry in indexed) entry.$2];
}

bool _isPg(Listing l) => l.pg != null || l.propertyType == 'pg';

bool _isRoom(Listing l) =>
    !_isPg(l) &&
    (l.propertyType.contains('room') || l.title.toLowerCase().contains('room'));

/// A villa or independent house, shown under Villas instead of Flats.
bool _isVilla(Listing l) =>
    !_isPg(l) &&
    !_isRoom(l) &&
    const {'villa', 'independent_house', 'house'}.contains(l.propertyType);

bool _inKind(Listing l, KitHomeKind kind) => switch (kind) {
  KitHomeKind.all => true,
  KitHomeKind.rooms => _isRoom(l),
  KitHomeKind.flats => !_isRoom(l) && !_isPg(l) && !_isVilla(l),
  KitHomeKind.villas => _isVilla(l),
  KitHomeKind.pgs => _isPg(l),
  KitHomeKind.flatmates => false,
};

/// The category Home opens on: Rooms when there are rooms, else the first
/// kind that has homes, so the first thing a person sees is never an empty
/// list while other homes exist. Rooms when there is nothing at all.
KitHomeKind kitKindWithHomes(List<Listing> homes) {
  for (final kind in const [
    KitHomeKind.rooms,
    KitHomeKind.flats,
    KitHomeKind.villas,
    KitHomeKind.pgs,
  ]) {
    if (homes.any((home) => _inKind(home, kind))) {
      return kind;
    }
  }
  return KitHomeKind.rooms;
}

/// Seeker Home, drawn from the canvas (Home.dc.html, Dec 2026): greeting,
/// current location with filters, the HOMIZI banner, category pictures,
/// "Your top picks" that opens the swipe deck, and a row of top homes.
/// HomeEmpty.dc.html shows when the city has no homes at all.
class KitHome extends ConsumerStatefulWidget {
  const KitHome({super.key, this.onNotifications, this.signedIn = true});

  final VoidCallback? onNotifications;

  /// Visitors see a welcome line and a Sign in button instead of their name.
  final bool signedIn;

  @override
  ConsumerState<KitHome> createState() => _KitHomeState();
}

class _KitHomeState extends ConsumerState<KitHome> {
  // Null until the person taps a category. Then Home opens on the first
  // category that has homes. There is no All tile (Deep, Dec 19).
  KitHomeKind? _picked;

  void _pick(KitHomeKind kind) {
    if (kind == KitHomeKind.flatmates) {
      unawaited(context.push(RoutePaths.roommate));
      return;
    }
    setState(() => _picked = kind);
  }

  @override
  Widget build(BuildContext context) {
    final loaded = ref.watch(locatedListingsProvider);
    // The server's order (deck_rank, else flat_fit), so the top row and the
    // top pick are the real best matches, not the newest homes. Homes the
    // server hides from decks are left out of the row and the counts.
    final all = watchRankedHomes(ref, loaded);
    final kind = _picked ?? kitKindWithHomes(all);
    // An empty Rooms tab stays empty: it never falls back to every home.
    final list = [
      for (final l in all)
        if (_inKind(l, kind)) l,
    ];
    final top = list.take(8).toList();
    final header = <Widget>[
      if (widget.signedIn)
        _Greeting(onNotifications: widget.onNotifications)
      else
        const _GuestGreeting(),
      const SizedBox(height: 8),
      const _SearchRow(),
    ];
    if (loaded.isEmpty) {
      return ListView(
        key: const Key('home-kit'),
        padding: const EdgeInsets.fromLTRB(20, 14, 20, 120),
        children: [
          ...header,
          const SizedBox(height: 16),
          HzEmptyPage(
            key: const Key('home-kit-empty-city'),
            art: 'glass_2bhk',
            badge: 'New homes added daily',
            title: 'No homes near you',
            italic: 'yet',
            body:
                'Homes in your area show up here as soon as owners list them. Widen your search or save it to hear first.',
            steps: const [
              ('step_areas', 'Add areas', 'Nearby localities'),
              ('paid_tenant', 'Stretch budget', 'Even by ₹2,000'),
              ('step_rules', 'Post a brief', 'Owners find you'),
            ],
            cta: 'Widen my search',
            ctaKey: const Key('home-kit-widen'),
            onCta: () => unawaited(context.push(RoutePaths.filters)),
            footnote: "We'll tell you when a home that fits goes live",
          ),
        ],
      );
    }
    return ListView(
      key: const Key('home-kit'),
      padding: const EdgeInsets.fromLTRB(0, 14, 0, 120),
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: header,
          ),
        ),
        const SizedBox(height: 10),
        const HomiziTaglineBanner(),
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Someone invited this person to their Homi House.
              if (widget.signedIn)
                const HomiInvitesCard(padding: EdgeInsets.only(bottom: 8)),
              _Categories(kind: kind, onPick: _pick),
              if (top.isNotEmpty) ...[
                const SizedBox(height: 10),
                _TopPicks(kind: kind, first: top.first),
              ],
              const SizedBox(height: 10),
              _SectionHead(
                title: 'Top ${_kindWord(kind)} for you',
                count: list.length,
                onSeeAll: () => context.go(RoutePaths.explore),
              ),
              const SizedBox(height: 8),
            ],
          ),
        ),
        if (top.isEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: _Empty(
              kind: kind,
              others: [
                for (final other in const [
                  KitHomeKind.rooms,
                  KitHomeKind.flats,
                  KitHomeKind.villas,
                  KitHomeKind.pgs,
                ])
                  if (other != kind)
                    (other, all.where((home) => _inKind(home, other)).length),
              ],
              onPick: _pick,
            ),
          )
        else
          LayoutBuilder(
            builder: (context, constraints) {
              final full = constraints.maxWidth - 40;
              final width = top.length == 1
                  ? full
                  : (full - 50).clamp(240, 320);
              return SingleChildScrollView(
                key: const Key('home-kit-top'),
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(horizontal: 20),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    for (var i = 0; i < top.length; i++) ...[
                      if (i > 0) const SizedBox(width: 14),
                      SizedBox(
                        width: width.toDouble(),
                        child: KitListingCard(listing: top[i]),
                      ),
                    ],
                  ],
                ),
              );
            },
          ),
        if (widget.signedIn)
          const Padding(
            padding: EdgeInsets.fromLTRB(20, 20, 20, 0),
            child: TodaysBestPick(),
          ),
      ],
    );
  }
}

/// Hello for the time of day on the phone.
String kitGreeting(DateTime now) => now.hour < 12
    ? 'Good morning'
    : now.hour < 17
    ? 'Good afternoon'
    : 'Good evening';

/// First word of [name], or the whole name when it has one word.
String firstNameOf(String name) {
  final trimmed = name.trim();
  final space = trimmed.indexOf(' ');
  return space < 0 ? trimmed : trimmed.substring(0, space);
}

/// The Home greeting (photo, hello, name, bell), for other Home pages.
class KitGreeting extends StatelessWidget {
  const KitGreeting({super.key, this.onNotifications});

  final VoidCallback? onNotifications;

  @override
  Widget build(BuildContext context) =>
      _Greeting(onNotifications: onNotifications);
}

class _Greeting extends ConsumerWidget {
  const _Greeting({this.onNotifications});

  final VoidCallback? onNotifications;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final session = ref.watch(sessionProvider);
    final name = currentUserName(ref, session.contact);
    final portrait = ref.watch(currentUserPhotoProvider).asData?.value;
    return Row(
      children: [
        PersonPhoto(
          name: name,
          bytes: portrait?.bytes,
          photoRef: displayAvatarRef(portrait?.url),
          diameter: 46,
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                // Canvas Home: the hello alone; the photo says who it is.
                homiziText(context, kitGreeting(DateTime.now())),
                key: const Key('home-kit-name'),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontSize: 12.5,
                  color: HomiziColors.muted,
                ),
              ),
              Text(
                homiziText(context, 'Find your next home'),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontFamily: 'PlusJakartaSans',
                  fontSize: 19,
                  fontWeight: FontWeight.w800,
                  color: HomiziColors.ink,
                ),
              ),
            ],
          ),
        ),
        if (onNotifications != null)
          GlassIconButton(
            key: const Key('home-notifications'),
            icon: Icons.notifications_none,
            label: homiziText(context, 'Notifications'),
            onPressed: onNotifications,
          ),
      ],
    );
  }
}

class _GuestGreeting extends StatelessWidget {
  const _GuestGreeting();

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                '${homiziText(context, 'Hello')} 👋',
                style: const TextStyle(
                  fontSize: 12.5,
                  color: HomiziColors.muted,
                ),
              ),
              Text(
                homiziText(context, 'Welcome to HOMIZI'),
                key: const Key('home-kit-guest'),
                style: const TextStyle(
                  fontFamily: 'PlusJakartaSans',
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
                  color: HomiziColors.ink,
                ),
              ),
            ],
          ),
        ),
        FilledButton(
          key: const Key('home-kit-sign-in'),
          onPressed: () =>
              unawaited(context.push(signInReturn(RoutePaths.home))),
          style: FilledButton.styleFrom(
            minimumSize: const Size(0, 42),
            padding: const EdgeInsets.symmetric(horizontal: 18),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(14),
            ),
          ),
          child: Text(homiziText(context, 'Sign in')),
        ),
      ],
    );
  }
}

/// Current location on the page with no box: the areas picture, a small
/// CURRENT LOCATION label, the area, a magnifier and the filter button.
class _SearchRow extends ConsumerWidget {
  const _SearchRow();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final city = ref.watch(feedCityProvider).trim();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(
              child: InkWell(
                key: const Key('home-kit-search'),
                borderRadius: BorderRadius.circular(14),
                onTap: () => unawaited(context.push(RoutePaths.searchStart)),
                child: ConstrainedBox(
                  constraints: const BoxConstraints(minHeight: 46),
                  child: Row(
                    children: [
                      const SizedBox(
                        width: 46,
                        height: 44,
                        child: HzArt('step_areas'),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              homiziText(context, 'CURRENT LOCATION'),
                              style: const TextStyle(
                                fontFamily: 'Inter',
                                fontSize: 10.5,
                                letterSpacing: 0.84,
                                fontWeight: FontWeight.w700,
                                color: Color(0xFFCC3015),
                              ),
                            ),
                            Text(
                              city.isEmpty
                                  ? homiziText(
                                      context,
                                      'Search area, society, office',
                                    )
                                  : city,
                              key: const Key('home-kit-location'),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontFamily: 'PlusJakartaSans',
                                fontSize: 16,
                                fontWeight: FontWeight.w700,
                                color: Hz.ink,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const Icon(Icons.search, size: 20, color: Hz.muted),
                    ],
                  ),
                ),
              ),
            ),
            const SizedBox(width: 6),
            IconButton(
              key: const Key('home-kit-filters'),
              tooltip: homiziText(context, 'Filters'),
              onPressed: () => unawaited(context.push(RoutePaths.filters)),
              icon: const Icon(Icons.tune, size: 21, color: HomiziColors.ink),
            ),
          ],
        ),
        const SizedBox(height: 6),
        Container(
          height: 1,
          decoration: const BoxDecoration(
            gradient: LinearGradient(
              colors: [Color(0x1A172033), Color(0x00172033)],
            ),
          ),
        ),
      ],
    );
  }
}

/// Room, flat, villa, PG and flatmate pictures. There is no All tile.
class _Categories extends StatelessWidget {
  const _Categories({required this.kind, required this.onPick});

  final KitHomeKind kind;
  final ValueChanged<KitHomeKind> onPick;

  @override
  Widget build(BuildContext context) {
    const items = [
      (KitHomeKind.rooms, Icons.bed_outlined, 'Rooms'),
      (KitHomeKind.flats, Icons.apartment_outlined, 'Flats'),
      (KitHomeKind.villas, Icons.villa_outlined, 'Villas'),
      (KitHomeKind.pgs, Icons.night_shelter_outlined, 'PGs'),
      (KitHomeKind.flatmates, Icons.people_outline, 'Flatmates'),
    ];
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (final (k, icon, label) in items)
          Flexible(
            child: _CategoryTile(
              kind: k,
              icon: icon,
              label: label,
              selected: k == kind,
              onTap: () => onPick(k),
            ),
          ),
      ],
    );
  }
}

/// One category: a picture with no tile behind it. The picked one lifts a
/// little with an orange glow, a bold red label and a short orange bar.
class _CategoryTile extends StatelessWidget {
  const _CategoryTile({
    required this.kind,
    required this.icon,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final KitHomeKind kind;
  final IconData icon;
  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final picture = Image.asset(
      'assets/images/category/${kind.name}.webp',
      key: Key('home-kit-kind-image-${kind.name}'),
      width: 46,
      height: 42,
      fit: BoxFit.contain,
      excludeFromSemantics: true,
      errorBuilder: (context, error, stack) => Icon(icon, color: Hz.ink),
    );
    return Semantics(
      button: true,
      selected: selected,
      label: homiziText(context, label),
      excludeSemantics: true,
      child: GestureDetector(
        key: Key('home-kit-kind-${kind.name}'),
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: SizedBox(
          width: 60,
          child: Column(
            children: [
              const SizedBox(height: 6),
              AnimatedSlide(
                duration: const Duration(milliseconds: 300),
                curve: Curves.easeOutBack,
                offset: Offset(0, selected ? -0.1 : 0),
                child: AnimatedScale(
                  duration: const Duration(milliseconds: 300),
                  curve: Curves.easeOutBack,
                  scale: selected ? 1.1 : 1,
                  child: selected
                      ? DecoratedBox(
                          decoration: const BoxDecoration(
                            boxShadow: [
                              BoxShadow(
                                color: Color(0x40F75620),
                                blurRadius: 18,
                                spreadRadius: -4,
                                offset: Offset(0, 8),
                              ),
                            ],
                          ),
                          child: picture,
                        )
                      : picture,
                ),
              ),
              const SizedBox(height: 3),
              Text(
                homiziText(context, label),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: selected ? FontWeight.w700 : FontWeight.w600,
                  color: selected ? const Color(0xFFCC3015) : Hz.ink,
                ),
              ),
              const SizedBox(height: 3),
              AnimatedContainer(
                duration: const Duration(milliseconds: 250),
                width: selected ? 16 : 0,
                height: 3,
                decoration: BoxDecoration(
                  color: Hz.orange,
                  borderRadius: BorderRadius.circular(3),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// "Your top picks": three home pictures, the line, the best match in a
/// red water box and a chevron. Opens the swipe deck.
class _TopPicks extends ConsumerWidget {
  const _TopPicks({required this.kind, required this.first});

  final KitHomeKind kind;
  final Listing first;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final fit = watchListingFit(ref, first.id);
    final score = fit?.score;
    return Semantics(
      button: true,
      label: homiziText(context, 'Open your top picks'),
      child: InkWell(
        key: const Key('home-kit-top-picks'),
        borderRadius: BorderRadius.circular(14),
        onTap: () => context.go(RoutePaths.explore),
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 48),
          child: Row(
            children: [
              SizedBox(
                width: 54,
                height: 30,
                child: Stack(
                  children: [
                    for (var i = 0; i < 3; i++)
                      Positioned(
                        left: i * 12.0,
                        child: Container(
                          width: 30,
                          height: 30,
                          padding: const EdgeInsets.all(2),
                          decoration: BoxDecoration(
                            color: const Color(0xFFFFF1EB),
                            shape: BoxShape.circle,
                            border: Border.all(
                              color: HomiziColors.white,
                              width: 2,
                            ),
                            boxShadow: const [
                              BoxShadow(
                                color: Color(0x59F75620),
                                blurRadius: 10,
                                offset: Offset(0, 4),
                              ),
                            ],
                          ),
                          child: Image.asset(
                            'assets/images/choice/bhk_${i + 1}.webp',
                            fit: BoxFit.contain,
                            excludeFromSemantics: true,
                            errorBuilder: (_, _, _) => const SizedBox.shrink(),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      homiziText(context, 'Your top picks: ${_kindWord(kind)}'),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontFamily: 'PlusJakartaSans',
                        fontSize: 13.5,
                        fontWeight: FontWeight.w700,
                        color: Hz.ink,
                      ),
                    ),
                    Text(
                      homiziText(context, 'Picked from your likes'),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontFamily: 'Inter',
                        fontSize: 11.5,
                        fontWeight: FontWeight.w500,
                        color: Hz.muted,
                      ),
                    ),
                  ],
                ),
              ),
              if (score != null) ...[
                const SizedBox(width: 10),
                _MatchBox(score: score),
              ],
              const SizedBox(width: 10),
              const Icon(Icons.chevron_right, size: 18, color: Hz.ink),
            ],
          ),
        ),
      ),
    );
  }
}

/// The unfilled part of the best-match box. White on it is about 8:1.
const matchBoxDry = Color(0xFF8A2A0B);

/// The canvas `.apq` box: the best match filled with red water.
class _MatchBox extends StatelessWidget {
  const _MatchBox({required this.score});

  final int score;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: homiziText(context, 'Best match: $score%'),
      excludeSemantics: true,
      child: Container(
        width: 52,
        height: 42,
        clipBehavior: Clip.antiAlias,
        // Dark brick under the red water: white text stays above 4.5:1
        // (WCAG AA) on both, at any score.
        decoration: BoxDecoration(
          color: matchBoxDry,
          borderRadius: BorderRadius.circular(13),
          boxShadow: const [
            BoxShadow(
              color: Color(0x38D63E12),
              blurRadius: 12,
              offset: Offset(0, 4),
            ),
          ],
        ),
        child: Stack(
          children: [
            Positioned(
              left: 0,
              right: 0,
              bottom: 0,
              top: 40 * (1 - score.clamp(0, 100) / 100) + 2,
              child: const ColoredBox(color: Hz.accent),
            ),
            Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text.rich(
                    TextSpan(
                      text: '$score',
                      children: const [
                        TextSpan(
                          text: '%',
                          style: TextStyle(
                            fontFamily: 'Inter',
                            fontSize: 9,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ],
                    ),
                    style: const TextStyle(
                      fontFamily: 'PlusJakartaSans',
                      fontSize: 15,
                      height: 1,
                      fontWeight: FontWeight.w800,
                      color: HomiziColors.white,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    homiziText(context, 'MATCH'),
                    style: const TextStyle(
                      fontFamily: 'Inter',
                      fontSize: 8.5,
                      height: 1,
                      letterSpacing: 0.85,
                      fontWeight: FontWeight.w700,
                      color: HomiziColors.white,
                    ),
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

class _SectionHead extends StatelessWidget {
  const _SectionHead({
    required this.title,
    required this.count,
    required this.onSeeAll,
  });

  final String title;
  final int count;
  final VoidCallback onSeeAll;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: Text(
            homiziText(context, title),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              fontFamily: 'PlusJakartaSans',
              fontSize: 20,
              fontWeight: FontWeight.w800,
              color: Hz.ink,
            ),
          ),
        ),
        if (count > 0)
          GestureDetector(
            key: const Key('home-kit-see-all'),
            onTap: onSeeAll,
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 8),
              child: Text(
                homiziText(context, 'See all $count'),
                style: const TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w700,
                  color: Hz.ink,
                  decoration: TextDecoration.underline,
                ),
              ),
            ),
          ),
      ],
    );
  }
}

String _kindWord(KitHomeKind kind, {bool plural = true}) => switch (kind) {
  KitHomeKind.all => plural ? 'homes' : 'home',
  KitHomeKind.rooms => plural ? 'rooms' : 'room',
  KitHomeKind.flats => plural ? 'flats' : 'flat',
  KitHomeKind.villas => plural ? 'villas' : 'villa',
  KitHomeKind.pgs => plural ? 'PGs' : 'PG',
  KitHomeKind.flatmates => 'flatmates',
};

class _Empty extends StatelessWidget {
  const _Empty({
    required this.kind,
    required this.others,
    required this.onPick,
  });

  final KitHomeKind kind;

  /// The other categories and how many homes each has in this city.
  final List<(KitHomeKind, int)> others;
  final ValueChanged<KitHomeKind> onPick;

  @override
  Widget build(BuildContext context) {
    final withHomes = [
      for (final other in others)
        if (other.$2 > 0) other,
    ];
    return Column(
      key: const Key('home-kit-empty'),
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        HzEmptyLine(
          homiziText(context, 'New ${_kindWord(kind)} show up here first.'),
          title: homiziText(context, 'No ${_kindWord(kind)} here yet'),
        ),
        if (withHomes.isNotEmpty) ...[
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final other in withHomes)
                HzChip(
                  chipKey: Key('home-kit-empty-${other.$1.name}'),
                  selected: false,
                  label: homiziText(
                    context,
                    'Show ${other.$2} ${_kindWord(other.$1, plural: other.$2 != 1)}',
                  ),
                  onTap: () => onPick(other.$1),
                ),
            ],
          ),
        ],
      ],
    );
  }
}

String _priceOf(Listing l) =>
    l.pg?.lowest != null ? formatInr(l.pg!.lowest!) : formatInr(l.rentInr);

String _perOf(Listing l) => l.pg?.lowest != null ? '/bed' : '/month';

String _furnishingWord(String raw) => switch (raw.trim()) {
  'furnished' || 'fully_furnished' => 'Furnished',
  'semi_furnished' || 'semi' => 'Semi-furnished',
  'unfurnished' => 'Unfurnished',
  _ => '',
};

/// Short facts under a card: beds, furnishing and the move-in day. Only
/// facts the home really gave.
List<String> kitListingFacts(Listing l) {
  final facts = <String>[];
  if (l.pg != null) {
    final gender = l.pg!.genderLabel.trim();
    if (gender.isNotEmpty) {
      facts.add(gender);
    }
  } else if (l.bedroomsGiven && l.bedrooms > 0 && !_isRoom(l)) {
    facts.add('${l.bedrooms} bed');
  }
  final furnishing = _furnishingWord(l.furnishing);
  if (furnishing.isNotEmpty) {
    facts.add(furnishing);
  }
  final from = DateTime.tryParse(l.availableFromIso ?? '');
  if (from != null) {
    const months = [
      'Jan',
      'Feb',
      'Mar',
      'Apr',
      'May',
      'Jun',
      'Jul',
      'Aug',
      'Sep',
      'Oct',
      'Nov',
      'Dec',
    ];
    facts.add('${months[from.month - 1]} ${from.day}');
  }
  return facts;
}

/// The canvas listing card: a rounded photo with the match pill, a save
/// heart and photo dots; then title and price, place and /month, and short
/// facts on the page with no box. The whole card opens the home.
class KitListingCard extends ConsumerWidget {
  const KitListingCard({required this.listing, super.key});

  final Listing listing;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final frames = homiziCardPhotos(listing.photoAssets, seed: listing.id);
    final saved = ref.watch(
      discoveryProvider.select((s) => s.savedIds.contains(listing.id)),
    );
    final facts = kitListingFacts(listing);
    return Material(
      color: HomiziColors.clear,
      child: InkWell(
        key: Key('home-kit-card-${listing.id}'),
        borderRadius: BorderRadius.circular(22),
        onTap: () => unawaited(context.push(RoutePaths.listing(listing.id))),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(22),
              child: SizedBox(
                height: 156,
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
                    Positioned(
                      left: 12,
                      top: 12,
                      child: _CardMatchPill(listingId: listing.id),
                    ),
                    Positioned(
                      right: 10,
                      top: 10,
                      child: Semantics(
                        button: true,
                        label: homiziText(context, saved ? 'Saved' : 'Save'),
                        excludeSemantics: true,
                        child: GestureDetector(
                          key: Key('home-kit-save-${listing.id}'),
                          onTap: () => unawaited(
                            ref
                                .read(discoveryProvider.notifier)
                                .toggleSave(listing.id),
                          ),
                          child: Container(
                            width: 38,
                            height: 38,
                            decoration: const BoxDecoration(
                              color: HomiziColors.white,
                              shape: BoxShape.circle,
                              boxShadow: [
                                BoxShadow(
                                  color: Color(0x1F172033),
                                  blurRadius: 10,
                                  offset: Offset(0, 4),
                                ),
                              ],
                            ),
                            child: Icon(
                              saved ? Icons.favorite : Icons.favorite_border,
                              size: 19,
                              color: saved ? Hz.orange : Hz.ink,
                            ),
                          ),
                        ),
                      ),
                    ),
                    if (frames.length > 1)
                      Positioned(
                        left: 12,
                        bottom: 12,
                        child: Row(
                          children: [
                            for (var i = 0; i < frames.length.clamp(0, 3); i++)
                              Container(
                                width: i == 0 ? 18 : 6,
                                height: 4,
                                margin: const EdgeInsets.only(right: 4),
                                decoration: BoxDecoration(
                                  color: i == 0
                                      ? HomiziColors.white
                                      : const Color(0x99FFFFFF),
                                  borderRadius: BorderRadius.circular(4),
                                ),
                              ),
                          ],
                        ),
                      ),
                  ],
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(4, 12, 4, 4),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          listing.title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontFamily: 'PlusJakartaSans',
                            fontSize: 16.5,
                            fontWeight: FontWeight.w700,
                            color: Hz.ink,
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Text(
                        _priceOf(listing),
                        style: const TextStyle(
                          fontFamily: 'PlusJakartaSans',
                          fontSize: 16.5,
                          fontWeight: FontWeight.w800,
                          color: Hz.ink,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 2),
                  Row(
                    children: [
                      const HzArt('hero_glass_city', size: 21),
                      const SizedBox(width: 4),
                      Expanded(
                        child: Text(
                          listingCardPlaceLine(listing.locality, listing.city),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(fontSize: 13, color: Hz.muted),
                        ),
                      ),
                      Text(
                        homiziText(context, _perOf(listing)),
                        style: const TextStyle(fontSize: 12, color: Hz.muted),
                      ),
                    ],
                  ),
                  if (facts.isNotEmpty) ...[
                    const SizedBox(height: 6),
                    Wrap(
                      spacing: 10,
                      children: [
                        for (final fact in facts)
                          Text(
                            homiziText(context, fact),
                            style: const TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                              color: Hz.muted,
                            ),
                          ),
                      ],
                    ),
                  ],
                  OfficeCommuteLine(listing: listing, compact: true),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// White pill on the photo: an orange dot and "91% match". Hidden until
/// the server has a real score.
class _CardMatchPill extends ConsumerWidget {
  const _CardMatchPill({required this.listingId});

  final String listingId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final fit = watchListingFit(ref, listingId);
    if (fit == null || !fit.hasScore) {
      return const SizedBox.shrink();
    }
    return Container(
      key: Key('home-kit-match-$listingId'),
      height: 28,
      padding: const EdgeInsets.symmetric(horizontal: 10),
      decoration: BoxDecoration(
        color: const Color(0xF0FFFFFF),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 8,
            height: 8,
            decoration: const BoxDecoration(
              color: Hz.orange,
              shape: BoxShape.circle,
            ),
          ),
          const SizedBox(width: 5),
          Text(
            homiziText(context, '${fit.score}% match'),
            style: const TextStyle(
              fontFamily: 'Inter',
              fontSize: 12.5,
              fontWeight: FontWeight.w700,
              color: Hz.ink,
            ),
          ),
        ],
      ),
    );
  }
}
