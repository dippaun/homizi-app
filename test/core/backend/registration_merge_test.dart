import 'package:flutter_test/flutter_test.dart';
import 'package:homizi/core/backend/registration_repository.dart';

void main() {
  test('seeker merge keeps list order and only fills blanks', () {
    final merged = RegistrationRepository.mergeSeekerRows(
      [
        {
          'user_id': 'a',
          'display_name': 'Asha',
          'profession': 'Product designer',
          'gender': 'woman',
          'city': 'Ahmedabad',
          'score': 82,
        },
        {'user_id': 'b', 'display_name': 'Meera', 'score': 40},
      ],
      [
        {
          'user_id': 'a',
          'public_name': 'Replaced',
          'occupation_type': 'working_professional',
          'gender': 'non_binary',
          'city': 'Surat',
        },
        {
          'user_id': 'viewer',
          'public_name': 'You',
          'occupation_type': 'working_professional',
        },
        {
          'user_id': 'b',
          'public_name': 'Other name',
          'occupation_type': 'working_professional',
          'gender': 'non_binary',
          'city': 'Mumbai',
          'age': 27,
          'lifestyle': {'smoking': 'no', 'sleep': 'early_riser', 'food': 'veg'},
        },
        {'user_id': 'blocked', 'public_name': 'Blocked'},
      ],
    );

    expect(merged.map((row) => row['user_id']), ['a', 'b']);
    expect(merged.first['profession'], 'Product designer');
    expect(merged.first['display_name'], 'Asha');
    expect(merged.first['gender'], 'woman');
    expect(merged.first['city'], 'Ahmedabad');
    expect(merged.first['score'], 82);
    expect(merged.last['display_name'], 'Meera');
    expect(merged.last['gender'], 'nonbinary');
    expect(merged.last['city'], 'Mumbai');
    expect(merged.last['age'], 27);
    expect(merged.last['smoking'], 'no');
    expect(merged.last['sleep'], 'early_riser');
    expect(merged.last['profession'], isNull);
    expect(merged.last['score'], 40);
  });
}
