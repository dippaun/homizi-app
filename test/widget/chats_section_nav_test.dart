import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:homizi/app.dart';
import 'package:homizi/core/routing/route_paths.dart';
import 'package:homizi/features/session/session_controller.dart';
import 'package:homizi/features/session/session_state.dart';
import 'package:homizi/features/shell/glassy_nav_bar.dart';

class _TenantSession extends SessionController {
  @override
  SessionState build() {
    return const SessionState(
      phase: SessionPhase.ready,
      contact: 'ananya@example.test',
      role: AccountRole.tenant,
      homiziWire: 'tenant',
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

void main() {
  testWidgets('chats shows Home, Chats, Likes and Home restores the bar', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(390, 844));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(
      ProviderScope(
        overrides: [sessionProvider.overrideWith(_TenantSession.new)],
        child: const HomiziApp(),
      ),
    );
    await _settle(tester);
    final context = tester.element(find.byType(Scaffold).first);
    GoRouter.of(context).go(RoutePaths.chats);
    await _settle(tester);

    expect(_barLabels(tester), ['Home', 'Chats', 'Likes']);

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
}
