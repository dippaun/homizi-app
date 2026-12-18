import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:homizi/app.dart';
import 'package:homizi/core/config/app_config_provider.dart';
import 'package:homizi/core/network/offline_failure.dart';
import 'package:homizi/core/routing/route_paths.dart';
import 'package:homizi/features/discovery/data/demo_catalog.dart';
import 'package:homizi/features/discovery/discovery_controller.dart';
import 'package:homizi/features/discovery/domain/discovery_state.dart';
import 'package:homizi/features/session/session_controller.dart';
import 'package:homizi/features/session/session_state.dart';

class _OfflineCache extends DiscoveryController {
  @override
  DiscoveryState build() {
    return const DiscoveryState(
      error: offlineMessage,
    ).copyWith(listings: DemoCatalog.listings);
  }
}

class ReadySession extends SessionController {
  @override
  SessionState build() {
    return const SessionState(
      phase: SessionPhase.ready,
      contact: 'ananya@example.test',
      role: AccountRole.tenant,
      policyVersion: '2026-10-11-draft',
    );
  }
}

Future<void> _pumpReady(
  WidgetTester tester, {
  bool showStatePreview = false,
}) async {
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        sessionProvider.overrideWith(ReadySession.new),
        if (showStatePreview) showStatePreviewProvider.overrideWithValue(true),
      ],
      child: const HomiziApp(),
    ),
  );
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 50));
  GoRouter.of(
    tester.element(find.byKey(const Key('home-screen'))),
  ).go(RoutePaths.explore);
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 50));
}

Future<void> _openDiscover(WidgetTester tester) async {
  GoRouter.of(
    tester.element(find.byType(Scaffold).first),
  ).go(RoutePaths.matchSwipe);
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 50));
}

