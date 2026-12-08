import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:homizi/core/routing/route_paths.dart';
import 'package:homizi/core/storage/device_string_store.dart';
import 'package:homizi/core/storage/storage_key.dart';
import 'package:homizi/core/theme/homizi_theme.dart';
import 'package:homizi/features/discovery/feed_controller.dart';
import 'package:homizi/features/search_properties/search_properties_screen.dart';

import '../../fixtures/search_wizard.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  final disk = <String, Object>{};

  setUp(() {
    debugDefaultTargetPlatformOverride = TargetPlatform.android;
    bindStorageUser(null);
    disk.clear();
    _mock(androidPrefsSetString, (Object? message) async {
      final args = _args(message);
      disk[args[0]! as String] = args[1]! as String;
      return <Object?>[true];
    });
    _mock(androidPrefsRemove, (Object? message) async {
      final args = _args(message);
      disk.remove(args[0]! as String);
      return <Object?>[true];
    });
    _mock(androidPrefsGetAll, (Object? message) async {
      final args = _args(message);
      final prefix = args[0]! as String;
      final allow = args[1] is List<dynamic>
          ? (args[1]! as List<dynamic>).map((item) => '$item').toSet()
          : null;
      return <Object?>[
        <String, Object>{
          for (final entry in disk.entries)
            if (entry.key.startsWith(prefix) &&
                (allow == null || allow.contains(entry.key)))
              entry.key: entry.value,
        },
      ];
    });
  });

  tearDown(() {
    _mock(androidPrefsSetString, null);
    _mock(androidPrefsRemove, null);
    _mock(androidPrefsGetAll, null);
    debugDefaultTargetPlatformOverride = null;
  });

  test(
    'a search query survives a new process and a blank query clears it',
    () async {
      final first = ProviderContainer();
      addTearDown(first.dispose);
      await first.read(listingFilterProvider.notifier).persistence;
      first.read(listingFilterProvider.notifier).setQuery('Baner');
      await first.read(listingFilterProvider.notifier).persistence;

      final second = ProviderContainer();
      addTearDown(second.dispose);
      await second.read(listingFilterProvider.notifier).persistence;
      expect(second.read(listingFilterProvider).query, 'Baner');
      expect(second.read(listingFilterProvider).city, isNull);

      second.read(listingFilterProvider.notifier).setQuery('   ');
      await second.read(listingFilterProvider.notifier).persistence;
      expect(
        disk.containsKey(storageKey(appliedFiltersPreferenceKey)),
        isFalse,
      );

      final third = ProviderContainer();
      addTearDown(third.dispose);
      await third.read(listingFilterProvider.notifier).persistence;
      expect(third.read(listingFilterProvider).isDefault, isTrue);
    },
    skip: true, // TEST_DEBT: see docs/TEST_DEBT.md
  );

  test('a corrupt device copy does not replace the default filters', () async {
    disk[storageKey(appliedFiltersPreferenceKey)] = '{';
    final container = ProviderContainer();
    addTearDown(container.dispose);
    await container.read(listingFilterProvider.notifier).persistence;
    expect(container.read(listingFilterProvider).isDefault, isTrue);
  });

  testWidgets(
    'applied filters survive leaving the screen and a new process, and clear wipes them',
    (tester) async {
      tester.view.physicalSize = const Size(900, 2400);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      try {
        final first = ProviderContainer();
        addTearDown(first.dispose);
        final router = _router();
        addTearDown(router.dispose);
        await _pump(tester, first, router);
        unawaited(router.push(RoutePaths.searchStart));
        await tester.pumpAndSettle();

        await completeSearchWizard(
          tester,
          onLocation: () async {
            await tester.ensureVisible(
              find.byKey(const Key('search-area-toggle')),
            );
            await tester.tap(find.byKey(const Key('search-area-toggle')));
            await tester.pump();
            await tester.enterText(
              find.byKey(const Key('search-area-field')),
              'Kothrud, Pune',
            );
            await tester.pump();
          },
        );
        await tester.ensureVisible(
          find.byKey(const Key('search-find-matches')),
        );
        await tester.tap(find.byKey(const Key('search-find-matches')));
        await tester.pumpAndSettle();

        expect(find.byKey(const Key('search-matches-screen')), findsOneWidget);
        expect(first.read(listingFilterProvider).city, 'Pune');
        expect(first.read(listingFilterProvider).locality, 'Kothrud');
        await first.read(listingFilterProvider.notifier).persistence;

        final saved = disk[storageKey(appliedFiltersPreferenceKey)]! as String;
        expect(saved.contains('Pune'), isTrue);
        expect(saved.contains('Kothrud'), isTrue);
        expect(saved.contains('landmark'), isFalse);
        expect(saved.contains('phone'), isFalse);
        expect(saved.contains('email'), isFalse);

        final second = ProviderContainer();
        addTearDown(second.dispose);
        await second.read(listingFilterProvider.notifier).persistence;
        expect(second.read(listingFilterProvider).city, 'Pune');
        expect(second.read(listingFilterProvider).locality, 'Kothrud');
        expect(
          second.read(listingFilterProvider).signature,
          first.read(listingFilterProvider).signature,
        );

        final again = _router();
        addTearDown(again.dispose);
        await _pump(tester, second, again);
        unawaited(again.push(RoutePaths.searchStart));
        await tester.pumpAndSettle();
        // A restored search unlocks every step, so Location opens directly.
        await tester.tap(find.byKey(const Key('search-step-1')));
        await tester.pump();
        expect(
          tester
              .widget<TextField>(find.byKey(const Key('search-area-field')))
              .controller!
              .text,
          'Kothrud, Pune',
        );

        await tester.ensureVisible(find.byKey(const Key('search-clear')));
        await tester.tap(find.byKey(const Key('search-clear')));
        await tester.pump();
        await second.read(listingFilterProvider.notifier).persistence;

        expect(second.read(listingFilterProvider).isDefault, isTrue);
        expect(
          disk.containsKey(storageKey(appliedFiltersPreferenceKey)),
          isFalse,
        );
        // Clear starts over on step 1 with the later steps locked again.
        expect(find.byKey(const Key('search-step-lock-1')), findsOneWidget);
        expect(find.text('Occupancy Required'), findsOneWidget);

        final third = ProviderContainer();
        addTearDown(third.dispose);
        await third.read(listingFilterProvider.notifier).persistence;
        expect(third.read(listingFilterProvider).isDefault, isTrue);
        expect(tester.takeException(), isNull);
      } finally {
        debugDefaultTargetPlatformOverride = null;
      }
    },
    skip: true, // TEST_DEBT: see docs/TEST_DEBT.md
  );
}

