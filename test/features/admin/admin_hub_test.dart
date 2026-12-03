import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:homizi/core/config/app_config.dart';
import 'package:homizi/core/config/app_config_provider.dart';
import 'package:homizi/core/routing/route_paths.dart';
import 'package:homizi/core/theme/homizi_theme.dart';
import 'package:homizi/features/admin/admin_access.dart';
import 'package:homizi/features/admin/admin_overview.dart';
import 'package:homizi/features/admin/admin_post_screen.dart';
import 'package:homizi/features/admin/admin_preview.dart';
import 'package:homizi/features/admin/admin_screens.dart';
import 'package:homizi/features/admin/official_posts.dart';
import 'package:homizi/features/session/session_controller.dart';
import 'package:homizi/features/session/session_state.dart';

void main() {
  group('official posts', () {
    test('a title is required and long text is refused', () {
      expect(officialPostError(title: 'Hi', body: ''), isNotNull);
      expect(officialPostError(title: 'Diwali offer', body: ''), isNull);
      expect(
        officialPostError(title: 'Diwali offer', body: 'x' * 1001),
        isNotNull,
      );
    });

    test('pinned posts come first, then the newest', () {
      final posts = sortOfficialPosts([
        OfficialPost(
          id: 'a',
          kind: OfficialPostKind.announcement,
          title: 'Old pinned',
          createdAt: DateTime(2026, 11),
        ),
        OfficialPost(
          id: 'b',
          kind: OfficialPostKind.listing,
          title: 'New unpinned',
          pinned: false,
          createdAt: DateTime(2026, 12),
        ),
        OfficialPost(
          id: 'c',
          kind: OfficialPostKind.roommate,
          title: 'New pinned',
          createdAt: DateTime(2026, 12, 2),
        ),
      ]);
      expect([for (final post in posts) post.id], ['c', 'a', 'b']);
    });

    test('a row from the server reads back', () {
      final post = OfficialPost.fromRow({
        'id': '1',
        'kind': 'roommate',
        'title': ' Roommates wanted in Ahmedabad ',
        'body': 'Satellite and Prahlad Nagar',
        'city': '',
        'pinned': false,
        'created_at': '2026-12-04T05:00:00Z',
      });
      expect(post.kind, OfficialPostKind.roommate);
      expect(post.title, 'Roommates wanted in Ahmedabad');
      expect(post.city, isNull);
      expect(post.pinned, isFalse);
    });

    testWidgets('feeds show the post badged Posted by HOMIZI', (tester) async {
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            officialPostsProvider.overrideWith(
              (ref) async => const [
                OfficialPost(
                  id: '1',
                  kind: OfficialPostKind.announcement,
                  title: 'Zero brokerage week',
                  body: 'Owners in Ahmedabad list free till Sunday.',
                ),
              ],
            ),
          ],
          child: MaterialApp(
            theme: HomiziTheme.light(),
            home: const Scaffold(body: OfficialPostsStrip()),
          ),
        ),
      );
      await tester.pump();
      expect(find.byKey(const Key('official-posts')), findsOneWidget);
      expect(find.text('Posted by HOMIZI'), findsOneWidget);
      expect(find.text('Zero brokerage week'), findsOneWidget);
      expect(find.textContaining('All cities'), findsOneWidget);
    });

    testWidgets('no posts take no space', (tester) async {
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            officialPostsProvider.overrideWith((ref) async => const []),
          ],
          child: const MaterialApp(home: Scaffold(body: OfficialPostsStrip())),
        ),
      );
      await tester.pump();
      expect(find.byKey(const Key('official-posts')), findsNothing);
    });
  });

  testWidgets('members who are not staff get no admin tools', (tester) async {
    final router = _router();
    addTearDown(router.dispose);
    await tester.pumpWidget(_app(router, admin: false));
    await tester.pump();
    await tester.pump();
    expect(find.text('Admin tools are only for staff.'), findsOneWidget);
  });

  testWidgets('admin sees every count and views the app as each role', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1200, 2600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final router = _router();
    addTearDown(router.dispose);
    await tester.pumpWidget(_app(router, admin: true));
    await tester.pump();
    await tester.pump();

    expect(find.byKey(const Key('admin-overview')), findsOneWidget);
    for (final key in AdminOverview.keys) {
      expect(find.byKey(Key('admin-stat-$key')), findsOneWidget, reason: key);
    }
    expect(find.text('Live listings'), findsOneWidget);
    expect(find.text('42'), findsOneWidget);
    for (final role in AdminViewRole.values) {
      expect(find.byKey(Key('admin-view-as-${role.name}')), findsOneWidget);
    }

    final element = tester.element(find.byKey(const Key('admin-overview')));
    final container = ProviderScope.containerOf(element);
    expect(container.read(sessionProvider).homiziWire, 'tenant');

    await tester.tap(find.byKey(const Key('admin-view-as-owner')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.byKey(const Key('home-stub')), findsOneWidget);
    expect(container.read(sessionProvider).homiziWire, 'host');
    expect(container.read(adminPreviewProvider)?.role, AdminViewRole.owner);

    container.read(adminPreviewProvider.notifier).start(AdminViewRole.broker);
    expect(container.read(sessionProvider).homiziWire, 'broker');
    container.read(adminPreviewProvider.notifier).stop();
    expect(container.read(sessionProvider).homiziWire, 'tenant');
    expect(container.read(adminPreviewProvider), isNull);
  });

  testWidgets('admin posts to everyone and lands on the confirmation', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1200, 2600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final gateway = DemoOfficialPostsGateway();
    final router = _router(RoutePaths.adminPost);
    addTearDown(router.dispose);
    await tester.pumpWidget(_app(router, admin: true, gateway: gateway));
    await tester.pump();
    await tester.pump();

    await tester.tap(find.byKey(const Key('admin-post-submit')));
    await tester.pump();
    expect(find.byKey(const Key('admin-post-error')), findsOneWidget);

    await tester.tap(find.byKey(const Key('admin-post-kind-listing')));
    await tester.enterText(
      find.byKey(const Key('admin-post-title')),
      '2 BHK in Satellite, verified by HOMIZI',
    );
    await tester.enterText(
      find.byKey(const Key('admin-post-body')),
      '₹18,000 a month, families welcome.',
    );
    await tester.pump();
    await tester.tap(find.byKey(const Key('admin-post-submit')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));

    expect(find.byKey(const Key('admin-posted-screen')), findsOneWidget);
    expect(find.text('Posted by HOMIZI is live'), findsOneWidget);
    expect(find.text('Posted by HOMIZI'), findsOneWidget);
    final posts = await gateway.list();
    expect(posts.single.kind, OfficialPostKind.listing);
    expect(posts.single.city, isNull);
  });

  testWidgets('before the database update, nothing is posted and it says so', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1200, 2600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final router = _router(RoutePaths.adminPost);
    addTearDown(router.dispose);
    await tester.pumpWidget(
      _app(router, admin: true, gateway: _MissingTable()),
    );
    await tester.pump();
    await tester.pump();
    await tester.enterText(
      find.byKey(const Key('admin-post-title')),
      'Holi safety tips',
    );
    await tester.tap(find.byKey(const Key('admin-post-submit')));
    await tester.pump();
    await tester.pump();
    expect(find.byKey(const Key('admin-post-screen')), findsOneWidget);
    expect(find.textContaining('Nothing was posted'), findsOneWidget);
  });
}

