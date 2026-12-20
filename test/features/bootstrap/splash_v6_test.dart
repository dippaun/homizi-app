import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:homizi/features/bootstrap/splash_v6_stage.dart';

void main() {
  test('the sky runs from deep burnt orange to bright orange', () {
    expect(splashV6SkyColors.first, const Color(0xFFA0280A));
    expect(splashV6SkyColors, hasLength(splashV6SkyStops.length));
    expect(splashV6SkyStops.first, 0);
    expect(splashV6SkyStops.last, 1);
  });

  test('the steps play in order: logo, sky, wave, copy, features, buttons', () {
    const order = [
      SplashV6Timing.rollStart,
      SplashV6Timing.glideStart,
      SplashV6Timing.wordStart,
      SplashV6Timing.skyStart,
      SplashV6Timing.waveStart,
      SplashV6Timing.pillsStart,
      SplashV6Timing.headlineStart,
      SplashV6Timing.sublineStart,
      SplashV6Timing.featuresStart,
      SplashV6Timing.buttonsStart,
      SplashV6Timing.sheenStart,
    ];
    for (var i = 1; i < order.length; i++) {
      expect(order[i], greaterThan(order[i - 1]), reason: 'step $i');
    }
    expect(SplashV6Timing.settled, greaterThan(SplashV6Timing.sheenEnd));
  });

  test('match badges count up to their value and never show zero', () {
    expect(splashV6BadgeValue(3.85, 3.85, 96), 1);
    expect(splashV6BadgeValue(10, 3.85, 96), 96);
    expect(splashV6Features.map((f) => f.match).whereType<int>(), [96, 92]);
    expect(splashV6Features, hasLength(4));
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
            home: Scaffold(
              body: SplashV6Stage(
                onGetStarted: () {},
                onHasAccount: () {},
                restoring: false,
              ),
            ),
          ),
        );
        await tester.pump();
        expect(tester.takeException(), isNull, reason: '$size');
        expect(find.text('Get started'), findsOneWidget);
        expect(find.text('Find a home.'), findsOneWidget);
        expect(find.text('Homi House'), findsOneWidget);
        expect(find.text('96% match'), findsOneWidget);
        expect(find.byKey(const Key('splash-wordmark')), findsOneWidget);
        expect(find.textContaining('brokerage'), findsNothing);
      }
    },
  );

  testWidgets('a restoring session shows the spinner, not the buttons', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SplashV6Stage(
            onGetStarted: () {},
            onHasAccount: () {},
            restoring: true,
          ),
        ),
      ),
    );
    await tester.pump();
    expect(find.byKey(const Key('splash-restoring')), findsOneWidget);
    expect(find.byKey(const Key('splash-sign-in')), findsNothing);
  });

  testWidgets('both choices call back', (tester) async {
    var started = 0;
    var signedIn = 0;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SplashV6Stage(
            onGetStarted: () => started++,
            onHasAccount: () => signedIn++,
            restoring: false,
          ),
        ),
      ),
    );
    await tester.pump();
    await tester.tap(find.byKey(const Key('splash-sign-in')));
    await tester.tap(find.byKey(const Key('splash-has-account')));
    expect(started, 1);
    expect(signedIn, 1);
  });
}
