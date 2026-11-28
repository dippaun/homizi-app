import 'package:flutter_test/flutter_test.dart';
import 'package:homizi/core/backend/registration_repository.dart';
import 'package:homizi/features/profile_create/profile_create_draft.dart';

void main() {
  test('a picked BHK maps onto the catalog codes', () {
    expect(bhkPreference(const ['2 BHK', 'apartment']), ['2bhk']);
    expect(bhkPreference(const ['room in 4bhk']), ['4bhk_plus']);
    expect(bhkPreference(const ['studio']), ['1rk']);
    expect(bhkPreference(const ['apartment']), [
      '1rk',
      '1bhk',
      '2bhk',
      '3bhk',
      '4bhk_plus',
    ]);
  });

  test('a calendar move-in is exact and any other answer is flexible', () {
    expect(moveInFlexibility('1 Dec 2026'), 'exact_date');
    expect(moveInFlexibility('2026-12-01'), 'exact_date');
    expect(moveInFlexibility('Next month'), 'flexible');
    expect(moveInFlexibility(''), 'flexible');
  });

  test('sharing a room is a friends group and a whole home is single', () {
    expect(
      sharesHome(const ProfileCreateDraft(lookingFor: ['shared_room'])),
      isTrue,
    );
    expect(
      sharesHome(const ProfileCreateDraft(tags: [roommateGoalTag])),
      isTrue,
    );
    expect(
      sharesHome(const ProfileCreateDraft(lookingFor: ['apartment'])),
      isFalse,
    );
  });
}
