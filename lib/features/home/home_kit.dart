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
import 'package:homizi/features/discovery/domain/listing.dart';
import 'package:homizi/features/fit/match_badge.dart';
import 'package:homizi/features/home/best_pick.dart';
import 'package:homizi/features/home/homizi_tagline_banner.dart';
import 'package:homizi/features/homi_house/homi_invites_card.dart';
import 'package:homizi/features/office/office_commute.dart';
import 'package:homizi/features/session/session_controller.dart';
import 'package:homizi/shared/widgets/homizi_match_card.dart';
import 'package:homizi/ui/kit/choice_photos.dart';

/// What the category buttons on Home show only. [all] shows every home.
enum KitHomeKind { all, rooms, flats, villas, pgs, flatmates }

/// How the Top matches row is ordered.
enum KitHomeSort { fit, newest, price }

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

/// Seeker Home from the UI kit (Dec 2026): greeting, search with a filter
/// button, category buttons, the post-for-free banner, a sort switch, a Top
/// matches carousel and a list of more homes. Listing cards carry no icon
/// buttons; a tap opens the home.
class KitHome extends ConsumerStatefulWidget {
  const KitHome({super.key, this.onNotifications, this.signedIn = true});

  final VoidCallback? onNotifications;

  /// Visitors see a welcome line and a Sign in button instead of their name.
  final bool signedIn;

  @override
  ConsumerState<KitHome> createState() => _KitHomeState();
}

class _KitHomeState extends ConsumerState<KitHome> {
  // Home opens on All. A tap on a category shows only that kind.
  KitHomeKind _picked = KitHomeKind.all;
  KitHomeSort _sort = KitHomeSort.fit;

  void _pick(KitHomeKind kind) {
    if (kind == KitHomeKind.flatmates) {
      unawaited(context.push(RoutePaths.roommate));
      return;
    }
    setState(() => _picked = kind);
  }

  List<Listing> _ordered(List<Listing> all, KitHomeKind kind) {
    final shown = [
      for (final l in all)
        if (_inKind(l, kind)) l,
    ];
    // An empty Rooms tab stays empty: it never falls back to every home.
    final list = shown;
    switch (_sort) {
      case KitHomeSort.fit:
        break;
      case KitHomeSort.newest:
        final sorted = newestFirst(list);
        list
          ..clear()
          ..addAll(sorted);
      case KitHomeSort.price:
        list.sort((a, b) => a.rentInr.compareTo(b.rentInr));
    }
    return list;
  }