class _MissingTable implements OfficialPostsGateway {
  @override
  Future<List<OfficialPost>> list() async => const [];

  @override
  Future<OfficialPost> create({
    required OfficialPostKind kind,
    required String title,
    required String body,
    String? city,
    bool pinned = true,
  }) async {
    throw const OfficialPostsUnavailable();
  }
}

GoRouter _router([String initial = RoutePaths.adminHome]) {
  return GoRouter(
    initialLocation: initial,
    routes: [
      GoRoute(
        path: RoutePaths.adminHome,
        builder: (context, state) => const AdminHomeScreen(),
      ),
      GoRoute(
        path: RoutePaths.adminPost,
        builder: (context, state) => const AdminPostScreen(),
      ),
      GoRoute(
        path: RoutePaths.adminPosted,
        builder: (context, state) => AdminPostedScreen(
          post: state.extra is OfficialPost
              ? state.extra! as OfficialPost
              : null,
        ),
      ),
      GoRoute(
        path: RoutePaths.home,
        builder: (context, state) =>
            const Scaffold(key: Key('home-stub'), body: Text('Home')),
      ),
    ],
  );
}

Widget _app(
  GoRouter router, {
  required bool admin,
  OfficialPostsGateway? gateway,
}) {
  return ProviderScope(
    overrides: [
      appConfigProvider.overrideWithValue(
        const AppConfig(
          environment: AppEnvironment.dev,
          supabaseUrl: '',
          supabaseAnonKey: '',
          policyVersion: '2026-10-11-draft',
          demoSkipLogin: true,
        ),
      ),
      sessionProvider.overrideWith(_Staff.new),
      adminAccessProvider.overrideWith((ref) async => admin),
      adminOverviewProvider.overrideWith(
        (ref) async => const AdminOverview({
          'people': 120,
          'listings': 42,
          'roommates': 18,
          'requirements': 9,
          'likes': 230,
          'matches': 31,
          'reports': 2,
          'kyc_pending': 5,
          'premium': 7,
          'roles_to_review': 3,
          'official_posts': 1,
        }),
      ),
      if (gateway != null)
        officialPostsGatewayProvider.overrideWithValue(gateway),
    ],
    child: MaterialApp.router(theme: HomiziTheme.light(), routerConfig: router),
  );
}

class _Staff extends SessionController {
  @override
  SessionState build() {
    return const SessionState(
      phase: SessionPhase.ready,
      contact: 'deeppaun123@gmail.com',
      role: AccountRole.tenant,
      homiziWire: 'tenant',
      policyVersion: '2026-10-11-draft',
      userId: '11111111-1111-4111-8111-111111111111',
    );
  }
}
