import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:homizi/core/l10n/translate.dart';
import 'package:homizi/core/routing/route_paths.dart';
import 'package:homizi/core/theme/homizi_colors.dart';
import 'package:homizi/features/analytics/analytics_providers.dart';
import 'package:homizi/features/session/session_controller.dart';
import 'package:homizi/features/session/session_state.dart';
import 'package:homizi/ui/kit/kit.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// Bundled room and home photos behind the welcome splash.
const welcomePhotoAssets = <String>[
  'assets/photos/living_04.webp',
  'assets/photos/living_02.webp',
  'assets/photos/kitchen_01.webp',
  'assets/photos/bed_03.webp',
  'assets/photos/dining_01.webp',
];

/// How long one photo stays up before the next cross-fade finishes.
const welcomeSlideHold = Duration(seconds: 4);

/// Share of [welcomeSlideHold] used by the cross-fade (1s of 4s).
const welcomeFadePortion = 0.25;

/// Opacity of the incoming photo. Zero until the last second of the slide.
double welcomeSlideFade(double slideT) {
  final t = slideT.clamp(0.0, 1.0);
  if (t <= 1 - welcomeFadePortion) {
    return 0;
  }
  return ((t - (1 - welcomeFadePortion)) / welcomeFadePortion).clamp(0.0, 1.0);
}

/// Ken Burns progress from 0 to 1.
///
/// [incoming] is the photo fading in, so it is already part-way through the
/// move when it becomes the current frame. [continued] is a later loop of
/// the same move. The opening frame starts at 0 so the first photo matches
/// the still cover.
double welcomeKenBurnsProgress({
  required double slideT,
  required bool incoming,
  required bool continued,
}) {
  final t = slideT.clamp(0.0, 1.0);
  if (incoming) {
    return welcomeFadePortion * welcomeSlideFade(t);
  }
  if (continued) {
    return welcomeFadePortion + (1 - welcomeFadePortion) * t;
  }
  return t;
}

/// Path chosen on the splash search start. The router opens it once the
/// demo session is ready.
class SplashChoice extends Notifier<String?> {
  @override
  String? build() => null;

  void choose(String path) => state = path;
}

final splashDestinationProvider = NotifierProvider<SplashChoice, String?>(
  SplashChoice.new,
);

/// Login opened on the Create account panel. Get started uses this.
const signupEntryPath = '${RoutePaths.login}?panel=signup';

/// Welcome splash. Guests stay until they tap. A signed-in session still
/// leaves from the router once boot finishes.
class SplashScreen extends ConsumerStatefulWidget {
  const SplashScreen({super.key});

