import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:homizi/core/storage/storage_key.dart';
import 'package:homizi/core/theme/homizi_theme.dart';
import 'package:homizi/features/discovery/discovery_controller.dart';
import 'package:homizi/features/discovery/domain/contact_gate.dart';
import 'package:homizi/features/discovery/domain/discovery_state.dart';
import 'package:homizi/features/likes/liked_you.dart';
import 'package:homizi/features/likes/seen_match_banner.dart';
import 'package:homizi/features/likes/social_graph_controller.dart';
import 'package:homizi/features/likes/social_snapshot.dart';
import 'package:homizi/features/likes/tenant_likes_screen.dart';
import 'package:homizi/features/roommates/finder/finder_controller.dart';
import 'package:homizi/features/session/session_controller.dart';
import 'package:homizi/features/session/session_state.dart';

const _userA = 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa';
const _userB = 'bbbbbbbb-bbbb-4bbb-8bbb-bbbbbbbbbbbb';
const _other = 'cccccccc-cccc-4ccc-8ccc-cccccccccccc';
const _matchA = '11111111-1111-4111-8111-111111111111';
const _matchB = '22222222-2222-4222-8222-222222222222';

const _oneBanner = '1 of them liked you back. Start chatting.';
const _twoBanner = '2 of them liked you back. Start chatting.';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(SeenMatchBannerStore.debugReset);

  test('seen match ids stay on that user\'s device key', () async {
    final disk = <String, String>{};
    void useDisk() {
      SeenMatchBannerStore.readKey = (key) async => disk[key];
      SeenMatchBannerStore.writeKey = (key, value) async {
        disk[key] = value;
        return true;
      };
    }

    useDisk();
    expect(isUserScopedKey(SeenMatchBannerStore.keyFor(_userA)), isFalse);
    expect(
      SeenMatchBannerStore.keyFor(_userA),
      isNot(SeenMatchBannerStore.keyFor(_userB)),
    );

    SeenMatchBannerStore.remember(_userA, const [_matchA]);
    await SeenMatchBannerStore.persist(_userA);
    expect(disk.keys, [SeenMatchBannerStore.keyFor(_userA)]);

    SeenMatchBannerStore.debugReset();
    useDisk();
    expect(await SeenMatchBannerStore.read(_userA), {_matchA});
    expect(await SeenMatchBannerStore.read(_userB), isEmpty);

    SeenMatchBannerStore.remember(_userA, const [_matchB]);
    await SeenMatchBannerStore.persist(_userA);
    SeenMatchBannerStore.remember(_userB, const [_matchB]);
    await SeenMatchBannerStore.persist(_userB);

    SeenMatchBannerStore.debugReset();
    useDisk();
    expect(await SeenMatchBannerStore.read(_userA), {_matchA, _matchB});
    expect(await SeenMatchBannerStore.read(_userB), {_matchB});
  });

  test('a web reload reads the banner back from localStorage', () async {
    SeenMatchBannerStore.remember(_userA, const [_matchA]);
    await SeenMatchBannerStore.persist(_userA);
    // A full page reload drops the in-memory copy and reads storage again.
    SeenMatchBannerStore.debugReset();
    expect(await SeenMatchBannerStore.read(_userA), {_matchA});
  }, skip: !kIsWeb);

  testWidgets('banner is visible for an unseen mutual match', (tester) async {
    await _open(tester, userId: _userA);
    expect(find.text(_oneBanner), findsOneWidget);
    expect(find.byKey(const Key('likes-match-banner')), findsOneWidget);
    await _finish(tester);
  });

  testWidgets('banner disappears immediately when tapped', (tester) async {
    await _open(tester, userId: _userA);
    expect(find.text(_oneBanner), findsOneWidget);

    await tester.tap(find.byKey(const Key('likes-match-banner')));
    await tester.pump();

    expect(find.text(_oneBanner), findsNothing);
    expect(find.byKey(const Key('tenant-match-list')), findsOneWidget);

    await tester.tap(find.byKey(const Key('likes-tab-liked')));
    await tester.pump();

    expect(find.text(_oneBanner), findsNothing);
    expect(find.byKey(const Key('tenant-liked-list')), findsOneWidget);
    await _finish(tester);
  });

  testWidgets('banner disappears when Matches is opened', (tester) async {
    await _open(tester, userId: _userA);
    expect(find.text(_oneBanner), findsOneWidget);

    await tester.tap(find.byKey(const Key('likes-tab-matches')));
    await tester.pump();
    expect(find.text(_oneBanner), findsNothing);

    await tester.tap(find.byKey(const Key('likes-tab-liked')));
    await tester.pump();
    expect(find.text(_oneBanner), findsNothing);
    await _finish(tester);
  });

  testWidgets('a seen banner stays gone, and a new match brings it back', (
    tester,
  ) async {
    final container = await _open(tester, userId: _userA);
    expect(find.text(_oneBanner), findsOneWidget);

    await _leave(tester, container);
    await _show(tester, container);
    expect(find.text(_oneBanner), findsNothing);
    expect(find.text(_twoBanner), findsNothing);

    container.read(_matchIdsProvider.notifier).set(const [_matchA, _matchB]);
    await tester.pump();

    expect(find.text(_oneBanner), findsOneWidget);
    expect(find.text(_twoBanner), findsNothing);
    await _finish(tester);
  });

  testWidgets('another account still sees the banner', (tester) async {
    final first = await _open(tester, userId: _userA);
    expect(find.text(_oneBanner), findsOneWidget);
    await _leave(tester, first);

    await _open(tester, userId: _userB);
    expect(find.text(_oneBanner), findsOneWidget);
    await _finish(tester);
  });

  testWidgets('the live Matches list uses the same banner', (tester) async {
    await _open(tester, userId: _userA, graph: _LiveGraph.new);
    expect(find.text(_oneBanner), findsOneWidget);

    await tester.tap(find.byKey(const Key('likes-tab-matches')));
    await tester.pump();
    await tester.tap(find.byKey(const Key('likes-tab-liked')));
    await tester.pump();

    expect(find.text(_oneBanner), findsNothing);
    await _finish(tester);
  });
}

