import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:homizi/core/backend/registration_repository.dart';
import 'package:homizi/core/ids/uuid_id.dart';
import 'package:homizi/core/routing/route_paths.dart';
import 'package:homizi/core/theme/homizi_theme.dart';
import 'package:homizi/features/discovery/discovery_controller.dart';
import 'package:homizi/features/discovery/domain/discovery_state.dart';
import 'package:homizi/features/discovery/domain/listing.dart';
import 'package:homizi/features/fit/fit_client.dart';
import 'package:homizi/features/fit/fit_providers.dart';
import 'package:homizi/features/fit/fit_result.dart';
import 'package:homizi/features/likes/like_repository.dart';
import 'package:homizi/features/profile_create/own_verification.dart';
import 'package:homizi/features/roommates/domain/roommate_seeker.dart';
import 'package:homizi/features/roommates/domain/roommate_traits.dart';
import 'package:homizi/features/roommates/finder/finder_controller.dart';
import 'package:homizi/features/roommates/finder/finder_models.dart';
import 'package:homizi/features/roommates/finder/roommate_ask.dart';
import 'package:homizi/features/roommates/finder/roommate_finder_screen.dart';
import 'package:homizi/features/roommates/finder/roommate_routes.dart';
import 'package:homizi/features/roommates/finder/roommate_swipe_deck.dart';
import 'package:homizi/features/roommates/finder/shared_home_seekers.dart';
import 'package:homizi/features/roommates/finder/viewer_roommate_answers.dart';
import 'package:homizi/features/roommates/roommate_gateway.dart';
import 'package:homizi/features/roommates/roommate_providers.dart';
import 'package:homizi/features/session/session_controller.dart';
import 'package:homizi/features/session/session_state.dart';

const _viewer = '11111111-1111-4111-8111-111111111111';
const _hostId = '22222222-2222-4222-8222-222222222222';
const _riyaId = '33333333-3333-4333-8333-333333333333';
const _aaravId = '44444444-4444-4444-8444-444444444444';
const _nidhiId = '55555555-5555-4555-8555-555555555555';

