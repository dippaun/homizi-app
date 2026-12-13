import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:lottie/lottie.dart';

/// Names of the designer-made Lottie files in `assets/animations/`.
///
/// A file may be missing or invalid. Every call site passes the view it shows
/// today as `fallback`, so the app looks the same until the file arrives.
abstract final class HomiziAnim {
  static const splashLogo = 'splash_logo';
  static const searchingLoader = 'searching_loader';
  static const likeSent = 'like_sent';
  static const itsAMatch = 'its_a_match';
  static const successTick = 'success_tick';
  static const otpVerified = 'otp_verified';
  static const locationPermission = 'location_permission';
  static const emptyMatches = 'empty_matches';
  static const emptyChats = 'empty_chats';
  static const emptyListings = 'empty_listings';
  static const pullRefresh = 'pull_refresh';
  static const onboardFlat = 'onboard_flat';
  static const onboardFlatmate = 'onboard_flatmate';
  static const onboardSafe = 'onboard_safe';

  static const all = <String>[
    splashLogo,
    searchingLoader,
    likeSent,
    itsAMatch,
    successTick,
    otpVerified,
    locationPermission,
    emptyMatches,
    emptyChats,
    emptyListings,
    pullRefresh,
    onboardFlat,
    onboardFlatmate,
    onboardSafe,
  ];
}

/// Finds and parses animation files once per name.
///
/// The asset manifest is checked first so a missing file never makes a failed
/// network request on web.
abstract final class HomiziAnimations {
  static const folder = 'assets/animations';
  static final _cache = <String, Future<LottieComposition?>>{};

  static String pathOf(String name) => '$folder/$name.json';

  /// False in widget tests (test/flutter_test_config.dart): screens there
  /// keep the view they show without the file, and looping files never hold
  /// up pumpAndSettle. A test that passes its own bundle still loads it.
  @visibleForTesting
  static bool readAppBundle = true;

  /// The parsed file, or null when it is missing or not a valid animation.
  static Future<LottieComposition?> load(String name, {AssetBundle? bundle}) {
    final source = bundle ?? rootBundle;
    if (!readAppBundle && identical(source, rootBundle)) {
      return Future<LottieComposition?>.value();
    }
    return _cache.putIfAbsent(
      '${identityHashCode(source)}/$name',
      () => _read(name, source),
    );
  }

  static Future<LottieComposition?> _read(
    String name,
    AssetBundle source,
  ) async {
    try {
      final manifest = await AssetManifest.loadFromAssetBundle(source);
      if (!manifest.listAssets().contains(pathOf(name))) {
        return null;
      }
      final data = await source.load(pathOf(name));
      return await LottieComposition.fromByteData(data);
    } on Object {
      return null;
    }
  }

  @visibleForTesting
  static void resetCache() => _cache.clear();
}

/// Shows animation [name], or [fallback] while it loads, or when the file is
/// missing or invalid.
///
/// - Reduced motion shows the last frame and never plays.
/// - The animation never takes taps.
/// - [repeat] loops it; otherwise it plays once and stays on its last frame.
///   A file with a `loop` marker plays its intro once, then loops that part.
/// - [onLoaded] runs once when the file is usable.
class HomiziAnimation extends StatefulWidget {
  const HomiziAnimation(
    this.name, {
    this.fallback = const SizedBox.shrink(),
    this.repeat = false,
    this.onLoaded,
    this.onCompleted,
    this.width,
    this.height,
    this.bundle,
    super.key,
  });

  final String name;
  final Widget fallback;
  final bool repeat;
  final VoidCallback? onLoaded;
  final VoidCallback? onCompleted;
  final double? width;
  final double? height;
  final AssetBundle? bundle;

  @override
  State<HomiziAnimation> createState() => _HomiziAnimationState();
}

class _HomiziAnimationState extends State<HomiziAnimation>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(vsync: this);
  LottieComposition? _composition;
  var _started = false;
  var _requested = false;

  @override
  void initState() {
    super.initState();
    _controller.addStatusListener((status) {
      if (status == AnimationStatus.completed) {
        widget.onCompleted?.call();
      }
    });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_requested) {
      return;
    }
    _requested = true;
    unawaited(_load());
  }

  Future<void> _load() async {
    final composition = await HomiziAnimations.load(
      widget.name,
      bundle: widget.bundle ?? DefaultAssetBundle.of(context),
    );
    if (!mounted || composition == null) {
      return;
    }
    _controller.duration = composition.duration;
    setState(() => _composition = composition);
    widget.onLoaded?.call();
  }

  void _start(bool still) {
    if (_started || _composition == null) {
      return;
    }
    _started = true;
    final loop = widget.repeat ? _composition!.getMarker('loop') : null;
    if (still) {
      _controller.value = 1;
    } else if (loop != null && loop.end > loop.start) {
      // An intro (such as a pin dropping in) plays once, then only the part
      // marked "loop" repeats, at the file's own speed.
      unawaited(_playThenLoop(loop.start, loop.end.clamp(0.0, 1.0)));
    } else if (widget.repeat) {
      unawaited(_controller.repeat());
    } else {
      unawaited(_controller.forward());
    }
  }

  Future<void> _playThenLoop(double start, double end) async {
    final full = _controller.duration ?? Duration.zero;
    try {
      await _controller.animateTo(end).orCancel;
    } on TickerCanceled {
      return;
    }
    if (!mounted) {
      return;
    }
    unawaited(
      _controller.repeat(min: start, max: end, period: full * (end - start)),
    );
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final composition = _composition;
    if (composition == null) {
      return widget.fallback;
    }
    _start(MediaQuery.disableAnimationsOf(context));
    return ExcludeSemantics(
      child: IgnorePointer(
        child: Lottie(
          key: Key('homizi-animation-${widget.name}'),
          composition: composition,
          controller: _controller,
          width: widget.width,
          height: widget.height,
          fit: BoxFit.contain,
        ),
      ),
    );
  }
}

/// Plays a short animation above everything and removes it. It never takes
/// taps. Does nothing when the file is missing or invalid.
Future<void> playHomiziAnimation(
  BuildContext context,
  String name, {
  double size = 220,
  Duration maxDuration = const Duration(milliseconds: 1800),
  Alignment alignment = Alignment.center,
}) async {
  final overlay = Overlay.maybeOf(context, rootOverlay: true);
  if (overlay == null) {
    return;
  }
  final bundle = DefaultAssetBundle.of(context);
  final still = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
  final composition = await HomiziAnimations.load(name, bundle: bundle);
  if (composition == null || !overlay.mounted) {
    return;
  }
  late final OverlayEntry entry;
  var gone = false;
  void remove() {
    if (gone) {
      return;
    }
    gone = true;
    entry.remove();
    entry.dispose();
  }

  entry = OverlayEntry(
    builder: (context) => Positioned.fill(
      child: IgnorePointer(
        child: Align(
          alignment: alignment,
          child: SizedBox(
            width: size,
            height: size,
            child: HomiziAnimation(name, bundle: bundle, onCompleted: remove),
          ),
        ),
      ),
    ),
  );
  overlay.insert(entry);
  final life = still ? const Duration(milliseconds: 700) : maxDuration;
  unawaited(Future<void>.delayed(life, remove));
}
