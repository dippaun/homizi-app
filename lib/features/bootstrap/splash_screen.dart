import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:homizi/core/brand/homizi_mark.dart';
import 'package:homizi/core/routing/route_paths.dart';
import 'package:homizi/core/theme/homizi_colors.dart';
import 'package:homizi/features/analytics/analytics_providers.dart';
import 'package:homizi/features/session/session_controller.dart';
import 'package:homizi/ui/kit/kit.dart';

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

/// Orange splash. A small white 2×2 mark draws into the full logo, then the
/// router opens the next screen. A tap skips the motion.
class SplashScreen extends ConsumerStatefulWidget {
  const SplashScreen({super.key});

  @override
  ConsumerState<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends ConsumerState<SplashScreen>
    with SingleTickerProviderStateMixin {
  late final AnimationController _motion;
  var _left = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _motion = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2300),
    );
    _motion.addStatusListener((status) {
      if (status == AnimationStatus.completed) {
        _leave();
      }
    });
    _motion.forward();
  }

  @override
  void dispose() {
    _motion.dispose();
    super.dispose();
  }

  Future<void> _leave() async {
    if (_left) {
      return;
    }
    _left = true;
    try {
      try {
        await ref.read(analyticsGatewayProvider).log('app_open');
      } on Object {
        // Analytics must never block the next screen.
      }
      await ref.read(sessionProvider.notifier).finishBoot();
    } on Object {
      if (!mounted) {
        return;
      }
      setState(() {
        _left = false;
        _error = 'Could not open sign-in. Try again.';
      });
    }
  }

  void _skip() {
    ref.read(splashDestinationProvider.notifier).choose(RoutePaths.login);
    if (_motion.status != AnimationStatus.completed) {
      _motion.stop();
    }
    _leave();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      key: const Key('splash-search'),
      backgroundColor: HomiziColors.ink,
      body: Stack(
        fit: StackFit.expand,
        children: [
          Image.asset('assets/photos/living_04.webp', fit: BoxFit.cover),
          const DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [Color(0x66171A21), HomiziColors.heroScrim],
              ),
            ),
          ),
          SafeArea(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(24, 48, 24, 24),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const Spacer(),
                  const Center(
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        color: HomiziColors.logoOrange,
                        borderRadius: BorderRadius.all(Radius.circular(16)),
                      ),
                      child: SizedBox(
                        width: 64,
                        height: 64,
                        child: Center(
                          child: HomiziSquareMark(
                            size: 36,
                            color: HomiziColors.white,
                          ),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),
                  const FadeUp(
                    child: Text(
                      'Homizi',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontFamily: 'PlusJakartaSans',
                        fontSize: 36,
                        fontWeight: FontWeight.w800,
                        color: HomiziColors.white,
                      ),
                    ),
                  ),
                  const SizedBox(height: 8),
                  const FadeUp(
                    delay: Duration(milliseconds: 60),
                    child: Text(
                      'Find a home. Find your people.',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 16,
                        height: 1.4,
                        color: HomiziColors.white,
                      ),
                    ),
                  ),
                  const Spacer(),
                  HandoffCta(
                    buttonKey: const Key('splash-sign-in'),
                    label: 'Get started',
                    onPressed: _skip,
                  ),
                  const SizedBox(height: 10),
                  PressScale(
                    child: OutlinedButton(
                      key: const Key('splash-has-account'),
                      onPressed: _skip,
                      style: OutlinedButton.styleFrom(
                        minimumSize: const Size.fromHeight(52),
                        foregroundColor: HomiziColors.ink,
                        side: const BorderSide(
                          color: Color(0xFFD9D6D0),
                          width: 1.5,
                        ),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                        ),
                      ),
                      child: const Text('I already have an account'),
                    ),
                  ),
                  if (_error != null) ...[
                    const SizedBox(height: 12),
                    Text(
                      _error!,
                      textAlign: TextAlign.center,
                      style: const TextStyle(color: HomiziColors.error),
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
