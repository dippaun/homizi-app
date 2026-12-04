import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:homizi/core/l10n/translate.dart';
import 'package:homizi/core/media/photo_source.dart';
import 'package:homizi/core/network/offline_failure.dart';
import 'package:homizi/core/routing/account_prompt.dart';
import 'package:homizi/core/routing/route_paths.dart';
import 'package:homizi/core/theme/homizi_colors.dart';
import 'package:homizi/core/widgets/homizi_back.dart';
import 'package:homizi/core/widgets/state_views.dart';
import 'package:homizi/features/browse/browse_place.dart';
import 'package:homizi/features/chat/open_profile_chat.dart';
import 'package:homizi/features/discovery/discovery_controller.dart';
import 'package:homizi/features/discovery/domain/listing.dart';
import 'package:homizi/features/discovery/listing_match_providers.dart';
import 'package:homizi/features/discovery/match_breakdown_sheet.dart';
import 'package:homizi/features/home/home_listing_deck.dart';
import 'package:homizi/features/matching/match_controller.dart';
import 'package:homizi/features/nearby/nearby.dart';
import 'package:homizi/features/post_analyzer/property_card_data.dart';
import 'package:homizi/features/post_analyzer/property_match_adapter.dart';
import 'package:homizi/features/search_properties/best_matches_deck.dart';
import 'package:homizi/features/session/session_controller.dart';
import 'package:homizi/features/session/sign_in_source.dart';
import 'package:homizi/shared/widgets/homizi_property_card.dart';
import 'package:homizi/ui/kit/kit.dart';

/// Full-screen flats deck. Home's See all and the signed-out Homes tab
/// both open this. Gestures match the best-matches deck, with no buttons.
class FlatsSwipeScreen extends ConsumerWidget {
  const FlatsSwipeScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final source = ref.watch(locatedListingsProvider);
    final listings = homeSwipeListings(source, limit: source.length);
    return FadeUp(
      child: Scaffold(
        key: const Key('flats-swipe-screen'),
        backgroundColor: HomiziColors.white,
        appBar: AppBar(
          automaticallyImplyLeading: false,
          backgroundColor: HomiziColors.white,
          surfaceTintColor: HomiziColors.white,
          leading: const HomiziBackButton(),
          title: Text(homiziText(context, 'Explore rentals')),
        ),
        body: FlatsSwipeDeck(listings: listings, returnPath: RoutePaths.flats),
      ),
    );
  }
}

/// Tinder deck for a set of homes. Right is interested, left is skip,
/// up on the photo is later. Signed-out interest, later, save, and
/// contact ask for sign-in and return to [returnPath].
class FlatsSwipeDeck extends ConsumerStatefulWidget {
  const FlatsSwipeDeck({
    required this.listings,
    required this.returnPath,
    this.cardKey = const Key('flats-swipe-card'),
    this.surfaceKey = const Key('flats-swipe-surface'),
    this.hintKey = const Key('flats-swipe-hint'),
    this.padding = const EdgeInsets.fromLTRB(12, 4, 12, 4),
    this.showHint = true,
    super.key,
  });

  final List<Listing> listings;
  final String returnPath;
  final Key cardKey;
  final Key surfaceKey;
  final Key hintKey;
  final EdgeInsets padding;
  final bool showHint;

  @override
  ConsumerState<FlatsSwipeDeck> createState() => _FlatsSwipeDeckState();
}

enum _DeckMotion { rest, drag, settle, hint, dismiss }

/// One transform for the top card. Rest is centered, upright, and full size.
class _CardPose {
  const _CardPose({this.dx = 0, this.dy = 0, this.angle = 0, this.scale = 1});

  final double dx;
  final double dy;
  final double angle;
  final double scale;

  static const rest = _CardPose();

  bool get isRest => dx == 0 && dy == 0 && angle == 0 && scale == 1;

  _CardPose lerp(_CardPose to, double t) {
    return _CardPose(
      dx: dx + (to.dx - dx) * t,
      dy: dy + (to.dy - dy) * t,
      angle: angle + (to.angle - angle) * t,
      scale: scale + (to.scale - scale) * t,
    );
  }
}

