import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:homizi/core/theme/homizi_theme.dart';

/// Pushed page. The screen underneath stays visible while the new one slides
/// in (320 ms), then stops painting and pauses its animations, so a deep
/// stack of pages does not slow the one on top.
CustomTransitionPage<void> homiziTransitionPage(
  GoRouterState state,
  Widget child, {
  LocalKey? key,
}) {
  return CustomTransitionPage<void>(
    key: key ?? state.pageKey,
    transitionDuration: const Duration(milliseconds: 320),
    reverseTransitionDuration: const Duration(milliseconds: 320),
    child: child,
    transitionsBuilder: (context, animation, secondaryAnimation, child) {
      return buildHomiziTransition(
        context,
        animation,
        secondaryAnimation,
        child,
      );
    },
  );
}
