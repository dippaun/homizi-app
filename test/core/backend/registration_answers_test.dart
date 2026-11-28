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

  test('stay duration uses the catalog codes, or 6_to_11_months', () {
    expect(stayDurationOrNull('11 months'), '6_to_11_months');
    expect(stayDurationOrNull('6 months'), '6_to_11_months');
    expect(stayDurationOrNull(3), 'under_6_months');
    expect(stayDurationOrNull('1 year'), '1_to_2_years');
    expect(stayDurationOrNull('24 months'), '1_to_2_years');
    expect(stayDurationOrNull('over 2 years'), 'over_2_years');
    expect(stayDurationOrNull('6_to_11_months'), '6_to_11_months');
    expect(stayDurationFor(const ProfileCreateDraft()), '6_to_11_months');
    expect(
      stayDurationFor(const ProfileCreateDraft(tags: ['11 months'])),
      '6_to_11_months',
    );
    expect(
      stayDurationFor(const ProfileCreateDraft(tags: ['3 months'])),
      'under_6_months',
    );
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
