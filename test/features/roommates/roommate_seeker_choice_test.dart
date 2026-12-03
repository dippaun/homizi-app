import 'package:flutter_test/flutter_test.dart';
import 'package:homizi/features/roommates/finder/roommate_finder_screen.dart';

void main() {
  test('a signup yes is listed and hides the banner', () {
    expect(roommateSeekerListed(discoverable: true), isTrue);
    expect(
      roommateSeekerListed(discoverable: true, deviceChoice: 'decline'),
      isTrue,
    );
  });

  test('a no or a missing answer is not listed', () {
    expect(roommateSeekerListed(discoverable: false), isFalse);
    expect(roommateSeekerListed(), isFalse);
  });

  test(
    'legacy flatmate and the device yes count when the new flag is absent',
    () {
      expect(roommateSeekerListed(legacyFlatmate: true), isTrue);
      expect(roommateSeekerListed(deviceChoice: 'allow'), isTrue);
      expect(roommateSeekerListed(askPosted: true), isTrue);
      expect(roommateSeekerListed(briefPosted: true), isTrue);
      expect(
        roommateSeekerListed(legacyFlatmate: true, discoverable: false),
        isFalse,
      );
    },
  );
}
