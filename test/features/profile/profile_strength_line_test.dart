import 'package:flutter_test/flutter_test.dart';
import 'package:homizi/features/profile/designed_profile_page.dart';

void main() {
  test('the finish-your-profile line fits each role', () {
    expect(
      profileStrengthLine('tenant'),
      'Owners reply faster to complete profiles',
    );
    expect(profileStrengthLine(''), 'Owners reply faster to complete profiles');
    expect(profileStrengthLine('owner'), 'Tenants trust complete profiles');
    expect(profileStrengthLine('pg'), 'Tenants trust complete profiles');
    expect(profileStrengthLine('broker'), 'Seekers trust complete profiles');
    for (final wire in ['owner', 'pg', 'broker']) {
      expect(profileStrengthLine(wire), isNot(contains('Owners reply')));
    }
  });
}
