import 'dart:async';

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:homizi/core/format/inr.dart';
import 'package:homizi/core/format/place_label.dart';
import 'package:homizi/core/l10n/translate.dart';
import 'package:homizi/core/routing/route_paths.dart';
import 'package:homizi/core/theme/homizi_colors.dart';
import 'package:homizi/core/widgets/glass_surface.dart';
import 'package:homizi/core/widgets/listing_widgets.dart';
import 'package:homizi/features/browse/browse_place.dart';
import 'package:homizi/features/discovery/discovery_controller.dart';
import 'package:homizi/features/discovery/domain/listing.dart';
import 'package:homizi/features/fit/match_badge.dart';
import 'package:homizi/shared/widgets/homizi_match_card.dart';

/// Tabs at the top of the full-screen feed, as in the approved design.
enum FullFeedKind { rooms, flats, pgs, flatmates }

bool _isRoom(Listing l) =>
    l.pg == null &&
    (l.propertyType.contains('room') || l.title.toLowerCase().contains('room'));

bool _isPg(Listing l) => l.pg != null || l.propertyType == 'pg';

/// Seeker Home: one home per screen, snapping as you scroll up. The photo
/// fills the screen, a frosted glass card carries the details, and glass
/// buttons float on the right (approved full-screen design, Dec 2026).
class HomeFullFeed extends ConsumerStatefulWidget {
  const HomeFullFeed({super.key, this.topActions = const []});

  /// Extra glass buttons next to search, such as notifications.
  final List<Widget> topActions;

  @override
  ConsumerState<HomeFullFeed> createState() => _HomeFullFeedState();
}

class _HomeFullFeedState extends ConsumerState<HomeFullFeed> {
  FullFeedKind _kind = FullFeedKind.rooms;
  final PageController _pages = PageController();

  @override
  void dispose() {
    _pages.dispose();
    super.dispose();
  }

  DateTime _lastWheel = DateTime(2000);

  /// A mouse wheel or trackpad flick moves one home at a time on desktop.
  void _wheel(PointerSignalEvent event) {
    if (event is! PointerScrollEvent || !_pages.hasClients) {
      return;
    }
    final dy = event.scrollDelta.dy;
    final now = DateTime.now();
    if (dy.abs() < 12 || now.difference(_lastWheel).inMilliseconds < 450) {
      return;
    }
    _lastWheel = now;
    const move = Duration(milliseconds: 420);
    if (dy > 0) {
      unawaited(_pages.nextPage(duration: move, curve: Curves.easeOutCubic));
    } else {
      unawaited(
        _pages.previousPage(duration: move, curve: Curves.easeOutCubic),
      );
    }
  }

  void _pick(FullFeedKind kind) {
    if (kind == FullFeedKind.flatmates) {
      context.push(RoutePaths.roommate);
      return;
    }
    setState(() => _kind = kind);
    if (_pages.hasClients) {
      _pages.jumpToPage(0);
    }
  }

