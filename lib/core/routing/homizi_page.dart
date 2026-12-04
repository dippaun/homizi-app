import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:homizi/core/theme/homizi_theme.dart';

/// Pushed page that keeps the screen underneath visible for 320ms.
CustomTransitionPage<void> homiziTransitionPage(
  GoRouterState state,
  Widget child, {
  LocalKey? key,
}) {
  return CustomTransitionPage<void>(
    key: key ?? state.pageKey,
    opaque: false,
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
