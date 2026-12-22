import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:homizi/app.dart';
import 'package:homizi/core/theme/homizi_colors.dart';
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
      (w.key! as ValueKey<String>).value.startsWith('home-kit-card-'),
);

void main() {
  testWidgets('a tenant lands on the UI kit Home', (tester) async {
    await _pump(tester);
    expect(tester.takeException(), isNull);
    expect(find.byKey(const Key('home-kit')), findsOneWidget);
    expect(find.byKey(const Key('home-kit-search')), findsOneWidget);
    expect(find.byKey(const Key('home-kit-filters')), findsOneWidget);
    // Posting lives on the owner side, not on the seeker Home.
    expect(find.byKey(const Key('home-kit-post')), findsNothing);
    expect(find.textContaining(RegExp(r'^Top .* for you$')), findsOneWidget);
    expect(_cards(), findsWidgets);
    // Listing cards carry no icon buttons; the card itself opens the home.
    expect(
      find.descendant(of: _cards().first, matching: find.byType(IconButton)),
      findsNothing,
    );
  });

  testWidgets('categories change the Top homes row', (tester) async {
    await _pump(tester);
    await tester.tap(find.byKey(const Key('home-kit-kind-flats')));
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('Top flats for you'), findsOneWidget);
    // The canvas Home has no Best fit / Newest / Price switch.
    expect(find.byKey(const Key('home-kit-sort-price')), findsNothing);
    expect(tester.takeException(), isNull);
    expect(
      _cards().evaluate().isNotEmpty ||
          find.byKey(const Key('home-kit-empty')).evaluate().isNotEmpty,
      isTrue,
    );
  });

  testWidgets('the filter button sits on the page in ink', (tester) async {
    await _pump(tester);
    final icon = tester.widget<Icon>(
      find.descendant(
        of: find.byKey(const Key('home-kit-filters')),
        matching: find.byType(Icon),
      ),
    );
    expect(icon.color, HomiziColors.ink);
  });

  testWidgets('Home has the HOMIZI banner and no All tile', (tester) async {
    await _pump(tester);
    expect(find.byKey(const Key('home-tagline-banner')), findsOneWidget);
    expect(find.byKey(const Key('home-kit-kind-all')), findsNothing);
    await tester.tap(find.byKey(const Key('home-kit-kind-pgs')));
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('Top PGs for you'), findsOneWidget);
  });
}
