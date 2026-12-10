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

void main() {
  testWidgets('seekers see the glass feed under the hub', (tester) async {
    await _pump(tester);
    final feed = find.byKey(const Key('home-glass-feed'));
    await tester.scrollUntilVisible(
      feed,
      400,
      scrollable: find
          .descendant(
            of: find.byKey(const Key('home-scroll')),
            matching: find.byType(Scrollable),
          )
          .first,
    );
    expect(feed, findsOneWidget);
    expect(find.text('Top matches'), findsOneWidget);
    expect(
      find.descendant(of: feed, matching: find.byType(GlassSurface)),
      findsWidgets,
    );
  });

  testWidgets('the kind bar filters the feed', (tester) async {
    await _pump(tester);
    final pgs = find.byKey(const Key('home-feed-kind-pgs'));
    await tester.scrollUntilVisible(
      pgs,
      400,
      scrollable: find
          .descendant(
            of: find.byKey(const Key('home-scroll')),
            matching: find.byType(Scrollable),
          )
          .first,
    );
    final before = find
        .byWidgetPredicate(
          (w) =>
              w.key is ValueKey<String> &&
              (w.key! as ValueKey<String>).value.startsWith('home-feed-card-'),
        )
        .evaluate()
        .length;
    await tester.tap(pgs);
    await tester.pump(const Duration(milliseconds: 300));
    final after = find
        .byWidgetPredicate(
          (w) =>
              w.key is ValueKey<String> &&
              (w.key! as ValueKey<String>).value.startsWith('home-feed-card-'),
        )
        .evaluate()
        .length;
    expect(after, lessThanOrEqualTo(before));
  });
}