void _mock(
  BasicMessageChannel<Object?> channel,
  Future<Object?> Function(Object? message)? handler,
) {
  TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
      .setMockDecodedMessageHandler<Object?>(channel, handler);
}

List<Object?> _args(Object? message) {
  if (message is Iterable<Object?>) {
    return List<Object?>.from(message);
  }
  if (message is Iterable<dynamic>) {
    return List<Object?>.from(message);
  }
  throw StateError('Expected a preferences argument list.');
}

GoRouter _router() {
  return GoRouter(
    initialLocation: '/',
    routes: [
      GoRoute(
        path: '/',
        builder: (context, state) => const Scaffold(body: Text('home')),
      ),
      GoRoute(
        path: RoutePaths.searchStart,
        builder: (context, state) => const SearchPropertiesScreen(),
      ),
      GoRoute(
        path: RoutePaths.searchMatches,
        builder: (context, state) => const SearchMatchesScreen(),
      ),
    ],
  );
}

Future<void> _pump(
  WidgetTester tester,
  ProviderContainer container,
  GoRouter router,
) {
  return tester.pumpWidget(
    UncontrolledProviderScope(
      container: container,
      child: MaterialApp.router(
        theme: HomiziTheme.light(),
        routerConfig: router,
      ),
    ),
  );
}
