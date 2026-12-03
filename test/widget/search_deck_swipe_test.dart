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
    expect(find.byKey(const Key('flats-swipe-stamp-interested')), findsNothing);
    expect(find.byKey(const Key('flats-swipe-stamp-skip')), findsNothing);
    expect(find.byKey(const Key('flats-liked-banner')), findsNothing);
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
}
