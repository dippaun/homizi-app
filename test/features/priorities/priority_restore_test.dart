import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:homizi/core/backend/registration_repository.dart';
import 'package:homizi/features/priorities/priority_preferences.dart';
import 'package:homizi/features/priorities/priority_profile.dart';
import 'package:homizi/features/roommates/roomie/priority_match.dart';
import 'package:homizi/features/roommates/roomie/roomie_store.dart';

class _SavedRemote implements PriorityRemote {
  var loads = 0;

  @override
  Future<Map<String, Object?>?> load(String side) async {
    loads++;
    if (side != 'tenant') {
      return null;
    }
    return {
      'order': ['location', 'budget'],
      'active': ['location', 'budget'],
      'must_have': ['location'],
    };
  }

  @override
  Future<bool> save(String side, Map<String, Object?> json) async => true;
}

void main() {
  test('saved priorities come back after the provider is rebuilt', () async {
    final remote = _SavedRemote();
    final container = ProviderContainer(
      overrides: [
        priorityRepositoryProvider.overrideWithValue(
          PriorityRepository(local: MemoryPriorityLocal(), remote: remote),
        ),
        priorityProfileProvider.overrideWith(
          (ref) async => const PriorityAnswers(),
        ),
      ],
    );
    addTearDown(container.dispose);
    final sub = container.listen(searchPrioritiesProvider, (_, _) {});
    addTearDown(sub.close);
    await Future<void>.delayed(const Duration(milliseconds: 20));
    expect(container.read(searchPrioritiesProvider).saved, isTrue);

    // The session reset after a page reload invalidates the provider.
    container.invalidate(searchPrioritiesProvider);
    container.read(searchPrioritiesProvider);
    await Future<void>.delayed(const Duration(milliseconds: 20));
    final restored = container.read(searchPrioritiesProvider);
    expect(restored.saved, isTrue);
    expect(restored.isMustHave(PriorityCriterion.location), isTrue);
    expect(remote.loads, greaterThanOrEqualTo(2));
  });

  test('adoptSaved fills an empty list but never replaces one in use', () {
    final container = ProviderContainer(
      overrides: [
        priorityRepositoryProvider.overrideWithValue(
          PriorityRepository(
            local: MemoryPriorityLocal(),
            remote: const SkippingPriorityRemote(),
          ),
        ),
        priorityProfileProvider.overrideWith(
          (ref) async => const PriorityAnswers(),
        ),
      ],
    );
    addTearDown(container.dispose);
    final notifier = container.read(searchPrioritiesProvider.notifier);
    final row = tenantPrioritiesFromJson({
      'order': ['budget'],
      'active': ['budget'],
      'must_have': <String>[],
    })!;
    notifier.adoptSaved(row);
    expect(container.read(searchPrioritiesProvider).saved, isTrue);
    final edited = container
        .read(searchPrioritiesProvider)
        .copyWith(mustHave: {PriorityCriterion.budget});
    notifier.replace(edited);
    notifier.adoptSaved(row);
    expect(
      container
          .read(searchPrioritiesProvider)
          .isMustHave(PriorityCriterion.budget),
      isTrue,
    );
  });

  test('askedFieldKeys lists only the questions the plan asks', () {
    expect(askedFieldKeys(null), isNull);
    expect(askedFieldKeys({'steps': <Object?>[]}), isNull);
    final keys = askedFieldKeys({
      'steps': [
        {
          'step': 'tenant_lifestyle',
          'fields': [
            {'key': 'smoking'},
            {'key': 'food'},
          ],
        },
        {
          'step': 'tenant_budget',
          'fields': [
            {'key': 'budget_max'},
          ],
        },
      ],
    });
    expect(keys, {'smoking', 'food', 'budget_max'});
    expect(keys!.contains('occupation_type'), isFalse);
  });
}
