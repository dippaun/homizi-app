import 'package:flutter_test/flutter_test.dart';
import 'package:homizi/features/roommates/same_city.dart';

void main() {
  test('a flatmate in the same city is shown', () {
    expect(showFlatmateInCity('Pune', 'Pune'), isTrue);
    expect(showFlatmateInCity('Pune', 'pune, Maharashtra'), isTrue);
  });

  test('a flatmate in another city is left out', () {
    expect(showFlatmateInCity('Pune', 'Ahmedabad'), isFalse);
    expect(showFlatmateInCity('Pune', 'Gurukul, Ahmedabad'), isFalse);
  });

  test('a flatmate with no city is left out once the viewer has one', () {
    expect(showFlatmateInCity('Pune', null), isFalse);
    expect(showFlatmateInCity('Pune', ''), isFalse);
  });

  test('a viewer with no city is not filtered', () {
    expect(showFlatmateInCity('', 'Ahmedabad'), isTrue);
  });
}
