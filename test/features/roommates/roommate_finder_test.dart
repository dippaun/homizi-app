import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:homizi/core/routing/route_paths.dart';
import 'package:homizi/core/theme/homizi_theme.dart';
import 'package:homizi/features/chat/chat_screen.dart';
import 'package:homizi/features/discovery/domain/discovery_state.dart';
import 'package:homizi/features/fit/fit_client.dart';
import 'package:homizi/features/fit/fit_providers.dart';
import 'package:homizi/features/fit/fit_result.dart';
import 'package:homizi/features/matching/match_engine.dart';
import 'package:homizi/features/matching/match_inputs.dart';
import 'package:homizi/features/profile_create/own_verification.dart';
import 'package:homizi/features/roommates/demo_roommate_gateway.dart';
import 'package:homizi/features/roommates/domain/roommate_seeker.dart';
import 'package:homizi/features/roommates/domain/roommate_traits.dart';
import 'package:homizi/features/roommates/finder/finder_catalog.dart';
import 'package:homizi/features/roommates/finder/finder_controller.dart';
import 'package:homizi/features/roommates/finder/finder_models.dart';
import 'package:homizi/features/roommates/finder/roommate_finder_screen.dart';
import 'package:homizi/features/roommates/finder/roommate_routes.dart';
import 'package:homizi/features/roommates/finder/viewer_roommate_answers.dart';
import 'package:homizi/features/roommates/roommate_providers.dart';
import 'package:homizi/features/roommates/roommate_screen.dart';
import 'package:homizi/features/session/session_controller.dart';
import 'package:homizi/features/session/session_state.dart';

