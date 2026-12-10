import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:homizi/app.dart';
import 'package:homizi/core/widgets/glass_surface.dart';
import 'package:homizi/features/session/session_controller.dart';
import 'package:homizi/features/session/session_state.dart';

class _Tenant extends SessionController {
  @override
  SessionState build() => const SessionState(
    phase: SessionPhase.ready,
    contact: 'ananya@example.test',
    role: AccountRole.tenant,
    policyVersion: '2026-10-11-draft',
  );
}

Future<void> _pump(WidgetTester tester) async {
  tester.view.physicalSize = const Size(390, 844);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  await tester.pumpWidget(
    ProviderScope(
      overrides: [sessionProvider.overrideWith(_Tenant.new)],
      child: const HomiziApp(),
    ),
  );
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 50));
}

Finder _cards() => find.byWidgetPredicate(
  (w) =>
      w.key is ValueKey<String> &&
      (w.key! as ValueKey<String>).value.startsWith('home-full-card-'),
);

void main() {
  testWidgets('a tenant lands on full-screen glass cards', (tester) async {
    await _pump(tester);
    expect(find.byKey(const Key('home-full-feed')), findsOneWidget);
    expect(_cards(), findsWidgets);
    final card = tester.getRect(_cards().first);
    expect(card.height, greaterThan(600));
    expect(
      find.byWidgetPredicate(
        (w) =>
            w is GlassSurface &&
            w.key is ValueKey<String> &&
            (w.key! as ValueKey<String>).value.startsWith('home-full-glass-'),
      ),
      findsOneWidget,
    );
    expect(find.byKey(const Key('home-full-kind-flatmates')), findsOneWidget);
  });

  testWidgets('the tabs switch what the feed shows', (tester) async {
    await _pump(tester);
    await tester.tap(find.byKey(const Key('home-full-kind-pgs')));
    await tester.pump(const Duration(milliseconds: 300));
    expect(tester.takeException(), isNull);
    expect(
      _cards().evaluate().isNotEmpty ||
          find.byKey(const Key('home-full-feed-empty')).evaluate().isNotEmpty,
      isTrue,
    );
  });
}