  @override
  ConsumerState<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends ConsumerState<SplashScreen> {
  Future<void>? _bootFuture;
  String? _error;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) {
        return;
      }
      _boot();
    });
  }

  void _boot() {
    _bootFuture ??= _runBoot();
  }

  Future<void> _runBoot() async {
    try {
      try {
        await ref.read(analyticsGatewayProvider).log('app_open');
      } on Object {
        // Analytics must never block the next screen.
      }
      await ref.read(sessionProvider.notifier).finishBoot();
    } on Object {
      _bootFuture = null;
      if (!mounted) {
        return;
      }
      setState(() {
        _error = 'Could not open sign-in. Try again.';
      });
    }
  }

  /// Get started opens the login screen on Create account. A new person
  /// lands on the sign-up form, not on Sign in.
  void _openSignup() => _openAuth(signupEntryPath);

  /// I already have an account opens the login screen on Sign in.
  void _openLogin() => _openAuth(RoutePaths.login);

  void _openAuth(String path) {
    ref.read(splashDestinationProvider.notifier).choose(path);
    if (ref.read(sessionProvider).phase == SessionPhase.booting) {
      _boot();
    }
  }

  /// A saved login is being restored. The two sign-in choices wait, so a
  /// returning member is not sent through sign-in (and sign-up) again.
  bool get _restoring {
    if (_error != null ||
        ref.watch(sessionProvider).phase != SessionPhase.booting) {
      return false;
    }
    try {
      return Supabase.instance.client.auth.currentSession != null;
    } on Object {
      return false;
    }
  }

  @override
  Widget build(BuildContext context) {
    // Redesign 2026-12 (welcome): one full-bleed room photo, the logo on
    // top, and the headline, two choices and legal line over a dark scrim.
    return Scaffold(
      key: const Key('splash-search'),
      backgroundColor: HomiziColors.ink,
      body: Stack(
        fit: StackFit.expand,
        children: [
          const WelcomeSlideshow(showMotion: false),
          const DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [
                  Color(0x59172033),
                  Color(0x00172033),
                  Color(0x8C172033),
                  Color(0xF5172033),
                ],
                stops: [0, 0.3, 0.55, 0.8],
              ),
            ),
          ),
          SafeArea(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(24, 12, 24, 16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const Row(
                    children: [
                      _WelcomeMark(),
                      SizedBox(width: 10),
                      Text.rich(
                        TextSpan(text: 'HOMIZI'),
                        key: Key('splash-wordmark'),
                        semanticsLabel: 'HOMIZI',
                        style: TextStyle(
                          fontFamily: 'PlusJakartaSans',
                          fontSize: 18,
                          fontWeight: FontWeight.w800,
                          letterSpacing: 2.8,
                          color: HomiziColors.white,
                        ),
                      ),
                    ],
                  ),
                  const Spacer(),
                  const Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      _WelcomeBadge(
                        icon: Icons.verified_user_outlined,
                        label: 'Verified owners',
                      ),
                      _WelcomeBadge(label: 'Zero brokerage'),
                    ],
                  ),
                  const SizedBox(height: 14),
                  FadeUp(
                    child: Text(
                      homiziText(context, 'Find a home. Find your people.'),
                      style: const TextStyle(
                        fontFamily: 'PlusJakartaSans',
                        fontSize: 34,
                        height: 1.1,
                        fontWeight: FontWeight.w800,
                        letterSpacing: -0.8,
                        color: HomiziColors.white,
                      ),
                    ),
                  ),
                  const SizedBox(height: 10),
                  FadeUp(
                    delay: const Duration(milliseconds: 60),
                    child: Text(
                      homiziText(
                        context,
                        'Homes and flatmates matched to how you live, in your city.',
                      ),
                      style: const TextStyle(
                        fontSize: 15.5,
                        height: 1.45,
                        color: Color(0xD1FFFFFF),
                      ),
                    ),
                  ),
                  const SizedBox(height: 22),
                  if (_restoring)
                    const Padding(
                      key: Key('splash-restoring'),
                      padding: EdgeInsets.only(bottom: 40),
                      child: Column(
                        children: [
                          SizedBox(
                            width: 28,
                            height: 28,
                            child: CircularProgressIndicator(
                              strokeWidth: 3,
                              color: HomiziColors.white,
                            ),
                          ),
                          SizedBox(height: 14),
                          Text(
                            'Signing you back in…',
                            style: TextStyle(color: HomiziColors.white),
                          ),
                        ],
                      ),
                    )
                  else ...[
                    HandoffCta(
                      buttonKey: const Key('splash-sign-in'),
                      label: 'Get started',
                      onPressed: _openSignup,
                    ),
                    const SizedBox(height: 10),
                    PressScale(
                      child: OutlinedButton(
                        key: const Key('splash-has-account'),
                        onPressed: _openLogin,
                        style: OutlinedButton.styleFrom(
                          minimumSize: const Size.fromHeight(54),
                          foregroundColor: HomiziColors.white,
                          backgroundColor: const Color(0x24FFFFFF),
                          side: const BorderSide(color: Color(0x59FFFFFF)),
                          textStyle: const TextStyle(
                            fontFamily: 'PlusJakartaSans',
                            fontSize: 16,
                            fontWeight: FontWeight.w700,
                          ),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(16),
                          ),
                        ),
                        child: const Text('I already have an account'),
                      ),
                    ),
                  ],
                  if (_error != null) ...[
                    const SizedBox(height: 12),
                    Text(
                      _error!,
                      textAlign: TextAlign.center,
                      style: const TextStyle(color: HomiziColors.white),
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

/// The HOMIZI mark: a white rounded square holding four orange squares.
class _WelcomeMark extends StatelessWidget {
  const _WelcomeMark();

  @override
  Widget build(BuildContext context) {
    Widget cell() => Container(
      width: 8,
      height: 8,
      decoration: BoxDecoration(
        color: HomiziColors.logoOrange,
        borderRadius: BorderRadius.circular(2.5),
      ),
    );
    return ExcludeSemantics(
      child: Container(
        width: 36,
        height: 36,
        decoration: BoxDecoration(
          color: HomiziColors.white,
          borderRadius: BorderRadius.circular(10),
        ),
        alignment: Alignment.center,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [cell(), const SizedBox(width: 4), cell()],
            ),
            const SizedBox(height: 4),
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [cell(), const SizedBox(width: 4), cell()],
            ),
          ],
        ),
      ),
    );
  }
}

/// A small see-through pill on the welcome photo.
class _WelcomeBadge extends StatelessWidget {
  const _WelcomeBadge({required this.label, this.icon});

  final String label;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 30,
      padding: const EdgeInsets.symmetric(horizontal: 12),
      decoration: BoxDecoration(
        color: const Color(0x29FFFFFF),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: const Color(0x47FFFFFF)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            Icon(icon, size: 15, color: HomiziColors.white),
            const SizedBox(width: 6),
          ],
          Text(
            homiziText(context, label),
            style: const TextStyle(
              color: HomiziColors.white,
              fontSize: 12.5,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }
}

/// Full-screen room photos. Each holds for about 4s, eases through a slow
/// zoom and pan, then cross-fades for about 1s. Photos are precached before
/// the loop starts so the first change is not a blank frame.
const _onboardAnimations = <String>[
  HomiziAnim.onboardFlat,
  HomiziAnim.onboardFlatmate,
  HomiziAnim.onboardSafe,
];

class WelcomeSlideshow extends StatefulWidget {
  const WelcomeSlideshow({super.key, this.showMotion = true});

