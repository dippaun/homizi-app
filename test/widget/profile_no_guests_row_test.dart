import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// Deep (14 Dec 2026): the Guests row on Profile does nothing when tapped,
/// because sign-up never asks about guests. It is removed from the Profile
/// page: from the own Edit tab rows and from the View / visitor Habits card.
void main() {
  test('Profile page has no Guests row in its edit or view sections', () {
    final source = File(
      'lib/features/profile/designed_profile_page.dart',
    ).readAsStringSync();
    expect(source, isNot(contains("('Guests',")));
    expect(source, isNot(contains("focus': 'Guests'")));
    // Other habit rows stay.
    for (final label in ['Food', 'Smoking', 'Drinking', 'Sleep', 'Tidiness']) {
      expect(source, contains("('$label',"), reason: label);
    }
  });
}
