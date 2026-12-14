import 'package:flutter_test/flutter_test.dart';
import 'package:homizi/core/backend/registration_repository.dart';

// match_preferences refuses a whole save when one key is not allowed on its
// side (mp_flat_factors / mp_mate_factors). The Priorities screen ranks keys
// from both worlds, so each key goes to the row the database accepts.
const flat = {
  'budget', 'location', 'commute', 'move_in', 'property_type', 'bhk', //
  'furnishing', 'food', 'pets', 'household', 'amenities', 'verified',
};
const mate = {
  'budget', 'location', 'move_in', 'flatmate_gender', 'age', 'food', //
  'smoking', 'drinking', 'pets', 'sleep', 'guests', 'cleanliness',
  'work_style', 'cooking', 'language',
};

void main() {
  test(
    'the tenant screen order the live app sent is split into valid rows',
    () {
      final split = RegistrationRepository.splitTenantMatchFactors([
        'location',
        'property_type',
        'lifestyle',
        'furnishing',
        'budget',
        'flatmate_gender',
      ]);
      expect(split.flat, ['location', 'property_type', 'furnishing', 'budget']);
      expect(split.mate, [
        'smoking',
        'drinking',
        'food',
        'cooking',
        'cleanliness',
        'flatmate_gender',
      ]);
      expect(split.flat.every(flat.contains), isTrue);
      expect(split.mate.every(mate.contains), isTrue);
    },
  );

  test('every key on the Priorities screen lands only where it is allowed', () {
    final split = RegistrationRepository.splitTenantMatchFactors([
      'budget',
      'location',
      'occupancy',
      'property_type',
      'gender',
      'lifestyle',
      'furnishing',
      'bathroom',
      'amenities',
      'move_in',
    ]);
    expect(split.flat.every(flat.contains), isTrue);
    expect(split.mate.every(mate.contains), isTrue);
    expect(split.flat, contains('amenities'));
    expect(split.mate, contains('flatmate_gender'));
    // No engine factor for these two, so nothing invented for them.
    expect(split.flat.followedBy(split.mate), isNot(contains('occupancy')));
    expect(split.flat.followedBy(split.mate), isNot(contains('bathroom')));
  });

  test('an empty or unknown list stays empty', () {
    final split = RegistrationRepository.splitTenantMatchFactors(['x', '']);
    expect(split.flat, isEmpty);
    expect(split.mate, isEmpty);
  });
}