void main() {
  testWidgets(
    'welcome records consent before login',
    (tester) async {
      await tester.pumpWidget(const ProviderScope(child: HomiziApp()));
      await tester.pump();
      await tester.tap(find.byKey(const Key('splash-sign-in')));
      await tester.pumpAndSettle();
      GoRouter.of(
        tester.element(find.byKey(const Key('home-screen'))),
      ).go(RoutePaths.welcome);
      await tester.pumpAndSettle();

      expect(find.text('Agree and continue'), findsOneWidget);
      final continueButton = tester.widget<FilledButton>(
        find.byKey(const Key('continue-button')),
      );
      expect(continueButton.onPressed, isNull);

      await tester.tap(find.byKey(const Key('consent-checkbox')));
      await tester.pump();
      await tester.ensureVisible(find.byKey(const Key('continue-button')));
      await tester.pump();
      await tester.tap(find.byKey(const Key('continue-button')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));

      expect(find.text('Sign in'), findsOneWidget);
      await tester.tap(find.byKey(const Key('auth-open-login')));
      await tester.pumpAndSettle();
      final tools = find.byKey(const Key('staging-tools-link'));
      await tester.ensureVisible(tools);
      await tester.pumpAndSettle();
      await tester.tap(tools);
      await tester.pumpAndSettle();
      final devCode = find.textContaining('000000', skipOffstage: false);
      await tester.ensureVisible(devCode);
      await tester.pumpAndSettle();
      expect(find.textContaining('000000'), findsOneWidget);
    },
    skip: true, // TEST_DEBT: see docs/TEST_DEBT.md
  );

  testWidgets('explore and discover hide the preview bar', (tester) async {
    await _pumpReady(tester);
    expect(find.text('Preview state'), findsNothing);
    expect(find.byKey(const Key('preview-loading')), findsNothing);

    await _openDiscover(tester);
    expect(find.text('Preview state'), findsNothing);
    expect(find.byKey(const Key('property-swipe-page')), findsOneWidget);
    expect(find.byKey(const Key('discover-like')), findsNothing);
  });

  testWidgets(
    'explore shows loading, empty, and error states',
    (tester) async {
      await _pumpReady(tester, showStatePreview: true);
      expect(
        find.byKey(const Key('listing-card-lst_koramangala')),
        findsOneWidget,
      );

      await tester.tap(find.byKey(const Key('preview-loading')));
      await tester.pump();
      expect(find.byKey(const Key('loading-state')), findsOneWidget);

      await tester.tap(find.byKey(const Key('preview-empty')));
      await tester.pump();
      expect(find.byKey(const Key('empty-state')), findsOneWidget);

      await tester.tap(find.byKey(const Key('preview-error')));
      await tester.pump();
      expect(find.byKey(const Key('error-state')), findsOneWidget);
      await tester.tap(find.byKey(const Key('retry-button')));
      await tester.pump();
      expect(
        find.byKey(const Key('listing-card-lst_koramangala')),
        findsOneWidget,
      );
    },
    skip: true, // TEST_DEBT: see docs/TEST_DEBT.md
  );

  testWidgets(
    'search on explore also filters the discover deck',
    (tester) async {
      await _pumpReady(tester);
      expect(
        find.byKey(const Key('listing-card-lst_koramangala')),
        findsOneWidget,
      );
      expect(find.textContaining('Showing 8 of '), findsOneWidget);
      expect(
        find.byKey(const Key('listing-card-lst_gachibowli')),
        findsNothing,
      );

      await tester.tap(find.byKey(const Key('show-more-homes')));
      await tester.pump();
      expect(find.textContaining('Showing 16 of '), findsOneWidget);

      await tester.enterText(find.byType(SearchBar), 'Kothrud');
      await tester.pump();

      expect(
        find.byKey(const Key('listing-card-lst_koramangala')),
        findsNothing,
      );
      final explore = tester.state<ScrollableState>(
        find.descendant(
          of: find.byType(CustomScrollView),
          matching: find.byWidgetPredicate(
            (widget) =>
                widget is Scrollable &&
                widget.axisDirection == AxisDirection.down,
          ),
        ),
      );
      final kothrud = find.byKey(const Key('listing-card-lst_kothrud'));
      for (var step = 0; step < 8 && kothrud.evaluate().isEmpty; step++) {
        explore.position.jumpTo(
          (explore.position.pixels + 500).clamp(
            0,
            explore.position.maxScrollExtent,
          ),
        );
        await tester.pump();
      }
      expect(kothrud, findsOneWidget);

      await _openDiscover(tester);
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('property-swipe-page')), findsOneWidget);
      expect(find.text('Sunlit 2BHK in Koramangala'), findsNothing);
      expect(find.text('No homes match'), findsOneWidget);
    },
    skip: true, // TEST_DEBT: see docs/TEST_DEBT.md
  );

  testWidgets(
    'an offline refresh keeps homes that are already on the phone',
    (tester) async {
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            sessionProvider.overrideWith(ReadySession.new),
            discoveryProvider.overrideWith(_OfflineCache.new),
          ],
          child: const HomiziApp(),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));
      GoRouter.of(
        tester.element(find.byKey(const Key('home-screen'))),
      ).go(RoutePaths.explore);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));

      expect(find.text(offlineMessage), findsOneWidget);
      expect(
        find.byKey(const Key('listing-card-lst_koramangala')),
        findsOneWidget,
      );
      expect(find.byKey(const Key('error-state')), findsNothing);

      await _openDiscover(tester);
      expect(find.text(offlineMessage), findsOneWidget);
      expect(find.byKey(const Key('swipe-card')), findsOneWidget);
      expect(find.byKey(const Key('discover-like')), findsNothing);
    },
    skip: true, // TEST_DEBT: see docs/TEST_DEBT.md
  );

  testWidgets(
    'listing detail does not render contact details',
    (tester) async {
      await _pumpReady(tester);
      await tester.tap(find.byKey(const Key('listing-card-lst_koramangala')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));

      expect(find.byKey(const Key('contact-gate')), findsOneWidget);
      expect(find.textContaining('+91'), findsNothing);
      expect(find.textContaining('@'), findsNothing);
      expect(find.textContaining('Contact stays hidden'), findsOneWidget);
    },
    skip: true, // TEST_DEBT: see docs/TEST_DEBT.md
  );

  testWidgets(
    'report flow confirms without claiming a moderator received it',
    (tester) async {
      await _pumpReady(tester);
      final context = tester.element(find.byType(Scaffold).first);
      GoRouter.of(
        context,
      ).go('/safety/report?targetType=listing&targetId=lst_koramangala');
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));

      await tester.ensureVisible(find.byKey(const Key('submit-report')));
      await tester.tap(find.byKey(const Key('submit-report')));
      await tester.pumpAndSettle();
      final confirmation = tester.widget<Text>(
        find.byKey(const Key('report-confirmation')),
      );
      expect(
        confirmation.data,
        contains('Demo mode does not open the staff queue'),
      );
      expect(confirmation.data, isNot(contains('received')));
      expect(confirmation.data, isNot(contains('@')));
    },
    skip: true, // TEST_DEBT: see docs/TEST_DEBT.md
  );
}
