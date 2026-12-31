import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:homizi/features/notifications/demo_notification_gateway.dart';
import 'package:homizi/features/notifications/domain/inbox_notice.dart';
import 'package:homizi/features/notifications/notification_gateway.dart';
import 'package:homizi/features/notifications/notification_providers.dart';
import 'package:homizi/features/notifications/notifications_screen.dart';
import 'package:homizi/ui/kit/homizi_reveal.dart';
import 'package:homizi/ui/kit/homizi_skeleton.dart';

const _skeletons = <String, Widget>{
  'row-list-skeleton': RowListSkeleton(),
  'listing-list-skeleton': ListingListSkeleton(),
  'listing-detail-skeleton': ListingDetailSkeleton(),
  'deck-skeleton': DeckSkeleton(),
  'profile-skeleton': ProfileSkeleton(),
  'stats-skeleton': StatsSkeleton(),
  'chat-skeleton': ChatSkeleton(),
  'form-skeleton': FormSkeleton(),
};

void main() {
  for (final MapEntry(:key, :value) in _skeletons.entries) {
    testWidgets('$key fits a small phone and sits inside a list', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(320, 480);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);

      await tester.pumpWidget(MaterialApp(home: Scaffold(body: value)));
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.byKey(Key(key)), findsOneWidget);
      expect(tester.takeException(), isNull);

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(body: ListView(children: [value])),
        ),
      );
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.byKey(Key(key)), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('chat bones sit on both sides', (tester) async {
    await tester.pumpWidget(
      const MaterialApp(home: Scaffold(body: ChatSkeleton())),
    );
    final bones = find.byType(SkeletonBox);
    expect(
      tester.getTopLeft(bones.at(0)).dx,
      lessThan(tester.getTopLeft(bones.at(1)).dx),
    );
  });

  testWidgets('loaded content rises in once and settles', (tester) async {
    await tester.pumpWidget(
      const MaterialApp(home: HomiziReveal(child: Text('Rooms'))),
    );
    final start = tester.getTopLeft(find.text('Rooms')).dy;
    await tester.pumpAndSettle();
    expect(tester.getTopLeft(find.text('Rooms')).dy, lessThan(start));
    expect(tester.widget<Opacity>(find.byType(Opacity)).opacity, 1);
  });

  testWidgets('reduced motion shows loaded content at once', (tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: MediaQuery(
          data: MediaQueryData(disableAnimations: true),
          child: HomiziReveal(child: Text('Rooms')),
        ),
      ),
    );
    expect(tester.widget<Opacity>(find.byType(Opacity)).opacity, 1);
  });

  testWidgets('a swiped alert leaves at once and returns if the save fails', (
    tester,
  ) async {
    final gateway = _SlowGateway()
      ..seedRow({
        'id': 'notice-1',
        'type': 'message',
        'payload_minimal': <String, Object?>{},
        'created_at': '2026-10-11T12:00:00Z',
      });
    await tester.pumpWidget(
      ProviderScope(
        overrides: [notificationGatewayProvider.overrideWith((ref) => gateway)],
        child: const MaterialApp(home: NotificationsScreen()),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    final alert = find.byKey(const ValueKey('notice-1'));
    expect(alert, findsOneWidget);

    await tester.fling(alert, const Offset(-600, 0), 2000);
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    await tester.pump(const Duration(seconds: 1));
    expect(gateway.saving, isNotNull);
    expect(alert, findsNothing);
    expect(tester.takeException(), isNull);

    gateway.saving!.completeError(const InboxFailure('Could not save.'));
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    expect(alert, findsOneWidget);
  });
}

/// Dismiss waits until the test answers.
class _SlowGateway extends DemoNotificationGateway {
  Completer<InboxSnapshot>? saving;

  @override
  Future<InboxSnapshot> dismiss(String id) {
    final next = Completer<InboxSnapshot>();
    saving = next;
    return next.future;
  }
}
