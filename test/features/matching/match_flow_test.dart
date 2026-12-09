import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:homizi/core/routing/route_paths.dart';
import 'package:homizi/core/theme/homizi_theme.dart';
import 'package:homizi/features/matching/match_routes.dart';
import 'package:homizi/features/priorities/priority_routes.dart';
import 'package:homizi/ui/kit/handoff_layout.dart';

/// One back control per screen. Since #186 (b0389de) handoff screens use the
/// kit bar's Back button; the others a [BackButton].
Finder _back() => find.byWidgetPredicate(
  (widget) =>
      widget is BackButton ||
      (widget is HandoffIconButton && widget.label == 'Back'),
);

/// The match feed's swipe deck loops a hint animation, so pump a bounded
/// time instead of settling.
Future<void> _settle(WidgetTester tester) async {
  for (var i = 0; i < 12; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}

void main() {
  testWidgets('priorities, colour feed, swipe, and a booked visit', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(900, 2200));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    final router = GoRouter(
      initialLocation: RoutePaths.intelligentMatch,
      routes: [...intelligentMatchRoutes(), ...priorityRoutes()],
    );
    addTearDown(router.dispose);

    await tester.pumpWidget(
      ProviderScope(
        child: MaterialApp.router(
          theme: HomiziTheme.light(),
          routerConfig: router,
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Simple. Smart. Social.'), findsOneWidget);
    expect(find.text('Browse Best Matches'), findsWidgets);
    expect(find.text("It's a Match!"), findsOneWidget);
    expect(find.text('Strong Match'), findsWidgets);
    expect(find.textContaining('Sign in'), findsNothing);
    expect(_back(), findsOneWidget);

    await tester.tap(find.byKey(const Key('match-go-priorities')));
    await tester.pumpAndSettle();
    // #186 (b0389de) retitled the screen; since #217 (d9ef7e9) a new
    // person starts with no rows instead of a pre-filled budget row.
    expect(find.text('What matters most to you?'), findsWidgets);
    expect(find.byKey(const Key('priority-empty')), findsOneWidget);
    expect(find.byKey(const Key('priority-row-budget')), findsNothing);
    expect(find.text('Tenant / Flatmate'), findsOneWidget);
    expect(find.byKey(const Key('priority-drag-hint')), findsOneWidget);
    expect(_back(), findsOneWidget);

    await tester.ensureVisible(find.byKey(const Key('priority-save')));
    await tester.tap(find.byKey(const Key('priority-save')));
    await tester.pumpAndSettle();
    expect(find.text('Priorities saved'), findsOneWidget);
    expect(_back(), findsOneWidget);

    router.go(RoutePaths.matchFeed);
    await _settle(tester);
    expect(find.byKey(const Key('match-feed')), findsOneWidget);
    expect(find.text('Interested'), findsOneWidget);
    expect(find.textContaining('28 min commute'), findsWidgets);
    expect(find.textContaining('Important mismatch'), findsWidgets);
    expect(find.textContaining('Sign in'), findsNothing);
    expect(_back(), findsOneWidget);

    await tester.tap(find.byKey(const Key('match-chip-top')));
    await _settle(tester);
    expect(
      find.descendant(
        of: find.byKey(const Key('swipe-match-reasons')),
        matching: find.text('Important mismatch'),
      ),
      findsNothing,
    );
    expect(find.text('Private Room in 2BHK'), findsOneWidget);

    await tester.tap(find.byKey(const Key('match-chip-commute')));
    await _settle(tester);
    expect(find.text('Shared Room in Dadar'), findsNothing);
    expect(find.textContaining('28 min commute'), findsWidgets);

    await tester.tap(find.byKey(const Key('match-chip-forYou')));
    await _settle(tester);
    // Skip until the Bandra card is on top of the shared swipe deck.
    for (var i = 0; i < 12; i++) {
      if (find
          .byKey(const Key('match-why-lst_match_bandra'))
          .evaluate()
          .isNotEmpty) {
        break;
      }
      await tester.tap(find.byKey(const Key('swipe-skip')));
      await _settle(tester);
    }
    await tester.ensureVisible(
      find.byKey(const Key('match-why-lst_match_bandra')),
    );
    await tester.tap(find.byKey(const Key('match-why-lst_match_bandra')));
    await _settle(tester);
    expect(find.text('Why this is a great match (Top 5)'), findsWidgets);
    expect(find.text('Some differences'), findsOneWidget);
    expect(find.text('Not a good match because'), findsOneWidget);
    expect(find.text('Complete photos'), findsOneWidget);
    expect(find.text('Recent listing'), findsOneWidget);
    expect(find.text('High rating'), findsOneWidget);
    expect(
      find.text('Verification is not added into the compatibility score.'),
      findsOneWidget,
    );
    expect(_back(), findsOneWidget);

    await tester.tap(_back());
    await _settle(tester);
    expect(find.text('Interested'), findsOneWidget);
    expect(_back(), findsOneWidget);

    await tester.tap(find.byKey(const Key('match-like')));
    await _settle(tester);
    expect(find.text("It's a Match!"), findsOneWidget);
    expect(find.text('Start Chat'), findsOneWidget);
    expect(find.text('View Contact Details'), findsOneWidget);
    expect(find.text('Book a Visit'), findsOneWidget);
    expect(_back(), findsOneWidget);

    await tester.tap(find.byKey(const Key('match-book-visit')));
    await _settle(tester);
    await tester.tap(find.text('Saturday 11:00 AM'));
    await _settle(tester);
    expect(find.text('Visit booked'), findsOneWidget);
    expect(_back(), findsOneWidget);
    expect(find.textContaining('Sign in'), findsNothing);
  });

  testWidgets('commute modes, a second office, and contact consent', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(900, 2000));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    final router = GoRouter(
      initialLocation: RoutePaths.matchCommute,
      routes: intelligentMatchRoutes(),
    );
    addTearDown(router.dispose);

    await tester.pumpWidget(
      ProviderScope(
        child: MaterialApp.router(
          theme: HomiziTheme.light(),
          routerConfig: router,
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('28 min commute'), findsOneWidget);
    expect(_back(), findsOneWidget);

    await tester.tap(find.byKey(const Key('match-mode-twoWheeler')));
    await tester.pumpAndSettle();
    expect(find.text('34 min commute'), findsOneWidget);

    await tester.tap(find.byKey(const Key('match-mode-walk')));
    await tester.pumpAndSettle();
    expect(find.text('2 hr 10 min commute'), findsOneWidget);

    await tester.tap(find.byKey(const Key('match-mode-publicTransport')));
    await tester.pumpAndSettle();
    expect(find.text('52 min commute'), findsOneWidget);

    await tester.ensureVisible(find.byKey(const Key('match-add-office-bkc')));
    await tester.tap(find.byKey(const Key('match-add-office-bkc')));
    await tester.pumpAndSettle();
    expect(find.text('BKC, Mumbai'), findsOneWidget);

    await tester.ensureVisible(
      find.byKey(const Key('match-set-commute-priority')),
    );
    await tester.tap(find.byKey(const Key('match-set-commute-priority')));
    await tester.pumpAndSettle();
    expect(find.text('Commute is now priority 1'), findsOneWidget);
    expect(_back(), findsOneWidget);

    // Since #136 (aff7b54) Start Chat opens the account chat, which asks a
    // signed-out person to sign in first and opens no thread.
    router.go(RoutePaths.matchMutual('lst_match_bandra'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('match-start-chat')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('sign-in-prompt')), findsOneWidget);
    expect(find.text('Share Contact'), findsNothing);
    await tester.tap(find.text('Not now'));
    await tester.pumpAndSettle();

    // The match chat with the contact consent flow has its own route.
    router.go(RoutePaths.matchChat('lst_match_bandra'));
    await tester.pumpAndSettle();
    expect(find.text('Share Contact'), findsOneWidget);
    expect(find.text('Schedule Visit'), findsOneWidget);
    expect(find.text('Share Documents'), findsOneWidget);
    expect(_back(), findsOneWidget);

    await tester.tap(find.byKey(const Key('match-share-contact')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('match-consent-check')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('match-consent-confirm')));
    await tester.pumpAndSettle();
    expect(find.text('Contact shared'), findsOneWidget);
    expect(find.textContaining('+91'), findsNothing);
    expect(_back(), findsOneWidget);

    router.go(RoutePaths.matchChat('lst_match_bandra'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('match-share-docs')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('match-docs-confirm')));
    await tester.pumpAndSettle();
    expect(find.text('Documents shared'), findsOneWidget);
    expect(_back(), findsOneWidget);
  });
}
