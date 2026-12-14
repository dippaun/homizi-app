import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:homizi/core/theme/homizi_theme.dart';
import 'package:homizi/features/notifications/domain/inbox_notice.dart';
import 'package:homizi/features/notifications/domain/notification_preferences.dart';
import 'package:homizi/features/notifications/notice_done_screen.dart';
import 'package:homizi/features/notifications/notification_gateway.dart';
import 'package:homizi/features/notifications/notification_providers.dart';
import 'package:homizi/features/notifications/notifications_screen.dart';

import 'hom68_capture.dart';

class _LoopNotices implements NotificationGateway {
  final _items = [
    InboxNotice(
      id: 'n-expired',
      type: 'listing_expired',
      propertyId: '39000000-0000-4000-8000-000000000001',
      createdAt: DateTime.utc(2026, 12, 14, 4, 5),
    ),
    InboxNotice(
      id: 'n-reminder',
      type: 'match_reminder',
      matchId: '6b1e2c3d-4f5a-4b6c-8d7e-9f0a1b2c3d4e',
      createdAt: DateTime.utc(2026, 12, 14, 3, 5),
    ),
    InboxNotice(
      id: 'n-digest',
      type: 'saved_search_digest',
      savedSearchId: '3f2b8c1a-4d5e-4f60-8a71-9b0c1d2e3f40',
      createdAt: DateTime.utc(2026, 12, 14, 2, 5),
    ),
  ];

  @override
  Future<InboxSnapshot> load({List<String> demoMatchIds = const []}) async =>
      InboxSnapshot(items: _items);

  @override
  Future<InboxSnapshot> markRead(String id) async =>
      InboxSnapshot(items: _items);

  @override
  Future<InboxSnapshot> markAllRead() async => InboxSnapshot(items: _items);

  @override
  Future<InboxSnapshot> dismiss(String id) async =>
      InboxSnapshot(items: _items);

  @override
  Future<NotificationPreferences> loadPreferences() async =>
      const NotificationPreferences();

  @override
  Future<NotificationPreferences> savePreferences(
    NotificationPreferences prefs,
  ) async => prefs;
}

void main() {
  testWidgets('loop notices at 390x844', (tester) async {
    final dir = hom68ShotDir();
    if (dir == null) {
      return;
    }
    await tester.runAsync(loadHom68Fonts);
    sizeHom68Phone(tester);
    final router = GoRouter(
      routes: [
        GoRoute(
          path: '/',
          builder: (context, state) => const NotificationsScreen(),
        ),
      ],
    );
    addTearDown(router.dispose);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          notificationGatewayProvider.overrideWithValue(_LoopNotices()),
        ],
        child: RepaintBoundary(
          key: const Key('hom68-shot'),
          child: MaterialApp.router(
            debugShowCheckedModeBanner: false,
            theme: HomiziTheme.light(),
            routerConfig: router,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.drag(find.byType(Scrollable).first, const Offset(0, -520));
    await tester.pumpAndSettle();
    await shootHom68(tester, dir, 'p3-01-notices-renew-extend');
  });

  for (final (name, title, detail, icon) in const [
    (
      'p3-02-renewed',
      'Your listing is live again',
      'It stays in the feed for 30 more days.',
      Icons.home_work_rounded,
    ),
    (
      'p3-03-extended',
      'Match extended by 3 days',
      'Say hello before it closes. A match can be extended once.',
      Icons.timer_rounded,
    ),
  ]) {
    testWidgets('confirmation $name at 390x844', (tester) async {
      final dir = hom68ShotDir();
      if (dir == null) {
        return;
      }
      await tester.runAsync(loadHom68Fonts);
      sizeHom68Phone(tester);
      await tester.pumpWidget(
        RepaintBoundary(
          key: const Key('hom68-shot'),
          child: MaterialApp(
            debugShowCheckedModeBanner: false,
            theme: HomiziTheme.light(),
            home: NoticeDoneScreen(title: title, detail: detail, icon: icon),
          ),
        ),
      );
      await tester.pumpAndSettle();
      await shootHom68(tester, dir, name);
    });
  }
}