void main() {
  test('roommate percents come from the match engine and are not fixed', () {
    final aditi = finderPeople.firstWhere(
      (person) => person.name == 'Aditi Mehta',
    );
    final rohan = finderPeople.firstWhere(
      (person) => person.name == 'Rohan Verma',
    );
    // Test fixture only. The app itself starts with nothing filled in.
    final viewer = FinderRequirements(
      city: 'Ahmedabad',
      locality: 'Satellite',
      budgetMin: 8000,
      budgetMax: 15000,
      genderPreference: 'any',
      diet: 'veg',
      smoking: 'never',
      drinking: 'occasional',
      petFriendly: true,
      moveIn: DateTime.utc(2026, 11, 20),
      lookingFor: '2BHK',
    );
    final high = scoreFinderPerson(viewer, aditi, saved: true);
    final low = scoreFinderPerson(viewer, rohan, saved: true);
    expect(
      high.percent,
      scoreMatch(
        seeker: seekerFromFinder(viewer),
        subject: matchSubjectFromFinderPerson(aditi),
        computedAt: DateTime.utc(2026, 11, 14),
      ).total,
    );
    expect(low.percent, isNotNull);
    expect(high.percent, isNotNull);
    expect(high.percent!, greaterThan(low.percent!));
    expect(high.percent, isNot(92));
    expect(high.parts.map((part) => part.key), [
      'budget',
      'lifestyle',
      'occupancy',
      'move_in',
    ]);
    expect(high.topReasons, isNotEmpty);

    final men = finderPeople.where(
      (person) => finderPersonMatches(
        person: person,
        filters: const FinderFilters(gender: 'man'),
        city: 'Ahmedabad',
      ),
    );
    expect(men.map((person) => person.name), contains('Karan Shah'));
    expect(men.map((person) => person.name), isNot(contains('Aditi Mehta')));

    final students = finderPeople.where(
      (person) => finderPersonMatches(
        person: person,
        filters: const FinderFilters(groups: {'Student'}),
        city: 'Ahmedabad',
      ),
    );
    expect(students.map((person) => person.name), contains('Mehul Joshi'));
    expect(
      students.map((person) => person.name),
      isNot(contains('Aditi Mehta')),
    );
  });

  test('a mutual like does not reveal contact', () async {
    final gateway = DemoRoommateGateway();
    final aditi = finderPeople.firstWhere(
      (person) => person.name == 'Aditi Mehta',
    );
    final message = await gateway.like(aditi.seeker);
    expect(message, DiscoveryCopy.demoLikeMatched);
    expect(message.contains('@'), isFalse);
    expect(message.contains('+91'), isFalse);
    expect(aditi.about.contains('@'), isFalse);
  });

  testWidgets('finder filters, preview, match, and chat', (tester) async {
    await tester.binding.setSurfaceSize(const Size(390, 844));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    final router = GoRouter(
      initialLocation: RoutePaths.roomie,
      routes: [
        GoRoute(
          path: RoutePaths.roommate,
          builder: (context, state) => const RoommateScreen(),
        ),
        ...roommateFinderRoutes(),
        GoRoute(
          path: '/matches/:matchId/chat',
          builder: (context, state) => ChatScreen(
            matchId: state.pathParameters['matchId'] ?? '',
            otherName: state.uri.queryParameters['name'] ?? 'Match',
          ),
        ),
      ],
    );
    addTearDown(router.dispose);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          sessionProvider.overrideWith(_SignedIn.new),
          finderSourceProvider.overrideWithValue(CatalogFinderSource()),
          ownVerificationProvider.overrideWith(VerifiedSession.new),
          roommateGatewayProvider.overrideWithValue(DemoRoommateGateway()),
          fitClientProvider.overrideWithValue(const _EngineFits(100)),
        ],
        child: MaterialApp.router(
          theme: HomiziTheme.light(),
          routerConfig: router,
        ),
      ),
    );
    await _show(tester);

    expect(router.state.uri.path, RoutePaths.roommate);
    expect(find.byKey(const Key('roommate-screen')), findsOneWidget);
    expect(find.text('Aditi Mehta'), findsWidgets);
    expect(find.text('Aarav Modi'), findsWidgets);
    expect(find.byKey(const Key('roommate-tab-find')), findsNothing);

    final aditi = finderPeople.firstWhere(
      (person) => person.name == 'Aditi Mehta',
    );
    expect(find.byKey(const Key('roommate-percent')), findsNothing);
    expect(find.byKey(Key('roommate-percent-${aditi.id}')), findsWidgets);
    expect(find.text('100%'), findsWidgets);
    // The person's details sit on a frosted glass card over the photo.
    expect(find.byKey(Key('roommate-glass-${aditi.id}')), findsWidgets);

    // Priorities opens the canvas rank page with flatmate factors; its one
    // Back button returns to the deck.
    await tester.tap(find.byKey(const Key('roommate-preferences')));
    await _show(tester);
    expect(router.state.uri.path, RoutePaths.roommatePriorities);
    expect(find.byKey(const Key('roommate-priorities-screen')), findsOneWidget);
    expect(find.byKey(const Key('priority-drag-hint')), findsOneWidget);
    expect(find.byKey(const Key('priority-row-ask-gender')), findsOneWidget);
    await tester.tap(find.byKey(const Key('roommate-wants-back')));
    await _show(tester);
    expect(router.state.uri.path, RoutePaths.roommate);
    await tester.tap(find.byKey(const Key('roommate-filters')));
    await _show(tester);
    expect(find.byKey(const Key('roommate-filters-title')), findsOneWidget);
    Navigator.of(
      tester.element(find.byKey(const Key('roommate-filter-sheet'))),
    ).pop();
    await _show(tester);

    final aditiOpen = find.byKey(Key('roommate-open-${aditi.id}'));
    for (var step = 0; step < 6; step++) {
      if (aditiOpen.hitTestable().evaluate().isNotEmpty) {
        break;
      }
      await tester.tap(find.byKey(const Key('roommate-skip')).hitTestable());
      await _show(tester);
    }
    // Since #229 (bcfc974) a card opens the shared visitor profile page
    // instead of the old roommate preview (and its share sheet).
    await tester.tap(aditiOpen.hitTestable());
    await _show(tester);
    expect(router.state.uri.path, '/roommate/person/${aditi.id}');
    expect(find.byKey(const Key('profile-visitor')), findsOneWidget);
    expect(find.byKey(const Key('profile-message')), findsOneWidget);
    expect(find.byKey(const Key('profile-like')), findsOneWidget);
    expect(find.textContaining('@'), findsNothing);
    expect(find.textContaining('+91'), findsNothing);
    await tester.tap(find.byKey(const Key('profile-back')));
    await _show(tester);
    expect(router.state.uri.path, RoutePaths.roommate);

    // Interested on the deck card: Aditi likes back, so it is a match.
    await tester.tap(
      find.byKey(const Key('roommate-interested')).hitTestable().first,
    );
    await _show(tester);
    expect(find.byKey(const Key('roommate-match')), findsOneWidget);
    expect(find.text('NEW FLATMATE MATCH'), findsOneWidget);
    expect(find.byKey(const Key('roommate-open-chat')), findsOneWidget);
  });

  testWidgets('the deck shows a loading state until people arrive', (
    tester,
  ) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          sessionProvider.overrideWith(_SignedIn.new),
          finderSourceProvider.overrideWithValue(_HangSource()),
        ],
        child: const MaterialApp(home: RoommateFinderScreen()),
      ),
    );
    await tester.pump();
    expect(find.text('Finding roommates for you…'), findsOneWidget);
  });

  test('a saved city typo is the same city, and a blank city is not', () {
    expect(sameRoommateCity('ahmedbad', 'Ahmedabad'), isTrue);
    expect(sameRoommateCity('Ahmedabad, Gujarat', 'ahmedabad'), isTrue);
    expect(sameRoommateCity('Delhi', 'Delhi NCR'), isFalse);
    expect(sameRoommateCity('', 'Ahmedabad'), isFalse);
  });

  testWidgets('a profile with no preferences sees everyone, other cities too', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(390, 844));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          sessionProvider.overrideWith(_SignedIn.new),
          finderSourceProvider.overrideWithValue(_SameCitySource()),
          viewerRoommateAnswersLoaderProvider.overrideWith(
            (ref) =>
                () async => const ViewerRoommateAnswers(
                  ready: true,
                  userId: '11111111-1111-4111-8111-111111111111',
                  city: 'Ahmedabad',
                  traits: RoommateTraits(city: 'Ahmedabad'),
                ),
          ),
        ],
        child: MaterialApp(
          theme: HomiziTheme.light(),
          home: const RoommateFinderScreen(),
        ),
      ),
    );
    await _show(tester);

    final snapshot = ProviderScope.containerOf(
      tester.element(find.byKey(const Key('roommate-screen'))),
    ).read(finderProvider);
    final names = snapshot.listed.map((person) => person.name).toList();
    expect(names, contains('Jay Mehta'));
    expect(names, contains('Pooja Desai'));
    // HOM-92: people in another city are listed too (they score 0%).
    expect(names, contains('Mira Shah'));
    expect(find.text('No roommate posts in your city yet'), findsNothing);
    // No preferences invent no score. Since #229 (bcfc974) a card without
    // a server flatmate_fit shows the 0% placeholder badge, never more.
    final percents = tester
        .widgetList<Text>(find.byKey(const Key('match-badge-percent')))
        .map((text) => text.data)
        .toSet();
    expect(percents, {'0%'});
  });

  testWidgets('a guest is asked to sign in, not told the city is empty', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(390, 844));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(
      ProviderScope(
        child: MaterialApp(
          theme: HomiziTheme.light(),
          home: const RoommateFinderScreen(),
        ),
      ),
    );
    await _show(tester);
    expect(find.byKey(const Key('roommate-card')), findsNothing);
    expect(find.text('Sign in to see roommates'), findsWidgets);
    expect(find.text('No roommate posts in your city yet'), findsNothing);
  });

  testWidgets('a failed load shows an error and a retry', (tester) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          sessionProvider.overrideWith(_SignedIn.new),
          finderSourceProvider.overrideWithValue(_BrokenSource()),
        ],
        child: const MaterialApp(home: RoommateFinderScreen()),
      ),
    );
    await tester.pump();
    await tester.pump();
    expect(find.text('Roommates did not load'), findsOneWidget);
    expect(find.byKey(const Key('retry-button')), findsOneWidget);
  });
}

