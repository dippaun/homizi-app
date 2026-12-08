import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:homizi/core/routing/route_paths.dart';
import 'package:homizi/core/theme/homizi_theme.dart';
import 'package:homizi/features/matching/match_routes.dart';
import 'package:homizi/features/priorities/priority_routes.dart';

void main() {
  testWidgets(
    'priorities, colour feed, swipe, and a booked visit',
    (tester) async {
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
      expect(find.byType(BackButton), findsOneWidget);

      await tester.tap(find.byKey(const Key('match-go-priorities')));
      await tester.pumpAndSettle();
      expect(find.text('Set My Priorities'), findsOneWidget);
      expect(find.byKey(const Key('priority-row-budget')), findsOneWidget);
      expect(find.text('Tenant / Flatmate'), findsOneWidget);
      expect(find.byKey(const Key('priority-drag-hint')), findsOneWidget);
      expect(find.byType(BackButton), findsOneWidget);

      await tester.ensureVisible(find.byKey(const Key('priority-save')));
      await tester.tap(find.byKey(const Key('priority-save')));
      await tester.pumpAndSettle();
      expect(find.text('Priorities saved'), findsOneWidget);
      expect(find.byType(BackButton), findsOneWidget);

      router.go(RoutePaths.matchFeed);
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('match-feed')), findsOneWidget);
      expect(find.text('Interested'), findsOneWidget);
      expect(find.textContaining('28 min commute'), findsWidgets);
      expect(find.textContaining('Important mismatch'), findsWidgets);
      expect(find.textContaining('Sign in'), findsNothing);
      expect(find.byType(BackButton), findsOneWidget);

      await tester.tap(find.byKey(const Key('match-chip-top')));
      await tester.pumpAndSettle();
      expect(
        find.descendant(
          of: find.byKey(const Key('swipe-match-reasons')),
          matching: find.text('Important mismatch'),
        ),
        findsNothing,
      );
      expect(find.text('Private Room in 2BHK'), findsOneWidget);

      await tester.tap(find.byKey(const Key('match-chip-commute')));
      await tester.pumpAndSettle();
      expect(find.text('Shared Room in Dadar'), findsNothing);
      expect(find.textContaining('28 min commute'), findsWidgets);

      await tester.tap(find.byKey(const Key('match-chip-forYou')));
      await tester.pumpAndSettle();
      // Skip until the Bandra card is on top of the shared swipe deck.
      for (var i = 0; i < 12; i++) {
        if (find
            .byKey(const Key('match-why-lst_match_bandra'))
            .evaluate()
            .isNotEmpty) {
          break;
        }
        await tester.tap(find.byKey(const Key('swipe-skip')));
        await tester.pumpAndSettle();
      }
      await tester.ensureVisible(
        find.byKey(const Key('match-why-lst_match_bandra')),
      );
      await tester.tap(find.byKey(const Key('match-why-lst_match_bandra')));
      await tester.pumpAndSettle();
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
      expect(find.byType(BackButton), findsOneWidget);

      await tester.tap(find.byType(BackButton));
      await tester.pumpAndSettle();
      expect(find.text('Interested'), findsOneWidget);
      expect(find.byType(BackButton), findsOneWidget);

      await tester.tap(find.byKey(const Key('match-like')));
      await tester.pumpAndSettle();
      expect(find.text("It's a Match!"), findsOneWidget);
      expect(find.text('Start Chat'), findsOneWidget);
      expect(find.text('View Contact Details'), findsOneWidget);
      expect(find.text('Book a Visit'), findsOneWidget);
      expect(find.byType(BackButton), findsOneWidget);

      await tester.tap(find.byKey(const Key('match-book-visit')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Saturday 11:00 AM'));
      await tester.pumpAndSettle();
      expect(find.text('Visit booked'), findsOneWidget);
      expect(find.byType(BackButton), findsOneWidget);
      expect(find.textContaining('Sign in'), findsNothing);
    },
    skip: true, // TEST_DEBT: see docs/TEST_DEBT.md
  );

  testWidgets(
    'commute modes, a second office, and contact consent',
    (tester) async {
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
      expect(find.byType(BackButton), findsOneWidget);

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
      expect(find.byType(BackButton), findsOneWidget);

      router.go(RoutePaths.matchMutual('lst_match_bandra'));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('match-start-chat')));
      await tester.pumpAndSettle();
      expect(find.text('Share Contact'), findsOneWidget);
      expect(find.text('Schedule Visit'), findsOneWidget);
      expect(find.text('Share Documents'), findsOneWidget);
      expect(find.byType(BackButton), findsOneWidget);

      await tester.tap(find.byKey(const Key('match-share-contact')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('match-consent-check')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('match-consent-confirm')));
      await tester.pumpAndSettle();
      expect(find.text('Contact shared'), findsOneWidget);
      expect(find.textContaining('+91'), findsNothing);
      expect(find.byType(BackButton), findsOneWidget);

      router.go(RoutePaths.matchChat('lst_match_bandra'));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('match-share-docs')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('match-docs-confirm')));
      await tester.pumpAndSettle();
      expect(find.text('Documents shared'), findsOneWidget);
      expect(find.byType(BackButton), findsOneWidget);
    },
    skip: true, // TEST_DEBT: see docs/TEST_DEBT.md
  );
}