  /// Draws the onboarding animation near the bottom. The welcome screen
  /// turns it off so it never sits under the buttons.
  final bool showMotion;

  @override
  State<WelcomeSlideshow> createState() => _WelcomeSlideshowState();
}

class _WelcomeSlideshowState extends State<WelcomeSlideshow>
    with SingleTickerProviderStateMixin {
  late final AnimationController _cycle;
  var _index = 0;
  var _continued = false;
  var _prepared = false;

  @override
  void initState() {
    super.initState();
    _cycle = AnimationController(vsync: this, duration: welcomeSlideHold)
      ..addStatusListener((status) {
        if (status != AnimationStatus.completed || !mounted) {
          return;
        }
        setState(() {
          _index = (_index + 1) % welcomePhotoAssets.length;
          _continued = true;
        });
        _cycle.forward(from: 0);
      });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_prepared) {
      _syncMotion();
      return;
    }
    _prepared = true;
    unawaited(_prepare());
  }

  @override
  void dispose() {
    _cycle.dispose();
    super.dispose();
  }

  bool get _animate {
    final tests = WidgetsBinding.instance.runtimeType.toString().contains(
      'Test',
    );
    return !tests &&
        TickerMode.valuesOf(context).enabled &&
        !MediaQuery.disableAnimationsOf(context);
  }

  void _syncMotion() {
    if (!_animate) {
      if (_cycle.isAnimating) {
        _cycle.stop();
      }
      return;
    }
    if (!_cycle.isAnimating) {
      _cycle.forward();
    }
  }

  Future<void> _prepare() async {
    final scope = context;
    try {
      await Future.wait([
        for (final asset in welcomePhotoAssets)
          precacheImage(AssetImage(asset), scope),
      ]);
    } on Object {
      // The first photo still paints. A failed prefetch must not blank it.
    }
    if (!mounted) {
      return;
    }
    _syncMotion();
  }

  @override
  Widget build(BuildContext context) {
    final next = (_index + 1) % welcomePhotoAssets.length;
    return AnimatedBuilder(
      animation: _cycle,
      builder: (context, _) {
        final t = _cycle.value;
        final fade = welcomeSlideFade(t);
        return Stack(
          fit: StackFit.expand,
          children: [
            _photo(
              welcomePhotoAssets[_index],
              progress: welcomeKenBurnsProgress(
                slideT: t,
                incoming: false,
                continued: _continued,
              ),
              zoomIn: _index.isEven,
            ),
            if (fade > 0)
              Opacity(
                opacity: Curves.easeInOut.transform(fade),
                child: _photo(
                  welcomePhotoAssets[next],
                  progress: welcomeKenBurnsProgress(
                    slideT: t,
                    incoming: true,
                    continued: true,
                  ),
                  zoomIn: next.isEven,
                ),
              ),
            // Designer-made onboarding motion. Empty until the files exist.
            if (widget.showMotion)
              Positioned(
                left: 0,
                right: 0,
                bottom: 16,
                child: IgnorePointer(
                  child: Center(
                    child: HomiziAnimation(
                      _onboardAnimations[_index % _onboardAnimations.length],
                      key: ValueKey<int>(_index),
                      width: 160,
                      height: 160,
                    ),
                  ),
                ),
              ),
          ],
        );
      },
    );
  }

  Widget _photo(
    String asset, {
    required double progress,
    required bool zoomIn,
  }) {
    final t = progress.clamp(0.0, 1.0);
    final scale = zoomIn ? 1 + 0.12 * t : 1.12 - 0.12 * t;
    final dx = (zoomIn ? -1 : 1) * 20.0 * t;
    final dy = (zoomIn ? 1 : -1) * 12.0 * t;
    return Transform.translate(
      offset: Offset(dx, dy),
      child: Transform.scale(
        scale: scale,
        child: Image.asset(asset, fit: BoxFit.cover, gaplessPlayback: true),
      ),
    );
  }
}

/// Maps a splash Search destination to `profiles.primary_role` wire.
String roleWireForSplashPath(String path) {
  final base = path.split('?').first;
  if (base == RoutePaths.roomie) {
    return 'roommate';
  }
  if (base == RoutePaths.flowBroker) {
    return 'broker';
  }
  if (base == RoutePaths.flowHost) {
    return 'host';
  }
  if (base == RoutePaths.listStart ||
      base == RoutePaths.flowHost ||
      path.contains('deck=demand')) {
    return 'host';
  }
  return 'tenant';
}