Future<void> _show(WidgetTester tester) async {
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 1300));
}

class _SignedIn extends SessionController {
  @override
  SessionState build() {
    return const SessionState(
      phase: SessionPhase.ready,
      userId: '11111111-1111-4111-8111-111111111111',
      contact: 'qa@homizi.in',
      role: AccountRole.tenant,
      homiziWire: 'roommate',
    );
  }
}

class _SameCitySource implements FinderSource {
  @override
  Future<List<FinderPerson>> load() async {
    return [
      _posted('Jay Mehta', 'Ahmedabad', 18000, 32000),
      _posted('Pooja Desai', 'Ahmedabad', 18000, 30000),
      _posted('Mira Shah', 'Mumbai', 18000, 32000),
    ];
  }
}

FinderPerson _posted(String name, String city, int min, int max) {
  return FinderPerson(
    seeker: RoommateSeeker(
      id: name,
      name: name,
      age: 27,
      profession: 'Working',
      traits: RoommateTraits(city: city, budgetMinInr: min, budgetMaxInr: max),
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

class _HangSource implements FinderSource {
  @override
  Future<List<FinderPerson>> load() => Completer<List<FinderPerson>>().future;
}

class _BrokenSource implements FinderSource {
  @override
  Future<List<FinderPerson>> load() async {
    throw StateError('offline');
  }
}

class _EngineFits implements FitClient {
  const _EngineFits(this.score);

  final int score;

  @override
  Future<Map<String, FitResult>> flatFit(List<String> listingIds) async {
    return const {};
  }

  @override
  Future<Map<String, FitResult>> flatmateFit(List<String> userIds) async {
    return {
      for (final id in userIds)
        id: FitResult(
          id: id,
          kind: 'flatmate',
          score: score,
          band: 'great',
          estimated: false,
          missesMust: false,
          factors: const [],
        ),
    };
  }

  @override
  Future<List<LearnedWeight>> learnedWeights() async => const [];

  @override
  Future<void> resetLearnedWeights() async {}
}