void main() {
  group('bug 1: the deck must hold everyone the list returns', () {
    test('a shared-home person is keyed by the real account id', () {
      final people = seekersFromSharedHomes([_home(_hostId, 'Karan Trivedi')]);
      expect(people, hasLength(1));
      expect(people.single.id, _hostId);
      expect(isUuid(people.single.id), isTrue);
    });

    testWidgets(
      'shared-home people arriving first do not stop the real list loading',
      (tester) async {
        await tester.binding.setSurfaceSize(const Size(390, 844));
        addTearDown(() => tester.binding.setSurfaceSize(null));
        final source = _CountingSource([
          _person(_riyaId, 'Riya Desai'),
          _person(_aaravId, 'Aarav Shah'),
          _person(_nidhiId, 'Nidhi Bhatt'),
        ]);
        final container = ProviderContainer(
          overrides: _overrides(source: source),
        );
        addTearDown(container.dispose);

        // The Roommate tab is opened. The finder is built and, before the
        // screen asks for the list, the homes feed lands with one sharer.
        container.read(finderProvider);
        (container.read(discoveryProvider.notifier) as _FakeDiscovery)
            .showHomes([_home(_hostId, 'Karan Trivedi')]);
        expect(container.read(finderProvider).people.map((p) => p.name), [
          'Karan Trivedi',
        ]);
        expect(container.read(finderProvider).seekersLoaded, isFalse);

        await tester.pumpWidget(
          UncontrolledProviderScope(
            container: container,
            child: MaterialApp(
              theme: HomiziTheme.light(),
              home: const RoommateFinderScreen(),
            ),
          ),
        );
        await _settle(tester);

        expect(source.calls, 1);
        final snapshot = container.read(finderProvider);
        expect(snapshot.seekersLoaded, isTrue);
        expect(
          snapshot.people.map((p) => p.name),
          containsAll(['Riya Desai', 'Aarav Shah', 'Nidhi Bhatt']),
        );
        expect(snapshot.deck, hasLength(4));
      },
    );

    test('ensureLoaded loads once and then stays quiet', () async {
      final source = _CountingSource([_person(_riyaId, 'Riya Desai')]);
      final container = ProviderContainer(
        overrides: _overrides(source: source),
      );
      addTearDown(container.dispose);
      final controller = container.read(finderProvider.notifier);
      await controller.ensureLoaded();
      await controller.ensureLoaded();
      expect(source.calls, 1);
      expect(container.read(finderProvider).seekersLoaded, isTrue);
    });

    test('a failed load is tried again next time', () async {
      final source = _CountingSource(const [], fail: true);
      final container = ProviderContainer(
        overrides: _overrides(source: source),
      );
      addTearDown(container.dispose);
      final controller = container.read(finderProvider.notifier);
      await controller.ensureLoaded();
      expect(container.read(finderProvider).seekersLoaded, isFalse);
      await controller.ensureLoaded();
      expect(source.calls, 2);
    });
  });

  group('bug 2: Interested after a Skip saves a like', () {
    test('a like for a shared-home person reaches the server', () async {
      final calls = <String>[];
      final repo = LikeRepository(
        viewerId: _viewer,
        call: (name, params) async {
          calls.add('$name $params');
          return {'ok': true, 'matched': false};
        },
      );
      final person = seekersFromSharedHomes([
        _home(_hostId, 'Karan Trivedi'),
      ]).single;
      final result = await repo.likeUser(person.id);
      expect(result.ok, isTrue);
      expect(calls.first, startsWith('create_interest'));
      expect(calls.first, contains(_hostId));
    });

    testWidgets('Skip then Interested records a pass and then a like', (
      tester,
    ) async {
      await tester.binding.setSurfaceSize(const Size(390, 844));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      final gateway = _RecordingGateway();
      final source = _CountingSource([
        _person(_nidhiId, 'Nidhi Bhatt', score: 90),
        _person(_aaravId, 'Aarav Shah', score: 80),
      ]);
      await _pumpFinder(tester, gateway: gateway, source: source);

      expect(find.text('Nidhi Bhatt'), findsWidgets);
      await tester.tap(find.byKey(const Key('roommate-skip')).hitTestable());
      await _settle(tester);
      await tester.tap(
        find.byKey(const Key('roommate-interested')).hitTestable().first,
      );
      await _settle(tester);

      expect(gateway.log, ['pass $_nidhiId', 'like $_aaravId']);
    });

    testWidgets('a failed Skip does not lock the deck', (tester) async {
      await tester.binding.setSurfaceSize(const Size(390, 844));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      final liked = <String>[];
      var attempts = 0;
      final people = [
        _person(_nidhiId, 'Nidhi Bhatt'),
        _person(_aaravId, 'Aarav Shah'),
      ];
      await tester.pumpWidget(
        ProviderScope(
          overrides: [fitClientProvider.overrideWithValue(const _NoFits())],
          child: MaterialApp(
            theme: HomiziTheme.light(),
            home: Scaffold(
              body: RoommateSwipeDeck(
                people: people,
                requirements: FinderRequirements.initial,
                ask: RoommateAsk.starter,
                requirementsSaved: false,
                noPeople: false,
                onSkip: (person) async {
                  attempts++;
                  throw StateError('network dropped');
                },
                onLater: (person) async {},
                onInterested: (person) async => liked.add(person.id),
                onOpen: (person) {},
                onReview: () {},
                onPreferences: () {},
              ),
            ),
          ),
        ),
      );
      await _settle(tester);
      await tester.tap(find.byKey(const Key('roommate-skip')).hitTestable());
      await _settle(tester);
      expect(tester.takeException(), isA<StateError>());
      expect(attempts, 1);

      await tester.tap(
        find.byKey(const Key('roommate-interested')).hitTestable().first,
      );
      await _settle(tester);
      expect(liked, [_nidhiId]);
    });
  });

  group('bug 3: no zero budget goes to save_registration_answer', () {
    test('a budget of 0 is not an answer', () {
      final fields = RegistrationRepository.tenantMirrorAnswers(
        city: 'Ahmedabad',
        budgetMin: 0,
        budgetMax: 0,
      );
      expect(fields.containsKey('budget_min'), isFalse);
      expect(fields.containsKey('budget_max'), isFalse);
      expect(fields['search_city'], 'Ahmedabad');
    });

    test('a real budget is still sent', () {
      final fields = RegistrationRepository.tenantMirrorAnswers(
        budgetMin: 9000,
        budgetMax: 15000,
      );
      expect(fields['budget_min'], 9000);
      expect(fields['budget_max'], 15000);
    });

    test('nothing real to send means no request at all', () {
      expect(
        RegistrationRepository.tenantMirrorAnswers(budgetMin: 0, budgetMax: 0),
        isEmpty,
      );
    });
  });
}

