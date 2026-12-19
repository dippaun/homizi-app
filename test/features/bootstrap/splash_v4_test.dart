import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:homizi/features/bootstrap/splash_v4_math.dart';
import 'package:homizi/features/bootstrap/splash_v4_stage.dart';

void main() {
  test('easing curves stay in range and ease out runs ahead', () {
    expect(splashEaseOut(0), 0);
    expect(splashEaseOut(1), 1);
    expect(splashEaseOut(0.5), greaterThan(0.7));
    expect(splashEaseIO(0), 0);
    expect(splashEaseIO(1), 1);
    expect(splashEaseSheet(0), 0);
    expect(splashEaseSheet(1), 1);
    expect(splashSpring(0), 0);
    expect(splashSpring(1), 1);
    expect(splashSpring(0.5), greaterThan(1));
  });

  test('the logo rolls clockwise from the left edge and stops upright', () {
    final start = SplashV4Lockup(t: SplashV4Timing.rollStart, wordWidth: 480);
    expect(start.wheelCenterX, closeTo(-start.wheelRadius, 0.01));
    expect(start.logoVisible, isTrue);
    expect(start.wordOpacity, 0);

    final stopped = SplashV4Lockup(
      t: SplashV4Timing.glideStart,
      wordWidth: 480,
    );
    expect(stopped.wheelCenterX, closeTo(540, 0.01));
    expect(stopped.wheelAngle, 0);
    expect(stopped.wordOpacity, 0);
  });

  test('the wordmark starts hidden behind the logo centre', () {
    final reveal = SplashV4Lockup(t: 1.35, wordWidth: 480);
    expect(reveal.wordX, lessThan(reveal.logoCenterX));
    expect(reveal.wordOpacity, greaterThan(0));

    final apart = SplashV4Lockup(t: SplashV4Timing.glideEnd, wordWidth: 480);
    expect(apart.wordX, greaterThan(apart.logoCenterX));
    expect(apart.backingAlpha, 1);
  });

  test('the hold frame shows the welcome sheet and not the sign-in morph', () {
    expect(splashContentOut(SplashV4Timing.hold), 0);
    expect(splashSheetMorph(SplashV4Timing.hold), 0);
    expect(splashContentOut(SplashV4Timing.exitEnd), 1);
    expect(splashSheetMorph(SplashV4Timing.exitEnd), 1);
    final pills = SplashStagger.at(SplashV4Timing.hold, 3);
    expect(pills.opacity, 1);
    expect(pills.dy, 0);
    expect(splashFeaturePills, [
      'Verified listings',
      'Smart match',
      'Move-in ready',
    ]);
    expect(splashFeaturePills.join(' '), isNot(contains('brokerage')));
    expect(splashWaveLayers, hasLength(5));
  });

  test('a wide window centres the stage and a tall phone fills the width', () {
    const phone = SplashMap(Size(390, 844));
    expect(phone.wide, isFalse);
    expect(phone.stageLeft, 0);
    expect(phone.scale, closeTo(390 / 1080, 0.0001));
    expect(phone.bgSy, greaterThan(phone.scale));

    const web = SplashMap(Size(1440, 900));
    expect(web.wide, isTrue);
    expect(web.stageLeft, greaterThan(0));
    expect(web.bgSy, web.scale);
    expect(web.x(0), web.stageLeft);
    expect(web.bx(1080), 1440);
  });

  testWidgets(
    'the settled splash fits a phone, a short window, and a wide one',
    (tester) async {
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      for (final size in const [
        Size(390, 844),
        Size(320, 568),
        Size(1440, 900),
        Size(800, 420),
      ]) {
        tester.view.physicalSize = size;
        tester.view.devicePixelRatio = 1;
        await tester.pumpWidget(
          MaterialApp(
            home: SplashV4Stage(
              onGetStarted: () {},
              onHasAccount: () {},
              restoring: false,
            ),
          ),
        );
        await tester.pump();
        expect(tester.takeException(), isNull, reason: '$size');
        expect(find.text('Get started'), findsOneWidget);
        expect(find.textContaining('brokerage'), findsNothing);
      }
    },
  );
}
