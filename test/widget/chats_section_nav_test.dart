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

const _tenantBar = ['Home', 'Search', 'Chats', 'Profile'];

int _selected(WidgetTester tester) {
  return tester
      .widget<GlassyNavigationBar>(find.byType(GlassyNavigationBar))
      .selectedIndex;
}

void main() {
  // QA bug 11: Chats and Likes showed a 3-tab Home, Chats, Likes bar with a
  // missing icon. A tenant keeps the same four tabs on every page.
  testWidgets('a tenant sees the same four tabs on home, search, chats and '
      'likes', (tester) async {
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
    final router = GoRouter.of(context);

    final selected = {
      RoutePaths.home: 'Home',
      RoutePaths.explore: 'Search',
      RoutePaths.chats: 'Chats',
      RoutePaths.likes: 'Chats',
    };
    for (final entry in selected.entries) {
      router.go(entry.key);
      await _settle(tester);
      expect(_barLabels(tester), _tenantBar, reason: entry.key);
      expect(
        _tenantBar[_selected(tester)],
        entry.value,
        reason: entry.key,
      );
      expect(
        find.descendant(
          of: find.byType(GlassyNavigationBar),
          matching: find.text('Likes'),
        ),
        findsNothing,
        reason: entry.key,
      );
    }
  });
}
