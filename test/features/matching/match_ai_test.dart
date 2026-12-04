import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:homizi/features/discovery/domain/listing.dart';
import 'package:homizi/features/discovery/domain/listing_sort.dart';
import 'package:homizi/features/matching/match_ai.dart';
import 'package:homizi/features/matching/match_ai_client.dart';
import 'package:homizi/features/matching/match_ai_widgets.dart';
import 'package:homizi/features/roommates/roomie/priority_match.dart';

void main() {
  test('a bio quote is kept and an invented one is dropped', () {
    const answered = {'budget': '8000-15000'};
    final profile = sanitizeMatchAiProfile(
      userId: 'user-1',
      answersHash: 'abc',
      answered: answered,
      bio: "I don't smoke and I cook most nights.",
      raw: {
        'summary': 'Budget is saved.',
        'missing': ['pets', 'budget', 'not_a_field'],
        'rank_hints': ['budget', 'smoking'],
        'inferred': [
          {
            'field': 'smoking',
            'value': 'no',
            'confidence': 0.9,
            'quote': "I don't smoke",
          },
          {
            'field': 'pets',
            'value': 'ok',
            'confidence': 0.95,
            'quote': 'I have a dog',
          },
        ],
      },
    );
    expect(profile, isNotNull);
    expect(profile!.inferred, hasLength(1));
    expect(profile.inferred.single.field, 'smoking');
    expect(profile.missing, ['pets']);
    expect(profile.rankHints, ['budget']);
  });

  test('no saved office blanks a commute sentence', () {
    final insight = sanitizeMatchAiInsight(
      raw: {
        'explanation': 'The rent fits the saved budget.',
        'place_line': 'The office is 10 min away.',
      },
      bio: '',
      answered: const {'budget': '8000-15000'},
      hasOffice: false,
      hasCommute: false,
      nearby: const [],
    );
    expect(insight!.placeLine, isEmpty);
    expect(insight.explanation, 'The rent fits the saved budget.');
  });

  test('an invented commute time is dropped', () {
    final insight = sanitizeMatchAiInsight(
      raw: {'place_line': 'The drive is 12 min.'},
      bio: '',
      answered: const {},
      hasOffice: true,
      hasCommute: true,
      commuteText: '18 min (5.8 km)',
      nearby: const [],
    );
    expect(insight!.placeLine, isEmpty);
  });

  test('a measured commute line is kept', () {
    final insight = sanitizeMatchAiInsight(
      raw: {'place_line': 'The saved office is 18 min away.'},
      bio: '',
      answered: const {},
      hasOffice: true,
      hasCommute: true,
      commuteText: '18 min (5.8 km)',
      nearby: const [
        MatchAiNearby(kind: 'metro', name: 'Indiranagar', km: 1.2),
      ],
    );
    expect(insight!.placeLine, contains('18 min'));
  });

  test('equal percents use the AI tie and the percent stays put', () {
    const profile = MatchAiProfile(
      userId: 'user-1',
      answersHash: 'hash',
      answered: {'food': 'vegetarian', 'city': 'Ahmedabad'},
      missing: [],
      inferred: [],
      rankHints: ['food', 'city'],
    );
    final veg = aiTieBreakScore(
      profile: profile,
      candidate: const {'food': 'vegetarian', 'city': 'Mumbai'},
    );
    final other = aiTieBreakScore(
      profile: profile,
      candidate: const {'food': 'non_vegetarian', 'city': 'Ahmedabad'},
    );
    expect(veg, greaterThan(0));
    final order = compareScoreThenAi(
      scoreA: 80,
      scoreB: 80,
      tieA: veg,
      tieB: other,
      fallback: () => 0,
    );
    expect(order, lessThan(0));
    expect(
      compareScoreThenAi(
        scoreA: 90,
        scoreB: 70,
        tieA: 0,
        tieB: 99,
        fallback: () => 0,
      ),
      lessThan(0),
    );
  });

  test('best-match sort breaks a tie without moving a higher percent', () {
    final low = _listing('low');
    final tiedA = _listing('tied-a');
    final tiedB = _listing('tied-b');
    final ordered = sortListings(
      [low, tiedA, tiedB],
      ListingSort.bestMatch,
      matchScores: const {'low': 40, 'tied-a': 80, 'tied-b': 80},
      tieBreaks: const {'tied-b': 3, 'tied-a': 1},
    );
    expect(ordered.map((home) => home.id).toList(), [
      'tied-b',
      'tied-a',
      'low',
    ]);
    expect(ordered.first.id, isNot('low'));
  });

  test('confirming a habit does not mark priorities saved', () {
    const draft = SearchPriorities(smoking: 'undisclosed');
    final next = applyConfirmedHabit(
      draft,
      const MatchAiInferred(
        field: 'smoking',
        value: 'no',
        confidence: 0.9,
        quote: 'I do not smoke',
      ),
    );
    expect(next, isNotNull);
    expect(next!.smoking, 'no');
    expect(next.saved, isFalse);
    expect(
      applyConfirmedHabit(
        next,
        const MatchAiInferred(
          field: 'smoking',
          value: 'yes',
          confidence: 0.9,
          quote: 'I smoke',
        ),
      ),
      isNull,
    );
  });

  test('the client calls the function once per answers hash', () async {
    var calls = 0;
    final client = MatchAiClient(
      invoke: (body) async {
        calls += 1;
        return {
          'ok': true,
          'summary': 'Budget is saved.',
          'missing': ['pets'],
          'inferred': <Object>[],
          'rank_hints': ['budget'],
        };
      },
    );
    final first = await client.profile(
      userId: 'user-1',
      answered: const {'budget': '8000-15000'},
      bio: '',
    );
    final second = await client.profile(
      userId: 'user-1',
      answered: const {'budget': '8000-15000'},
      bio: '',
    );
    expect(first?.missing, ['pets']);
    expect(second?.answersHash, first?.answersHash);
    expect(calls, 1);
  });

  test('a missing key hides later calls', () async {
    var calls = 0;
    final client = MatchAiClient(
      invoke: (body) async {
        calls += 1;
        return {'ok': false, 'reason': 'unconfigured'};
      },
    );
    expect(
      await client.profile(userId: 'user-1', answered: const {}, bio: ''),
      isNull,
    );
    expect(
      await client.profile(
        userId: 'user-1',
        answered: const {'city': 'Pune'},
        bio: '',
      ),
      isNull,
    );
    expect(calls, 1);
  });

  testWidgets('the explanation fades in and an empty one stays hidden', (
    tester,
  ) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(body: MatchAiFadeIn(child: Text('Rent fits.'))),
      ),
    );
    expect(find.text('Rent fits.'), findsOneWidget);
    await tester.pumpWidget(
      const MaterialApp(home: Scaffold(body: MatchAiFadeIn(child: null))),
    );
    expect(find.text('Rent fits.'), findsNothing);
  });

  test('the hash matches itself and changes when the office changes', () {
    final first = matchAiAnswersHash(
      answered: const {'budget': '8000-15000'},
      bio: 'hello',
    );
    final again = matchAiAnswersHash(
      answered: const {'budget': '8000-15000'},
      bio: 'hello',
    );
    final withOffice = matchAiAnswersHash(
      answered: const {'budget': '8000-15000'},
      bio: 'hello',
      office: 'Koramangala',
    );
    expect(first, again);
    expect(withOffice, isNot(first));
    expect(fnv1a64('v1\nhello'), fnv1a64('v1\nhello'));
  });
}

Listing _listing(String id) {
  return Listing(
    id: id,
    hostUserId: 'host',
    title: id,
    city: 'Ahmedabad',
    locality: 'Navrangpura',
    rentInr: 12000,
    depositInr: 0,
    furnishing: 'furnished',
    propertyType: 'flat',
    hostDisplayName: 'Host',
    amenities: const [],
    summary: '',
  );
}
