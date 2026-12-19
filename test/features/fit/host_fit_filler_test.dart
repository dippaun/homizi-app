import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:homizi/core/theme/homizi_theme.dart';
import 'package:homizi/features/fit/fit_providers.dart';
import 'package:homizi/features/fit/fit_result.dart';
import 'package:homizi/features/fit/host_fit_rpc.dart';
import 'package:homizi/features/fit/seeker_host_fit.dart';
import 'package:homizi/features/roles/role_provider.dart';
import 'package:homizi/features/roles/seeker_match.dart';
import 'package:homizi/features/roles/seeker_providers.dart';

const _seekerA = '11111111-1111-4111-8111-111111111111';
const _seekerB = '22222222-2222-4222-8222-222222222222';
const _seekerC = '33333333-3333-4333-8333-333333333333';
const _home = '44444444-4444-4444-8444-444444444444';

/// The stand-in row seeker_fit_reasons_for_host returns when the host has no
/// published home in the seeker's city.
Map<String, dynamic> _filler(String user) => {
  'user_id': user,
  'listing_id': _home,
  'listing_title': '2 BHK in Baner',
  'score': 0,
  'band': 'low',
  'estimated': false,
  'misses_must': false,
  'factors': [
    {
      'key': 'location',
      'state': 'miss',
      'credit': 0,
      'weight_tier': 'high',
      'host_rule': false,
      'mine': null,
      'theirs': 'Pune',
      'gap_side': null,
    },
  ],
};

Map<String, dynamic> _scored(String user, int score) => {
  'user_id': user,
  'listing_id': _home,
  'listing_title': '2 BHK in Baner',
  'score': score,
  'band': 'fair',
  'estimated': false,
  'misses_must': false,
  'factors': [
    {'key': 'budget', 'state': 'full', 'credit': 1, 'weight_tier': 'high'},
    {'key': 'location', 'state': 'partial', 'credit': 0.5},
  ],
};

SeekerMatch _seeker(String id, String user, {int? percent}) {
  return SeekerMatch(
    requirementId: id,
    displayName: 'Seeker $id',
    city: 'Pune',
    localities: const ['Baner'],
    budgetMinInr: 15000,
    budgetMaxInr: 25000,
    roomType: '1bhk',
    seekerKind: 'tenant',
    aboutMe: '',
    profession: '',
    matchPercent: percent,
    userId: user,
  );
}

