import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:homizi/core/routing/route_paths.dart';
import 'package:homizi/core/theme/homizi_theme.dart';
import 'package:homizi/features/discovery/domain/listing.dart';
import 'package:homizi/features/matching/domain/intelligent_match.dart';
import 'package:homizi/features/matching/match_engine.dart';
import 'package:homizi/features/matching/priority_score.dart';
import 'package:homizi/features/priorities/priority_preferences.dart';
import 'package:homizi/features/priorities/priority_profile.dart';
import 'package:homizi/features/priorities/priority_routes.dart';
import 'package:homizi/features/profile_create/profile_create_draft.dart';
import 'package:homizi/features/roommates/roomie/priority_match.dart';
import 'package:homizi/ui/kit/option_tile.dart';

void main() {
  test('signup values map onto priority chips and blanks stay blank', () {
    final answers = priorityAnswersFrom(
      lifestyle: {
        'smoking': 'no',
        'drinking': 'occasional',
        'food': 'veg',
        'sleep_schedule': 'early_riser',
        'work_from_home': 'always',
        'guests': 'rarely',
        'cooking': 'cook_myself',
        'cleanliness': 5,
        'flatmate_gender_pref': 'women',
      },
      tenant: {
        'budget_min_inr': 12000,
        'budget_max_inr': 18000,
        'search_city': 'Ahmedabad',
        'preferred_localities': ['Navrangpura'],
        'looking_for': ['entire_home'],
        'move_in_date': '2026-08-01',
        'pets': 'none',
        'furnishing_preference': ['semi_furnished'],
      },
    );
    final priorities = prioritiesWithProfile(
      const SearchPriorities(
        budgetMinInr: 18000,
        budgetMaxInr: 28000,
        city: 'Bengaluru',
        locations: ['Koramangala', 'Whitefield', 'HSR Layout'],
        occupancy: 'single',
        propertyTypes: ['flat', 'pg', 'shared_room'],
        moveInYear: 2026,
        moveInMonth: 11,
        moveInDay: 20,
        smoking: 'undisclosed',
        food: 'undisclosed',
        pets: 'undisclosed',
      ),
      answers,
    );

    expect(priorities.smoking, 'no');
    expect(priorities.drinking, 'occasional');
    expect(priorities.food, 'vegetarian');
    expect(priorities.schedule, 'early');
    expect(priorities.workStyle, 'home');
    expect(priorities.guests, 'rarely');
    expect(priorities.cooking, 'cook_myself');
    expect(priorities.tidy, 'tidy');
    expect(priorities.pets, 'avoid');
    expect(priorities.gender, 'women');
    expect(priorities.budgetMinInr, 12000);
    expect(priorities.budgetMaxInr, 18000);
    expect(priorities.city, 'Ahmedabad');
    expect(priorities.locations, ['Navrangpura']);
    expect(priorities.occupancy, 'single');
    expect(priorities.propertyTypes, ['flat']);
    expect(priorities.furnishing, 'semi_furnished');
    expect(priorities.hasMoveIn, isTrue);
    expect(priorities.moveInYear, 2026);
    expect(priorities.moveInMonth, 8);
    expect(priorities.moveInDay, 1);
    expect(
      criterionValue(priorities, PriorityCriterion.location),
      'Navrangpura, Ahmedabad',
    );
  });

  test(
    'unanswered signup fields are not Prefer not to say or sample defaults',
    () {
      final answers = priorityAnswersFrom(
        lifestyle: {'smoking': 'yes'},
        draft: const ProfileCreateDraft(food: 'Both'),
      );
      final priorities = prioritiesWithProfile(
        blankTenantPriorities(),
        answers,
      );

      expect(priorities.smoking, 'yes');
      expect(priorities.food, 'both');
      expect(priorities.drinking, isEmpty);
      expect(priorities.pets, isEmpty);
      expect(priorities.schedule, isEmpty);
      expect(priorities.budgetMinInr, 0);
      expect(priorities.locations, isEmpty);
      expect(priorities.city, isEmpty);
      expect(priorities.occupancy, isEmpty);
      expect(priorities.propertyTypes, isEmpty);
      expect(priorities.hasMoveIn, isFalse);
      expect(
        criterionValue(priorities, PriorityCriterion.budget),
        priorityUnsetLabel,
      );
      expect(
        criterionValue(priorities, PriorityCriterion.occupancy),
        priorityUnsetLabel,
      );
      expect(
        priorityCriterionAnswered(priorities, PriorityCriterion.budget),
        isFalse,
      );
      expect(priorities.smoking, 'yes');
    },
  );

  test('empty host factors are left out and a chosen Any still matches', () {
    final listing = Listing(
      id: 'home',
      hostUserId: 'host',
      title: 'Home',
      city: 'Ahmedabad',
      locality: 'Navrangpura',
      rentInr: 15000,
      depositInr: 15000,
      furnishing: 'furnished',
      propertyType: 'apartment',
      petsAllowed: true,
      hostDisplayName: 'Host',
      amenities: const [],
      summary: '',
    );
    final blank = scoreHostSeeker(listing, _lead(occupancy: ''));
    expect(blank.topReasons, contains('Rent is inside the seeker budget'));
    expect(blank.topReasons, isNot(contains('Property type fits')));
    expect(blank.topReasons, isNot(contains('House rules fit')));
    expect(blank.topReasons, isNot(contains('Tenant profile matches')));
    expect(blank.topReasons, isNot(contains('Any occupancy is fine')));

    final anyOccupancy = scoreHostSeeker(listing, _lead(occupancy: 'any'));
    expect(anyOccupancy.topReasons, contains('Any occupancy is fine'));
  });

  test('an empty property type does not score as a full match', () {
    final subject = MatchSubject(
      rentInr: 15000,
      propertyType: 'apartment',
      smoking: '',
    );
    final emptyType = scoreMatch(
      seeker: const SeekerMatchInput(budgetMinInr: 10000, budgetMaxInr: 20000),
      subject: subject,
      computedAt: DateTime.utc(2026, 8, 1),
    );
    final statedType = scoreMatch(
      seeker: const SeekerMatchInput(
        budgetMinInr: 10000,
        budgetMaxInr: 20000,
        propertyTypes: ['flat'],
      ),
      subject: subject,
      computedAt: DateTime.utc(2026, 8, 1),
    );
    final property = emptyType.factors
        .where((factor) => factor.id == MatchFactorId.propertyType)
        .single;
    expect(property.gap, MatchGap.seeker);
    expect(property.matched, isFalse);
    expect(property.points, 0);

    final anyType = scoreMatch(
      seeker: const SeekerMatchInput(
        budgetMinInr: 10000,
        budgetMaxInr: 20000,
        propertyTypes: ['any'],
      ),
      subject: subject,
      computedAt: DateTime.utc(2026, 8, 1),
    );
    final anyFactor = anyType.factors
        .where((factor) => factor.id == MatchFactorId.propertyType)
        .single;
    expect(anyFactor.gap, MatchGap.none);
    expect(anyFactor.matched, isTrue);
  });

  testWidgets('priorities prefill saved answers and leave the rest unset', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(390, 900));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final router = GoRouter(
      initialLocation: RoutePaths.priorities,
      routes: [
        GoRoute(
          path: RoutePaths.home,
          builder: (context, state) => const Scaffold(body: Text('Home')),
        ),
        ...priorityRoutes(),
      ],
    );
    addTearDown(router.dispose);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          priorityProfileProvider.overrideWith(
            (ref) async => priorityAnswersFrom(
              lifestyle: {
                'smoking': 'no',
                'food': 'non_veg',
                'sleep_schedule': 'night_owl',
              },
              tenant: {
                'budget_min_inr': 12000,
                'budget_max_inr': 16000,
                'search_city': 'Ahmedabad',
                'preferred_localities': ['Navrangpura'],
                'move_in_date': '2026-08-01',
              },
            ),
          ),
        ],
        child: MaterialApp.router(
          theme: HomiziTheme.light(),
          routerConfig: router,
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('₹12,000 – ₹16,000'), findsOneWidget);
    expect(find.text('Navrangpura, Ahmedabad'), findsOneWidget);
    expect(find.text('From 1 Aug 2026'), findsOneWidget);
    expect(find.text(priorityUnsetLabel), findsNothing);
    expect(find.textContaining('Koramangala'), findsNothing);
    expect(find.textContaining('Whitefield'), findsNothing);
    expect(find.textContaining('HSR Layout'), findsNothing);
    expect(find.textContaining('Bengaluru'), findsNothing);
    expect(find.text('₹18,000 – ₹28,000'), findsNothing);

    await tester.tap(find.byKey(const Key('priority-tab-lifestyle')));
    await tester.pumpAndSettle();
    expect(_selected(tester, 'life-smoking', 'No'), isTrue);
    expect(_selected(tester, 'life-smoking', 'Prefer not to say'), isFalse);
    expect(_selected(tester, 'life-food', 'Non-vegetarian'), isTrue);
    expect(_selected(tester, 'life-food', 'Prefer not to say'), isFalse);
    expect(_selected(tester, 'life-schedule', 'Night'), isTrue);
    expect(_selected(tester, 'life-drinking', 'Prefer not to say'), isFalse);
    expect(_selected(tester, 'life-drinking', 'No'), isFalse);
    expect(_selected(tester, 'life-drinking', 'Yes'), isFalse);
    expect(_selected(tester, 'life-pets', 'Prefer not to say'), isFalse);
  });
}

TenantLead _lead({required String occupancy}) {
  return TenantLead(
    id: 'seeker',
    name: 'Asha',
    city: 'Ahmedabad',
    locality: 'Navrangpura',
    budgetMinInr: 10000,
    budgetMaxInr: 20000,
    workingProfessional: true,
    nonDrinker: true,
    nonSmoker: true,
    cleanliness: 0,
    gender: 'woman',
    longStay: false,
    furnishing: 'furnished',
    hasPets: false,
    verified: false,
    likesYou: false,
    about: '',
    occupancy: occupancy,
    propertyTypes: const [],
    roomie: const RoomieProfile(
      budgetMinInr: 10000,
      budgetMaxInr: 20000,
      city: 'Ahmedabad',
      localities: ['Navrangpura'],
      smoking: '',
      drinking: '',
      food: '',
      cleanliness: 0,
      sleep: '',
      guests: '',
      cooking: '',
    ),
  );
}

bool _selected(WidgetTester tester, String field, String label) {
  final tiles = tester.widgetList<OptionTile>(
    find.descendant(
      of: find.byKey(Key(field)),
      matching: find.byType(OptionTile),
    ),
  );
  return tiles.singleWhere((tile) => tile.label == label).selected;
}
