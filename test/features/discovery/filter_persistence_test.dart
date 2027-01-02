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
import 'package:homizi/features/discovery/domain/listing_filters.dart';
import 'package:homizi/features/discovery/feed_controller.dart';
import 'package:homizi/features/search_properties/search_store.dart';
import 'package:homizi/features/session/session_controller.dart';

import '../../fixtures/filters_flow.dart';
import '../../fixtures/tenant_session.dart';

/// Since #191 (37a1a6b) the device store returns nothing under a test
/// binding, so the shared_preferences channel is never reached here. This
/// store keeps the same serialized copy in [disk] under the same key, so a
/// new [ProviderContainer] still stands in for a new process.
class _DiskFilterStore implements AppliedFilterStore {
  _DiskFilterStore(this.disk);

  final Map<String, Object> disk;

  String get _key => storageKey(appliedFiltersPreferenceKey);

  @override
  Future<ListingFilters?> read() async {
    final raw = disk[_key] as String?;
    if (raw == null || raw.isEmpty) {
      return null;
    }
    return ListingFilters.tryParseApplied(raw);
  }

  @override
  Future<void> write(ListingFilters filters) async {
    if (filters.isDefault) {
      disk.remove(_key);
      return;
    }
    disk[_key] = filters.toAppliedJson();
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  final disk = <String, Object>{};
  final searches = MemorySearchStore();
  ProviderContainer process() => ProviderContainer(
    overrides: [
      appliedFilterStoreProvider.overrideWithValue(_DiskFilterStore(disk)),
      propertySearchStoreProvider.overrideWithValue(searches),
      sessionProvider.overrideWith(TenantSession.new),
    ],
  );

  setUp(() {
    debugDefaultTargetPlatformOverride = TargetPlatform.android;
    bindStorageUser(null);
    disk.clear();
    searches.saved = null;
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
      final first = process();
      addTearDown(first.dispose);
      await first.read(listingFilterProvider.notifier).persistence;
      first.read(listingFilterProvider.notifier).setQuery('Baner');
      await first.read(listingFilterProvider.notifier).persistence;

      final second = process();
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

      final third = process();
      addTearDown(third.dispose);
      await third.read(listingFilterProvider.notifier).persistence;
      expect(third.read(listingFilterProvider).isDefault, isTrue);
    },
  );

  test('a corrupt device copy does not replace the default filters', () async {
    disk[storageKey(appliedFiltersPreferenceKey)] = '{';
    final container = ProviderContainer();
    addTearDown(container.dispose);
    await container.read(listingFilterProvider.notifier).persistence;
    expect(container.read(listingFilterProvider).isDefault, isTrue);
  });

  // Since Jan 2027 the canvas Filters page writes the applied filters that
  // the Search tab reads. They survive a new process; Clear all takes the
  // home type, bedrooms and furnishing off again.
  testWidgets(
    'applied filters survive leaving the screen and a new process, and clear wipes them',
    (tester) async {
      tester.view.physicalSize = const Size(900, 2400);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      try {
        final first = process();
        addTearDown(first.dispose);
        final router = filtersRouter();
        addTearDown(router.dispose);
        await _pump(tester, first, router);
        unawaited(router.push(RoutePaths.filters));
        await pumpUntil(tester, find.byKey(const Key('filters-screen')));

        await tapFilter(tester, const Key('filters-bhk-bhk2'));
        await tapFilter(tester, const Key('filters-furnishing-semi'));
        await tapFilter(tester, const Key('filters-rent-20000'));
        await tapFilter(tester, const Key('filters-show'));
        await pumpUntil(tester, find.byKey(const Key('results-stub')));

        expect(find.byKey(const Key('results-stub')), findsOneWidget);
        expect(first.read(listingFilterProvider).bedrooms, 2);
        expect(first.read(listingFilterProvider).furnishing, 'semi_furnished');
        expect(first.read(listingFilterProvider).budgetMaxInr, 20000);
        await first.read(listingFilterProvider.notifier).persistence;

        final saved = disk[storageKey(appliedFiltersPreferenceKey)]! as String;
        expect(saved.contains('semi_furnished'), isTrue);
        expect(saved.contains('20000'), isTrue);
        expect(saved.contains('landmark'), isFalse);
        expect(saved.contains('phone'), isFalse);
        expect(saved.contains('email'), isFalse);

        final second = process();
        addTearDown(second.dispose);
        await second.read(listingFilterProvider.notifier).persistence;
        expect(second.read(listingFilterProvider).bedrooms, 2);
        expect(second.read(listingFilterProvider).furnishing, 'semi_furnished');
        expect(
          second.read(listingFilterProvider).signature,
          first.read(listingFilterProvider).signature,
        );

        final again = filtersRouter();
        addTearDown(again.dispose);
        await _pump(tester, second, again);
        unawaited(again.push(RoutePaths.filters));
        await pumpUntil(tester, find.byKey(const Key('filters-screen')));
        // The saved search opens Filters with its answers.
        expect(find.text('Up to ₹20,000'), findsOneWidget);

        await tapFilter(tester, const Key('filters-clear'));
        await tapFilter(tester, const Key('filters-show'));
        await pumpUntil(tester, find.byKey(const Key('results-stub')));
        await second.read(listingFilterProvider.notifier).persistence;

        expect(second.read(listingFilterProvider).bedrooms, isNull);
        expect(second.read(listingFilterProvider).furnishing, isNull);

        final third = process();
        addTearDown(third.dispose);
        await third.read(listingFilterProvider.notifier).persistence;
        expect(third.read(listingFilterProvider).bedrooms, isNull);
        expect(third.read(listingFilterProvider).furnishing, isNull);
        expect(tester.takeException(), isNull);
      } finally {
        debugDefaultTargetPlatformOverride = null;
      }
    },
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
