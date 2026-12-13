import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:homizi/app.dart';
import 'package:homizi/features/session/session_controller.dart';
import 'package:homizi/features/session/session_state.dart';
import 'package:homizi/features/shell/glassy_nav_bar.dart';

class _WireSession extends SessionController {
  _WireSession(this.wire);

  final String wire;

  @override
  SessionState build() {
    final host = wire == 'host' || wire == 'broker';
    return SessionState(
      phase: SessionPhase.ready,
      contact: 'ananya@example.test',
      role: host ? AccountRole.host : AccountRole.tenant,
      homiziWire: wire,
      policyVersion: '2026-10-11-draft',
    );
  }
}

List<String> _barLabels(WidgetTester tester) {
  final bar = find.byType(GlassyNavigationBar);
  expect(bar, findsOneWidget);
  final navigation = tester.widget<GlassyNavigationBar>(bar);
  return [for (final destination in navigation.destinations) destination.label];
}

Future<void> _settle(WidgetTester tester) async {
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 100));
  await tester.pump(const Duration(milliseconds: 400));
}

Future<void> _openThread(WidgetTester tester, String wire) async {
  await tester.pumpWidget(
    ProviderScope(
      key: ValueKey(wire),
      overrides: [sessionProvider.overrideWith(() => _WireSession(wire))],
      child: const HomiziApp(),
    ),
  );
  await _settle(tester);
  final context = tester.element(find.byType(Scaffold).first);
  // push completes only when the page is popped.
  unawaited(GoRouter.of(context).push('/chats/with?user=u2&name=Rohan'));
  await _settle(tester);
}

void main() {
  testWidgets('a seeker on a chat thread sees Home, Chats, Likes', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(390, 844));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await _openThread(tester, 'tenant');

    expect(_barLabels(tester), ['Home', 'Chats', 'Likes']);
    // One Back button on the page.
    expect(find.byType(BackButton), findsOneWidget);

    // The message input sits above the bar.
    final input = find.byType(TextField);
    expect(input, findsWidgets);
    final barTop = tester.getTopLeft(find.byType(GlassyNavigationBar)).dy;
    expect(tester.getBottomLeft(input.last).dy, lessThanOrEqualTo(barTop));

    // With the keyboard open the input stays above the keyboard and the bar.
    await tester.tap(find.byType(TextField).last);
    await _settle(tester);
    tester.view.viewInsets = const FakeViewPadding(bottom: 300);
    addTearDown(tester.view.resetViewInsets);
    await _settle(tester);
    expect(find.byType(GlassyNavigationBar), findsOneWidget);
    // viewInsets are physical pixels.
    final keyboardTop = 844 - 300 / tester.view.devicePixelRatio;
    expect(
      tester.getBottomLeft(find.byType(TextField).last).dy,
      lessThanOrEqualTo(keyboardTop),
    );

    // Home leaves the chats section and restores the full tenant bar.
    tester.view.resetViewInsets();
    await _settle(tester);
    await tester.tap(
      find.descendant(
        of: find.byType(GlassyNavigationBar),
        matching: find.text('Home'),
      ),
    );
    await _settle(tester);
    expect(_barLabels(tester), [
      'Home',
      'Search',
      'Chats',
      'Priorities',
      'Profile',
    ]);
  });

  testWidgets('a seeker on a /chats/<id> thread sees Home, Chats, Likes', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(390, 844));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(
      ProviderScope(
        overrides: [sessionProvider.overrideWith(() => _WireSession('tenant'))],
        child: const HomiziApp(),
      ),
    );
    await _settle(tester);
    final context = tester.element(find.byType(Scaffold).first);
    // push completes only when the page is popped.
    unawaited(GoRouter.of(context).push('/chats/match-1?name=Rohan'));
    await _settle(tester);
    expect(_barLabels(tester), ['Home', 'Chats', 'Likes']);
  });

  testWidgets('an owner on a chat thread keeps no bar', (tester) async {
    await tester.binding.setSurfaceSize(const Size(390, 844));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await _openThread(tester, 'host');
    expect(find.byType(GlassyNavigationBar), findsNothing);
    expect(find.byType(BackButton), findsOneWidget);
  });
}
