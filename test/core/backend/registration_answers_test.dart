import 'package:flutter_test/flutter_test.dart';
import 'package:homizi/core/backend/registration_repository.dart';
import 'package:homizi/features/profile_create/profile_create_draft.dart';

void main() {
  test('a picked BHK maps onto the catalog codes', () {
    expect(bhkPreference(const ['2 BHK', 'apartment']), ['2bhk']);
    expect(bhkPreference(const ['room in 4bhk']), ['4bhk_plus']);
    expect(bhkPreference(const ['studio']), ['1rk']);
    expect(bhkPreference(const ['apartment']), isEmpty);
    expect(answeredBhk(const ['bhk:2bhk', 'bhk:1rk']), ['1rk', '2bhk']);
    expect(answeredBhk(const ['bhk:any']), bhkCodes);
    expect(answeredBhk(const []), isEmpty);
  });

  test('a calendar move-in is exact and a blank one is not an answer', () {
    expect(moveInFlexibility('1 Dec 2026'), 'exact_date');
    expect(moveInFlexibility('2026-12-01'), 'exact_date');
    expect(moveInFlexibility('Next month'), isNull);
    expect(moveInFlexibility(''), isNull);
  });

  test('stay duration uses a catalog code only when one was given', () {
    expect(stayDurationOrNull('11 months'), '6_to_11_months');
    expect(stayDurationOrNull('6 months'), '6_to_11_months');
    expect(stayDurationOrNull(3), 'under_6_months');
    expect(stayDurationOrNull('1 year'), '1_to_2_years');
    expect(stayDurationOrNull('24 months'), '1_to_2_years');
    expect(stayDurationOrNull('over 2 years'), 'over_2_years');
    expect(stayDurationOrNull('6_to_11_months'), '6_to_11_months');
    expect(stayDurationFor(const ProfileCreateDraft()), isNull);
    expect(
      stayDurationFor(const ProfileCreateDraft(tags: ['stay:under_6_months'])),
      'under_6_months',
    );
    expect(answeredHousehold(const ['household:single']), 'single');
    expect(answeredOccupants(const ['occupants:3']), 3);
    expect(
      registrationBudgetReady(
        const ProfileCreateDraft(
          tags: [
            'bhk:1bhk',
            'stay:6_to_11_months',
            'flex:flexible',
            'household:single',
          ],
        ),
      ),
      isTrue,
    );
    expect(registrationBudgetReady(const ProfileCreateDraft()), isFalse);
  });
}