class _FlatsSwipeDeckState extends ConsumerState<FlatsSwipeDeck>
    with SingleTickerProviderStateMixin {
  final _focus = FocusNode();
  final _scroll = ScrollController();
  final _sent = <String>{};
  late final AnimationController _motion;
  var _index = 0;
  var _pose = _CardPose.rest;
  var _motionKind = _DeckMotion.rest;
  var _dismissing = false;
  var _tracking = false;
  var _fromPhoto = false;
  var _origin = Offset.zero;
  var _vx = 0.0;
  var _liked = false;
  var _token = 0;
  var _visible = true;
  var _sawRoute = false;
  var _departed = false;
  var _hintArmed = false;
  int? _pointer;
  String? _shownId;
  String? _trackedId;
  String? _note;
  List<NearbyCommuteRow>? _nearbyRows;
  Timer? _idle;

  double get _dx => _pose.dx;

  double get _dy => _pose.dy;

  bool get _busy => _dismissing;

  @override
  void initState() {
    super.initState();
    _motion = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 280),
    );
    if (widget.listings.isNotEmpty) {
      _shownId = widget.listings.first.id;
    }
    _syncNearby();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        _warmUpcoming();
        _focus.requestFocus();
      }
    });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final visible =
        (ModalRoute.of(context)?.isCurrent ?? true) &&
        TickerMode.valuesOf(context).enabled;
    if (!_sawRoute) {
      _sawRoute = true;
      _visible = visible;
      return;
    }
    if (visible == _visible) {
      return;
    }
    _visible = visible;
    _idle?.cancel();
    _idle = null;
    if (!visible) {
      _departed = true;
      _haltToRest();
      return;
    }
    if (_departed) {
      _departed = false;
      if (_hintArmed) {
        _armIdle();
      }
    }
  }

  @override
  void didUpdateWidget(covariant FlatsSwipeDeck oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (_index > widget.listings.length) {
      _index = widget.listings.length;
    }
    final id = _current?.id;
    if (!_dismissing && !_tracking && id != _shownId) {
      _shownId = id;
      _idle?.cancel();
      _haltToRest();
    }
    _syncNearby();
  }

  @override
  void dispose() {
    _idle?.cancel();
    _token++;
    _releasePointer();
    _motion.dispose();
    _focus.dispose();
    _scroll.dispose();
    super.dispose();
  }

  /// Drops whatever flight is running and parks the card at rest.
  /// Safe during build and deactivate: it does not call setState.
  void _haltToRest() {
    _token++;
    if (_motion.isAnimating) {
      _motion.stop();
    }
    _tracking = false;
    _releasePointer();
    _pose = _CardPose.rest;
    _fromPhoto = false;
    _liked = false;
    _vx = 0;
    _motionKind = _DeckMotion.rest;
    _dismissing = false;
  }

  int _beginFlight(_DeckMotion kind) {
    final token = ++_token;
    if (_motion.isAnimating) {
      _motion.stop();
    }
    _motionKind = kind;
    return token;
  }

  double _dragAngle(double dx) => (dx / 20 * 0.0174533).clamp(-0.25, 0.25);

  void _poseDrag(double dx, double dy) {
    _pose = _CardPose(dx: dx, dy: dy, angle: dx == 0 ? 0 : _dragAngle(dx));
  }

  void _armIdle() {
    _hintArmed = true;
    _idle?.cancel();
    if (!mounted || !_visible || _current == null || _dismissing) {
      _idle = null;
      return;
    }
    _idle = Timer(const Duration(seconds: 5), () {
      if (!mounted || !_visible || _tracking || _dismissing) {
        return;
      }
      unawaited(_playHint());
    });
  }

  /// A tap, drag, or button press. Cancels a hint and restarts the 5s wait.
  void _noteInteraction() {
    _hintArmed = true;
    _idle?.cancel();
    _idle = null;
    if (_dismissing || _tracking) {
      return;
    }
    if (_motionKind == _DeckMotion.hint || _motionKind == _DeckMotion.settle) {
      unawaited(_settleToRest());
      return;
    }
    _armIdle();
  }

  bool get _signedIn => ref.read(signedInProvider);

  void _warmUpcoming() {
    for (var step = 1; step <= 2; step++) {
      final next = _index + step;
      if (next < 0 || next >= widget.listings.length) {
        continue;
      }
      final photos = widget.listings[next].photoAssets;
      if (photos.isEmpty) {
        continue;
      }
      final ref = photoRefForDisplay(photos.first);
      if (ref == null) {
        continue;
      }
      final ImageProvider provider = switch (photoKind(ref)) {
        PhotoKind.asset => AssetImage(ref),
        PhotoKind.network => NetworkImage(listingThumbnailUrl(ref)),
        _ => const AssetImage('assets/photos/living_01.webp'),
      };
      unawaited(precacheImage(provider, context));
    }
  }

  Listing? get _current {
    if (_index < 0 || _index >= widget.listings.length) {
      return null;
    }
    return widget.listings[_index];
  }

  void _syncNearby() {
    final listing = _current;
    if (listing == null || _trackedId == listing.id) {
      return;
    }
    _trackedId = listing.id;
    _nearbyRows = ref
        .read(nearbyPlacesServiceProvider)
        .peek(
          cacheKey: listing.id,
          latitude: listing.approxLatitude,
          longitude: listing.approxLongitude,
        );
    if (_nearbyRows == null) {
      unawaited(_fetchNearby(listing));
    }
  }

  Future<void> _fetchNearby(Listing listing) async {
    final rows = await ref
        .read(nearbyPlacesServiceProvider)
        .load(
          cacheKey: listing.id,
          city: listing.city,
          locality: listing.locality,
          latitude: listing.approxLatitude,
          longitude: listing.approxLongitude,
        );
    if (!mounted || _trackedId != listing.id) {
      return;
    }
    setState(() => _nearbyRows = rows);
  }

  KeyEventResult _onKey(FocusNode node, KeyEvent event) {
    if (event is! KeyDownEvent || _busy) {
      return KeyEventResult.ignored;
    }
    switch (event.logicalKey) {
      case LogicalKeyboardKey.arrowRight:
        unawaited(_commit(BestMatchSwipe.interested));
        return KeyEventResult.handled;
      case LogicalKeyboardKey.arrowLeft:
        unawaited(_commit(BestMatchSwipe.skip));
        return KeyEventResult.handled;
      case LogicalKeyboardKey.arrowUp:
        unawaited(_commit(BestMatchSwipe.later));
        return KeyEventResult.handled;
      default:
        return KeyEventResult.ignored;
    }
  }

  void _pointerDown(PointerDownEvent event) {
    if (_dismissing || _pointer != null) {
      return;
    }
    _idle?.cancel();
    _idle = null;
    // Take over from a hint or a spring so the pose cannot stay half-applied.
    _beginFlight(_DeckMotion.drag);
    _pointer = event.pointer;
    _tracking = true;
    _origin = event.position;
    _fromPhoto = event.localPosition.dy < 230;
    _vx = 0;
    // Follow the pointer after it leaves the card, including mouse-up on web.
    WidgetsBinding.instance.pointerRouter.addRoute(event.pointer, _onPointer);
  }

  void _onPointer(PointerEvent event) {
    if (event.pointer != _pointer) {
      return;
    }
    if (event is PointerUpEvent || event is PointerCancelEvent) {
      _endPointer(event, canceled: event is PointerCancelEvent);
      return;
    }
    if (event is PointerMoveEvent) {
      _onMove(event);
    }
  }

  /// Pointer up or cancel, including a release outside the card.
  void _pointerUp(PointerUpEvent event) {
    _endPointer(event, canceled: false);
  }

  void _pointerCancel(PointerCancelEvent event) {
    _endPointer(event, canceled: true);
  }

  void _endPointer(PointerEvent event, {required bool canceled}) {
    if (!_tracking && _pointer == null) {
      return;
    }
    if (_pointer != null && event.pointer != _pointer) {
      return;
    }
    _releasePointer();
    _finishDrag(canceled: canceled);
  }

  void _releasePointer() {
    final pointer = _pointer;
    if (pointer == null) {
      return;
    }
    _pointer = null;
    WidgetsBinding.instance.pointerRouter.removeRoute(pointer, _onPointer);
  }

  void _onMove(PointerMoveEvent event) {
    if (_dismissing || !_tracking) {
      return;
    }
    _vx = event.delta.dx;
    final delta = event.position - _origin;
    if (_fromPhoto && delta.dx.abs() > delta.dy.abs() && delta.dx.abs() > 8) {
      return;
    }
    setState(() {
      if (_fromPhoto) {
        _poseDrag(0, delta.dy);
      } else {
        _poseDrag(delta.dx, 0);
      }
    });
  }

  void _finishDrag({required bool canceled}) {
    if (!_tracking) {
      return;
    }
    _tracking = false;
    if (_dismissing) {
      return;
    }
    final flung = !canceled && !_fromPhoto && _vx.abs() > 14;
    if (_fromPhoto && _dy < -110) {
      unawaited(_commit(BestMatchSwipe.later));
      return;
    }
    if (!_fromPhoto && (_dx > 110 || (flung && _vx > 0))) {
      unawaited(_commit(BestMatchSwipe.interested));
      return;
    }
    if (!_fromPhoto && (_dx < -110 || (flung && _vx < 0))) {
      unawaited(_commit(BestMatchSwipe.skip));
      return;
    }
    // A cancel, an outside release, or a short drag has not committed.
    unawaited(_settleToRest());
  }

  Future<void> _settleToRest() async {
    if (!mounted || _dismissing) {
      return;
    }
    final start = _pose;
    if (start.isRest) {
      _motionKind = _DeckMotion.rest;
      _armIdle();
      return;
    }
    final token = _beginFlight(_DeckMotion.settle);
    await _drive(token, const Duration(milliseconds: 280), (t) {
      final eased = Curves.easeOutCubic.transform(t.clamp(0, 1));
      _pose = start.lerp(_CardPose.rest, eased);
      _vx = 0;
    });
    if (!mounted || token != _token) {
      return;
    }
    setState(() {
      _pose = _CardPose.rest;
      _fromPhoto = false;
      _liked = false;
      _motionKind = _DeckMotion.rest;
    });
    _armIdle();
  }

  Future<void> _playHint() async {
    if (!mounted ||
        !_visible ||
        _tracking ||
        _dismissing ||
        _motionKind == _DeckMotion.drag ||
        _motionKind == _DeckMotion.settle ||
        MediaQuery.disableAnimationsOf(context)) {
      return;
    }
    final token = _beginFlight(_DeckMotion.hint);
    for (var pass = 0; pass < 2; pass++) {
      if (!mounted || token != _token) {
        return;
      }
      await _drive(token, const Duration(milliseconds: 3000), (t) {
        final moved = _hintNudge(t);
        _pose = _CardPose(dx: moved.$1, angle: moved.$2 * 3.1415926535 / 180);
      });
    }
    if (!mounted || token != _token) {
      return;
    }
    setState(() {
      _pose = _CardPose.rest;
      _motionKind = _DeckMotion.rest;
    });
  }

  Future<void> _commit(BestMatchSwipe decision) async {
    final listing = _current;
    if (_dismissing || listing == null) {
      return;
    }
    final needsAccount =
        !_signedIn &&
        (decision == BestMatchSwipe.interested ||
            decision == BestMatchSwipe.later);
    if (needsAccount) {
      _idle?.cancel();
      _haltToRest();
      if (mounted) {
        setState(() {});
      }
      await _askToSignIn();
      return;
    }
    _dismissing = true;
    _idle?.cancel();
    _idle = null;
    _tracking = false;
    _releasePointer();
    final token = _beginFlight(_DeckMotion.dismiss);
    setState(() {
      _note = null;
      _liked = decision == BestMatchSwipe.interested;
    });
    try {
      await _glide(token, decision);
      if (!mounted || token != _token) {
        return;
      }
      final nextIndex = _index + 1;
      final nextId = nextIndex >= 0 && nextIndex < widget.listings.length
          ? widget.listings[nextIndex].id
          : null;
      setState(() {
        _index = nextIndex;
        _pose = _CardPose.rest;
        _fromPhoto = false;
        _liked = false;
        _vx = 0;
        _motionKind = _DeckMotion.rest;
        _shownId = nextId;
        _trackedId = null;
        _nearbyRows = null;
      });
      _syncNearby();
      _warmUpcoming();
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (_scroll.hasClients) {
          _scroll.jumpTo(0);
        }
        if (mounted) {
          _focus.requestFocus();
        }
      });
      if (_signedIn) {
        await _persist(listing, decision);
      }
      if (mounted && token == _token) {
        _armIdle();
      }
    } finally {
      if (mounted) {
        setState(() => _dismissing = false);
      }
    }
  }

  Future<void> _glide(int token, BestMatchSwipe decision) async {
    if (!mounted || token != _token) {
      return;
    }
    final size = MediaQuery.sizeOf(context);
    // Clear a rotated card. Screen width alone leaves a tall card's corner on screen.
    final travelX = size.width + size.height;
    final travelY = size.height + size.width;
    final target = switch (decision) {
      BestMatchSwipe.interested => Offset(travelX, 0),
      BestMatchSwipe.skip => Offset(-travelX, 0),
      BestMatchSwipe.later => Offset(0, -travelY),
    };
    final start = Offset(_dx, _dy);
    await _drive(token, const Duration(milliseconds: 280), (t) {
      final eased = Curves.easeIn.transform(t.clamp(0, 1));
      final dx = start.dx + (target.dx - start.dx) * eased;
      final dy = start.dy + (target.dy - start.dy) * eased;
      _pose = _CardPose(dx: dx, dy: dy, angle: _dragAngle(dx));
      _vx = 0;
    });
  }

  /// Runs [apply] from 0 to 1 for [token]. A newer flight or a dispose
  /// leaves the pose to that owner, and this one snaps to its end only
  /// when it is still current.
  Future<void> _drive(
    int token,
    Duration duration,
    void Function(double t) apply,
  ) async {
    if (!mounted || token != _token) {
      return;
    }
    if (MediaQuery.disableAnimationsOf(context)) {
      setState(() => apply(1));
      return;
    }
    void tick() {
      if (!mounted || token != _token) {
        return;
      }
      setState(() => apply(_motion.value.clamp(0.0, 1.0)));
    }

    _motion
      ..duration = duration
      ..stop();
    _motion.addListener(tick);
    try {
      await _motion.forward(from: 0);
    } on TickerCanceled {
      // A newer drag, button, or route change replaced this flight.
    } finally {
      if (mounted) {
        _motion.removeListener(tick);
      }
    }
    if (!mounted || token != _token) {
      return;
    }
    setState(() => apply(1));
  }

  Future<void> _persist(Listing listing, BestMatchSwipe decision) async {
    if (!_sent.add('${listing.id}:${decision.name}')) {
      return;
    }
    final id = listing.id;
    final session = ref.read(matchControllerProvider.notifier);
    switch (decision) {
      case BestMatchSwipe.interested:
        session.like(id);
        final notice = await ref.read(discoveryProvider.notifier).like(id);
        _show(notice.ok ? null : notice.message);
      case BestMatchSwipe.skip:
        session.skip(id);
        final notice = await ref.read(discoveryProvider.notifier).pass(id);
        _show(notice.ok ? null : notice.message);
      case BestMatchSwipe.later:
        if (!ref.read(matchControllerProvider).saved.contains(id)) {
          session.toggleSave(id);
        }
        if (ref.read(discoveryProvider).savedIds.contains(id)) {
          return;
        }
        final notice = await ref
            .read(discoveryProvider.notifier)
            .toggleSave(id);
        _show(notice.ok ? null : notice.message);
    }
  }

  void _show(String? message) {
    final text = userFacingError(message?.trim() ?? '');
    if (!mounted || text.isEmpty || text == 'The request failed.') {
      return;
    }
    setState(() => _note = text);
  }

  Future<void> _askToSignIn() {
    return openAccountPath(
      context,
      ref.read(sessionProvider),
      widget.returnPath,
    );
  }

  Future<void> _heart(Listing listing) async {
    if (!_signedIn) {
      await _askToSignIn();
      return;
    }
    final notice = await ref
        .read(discoveryProvider.notifier)
        .toggleSave(listing.id);
    _show(notice.ok ? null : notice.message);
  }

  Future<void> _contact(Listing listing) async {
    final match = ref.read(discoveryProvider).matchForHost(listing.hostUserId);
    await openProfileChat(
      context,
      ref,
      otherUserId: listing.hostUserId,
      name: match?.otherDisplayName ?? listing.hostDisplayName,
      avatarUrl: listing.hostAvatarUrl,
      listingId: listing.id,
      listingTitle: listing.title,
    );
  }

  void _openNearby(Listing listing) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (context) => NearbyPlacesPage(
          cacheKey: listing.id,
          city: listing.city,
          locality: listing.locality,
          latitude: listing.approxLatitude,
          longitude: listing.approxLongitude,
          listing: listing,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final total = widget.listings.length;
    final listing = _current;
    final done = total > 0 && listing == null;
    return Focus(
      focusNode: _focus,
      autofocus: true,
      onKeyEvent: _onKey,
      child: Column(
        children: [
          if (_note != null)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 4),
              child: Text(
                homiziText(context, _note!),
                key: const Key('flats-swipe-note'),
                style: const TextStyle(color: HomiziColors.error),
              ),
            ),
          Expanded(
            child: total == 0
                ? const EmptyState(
                    title: 'No homes to show',
                    message: 'Published listings will show up here.',
                  )
                : done
                ? const _Done()
                : _card(listing!),
          ),
          if (listing != null && widget.showHint)
            _Hint(hintKey: widget.hintKey),
        ],
      ),
    );
  }

  Widget _card(Listing listing) {
    final signedIn = ref.watch(signedInProvider);
    final match = ref.watch(listingScorerProvider)(listing);
    final scored = scoreFromListingMatch(match, listing);
    final score = signedIn
        ? scored
        : const PropertyMatchScore(
            percent: null,
            topReasons: [],
            missing: [],
            importantMismatch: false,
            strong: false,
          );
    final nearby = cardNearbyPlaces(listing: listing, rows: _nearbyRows);
    final saved = ref.watch(discoveryProvider).savedIds.contains(listing.id);
    final data = propertyCardData(
      listing: listing,
      score: score,
      saved: saved,
      nearby: nearby,
      cityNote: differentCityNote(
        listing.city,
        ref.watch(browsePlaceProvider).city,
      ),
    );
    final stamp = _stamp(context);
    final behind = 0.95 + 0.05 * (_dx.abs() / 160).clamp(0.0, 1.0);
    return Padding(
      padding: widget.padding,
      child: Stack(
        clipBehavior: Clip.none,
        fit: StackFit.expand,
        children: [
          if (_index + 1 < widget.listings.length)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
              child: Transform.scale(
                scale: behind,
                child: const DecoratedBox(
                  decoration: BoxDecoration(
                    color: HomiziColors.white,
                    borderRadius: BorderRadius.all(Radius.circular(24)),
                    border: Border.fromBorderSide(
                      BorderSide(color: HomiziColors.line),
                    ),
                  ),
                ),
              ),
            ),
          Listener(
            key: widget.surfaceKey,
            onPointerDown: _pointerDown,
            onPointerUp: _pointerUp,
            onPointerCancel: _pointerCancel,
            child: KeyedSubtree(
              key: ValueKey<String>(listing.id),
              child: Transform.scale(
                key: ValueKey<String>('flats-swipe-scale-${listing.id}'),
                scale: _pose.scale,
                child: Transform.translate(
                  key: ValueKey<String>('flats-swipe-offset-${listing.id}'),
                  offset: Offset(_pose.dx, _pose.dy),
                  child: Transform.rotate(
                    key: ValueKey<String>('flats-swipe-angle-${listing.id}'),
                    angle: _pose.angle,
                    child: Stack(
                      key: widget.cardKey,
                      fit: StackFit.expand,
                      children: [
                        HomiziPropertyCard(
                          data: data,
                          busy: _busy,
                          scrollController: _scroll,
                          onTap: () {
                            _noteInteraction();
                            context.push(RoutePaths.listing(listing.id));
                          },
                          onSave: () {
                            _noteInteraction();
                            unawaited(_heart(listing));
                          },
                          onWhy: () {
                            _noteInteraction();
                            if (!match.showBadge) {
                              context.push(RoutePaths.priorities);
                              return;
                            }
                            showMatchBreakdown(context, match: match);
                          },
                          onContact: () {
                            _noteInteraction();
                            unawaited(_contact(listing));
                          },
                          onNearby: () {
                            _noteInteraction();
                            _openNearby(listing);
                          },
                        ),
                        if (stamp != null)
                          Positioned.fill(child: IgnorePointer(child: stamp)),
                        if (match.showBadge && match.score > 0)
                          Positioned(
                            top: 16,
                            right: 16,
                            child: IgnorePointer(
                              child: _FitRing(score: match.score),
                            ),
                          ),
                        if (_liked)
                          const Positioned(
                            top: 28,
                            left: 0,
                            right: 0,
                            child: _LikedBanner(),
                          ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
          Positioned(
            top: 112,
            right: 8,
            child: _RoundAction(
              buttonKey: const Key('search-deck-skip'),
              tooltip: 'Skip',
              icon: Icons.close,
              onPressed: _dismissing
                  ? null
                  : () => unawaited(_commit(BestMatchSwipe.skip)),
            ),
          ),
          Positioned(
            top: 168,
            right: 8,
            child: _RoundAction(
              buttonKey: const Key('search-deck-like'),
              tooltip: 'Like',
              icon: Icons.favorite_border,
              onPressed: _dismissing
                  ? null
                  : () => unawaited(_commit(BestMatchSwipe.interested)),
            ),
          ),
        ],
      ),
    );
  }

  Widget? _stamp(BuildContext context) {
    if (_fromPhoto && _dy < -20) {
      return _Stamp(
        key: const Key('flats-swipe-stamp-later'),
        label: homiziText(context, 'LATER'),
        color: HomiziColors.logoOrange,
        foreground: HomiziColors.ink,
        alignment: Alignment.topCenter,
        opacity: (-_dy / 110).clamp(0, 1),
      );
    }
    if (!_fromPhoto && _dx > 20) {
      return _Stamp(
        key: const Key('flats-swipe-stamp-interested'),
        label: homiziText(context, 'INTERESTED'),
        color: HomiziColors.success,
        foreground: HomiziColors.onSuccess,
        alignment: Alignment.centerLeft,
        opacity: (_dx / 110).clamp(0, 1),
      );
    }
    if (!_fromPhoto && _dx < -20) {
      return _Stamp(
        key: const Key('flats-swipe-stamp-skip'),
        label: homiziText(context, 'SKIP'),
        color: HomiziColors.error,
        foreground: HomiziColors.onError,
        alignment: Alignment.centerRight,
        opacity: (-_dx / 110).clamp(0, 1),
      );
    }
    return null;
  }
}

/// Same two-beat hint as the home deck: right, left, then upright.
(double, double) _hintNudge(double t) {
  double mix(double a, double b, double u) {
    return a + (b - a) * Curves.easeInOut.transform(u.clamp(0, 1));
  }

  if (t < 0.2) {
    final u = t / 0.2;
    return (mix(0, 18, u), mix(0, 2, u));
  }
  if (t < 0.4) {
    final u = (t - 0.2) / 0.2;
    return (mix(18, -18, u), mix(2, -2, u));
  }
  if (t < 0.6) {
    final u = (t - 0.4) / 0.2;
    return (mix(-18, 0, u), mix(-2, 0, u));
  }
  return (0, 0);
}

class _RoundAction extends StatelessWidget {
  const _RoundAction({
    required this.buttonKey,
    required this.tooltip,
    required this.icon,
    required this.onPressed,
  });

  final Key buttonKey;
  final String tooltip;
  final IconData icon;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: HomiziColors.white,
      shape: const CircleBorder(),
      child: IconButton(
        key: buttonKey,
        tooltip: homiziText(context, tooltip),
        onPressed: onPressed,
        icon: Icon(icon, color: HomiziColors.ink),
      ),
    );
  }
}

class _Hint extends StatelessWidget {
  const _Hint({required this.hintKey});

  final Key hintKey;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 2, 16, 8),
      child: Text(
        homiziText(context, '← Skip  ↑ Later  Interested →'),
        key: hintKey,
        textAlign: TextAlign.center,
        style: const TextStyle(
          color: HomiziColors.inkSoft,
          fontSize: 13,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }
}

class _Done extends StatelessWidget {
  const _Done();

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          key: const Key('flats-swipe-done'),
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Icon(
              Icons.check_circle,
              color: HomiziColors.success,
              size: 48,
            ),
            const SizedBox(height: 12),
            Text(
              homiziText(context, 'You have seen these homes'),
              textAlign: TextAlign.center,
              style: const TextStyle(
                color: HomiziColors.ink,
                fontWeight: FontWeight.w800,
                fontSize: 18,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Stamp extends StatelessWidget {
  const _Stamp({
    required this.label,
    required this.color,
    required this.foreground,
    required this.alignment,
    required this.opacity,
    super.key,
  });

  final String label;
  final Color color;
  final Color foreground;
  final Alignment alignment;
  final double opacity;

  @override
  Widget build(BuildContext context) {
    return ColoredBox(
      color: color.withValues(alpha: 0.28 * opacity),
      child: Align(
        alignment: alignment,
        child: Padding(
          padding: const EdgeInsets.all(28),
          child: Opacity(
            opacity: opacity,
            child: DecoratedBox(
              decoration: BoxDecoration(
                color: color,
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: foreground, width: 3),
              ),
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 8,
                ),
                child: Text(
                  label,
                  style: TextStyle(
                    color: foreground,
                    fontWeight: FontWeight.w800,
                    fontSize: 22,
                    letterSpacing: 1.1,
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _FitRing extends StatelessWidget {
  const _FitRing({required this.score});

  final int score;

  @override
  Widget build(BuildContext context) {
    final still = MediaQuery.disableAnimationsOf(context);
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        HandoffRing(progress: score / 100, size: 36),
        const SizedBox(height: 2),
        TweenAnimationBuilder<int>(
          tween: IntTween(begin: still ? score : 0, end: score),
          duration: still ? Duration.zero : const Duration(milliseconds: 1100),
          curve: const Cubic(0.2, 0.8, 0.2, 1),
          builder: (context, value, _) {
            return Text(
              '$value%',
              style: const TextStyle(
                color: HomiziColors.white,
                fontWeight: FontWeight.w800,
                fontSize: 11,
                shadows: [
                  Shadow(blurRadius: 6, color: HomiziColors.shadowNight),
                ],
              ),
            );
          },
        ),
      ],
    );
  }
}

class _LikedBanner extends StatelessWidget {
  const _LikedBanner();

  @override
  Widget build(BuildContext context) {
    return Center(
      child: HandoffPop(
        child: DecoratedBox(
          key: const Key('flats-liked-banner'),
          decoration: BoxDecoration(
            color: HomiziColors.accent,
            borderRadius: BorderRadius.circular(999),
          ),
          child: const Padding(
            padding: EdgeInsets.symmetric(horizontal: 14, vertical: 8),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(Icons.favorite, color: HomiziColors.ink, size: 18),
                SizedBox(width: 6),
                Text(
                  'Liked',
                  style: TextStyle(
                    color: HomiziColors.ink,
                    fontWeight: FontWeight.w800,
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