List<Override> _overrides({
  required FinderSource source,
  RoommateGateway? gateway,
}) {
  return [
    sessionProvider.overrideWith(_SignedIn.new),
    discoveryProvider.overrideWith(_FakeDiscovery.new),
    finderSourceProvider.overrideWithValue(source),
    ownVerificationProvider.overrideWith(VerifiedSession.new),
    fitClientProvider.overrideWithValue(const _NoFits()),
    if (gateway != null) roommateGatewayProvider.overrideWithValue(gateway),
    viewerRoommateAnswersLoaderProvider.overrideWith(
      (ref) =>
          () async => const ViewerRoommateAnswers(
            ready: true,
            userId: _viewer,
            city: 'Ahmedabad',
            traits: RoommateTraits(city: 'Ahmedabad'),
          ),
    ),
  ];
}

Future<void> _pumpFinder(
  WidgetTester tester, {
  required RoommateGateway gateway,
  required FinderSource source,
}) async {
  final router = GoRouter(
    initialLocation: RoutePaths.roommate,
    routes: [
      GoRoute(
        path: RoutePaths.roommate,
        builder: (context, state) => const RoommateFinderScreen(),
      ),
      ...roommateFinderRoutes(),
    ],
  );
  addTearDown(router.dispose);
  await tester.pumpWidget(
    ProviderScope(
      overrides: _overrides(source: source, gateway: gateway),
      child: MaterialApp.router(
        theme: HomiziTheme.light(),
        routerConfig: router,
      ),
    ),
  );
  await _settle(tester);
}

Future<void> _settle(WidgetTester tester) async {
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 1300));
}

Listing _home(String hostId, String hostName) {
  return Listing(
    id: 'lst-$hostId',
    hostUserId: hostId,
    title: 'Room in a shared flat',
    city: 'Ahmedabad',
    locality: 'Satellite',
    rentInr: 14000,
    depositInr: 0,
    furnishing: 'furnished',
    propertyType: 'shared_room',
    hostDisplayName: hostName,
    amenities: const [],
    summary: '',
    hostKind: 'Flatmate',
  );
}

FinderPerson _person(String id, String name, {int score = 0}) {
  return FinderPerson(
    seeker: RoommateSeeker(
      id: id,
      name: name,
      age: 27,
      profession: 'Working',
      score: score,
      traits: const RoommateTraits(
        city: 'Ahmedabad',
        budgetMinInr: 9000,
        budgetMaxInr: 15000,
      ),
    ),
    group: 'Working Professional',
    field: 'Working',
    drinking: '',
    lookingFor: 'roommate',
    education: '',
    hometown: '',
    about: name,
    gallery: const [],
  );
}

class _FakeDiscovery extends DiscoveryController {
  @override
  DiscoveryState build() => const DiscoveryState();

  void showHomes(List<Listing> homes) {
    state = DiscoveryState(listings: homes);
  }
}

class _CountingSource implements FinderSource {
  _CountingSource(this.people, {this.fail = false});

  final List<FinderPerson> people;
  final bool fail;
  var calls = 0;

  @override
  Future<List<FinderPerson>> load() async {
    calls++;
    if (fail) {
      throw StateError('offline');
    }
    return people;
  }
}

class _RecordingGateway implements RoommateGateway {
  final log = <String>[];

  @override
  Future<String> like(RoommateSeeker seeker) async {
    log.add('like ${seeker.id}');
    return 'Interest sent';
  }

  @override
  Future<String> pass(RoommateSeeker seeker) async {
    log.add('pass ${seeker.id}');
    return 'Passed';
  }

  @override
  Future<List<RoommateSeeker>> load(RoommateQuery query) async => const [];

  @override
  Future<RoommateScore> breakdown(RoommateSeeker seeker) {
    throw UnimplementedError();
  }

  @override
  Future<List<RoommateSeeker>> mutual() async => const [];

  @override
  Future<RoommateSeeker?> byId(String id) async => null;
}

class _SignedIn extends SessionController {
  @override
  SessionState build() {
    return const SessionState(
      phase: SessionPhase.ready,
      userId: _viewer,
      contact: 'qa@homizi.in',
      role: AccountRole.tenant,
      homiziWire: 'roommate',
    );
  }
}

class _NoFits implements FitClient {
  const _NoFits();

  @override
  Future<Map<String, FitResult>> flatFit(List<String> listingIds) async =>
      const {};

  @override
  Future<Map<String, FitResult>> flatmateFit(List<String> userIds) async =>
      const {};

  @override
  Future<List<LearnedWeight>> learnedWeights() async => const [];

  @override
  Future<void> resetLearnedWeights() async {}
}
