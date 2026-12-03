import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:homizi/features/bootstrap/splash_screen.dart';

void main() {
  test('the welcome loop uses five bundled room photos', () {
    expect(welcomeSlideHold, const Duration(seconds: 4));
    expect(welcomePhotoAssets, hasLength(5));
    for (final asset in welcomePhotoAssets) {
      expect(File(asset).existsSync(), isTrue, reason: asset);
    }
  });

  test('each photo fades across the last second of its four seconds', () {
    expect(welcomeSlideFade(0), 0);
    expect(welcomeSlideFade(0.75), 0);
    expect(welcomeSlideFade(0.875), closeTo(0.5, 0.001));
    expect(welcomeSlideFade(1), 1);
  });

  test('the incoming photo keeps its zoom when it becomes current', () {
    final atHandoff = welcomeKenBurnsProgress(
      slideT: 1,
      incoming: true,
      continued: true,
    );
    final asCurrent = welcomeKenBurnsProgress(
      slideT: 0,
      incoming: false,
      continued: true,
    );
    expect(atHandoff, asCurrent);
    expect(
      welcomeKenBurnsProgress(slideT: 0, incoming: false, continued: false),
      0,
    );
    expect(
      welcomeKenBurnsProgress(slideT: 1, incoming: false, continued: true),
      1,
    );
  });
}