  @override
  Widget build(BuildContext context) {
    final all = ref.watch(locatedListingsProvider);
    final kind = _picked;
    final list = _ordered(all, kind);
    final top = list.take(6).toList();
    final more = list.skip(6).take(6).toList();
    return ListView(
      key: const Key('home-kit'),
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 120),
      children: [
        if (widget.signedIn)
          _Greeting(onNotifications: widget.onNotifications)
        else
          const _GuestGreeting(),
        const SizedBox(height: 18),
        const _SearchRow(),
        const SizedBox(height: 14),
        const HomiziTaglineBanner(),
        const SizedBox(height: 18),
        // Someone invited this person to their Homi House.
        if (widget.signedIn)
          const HomiInvitesCard(padding: EdgeInsets.only(bottom: 8)),
        if (widget.signedIn) const TodaysBestPick(),
        _Categories(kind: kind, onPick: _pick),
        const SizedBox(height: 20),
        const _PostBanner(),
        const SizedBox(height: 20),
        _SortRow(sort: _sort, onSort: (s) => setState(() => _sort = s)),
        const SizedBox(height: 18),
        _SectionHead(
          title: kind == KitHomeKind.all
              ? 'Top matches for you'
              : 'Top ${_kindWord(kind)} for you',
          onSeeAll: () => context.go(RoutePaths.explore),
        ),
        const SizedBox(height: 12),
        if (top.isEmpty)
          _Empty(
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
          )
        else
          SizedBox(
            height: 318,
            child: ListView.separated(
              key: const Key('home-kit-top'),
              scrollDirection: Axis.horizontal,
              clipBehavior: Clip.none,
              itemCount: top.length,
              separatorBuilder: (_, _) => const SizedBox(width: 12),
              itemBuilder: (context, i) =>
                  SizedBox(width: 262, child: KitListingCard(listing: top[i])),
            ),
          ),
        if (more.isNotEmpty) ...[
          const SizedBox(height: 24),
          _SectionHead(
            title: 'More homes',
            onSeeAll: () => context.go(RoutePaths.explore),
          ),
          const SizedBox(height: 10),
          DecoratedBox(
            decoration: kitCardDecoration(),
            child: Column(
              children: [
                for (var i = 0; i < more.length; i++) ...[
                  if (i > 0)
                    const Divider(
                      height: 1,
                      indent: 14,
                      endIndent: 14,
                      color: HomiziColors.hairline,
                    ),
                  KitListingRow(listing: more[i]),
                ],
              ],
            ),
          ),
        ],
      ],
    );
  }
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
                '${homiziText(context, 'Hello')} 👋',
                style: const TextStyle(
                  fontSize: 12.5,
                  color: HomiziColors.muted,
                ),
              ),
              Text(
                name,
                key: const Key('home-kit-name'),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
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

/// The search field sits on the page with no box. It shows the area Home
/// is using now, under a small Current location label.
class _SearchRow extends ConsumerWidget {
  const _SearchRow();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final city = ref.watch(feedCityProvider).trim();
    return Row(
      children: [
        Expanded(
          child: InkWell(
            key: const Key('home-kit-search'),
            borderRadius: BorderRadius.circular(14),
            onTap: () => unawaited(context.push(RoutePaths.searchStart)),
            child: SizedBox(
              height: 52,
              child: Row(
                children: [
                  Container(
                    width: 38,
                    height: 38,
                    decoration: const BoxDecoration(
                      color: HomiziColors.primaryTint,
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(
                      Icons.location_on_outlined,
                      size: 20,
                      color: HomiziColors.logoOrange,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          homiziText(context, 'CURRENT LOCATION'),
                          style: const TextStyle(
                            fontSize: 10.5,
                            letterSpacing: 0.8,
                            fontWeight: FontWeight.w800,
                            color: HomiziColors.brandRedOrange,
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
                            color: HomiziColors.ink,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const Icon(
                    Icons.search,
                    size: 21,
                    color: HomiziColors.muted,
                  ),
                  const SizedBox(width: 4),
                ],
              ),
            ),
          ),
        ),
        const SizedBox(width: 4),
        IconButton(
          key: const Key('home-kit-filters'),
          tooltip: homiziText(context, 'Filters'),
          onPressed: () => unawaited(context.push(RoutePaths.filters)),
          icon: const Icon(Icons.tune, color: HomiziColors.ink),
        ),
      ],
    );
  }
}

/// The All tile: the room, flat, villa and PG pictures in a small grid.
class _AllCollage extends StatelessWidget {
  const _AllCollage();

  @override
  Widget build(BuildContext context) {
    Widget pic(String name) => Image.asset(
      'assets/images/category/$name.webp',
      width: 26,
      height: 26,
      fit: BoxFit.contain,
      excludeFromSemantics: true,
      errorBuilder: (_, _, _) => const SizedBox.square(dimension: 26),
    );
    return SizedBox(
      width: 56,
      height: 56,
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [pic('rooms'), const SizedBox(width: 2), pic('flats')],
          ),
          const SizedBox(height: 2),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [pic('villas'), const SizedBox(width: 2), pic('pgs')],
          ),
        ],
      ),
    );
  }
}

class _Categories extends StatelessWidget {
  const _Categories({required this.kind, required this.onPick});

  final KitHomeKind kind;
  final ValueChanged<KitHomeKind> onPick;