  @override
  Widget build(BuildContext context) {
    final all = ref.watch(locatedListingsProvider);
    final shown = [
      for (final l in all)
        if (switch (_kind) {
          FullFeedKind.rooms => _isRoom(l),
          FullFeedKind.flats => !_isRoom(l) && !_isPg(l),
          FullFeedKind.pgs => _isPg(l),
          FullFeedKind.flatmates => false,
        })
          l,
    ];
    final list = shown.isEmpty && _kind == FullFeedKind.rooms ? all : shown;
    final place = ref.watch(browsePlaceProvider);
    final where = place.localities.isNotEmpty
        ? '${place.localities.first}, ${place.city}'
        : (place.city.isNotEmpty ? place.city : 'Pune');
    return ColoredBox(
      key: const Key('home-full-feed'),
      color: HomiziColors.ink,
      child: Stack(
        fit: StackFit.expand,
        children: [
          if (list.isEmpty)
            const WarmMeshBackground(
              child: Center(
                child: Padding(
                  padding: EdgeInsets.all(32),
                  child: Text(
                    'No homes of this kind here yet.',
                    key: Key('home-full-feed-empty'),
                    textAlign: TextAlign.center,
                  ),
                ),
              ),
            )
          else
            Listener(
              onPointerSignal: _wheel,
              child: ScrollConfiguration(
                behavior: ScrollConfiguration.of(context).copyWith(
                  dragDevices: {
                    PointerDeviceKind.touch,
                    PointerDeviceKind.mouse,
                    PointerDeviceKind.trackpad,
                    PointerDeviceKind.stylus,
                  },
                ),
                child: PageView.builder(
                  key: const Key('home-full-feed-pages'),
                  controller: _pages,
                  scrollDirection: Axis.vertical,
                  itemCount: list.length,
                  itemBuilder: (context, i) =>
                      _FullCard(listing: list[i], index: i, total: list.length),
                ),
              ),
            ),
          Positioned(
            left: 14,
            right: 14,
            top: 0,
            child: SafeArea(
              bottom: false,
              child: Padding(
                padding: const EdgeInsets.only(top: 10),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      children: [
                        const _Wordmark(),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Align(
                            alignment: Alignment.centerRight,
                            child: _GlassPill(
                              key: const Key('home-full-feed-place'),
                              icon: Icons.location_on_outlined,
                              label: where,
                              onTap: () => context.push(RoutePaths.filters),
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        GlassIconButton(
                          key: const Key('home-full-feed-search'),
                          icon: Icons.search,
                          label: homiziText(context, 'Search'),
                          size: 44,
                          onPressed: () => context.push(RoutePaths.searchStart),
                        ),
                        ...widget.topActions,
                      ],
                    ),
                    const SizedBox(height: 10),
                    _KindTabs(kind: _kind, onPick: _pick),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _Wordmark extends StatelessWidget {
  const _Wordmark();

  @override
  Widget build(BuildContext context) {
    return Text.rich(
      const TextSpan(
        text: 'homizi',
        children: [
          TextSpan(
            text: '.',
            style: TextStyle(color: HomiziColors.logoOrange),
          ),
        ],
      ),
      style: Theme.of(context).textTheme.titleLarge?.copyWith(
        fontWeight: FontWeight.w800,
        letterSpacing: -0.6,
        color: HomiziColors.ink,
      ),
    );
  }
}

class _GlassPill extends StatelessWidget {
  const _GlassPill({
    super.key,
    required this.icon,
    required this.label,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 170),
      child: GlassSurface(
        radius: 22,
        strength: GlassStrength.medium,
        blur: 18,
        shadow: false,
        child: Material(
          type: MaterialType.transparency,
          child: InkWell(
            onTap: onTap,
            borderRadius: BorderRadius.circular(22),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12),
              child: SizedBox(
                height: 44,
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(icon, size: 16, color: HomiziColors.logoOrange),
                    const SizedBox(width: 4),
                    Flexible(
                      child: Text(
                        label,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                          color: HomiziColors.ink,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _KindTabs extends StatelessWidget {
  const _KindTabs({required this.kind, required this.onPick});

  final FullFeedKind kind;
  final ValueChanged<FullFeedKind> onPick;

  @override
  Widget build(BuildContext context) {
    const labels = {
      FullFeedKind.rooms: 'Rooms',
      FullFeedKind.flats: 'Flats',
      FullFeedKind.pgs: 'PGs',
      FullFeedKind.flatmates: 'Flatmates',
    };
    return GlassSurface(
      radius: 24,
      strength: GlassStrength.medium,
      blur: 18,
      padding: const EdgeInsets.all(4),
      child: Row(
        children: [
          for (final e in labels.entries)
            Expanded(
              child: Semantics(
                button: true,
                selected: e.key == kind,
                child: InkWell(
                  key: Key('home-full-kind-${e.key.name}'),
                  borderRadius: BorderRadius.circular(20),
                  onTap: () => onPick(e.key),
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 220),
                    height: 40,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: e.key == kind
                          ? HomiziColors.ink
                          : HomiziColors.clear,
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Text(
                      homiziText(context, e.value),
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                        color: e.key == kind
                            ? HomiziColors.white
                            : HomiziColors.ink,
                      ),
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _FullCard extends ConsumerStatefulWidget {
  const _FullCard({
    required this.listing,
    required this.index,
    required this.total,
  });

  final Listing listing;
  final int index;
  final int total;

  @override
  ConsumerState<_FullCard> createState() => _FullCardState();
}

class _FullCardState extends ConsumerState<_FullCard>
    with SingleTickerProviderStateMixin {
  late final AnimationController _drift = AnimationController(
    vsync: this,
    duration: const Duration(seconds: 18),
  );

  @override
  void initState() {
    super.initState();
    final calm = WidgetsBinding
        .instance
        .platformDispatcher
        .accessibilityFeatures
        .disableAnimations;
    if (!calm) {
      unawaited(_drift.repeat(reverse: true));
    }
  }

  @override
  void dispose() {
    _drift.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final listing = widget.listing;
    final discovery = ref.watch(discoveryProvider);
    final saved = discovery.savedIds.contains(listing.id);
    final frames = homiziCardPhotos(listing.photoAssets, seed: listing.id);
    final pg = listing.pg;
    final price = pg?.lowest != null
        ? formatInr(pg!.lowest!)
        : formatInr(listing.rentInr);
    final per = pg?.lowest != null ? ' /bed' : ' /month';
    void open() => context.push(RoutePaths.listing(listing.id));
    return Stack(
      key: Key('home-full-card-${listing.id}'),
      fit: StackFit.expand,
      children: [
        GestureDetector(
          onTap: open,
          child: AnimatedBuilder(
            animation: _drift,
            builder: (context, child) => Transform.scale(
              scale: 1.04 + 0.1 * _drift.value,
              alignment: Alignment.topLeft,
              child: child,
            ),
            child: ListingPhoto(
              asset: frames.isEmpty ? null : frames.first,
              fallbackAsset: homiziFallbackPhoto('${listing.id}-stand-in'),
              semanticLabel: listing.title,
            ),
          ),
        ),
        const IgnorePointer(
          child: DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [
                  HomiziColors.glassStrong,
                  HomiziColors.clear,
                  HomiziColors.clear,
                  HomiziColors.inkPressed,
                ],
                stops: [0, 0.22, 0.55, 1],
              ),
            ),
          ),
        ),
        Positioned(
          right: 14,
          bottom: 250,
          child: Column(
            children: [
              GlassIconButton(
                key: Key('home-full-save-${listing.id}'),
                icon: saved ? Icons.favorite : Icons.favorite_border,
                color: saved ? HomiziColors.logoOrange : HomiziColors.ink,
                label: homiziText(context, saved ? 'Remove save' : 'Save'),
                onPressed: discovery.busy
                    ? null
                    : () => unawaited(_toggle(context)),
              ),
              const SizedBox(height: 12),
              GlassIconButton(
                key: Key('home-full-open-${listing.id}'),
                icon: Icons.ios_share,
                label: homiziText(context, 'Share'),
                onPressed: open,
              ),
              const SizedBox(height: 12),
              GlassIconButton(
                key: Key('home-full-chat-${listing.id}'),
                icon: Icons.chat_bubble_outline,
                label: homiziText(context, 'Ask the owner'),
                onPressed: open,
              ),
            ],
          ),
        ),
        Positioned(
          left: 12,
          right: 12,
          bottom: 16,
          child: GlassSurface(
            key: Key('home-full-glass-${listing.id}'),
            padding: const EdgeInsets.fromLTRB(18, 16, 12, 12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Row(
                  children: [
                    ListingFitBadge(
                      listingId: listing.id,
                      badgeKey: Key('home-full-fit-${listing.id}'),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        '${widget.index + 1} of ${widget.total} · scroll',
                        textAlign: TextAlign.end,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: HomiziColors.inkSoft,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Text(
                  listing.title,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 26,
                    height: 1.08,
                    letterSpacing: -0.6,
                    fontWeight: FontWeight.w800,
                    color: HomiziColors.ink,
                  ),
                ),
                const SizedBox(height: 6),
                Row(
                  children: [
                    const Icon(
                      Icons.location_on_outlined,
                      size: 16,
                      color: HomiziColors.logoOrange,
                    ),
                    const SizedBox(width: 4),
                    Flexible(
                      child: Text(
                        listingPlaceLine(listing.locality, listing.city),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 14,
                          color: HomiziColors.inkSoft,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: Text.rich(
                        TextSpan(
                          text: price,
                          children: [
                            TextSpan(
                              text: per,
                              style: const TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w500,
                                color: HomiziColors.inkSoft,
                              ),
                            ),
                          ],
                        ),
                        style: const TextStyle(
                          fontSize: 22,
                          fontWeight: FontWeight.w800,
                          color: HomiziColors.ink,
                        ),
                      ),
                    ),
                    FilledButton.icon(
                      key: Key('home-full-view-${listing.id}'),
                      onPressed: open,
                      style: FilledButton.styleFrom(
                        backgroundColor: HomiziColors.ink,
                        foregroundColor: HomiziColors.white,
                        minimumSize: const Size(0, 44),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(22),
                        ),
                      ),
                      iconAlignment: IconAlignment.end,
                      icon: const Icon(Icons.arrow_forward, size: 18),
                      label: Text(homiziText(context, 'View')),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Future<void> _toggle(BuildContext context) async {
    final notice = await ref
        .read(discoveryProvider.notifier)
        .toggleSave(widget.listing.id);
    if (!context.mounted) {
      return;
    }
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(homiziText(context, notice.message))),
    );
  }
}