final _matchIdsProvider = NotifierProvider<_MatchIds, List<String>>(
  _MatchIds.new,
);

class _MatchIds extends Notifier<List<String>> {
  @override
  List<String> build() => const [_matchA];

  void set(List<String> ids) => state = ids;
}

class _Session extends SessionController {
  _Session(this.userId);

  final String userId;

  @override
  SessionState build() {
    return SessionState(
      phase: SessionPhase.ready,
      userId: userId,
      contact: 'qa@homizi.in',
      role: AccountRole.tenant,
      homiziWire: 'tenant',
    );
  }
}

class _Matches extends DiscoveryController {
  @override
  DiscoveryState build() {
    final ids = ref.watch(_matchIdsProvider);
    return DiscoveryState(
      matches: [
        for (final id in ids)
          MatchSummary(
            matchId: id,
            otherUserId: _other,
            otherDisplayName: 'Asha',
            contact: const ContactGate.hidden('no_match'),
          ),
      ],
    );
  }

  @override
  Future<void> refresh() async {}
}

class _EmptyGraph extends SocialGraphController {
  @override
  Future<SocialSnapshot> build() async => SocialSnapshot.empty;
}

class _LiveGraph extends SocialGraphController {
  @override
  Future<SocialSnapshot> build() async {
    return const SocialSnapshot(
      selfId: _userA,
      live: true,
      people: {_other: SocialPerson(id: _other, name: 'Asha', city: '')},
      activeMatchIds: {_other: _matchA},
    );
  }
}

Future<ProviderContainer> _open(
  WidgetTester tester, {
  required String userId,
  SocialGraphController Function()? graph,
}) async {
  final container = ProviderContainer(
    overrides: [
      sessionProvider.overrideWith(() => _Session(userId)),
      discoveryProvider.overrideWith(_Matches.new),
      socialGraphProvider.overrideWith(graph ?? _EmptyGraph.new),
      likedYouProvider.overrideWith((ref) async => const <LikedYou>[]),
      finderSourceProvider.overrideWithValue(EmptyFinderSource()),
    ],
  );
  addTearDown(container.dispose);
  await _show(tester, container);
  return container;
}

Future<void> _show(WidgetTester tester, ProviderContainer container) async {
  await tester.pumpWidget(
    UncontrolledProviderScope(
      container: container,
      child: MaterialApp(
        theme: HomiziTheme.light(),
        home: const TenantLikesScreen(),
      ),
    ),
  );
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 50));
}

/// Lets the match-fit batch timer finish. A pending zero-length timer fails
/// the test after the tree is disposed.
Future<void> _finish(WidgetTester tester) async {
  await tester.pump(const Duration(seconds: 1));
  await tester.pumpWidget(const SizedBox.shrink());
  await tester.pump(const Duration(seconds: 1));
}

Future<void> _leave(WidgetTester tester, ProviderContainer container) async {
  await tester.pumpWidget(
    UncontrolledProviderScope(
      container: container,
      child: const MaterialApp(home: SizedBox(key: Key('left-likes'))),
    ),
  );
  await tester.pump();
}
