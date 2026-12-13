import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:homizi/ui/kit/homizi_animation.dart';
import 'package:lottie/lottie.dart';

/// Real files from assets/animations, served as a bundle.
class _DiskBundle extends CachingAssetBundle {
  @override
  Future<ByteData> load(String key) async {
    if (key == 'AssetManifest.bin') {
      return const StandardMessageCodec().encodeMessage(<String, Object>{
        for (final name in HomiziAnim.all)
          HomiziAnimations.pathOf(name): <Object>[],
      })!;
    }
    final bytes = File(key).readAsBytesSync();
    return ByteData.sublistView(Uint8List.fromList(bytes));
  }
}

void main() {
  tearDown(HomiziAnimations.resetCache);

  for (final name in HomiziAnim.all) {
    test('$name.json is a valid 60 fps animation', () async {
      final bytes = File(HomiziAnimations.pathOf(name)).readAsBytesSync();
      final composition = await LottieComposition.fromBytes(bytes);
      expect(composition.frameRate, 60);
      expect(composition.duration, greaterThan(Duration.zero));
      final bounds = composition.bounds;
      final pull = name == HomiziAnim.pullRefresh;
      expect(bounds.width, pull ? 120 : 1080);
      expect(bounds.height, pull ? 120 : 1080);
    });
  }

  testWidgets('every file loads through HomiziAnimation', (tester) async {
    final bundle = _DiskBundle();
    for (final name in HomiziAnim.all) {
      final composition = await tester.runAsync(
        () => HomiziAnimations.load(name, bundle: bundle),
      );
      expect(composition, isNotNull, reason: name);
    }
  });

  testWidgets('location_permission drops the pin once, then loops the rings', (
    tester,
  ) async {
    final bundle = _DiskBundle();
    await tester.runAsync(
      () =>
          HomiziAnimations.load(HomiziAnim.locationPermission, bundle: bundle),
    );
    await tester.pumpWidget(
      MaterialApp(
        home: HomiziAnimation(
          HomiziAnim.locationPermission,
          repeat: true,
          bundle: bundle,
          width: 200,
          height: 200,
        ),
      ),
    );
    await tester.runAsync(() => Future<void>.delayed(Duration.zero));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 10));
    final lottie = tester.widget<Lottie>(find.byType(Lottie));
    final controller = lottie.controller! as AnimationController;
    final loop = lottie.composition!.getMarker('loop')!;
    // Past the intro and several loops: never back inside the intro.
    for (var i = 0; i < 12; i++) {
      await tester.pump(const Duration(milliseconds: 700));
      if (i > 1) {
        expect(controller.value, greaterThanOrEqualTo(loop.start - 0.001));
      }
    }
    expect(controller.isAnimating, isTrue);
    await tester.pumpWidget(const SizedBox());
  });
}
