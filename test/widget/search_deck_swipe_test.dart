import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:homizi/app.dart';
import 'package:homizi/core/routing/route_paths.dart';
import 'package:homizi/features/discovery/demo_discovery_gateway.dart';
import 'package:homizi/features/discovery/discovery_providers.dart';
import 'package:homizi/features/discovery/domain/listing.dart';
import 'package:homizi/features/session/session_controller.dart';
import 'package:homizi/features/session/session_state.dart';

class _ReadySession extends SessionController {
  @override
  SessionState build() {
    return const SessionState(
      phase: SessionPhase.ready,
      contact: 'ananya@example.test',
      role: AccountRole.tenant,
      policyVersion: '2026-10-11-draft',
    );
  }
}

class _CountingDiscovery extends DemoDiscoveryGateway {
  final liked = <String>[];

  @override
  Future<String> likeListing(Listing listing) async {
    liked.add(listing.id);
    return super.likeListing(listing);
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  Future<_CountingDiscovery> pump(WidgetTester tester) async {
    tester.view.physicalSize = const Size(390, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final gateway = _CountingDiscovery();
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          sessionProvider.overrideWith(_ReadySession.new),
          discoveryGatewayProvider.overrideWithValue(gateway),
        ],
        child: const HomiziApp(),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));
    final router = GoRouter.of(
      tester.element(find.byKey(const Key('home-screen'))),
    );
    router.go(RoutePaths.explore);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));
    expect(find.byKey(const Key('search-deck-screen')), findsOneWidget);
    // Results open on the full-screen swipe deck; List switches to the list
    // and Swipe brings the deck back.
    expect(find.byKey(const Key('search-deck-card')), findsOneWidget);
    expect(find.byKey(const Key('search-deck-like')), findsNothing);
    await tester.tap(find.byKey(const Key('search-mode-list')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));
    expect(find.byKey(const Key('search-list')), findsOneWidget);
    await tester.tap(find.byKey(const Key('search-mode-swipe')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));
    expect(find.byKey(const Key('search-deck-card')), findsOneWidget);
    return gateway;
  }

  String motionId(WidgetTester tester, String prefix) {
    final finder = find.byWidgetPredicate((widget) {
      final key = widget.key;
      return key is ValueKey<String> && key.value.startsWith(prefix);
    });
    expect(finder, findsOneWidget);
    final key = tester.widget(finder).key! as ValueKey<String>;
    return key.value.substring(prefix.length);
  }

  void expectUpright(WidgetTester tester, String id) {
    final offset = tester.widget<Transform>(
      find.byKey(ValueKey<String>('flats-swipe-offset-$id')),
    );
    final translation = offset.transform.getTranslation();
    expect(translation.x, 0);
    expect(translation.y, 0);
    final spin = tester.widget<Transform>(
      find.byKey(ValueKey<String>('flats-swipe-angle-$id')),
    );
    expect(spin.transform.isIdentity(), isTrue);
    final scale = tester.widget<Transform>(
      find.byKey(ValueKey<String>('flats-swipe-scale-$id')),
    );
    expect(scale.transform.isIdentity(), isTrue);
    expect(find.byKey(const Key('flats-swipe-stamp-interested')), findsNothing);
    expect(find.byKey(const Key('flats-swipe-stamp-skip')), findsNothing);
    expect(find.byKey(const Key('flats-liked-banner')), findsNothing);
  }

  bool isUpright(WidgetTester tester, String id) {
    final offset = tester.widget<Transform>(
      find.byKey(ValueKey<String>('flats-swipe-offset-$id')),
    );
    final moved = offset.transform.getTranslation();
    final spin = tester.widget<Transform>(
      find.byKey(ValueKey<String>('flats-swipe-angle-$id')),
    );
    final scale = tester.widget<Transform>(
      find.byKey(ValueKey<String>('flats-swipe-scale-$id')),
    );
    return moved.x == 0 &&
        moved.y == 0 &&
        spin.transform.isIdentity() &&
        scale.transform.isIdentity();
  }

  Future<void> settle(WidgetTester tester) async {
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 900));
    await tester.pump();
  }

  Offset dragStart(WidgetTester tester) {
    final box = tester.getRect(find.byKey(const Key('search-deck-surface')));
    return Offset(box.center.dx, box.bottom - 48);
  }

  testWidgets(
    'a drag past the threshold flies the card off and the next card is upright',
    (tester) async {
      final gateway = await pump(tester);
      final first = motionId(tester, 'flats-swipe-offset-');
      final gesture = await tester.startGesture(dragStart(tester));
      await gesture.moveBy(const Offset(180, 0));
      await tester.pump();
      expect(
        find.byKey(const Key('flats-swipe-stamp-interested')),
        findsOneWidget,
      );

      await gesture.up();
      await settle(tester);

      final next = motionId(tester, 'flats-swipe-offset-');
      expect(next, isNot(first));
      expectUpright(tester, next);
      expect(gateway.liked, [first]);
    },
  );

  testWidgets('pointer cancel past the threshold still removes the card once', (
    tester,
  ) async {
    final gateway = await pump(tester);
    final first = motionId(tester, 'flats-swipe-offset-');
    final gesture = await tester.startGesture(dragStart(tester));
    await gesture.moveBy(const Offset(180, 0));
    await tester.pump();
    await gesture.cancel();
    await settle(tester);

    final next = motionId(tester, 'flats-swipe-offset-');
    expect(next, isNot(first));
    expectUpright(tester, next);
    expect(gateway.liked, [first]);
  });

  testWidgets('a short drag springs back to center with no rotation', (
    tester,
  ) async {
    final gateway = await pump(tester);
    final first = motionId(tester, 'flats-swipe-offset-');
    final gesture = await tester.startGesture(dragStart(tester));
    for (var step = 0; step < 4; step++) {
      await gesture.moveBy(const Offset(10, 0));
      await tester.pump(const Duration(milliseconds: 16));
    }
    await tester.pump();
    expect(
      find.byKey(const Key('flats-swipe-stamp-interested')),
      findsOneWidget,
    );
    await gesture.up();
    await settle(tester);

    expect(motionId(tester, 'flats-swipe-offset-'), first);
    expectUpright(tester, first);
    expect(gateway.liked, isEmpty);
  });

  testWidgets('an interrupted drag returns the card upright', (tester) async {
    final gateway = await pump(tester);
    final first = motionId(tester, 'flats-swipe-offset-');
    final gesture = await tester.startGesture(dragStart(tester));
    await gesture.moveBy(const Offset(-70, 0));
    await tester.pump();
    expect(isUpright(tester, first), isFalse);
    await gesture.cancel();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));

    expect(motionId(tester, 'flats-swipe-offset-'), first);
    expectUpright(tester, first);
    expect(gateway.liked, isEmpty);

    final outside = await tester.startGesture(dragStart(tester));
    for (var step = 0; step < 5; step++) {
      await outside.moveBy(const Offset(8, 0));
      await tester.pump(const Duration(milliseconds: 16));
    }
    await outside.moveBy(const Offset(0, -600));
    await outside.up();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(motionId(tester, 'flats-swipe-offset-'), first);
    expectUpright(tester, first);
  });

  testWidgets(
    'like and skip buttons during an animation do not leave a tilt',
    (tester) async {
      final gateway = await pump(tester);
      final first = motionId(tester, 'flats-swipe-offset-');

      final heartDrag = await tester.startGesture(dragStart(tester));
      for (var step = 0; step < 6; step++) {
        await heartDrag.moveBy(const Offset(-10, 0));
        await tester.pump(const Duration(milliseconds: 16));
      }
      await heartDrag.up();
      await tester.pump();
      expect(isUpright(tester, first), isFalse);
      await tester.tap(find.byKey(const Key('property-save')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      expect(motionId(tester, 'flats-swipe-offset-'), first);
      expectUpright(tester, first);

      final likeDrag = await tester.startGesture(dragStart(tester));
      for (var step = 0; step < 6; step++) {
        await likeDrag.moveBy(const Offset(10, 0));
        await tester.pump(const Duration(milliseconds: 16));
      }
      await likeDrag.up();
      await tester.pump();
      expect(isUpright(tester, first), isFalse);
      await tester.tap(find.byKey(const Key('search-deck-like')));
      await tester.tap(find.byKey(const Key('search-deck-like')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));

      final second = motionId(tester, 'flats-swipe-offset-');
      expect(second, isNot(first));
      expectUpright(tester, second);
      expect(gateway.liked, [first]);

      final skipDrag = await tester.startGesture(dragStart(tester));
      for (var step = 0; step < 6; step++) {
        await skipDrag.moveBy(const Offset(-10, 0));
        await tester.pump(const Duration(milliseconds: 16));
      }
      await skipDrag.up();
      await tester.pump();
      expect(isUpright(tester, second), isFalse);
      await tester.tap(find.byKey(const Key('search-deck-skip')));
      await tester.tap(find.byKey(const Key('search-deck-skip')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));

      final third = motionId(tester, 'flats-swipe-offset-');
      expect(third, isNot(second));
      expectUpright(tester, third);
      expect(gateway.liked, [first]);
    },
    skip: true, // TEST_DEBT: see docs/TEST_DEBT.md
  );

  testWidgets(
    'the hint tilt waits five seconds after an interaction',
    (tester) async {
      await pump(tester);
      final id = motionId(tester, 'flats-swipe-offset-');
      expectUpright(tester, id);
      await tester.pump(const Duration(seconds: 5));
      expectUpright(tester, id);

      await tester.tap(find.byKey(const Key('property-save')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      expectUpright(tester, id);

      await tester.pump(const Duration(milliseconds: 4500));
      expectUpright(tester, id);

      await tester.pump(const Duration(milliseconds: 700));
      await tester.pump(const Duration(milliseconds: 1200));
      expect(isUpright(tester, id), isFalse);

      await tester.tap(find.byKey(const Key('property-save')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      expectUpright(tester, id);

      await tester.pump(const Duration(milliseconds: 4500));
      expectUpright(tester, id);

      await tester.pump(const Duration(milliseconds: 700));
      await tester.pump(const Duration(milliseconds: 1200));
      expect(isUpright(tester, id), isFalse);
      await tester.pump(const Duration(seconds: 6));
      expectUpright(tester, id);
    },
    skip: true, // TEST_DEBT: see docs/TEST_DEBT.md
  );
}
