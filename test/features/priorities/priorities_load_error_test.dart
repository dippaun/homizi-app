import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:homizi/core/theme/homizi_theme.dart';
import 'package:homizi/features/priorities/priorities_screen.dart';
import 'package:homizi/features/priorities/priority_preferences.dart';

class _BrokenRemote implements PriorityRemote {
  var loads = 0;

  @override
  Future<Map<String, Object?>?> load(String side) async {
    loads++;
    throw StateError('relation does not exist');
  }

  @override
  Future<bool> save(String side, Map<String, Object?> json) async => false;
}

void main() {
  test('a saved row with text numbers and odd fields still parses', () {
    final row = tenantPrioritiesFromJson({
      'order': ['budget', 'location'],
      'active': 'budget',
      'must_have': null,
      'budget_min_inr': '15000',
      'budget_max_inr': 25000.0,
      'locations': 'Baner',
      'property_types': ['flat'],
    });
    expect(row, isNotNull);
    expect(row!.saved, isTrue);
    expect(row.budgetMinInr, 15000);
    expect(row.budgetMaxInr, 25000);
    expect(row.locations, isEmpty);
  });

  testWidgets('a failing load shows the error with Retry, never a skeleton', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(390, 844));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final remote = _BrokenRemote();
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          priorityRepositoryProvider.overrideWithValue(
            PriorityRepository(local: MemoryPriorityLocal(), remote: remote),
          ),
        ],
        child: MaterialApp(
          theme: HomiziTheme.light(),
          home: const PrioritiesScreen(side: 'tenant'),
        ),
      ),
    );
    for (var i = 0; i < 10; i++) {
      await tester.pump(const Duration(milliseconds: 50));
    }

    expect(find.byKey(const Key('priority-error')), findsOneWidget);
    expect(find.byKey(const Key('priority-retry')), findsOneWidget);
    expect(remote.loads, 1);

    await tester.tap(find.byKey(const Key('priority-retry')));
    for (var i = 0; i < 10; i++) {
      await tester.pump(const Duration(milliseconds: 50));
    }
    expect(remote.loads, 2);
    expect(find.byKey(const Key('priority-error')), findsOneWidget);
  });
}