  @override
  Widget build(BuildContext context) {
    const items = [
      (KitHomeKind.all, Icons.apps, 'All'),
      (KitHomeKind.rooms, Icons.bed_outlined, 'Rooms'),
      (KitHomeKind.flats, Icons.apartment_outlined, 'Flats'),
      (KitHomeKind.villas, Icons.villa_outlined, 'Villas'),
      (KitHomeKind.pgs, Icons.night_shelter_outlined, 'PGs'),
      (KitHomeKind.flatmates, Icons.people_outline, 'Flatmates'),
    ];
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (final (k, icon, label) in items)
          Expanded(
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

/// One category: a picture with no tile behind it, sitting on the page and
/// rising a little above the outline area. The picked one gets an orange
/// outline and a bold label; nothing is filled.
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
    return Semantics(
      button: true,
      selected: selected,
      label: homiziText(context, label),
      excludeSemantics: true,
      child: GestureDetector(
        key: Key('home-kit-kind-${kind.name}'),
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: Column(
          children: [
            SizedBox(
              width: 56,
              height: 64,
              child: Stack(
                clipBehavior: Clip.none,
                alignment: Alignment.bottomCenter,
                children: [
                  Positioned(
                    bottom: 4,
                    child: SilhouetteOutline(
                      key: Key('home-kit-kind-image-${kind.name}'),
                      enabled: selected,
                      child: kind == KitHomeKind.all
                          ? const _AllCollage()
                          : Image.asset(
                              'assets/images/category/${kind.name}.webp',
                              width: 56,
                              height: 56,
                              fit: BoxFit.contain,
                              alignment: Alignment.bottomCenter,
                              excludeFromSemantics: true,
                              errorBuilder: (context, error, stack) =>
                                  Icon(icon, color: HomiziColors.ink),
                            ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 6),
            Text(
              homiziText(context, label),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 12,
                fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                color: selected
                    ? HomiziColors.brandRedOrange
                    : HomiziColors.muted,
              ),
            ),
            PickedUnderline(selected: selected),
          ],
        ),
      ),
    );
  }
}

class _PostBanner extends StatelessWidget {
  const _PostBanner();

  @override
  Widget build(BuildContext context) {
    return Material(
      color: HomiziColors.clear,
      borderRadius: BorderRadius.circular(22),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        key: const Key('home-kit-post'),
        onTap: () => unawaited(context.push(RoutePaths.postProperty)),
        child: Ink(
          decoration: const BoxDecoration(
            gradient: RadialGradient(
              center: Alignment.topRight,
              radius: 1.6,
              colors: [
                HomiziColors.logoOrange,
                HomiziColors.primary,
                HomiziColors.brandRedOrange,
              ],
              stops: [0, 0.45, 1],
            ),
          ),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(18, 18, 18, 18),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text.rich(
                        TextSpan(
                          text: homiziText(context, 'Post your property for '),
                          children: [
                            TextSpan(
                              text: homiziText(context, 'Free'),
                              style: const TextStyle(
                                fontStyle: FontStyle.italic,
                              ),
                            ),
                          ],
                        ),
                        style: const TextStyle(
                          fontFamily: 'PlusJakartaSans',
                          fontSize: 19,
                          height: 1.2,
                          fontWeight: FontWeight.w800,
                          color: HomiziColors.onPrimary,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        homiziText(
                          context,
                          'No brokerage. Verified tenants matched to your rules.',
                        ),
                        style: const TextStyle(
                          fontSize: 12.5,
                          color: HomiziColors.onPrimary,
                        ),
                      ),
                      const SizedBox(height: 12),
                      DecoratedBox(
                        decoration: BoxDecoration(
                          color: HomiziColors.white,
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 9,
                          ),
                          child: Text(
                            homiziText(context, 'Post your property'),
                            style: const TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w700,
                              color: HomiziColors.ink,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 12),
                Container(
                  width: 76,
                  height: 76,
                  decoration: BoxDecoration(
                    color: HomiziColors.white.withValues(alpha: 0.18),
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(
                    Icons.home_work_outlined,
                    size: 38,
                    color: HomiziColors.onPrimary,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _SortRow extends StatelessWidget {
  const _SortRow({required this.sort, required this.onSort});

  final KitHomeSort sort;
  final ValueChanged<KitHomeSort> onSort;

  @override
  Widget build(BuildContext context) {
    const items = [
      (KitHomeSort.fit, 'Best fit'),
      (KitHomeSort.newest, 'Newest'),
      (KitHomeSort.price, 'Price'),
    ];
    return Align(
      alignment: Alignment.centerLeft,
      child: Container(
        padding: const EdgeInsets.all(3),
        decoration: BoxDecoration(
          color: HomiziColors.field,
          borderRadius: BorderRadius.circular(12),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (final (s, label) in items)
              Semantics(
                button: true,
                selected: s == sort,
                child: GestureDetector(
                  key: Key('home-kit-sort-${s.name}'),
                  onTap: () => onSort(s),
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 200),
                    height: 34,
                    padding: const EdgeInsets.symmetric(horizontal: 14),
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: s == sort ? HomiziColors.white : null,
                      borderRadius: BorderRadius.circular(9),
                      boxShadow: s == sort
                          ? const [
                              BoxShadow(
                                color: HomiziColors.glassShadowSoft,
                                blurRadius: 6,
                                offset: Offset(0, 2),
                              ),
                            ]
                          : null,
                    ),
                    child: Text(
                      homiziText(context, label),
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: s == sort
                            ? FontWeight.w700
                            : FontWeight.w500,
                        color: s == sort
                            ? HomiziColors.ink
                            : HomiziColors.muted,
                      ),
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _SectionHead extends StatelessWidget {
  const _SectionHead({required this.title, required this.onSeeAll});

  final String title;
  final VoidCallback onSeeAll;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: Text(
            homiziText(context, title),
            style: const TextStyle(
              fontFamily: 'PlusJakartaSans',
              fontSize: 19,
              fontWeight: FontWeight.w800,
              letterSpacing: -0.3,
              color: HomiziColors.ink,
            ),
          ),
        ),
        TextButton(
          onPressed: onSeeAll,
          child: Text(
            homiziText(context, 'See all'),
            style: const TextStyle(
              color: HomiziColors.primary,
              fontWeight: FontWeight.w700,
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
    return Container(
      key: const Key('home-kit-empty'),
      padding: const EdgeInsets.all(20),
      decoration: kitCardDecoration(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            homiziText(context, 'No homes of this kind here yet.'),
            style: const TextStyle(color: HomiziColors.muted),
          ),
          if (withHomes.isNotEmpty) ...[
            const SizedBox(height: 10),
            Wrap(
              spacing: 8,
              runSpacing: 4,
              children: [
                for (final other in withHomes)
                  ActionChip(
                    key: Key('home-kit-empty-${other.$1.name}'),
                    label: Text(
                      homiziText(
                        context,
                        'Show ${other.$2} ${_kindWord(other.$1, plural: other.$2 != 1)}',
                      ),
                    ),
                    onPressed: () => onPick(other.$1),
                  ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

String _priceOf(Listing l) =>
    l.pg?.lowest != null ? formatInr(l.pg!.lowest!) : formatInr(l.rentInr);

String _perOf(Listing l) => l.pg?.lowest != null ? ' /bed' : ' /month';

/// Listing card from the UI kit: photo on top, details on white below, a
/// match label on the photo. No icon buttons; the whole card opens the home.
class KitListingCard extends StatelessWidget {
  const KitListingCard({required this.listing, super.key});

  final Listing listing;

  @override
  Widget build(BuildContext context) {
    final frames = homiziCardPhotos(listing.photoAssets, seed: listing.id);
    return DecoratedBox(
      decoration: kitCardDecoration(radius: 24),
      child: Material(
        color: HomiziColors.clear,
        borderRadius: BorderRadius.circular(24),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          key: Key('home-kit-card-${listing.id}'),
          onTap: () => unawaited(context.push(RoutePaths.listing(listing.id))),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              SizedBox(
                height: 180,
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
                      left: 10,
                      top: 10,
                      child: ListingFitBadge(
                        listingId: listing.id,
                        hideWithoutScore: true,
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
                    Text.rich(
                      TextSpan(
                        text: _priceOf(listing),
                        children: [
                          TextSpan(
                            text: homiziText(context, _perOf(listing)),
                            style: const TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w500,
                              color: HomiziColors.muted,
                            ),
                          ),
                        ],
                      ),
                      style: const TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w800,
                        color: HomiziColors.ink,
                      ),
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
                        color: HomiziColors.ink,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Row(
                      children: [
                        const Icon(
                          Icons.location_on_outlined,
                          size: 15,
                          color: HomiziColors.logoOrange,
                        ),
                        const SizedBox(width: 4),
                        Expanded(
                          child: Text(
                            listingCardPlaceLine(
                              listing.locality,
                              listing.city,
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 12.5,
                              color: HomiziColors.muted,
                            ),
                          ),
                        ),
                      ],
                    ),
                    OfficeCommuteLine(listing: listing, compact: true),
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

/// Compact row: small photo, title, place and price.
class KitListingRow extends StatelessWidget {
  const KitListingRow({required this.listing, super.key});

  final Listing listing;

  @override
  Widget build(BuildContext context) {
    final frames = homiziCardPhotos(listing.photoAssets, seed: listing.id);
    return InkWell(
      key: Key('home-kit-row-${listing.id}'),
      onTap: () => unawaited(context.push(RoutePaths.listing(listing.id))),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Row(
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(16),
              child: SizedBox.square(
                dimension: 72,
                child: ListingPhoto(
                  asset: frames.isEmpty ? null : frames.first,
                  fallbackAsset: homiziFallbackPhoto('${listing.id}-stand-in'),
                  semanticLabel: listing.title,
                ),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    listing.title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontFamily: 'PlusJakartaSans',
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                      color: HomiziColors.ink,
                    ),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    listingCardPlaceLine(listing.locality, listing.city),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 12.5,
                      color: HomiziColors.muted,
                    ),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    '${_priceOf(listing)}${_perOf(listing)}',
                    style: const TextStyle(
                      fontWeight: FontWeight.w800,
                      color: HomiziColors.ink,
                    ),
                  ),
                ],
              ),
            ),
            const Icon(Icons.chevron_right, color: HomiziColors.muted),
          ],
        ),
      ),
    );
  }
}