void main() {
  group('isHostFitFiller', () {
    test('the 0% stand-in from seeker_fit_reasons_for_host', () {
      expect(isHostFitFiller(_filler(_seekerA)), isTrue);
    });

    test('the plain seeker_fit_for_host stand-in (no factors key)', () {
      final row = Map<String, dynamic>.from(_filler(_seekerA))
        ..remove('factors');
      expect(isHostFitFiller(row), isTrue);
    });

    test('a stand-in for a seeker hidden from hosts (empty factors)', () {
      final row = Map<String, dynamic>.from(_filler(_seekerA))
        ..['factors'] = <Object>[];
      expect(isHostFitFiller(row), isTrue);
    });

    test('a real score is never filler', () {
      expect(isHostFitFiller(_scored(_seekerA, 40)), isFalse);
      expect(
        isHostFitFiller({..._scored(_seekerA, 0), 'band': 'low'}),
        isFalse,
        reason: 'a real 0 keeps the engine factors',
      );
      expect(
        isHostFitFiller({..._filler(_seekerA), 'misses_must': true}),
        isFalse,
      );
      expect(
        isHostFitFiller({..._filler(_seekerA), 'estimated': true}),
        isFalse,
      );
      expect(isHostFitFiller({..._filler(_seekerA), 'score': 12}), isFalse);
    });
  });

  test('hostFitScores keeps real scores and drops the filler', () {
    final scores = hostFitScores([
      _scored(_seekerA, 40),
      _filler(_seekerB),
      {'user_id': _seekerC, 'score': null},
    ]);
    expect(scores, {_seekerA: 40});
  });

  test('briefs take the fit score: scored first, filler shows none', () {
    final listed = [
      _seeker('r1', _seekerB, percent: 75),
      _seeker('r2', _seekerA, percent: 3),
      _seeker('r3', ''),
      _seeker('r4', _seekerC),
    ];
    final shown = withHostFitScores(listed, [
      _filler(_seekerB),
      _scored(_seekerA, 40),
      _scored(_seekerC, 62),
    ]);
    expect([for (final s in shown) s.requirementId], ['r4', 'r2', 'r1', 'r3']);
    expect([for (final s in shown) s.matchPercent], [62, 40, null, null]);
  });

  test('sortSeekersByScore keeps unscored seekers in their order', () {
    final sorted = sortSeekersByScore([
      _seeker('a', _seekerA),
      _seeker('b', _seekerB, percent: 10),
      _seeker('c', _seekerC),
      _seeker('d', _seekerA, percent: 90),
    ]);
    expect([for (final s in sorted) s.requirementId], ['d', 'b', 'a', 'c']);
  });

  test('seekerHostFitFromRows: filler has no score, a real row keeps it', () {
    final filler = seekerHostFitFromRows([_filler(_seekerA)], _seekerA);
    expect(filler, isNotNull);
    expect(filler!.result.hasScore, isFalse);
    expect(filler.listingId, _home);

    final real = seekerHostFitFromRows([_scored(_seekerA, 40)], _seekerA);
    expect(real!.result.score, 40);
    expect(seekerHostFitFromRows([_scored(_seekerB, 40)], _seekerA), isNull);
  });

  group('ChatFitBadge for a host', () {
    Future<void> pump(WidgetTester tester, SeekerHostFit? fit) async {
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            seekerHostFitProvider(_seekerA).overrideWith((ref) async => fit),
          ],
          child: MaterialApp(
            theme: HomiziTheme.light(),
            home: const Scaffold(
              body: ChatFitBadge(
                otherUserId: _seekerA,
                badgeKey: Key('chat-fit'),
              ),
            ),
          ),
        ),
      );
      await tester.pump();
      await tester.pump();
    }

    testWidgets('shows the database score', (tester) async {
      await pump(
        tester,
        SeekerHostFit(
          listingId: _home,
          listingTitle: '2 BHK in Baner',
          result: fitResultFromRow(_scored(_seekerA, 40), kind: 'seeker')!,
        ),
      );
      expect(find.byKey(const Key('chat-fit')), findsOneWidget);
      expect(find.textContaining('40%'), findsOneWidget);
    });

    testWidgets('hides the badge when the database has no score', (
      tester,
    ) async {
      await pump(
        tester,
        const SeekerHostFit(
          listingId: _home,
          listingTitle: '2 BHK in Baner',
          result: FitResult(
            id: _home,
            kind: 'seeker',
            score: null,
            band: 'unknown',
            estimated: false,
            missesMust: false,
            factors: [],
          ),
        ),
      );
      expect(find.byKey(const Key('chat-fit')), findsNothing);
      expect(find.textContaining('0%'), findsNothing);
    });
  });

  group('ChatFitBadge with no home scored', () {
    const roommateFit = FitResult(
      id: _seekerA,
      kind: 'flatmate',
      score: 0,
      band: 'low',
      estimated: true,
      missesMust: false,
      factors: [],
    );

    Future<void> pump(WidgetTester tester, HomiziRole role) async {
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            seekerHostFitProvider(_seekerA).overrideWith((ref) async => null),
            flatmateFitProvider(
              _seekerA,
            ).overrideWith((ref) async => roommateFit),
            currentRoleProvider.overrideWithValue(role),
          ],
          child: MaterialApp(
            theme: HomiziTheme.light(),
            home: const Scaffold(
              body: ChatFitBadge(
                otherUserId: _seekerA,
                badgeKey: Key('chat-fit'),
              ),
            ),
          ),
        ),
      );
      await tester.pump();
      await tester.pump();
    }

    testWidgets('a broker sees no stray flatmate 0% badge', (tester) async {
      await pump(tester, HomiziRole.broker);
      expect(find.textContaining('0%'), findsNothing);
    });

    testWidgets('an owner sees no stray flatmate 0% badge', (tester) async {
      await pump(tester, HomiziRole.host);
      expect(find.textContaining('0%'), findsNothing);
    });

    testWidgets('a flatmate seeker still sees their flatmate fit', (
      tester,
    ) async {
      await pump(tester, HomiziRole.roommate);
      expect(find.textContaining('0%'), findsOneWidget);
    });
  });
}
