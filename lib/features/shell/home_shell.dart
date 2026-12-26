import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

/// Indexed shell for the main tabs. The bottom bar lives in the app chrome
/// so the same bar sits on Home and on routes outside this shell.
class HomeShell extends StatelessWidget {
  const HomeShell({required this.navigationShell, super.key});

  final StatefulNavigationShell navigationShell;

  @override
  Widget build(BuildContext context) {
    final still = MediaQuery.disableAnimationsOf(context);
    return TweenAnimationBuilder<double>(
      key: ValueKey(navigationShell.currentIndex),
      // Starts part way in, so a tab change never blinks white.
      tween: Tween(begin: still ? 1 : 0.4, end: 1),
      duration: still ? Duration.zero : const Duration(milliseconds: 200),
      builder: (context, opacity, child) =>
          Opacity(opacity: opacity, child: child),
      child: navigationShell,
    );
  }
}
