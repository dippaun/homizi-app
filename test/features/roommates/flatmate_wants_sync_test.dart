import 'package:flutter_test/flutter_test.dart';
import 'package:homizi/features/roommates/finder/flatmate_wants_sync.dart';
import 'package:homizi/features/roommates/finder/roommate_ask.dart';

void main() {
  test('a fresh want list has no starting answers', () {
    const own = RoommateAsk(
      city: 'Pune',
      budgetMin: 9000,
      budgetMax: 14000,
      smoking: 'no',
      food: 'veg',
    );
    final want = blankWant(own);
    expect(want.city, 'Pune');
    expect(want.budgetMax, 14000);
    expect(want.smoking, isEmpty);
    expect(want.food, isEmpty);
    expect(want.gender, isEmpty);
    expect(want.order, RoommateAsk.wantOrder);
    final match = FlatmateWantsSync.matchRow(want);
    // Only answered rows are ranked: location and budget.
    expect(match.ranked, ['budget', 'location']);
    expect(match.must, isEmpty);
    final row = FlatmateWantsSync.wantsRow(want);
    expect(row['smoking'], 'any');
    expect(row['food'], 'any');
    expect(row['gender'], 'any');
    expect(row['cleanliness_min'], isNull);
    expect(row['age_min'], isNull);
  });

  test('answers map onto the role_tenant_flatmate_wants checks', () {
    final want = blankWant(const RoommateAsk()).copyWith(
      gender: 'women',
      food: 'jain',
      smoking: 'never',
      drinking: 'occasional',
      pets: 'none',
      sleep: 'night',
      guests: 'rare',
      schedule: 'hybrid',
      cleanliness: 4,
      ageMin: 22,
      ageMax: 30,
      must: {RoommateAskId.smoking, RoommateAskId.city},
    );
    final row = FlatmateWantsSync.wantsRow(want);
    expect(row, {
      'gender': 'women',
      'food': 'veg_only',
      'smoking': 'never',
      'drinking': 'occasional_ok',
      'pets': 'no_pets',
      'sleep': 'night_owl',
      'guests': 'rarely',
      'work_style': 'hybrid',
      'cleanliness_min': 4,
      'age_min': 22,
      'age_max': 30,
    });
    final match = FlatmateWantsSync.matchRow(want);
    expect(match.ranked.first, 'flatmate_gender');
    expect(match.ranked, isNot(contains('location')));
    // A must-have on an unanswered row (city) is dropped, never invented.
    expect(match.must, ['smoking']);
    for (final key in match.must) {
      expect(match.ranked, contains(key));
    }
  });

  test('saved rows come back as the same answers', () {
    final want = FlatmateWantsSync.wantFromRows(
      blankWant(const RoommateAsk()),
      wants: {
        'gender': 'any',
        'food': 'veg_only',
        'smoking': 'any',
        'drinking': 'never',
        'pets': 'any',
        'sleep': 'early_riser',
        'guests': 'any',
        'work_style': 'any',
        'cleanliness_min': 3,
        'age_min': null,
        'age_max': null,
      },
      match: {
        'ranked': ['food', 'flatmate_gender', 'sleep'],
        'must_have': ['food'],
      },
    );
    expect(want.order.take(3), [
      RoommateAskId.food,
      RoommateAskId.gender,
      RoommateAskId.sleep,
    ]);
    expect(want.must, {RoommateAskId.food});
    expect(want.food, 'veg');
    // 'any' on a ranked row is an answer; on an unranked row it stays blank.
    expect(want.gender, 'any');
    expect(want.smoking, isEmpty);
    expect(want.drinking, 'no');
    expect(want.sleep, 'early');
    expect(want.cleanliness, 3);
    expect(want.ageMin, 0);
  });
}
