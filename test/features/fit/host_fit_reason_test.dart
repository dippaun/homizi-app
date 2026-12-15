import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:homizi/features/fit/factor_row.dart';
import 'package:homizi/features/fit/fit_reason.dart';
import 'package:homizi/features/fit/fit_result.dart';
import 'package:homizi/features/fit/host_fit_reasons.dart';
import 'package:homizi/features/fit/seeker_host_fit.dart';

/// Rows shaped exactly like seeker_fit_reasons_for_host returns them (see
/// supabase/tests/S49_host_fit_reasons.sql): the seeker's side is already cut
/// down by the database, "theirs" is the owner's own home.
Map<String, dynamic> _row(
  String key,
  String state, {
  Object? mine,
  Object? theirs,
  double? credit,
  bool hostRule = false,
  String? gapSide,
  String tier = 'low',
}) => {
  'key': key,
  'state': state,
  'credit': credit ?? (state == 'full' ? 1 : (state == 'miss' ? 0 : 0.5)),
  'weight_tier': tier,
  'host_rule': hostRule,
  'mine': mine,
  'theirs': theirs,
  'gap_side': gapSide,
};

FitResult _fit(List<Map<String, dynamic>> factors, {int score = 84}) {
  return fitResultFromRow({
    'user_id': '22222222-2222-4222-8222-222222222222',
    'listing_id': '11111111-1111-4111-8111-111111111111',
    'listing_title': 'Vastrapur flat',
    'score': score,
    'band': 'good',
    'estimated': false,
    'misses_must': false,
    'factors': factors,
  }, kind: 'seeker')!;
}

String? _line(FitFactor f) => f.state == 'gap'
    ? gapReason(f, mineMissing: false, theirsMissing: false)
    : friendlyReason(f);

void main() {
  group('owner lines', () {
    test('every state reads warm and plain', () {
      final fit = _fit([
        _row('budget', 'full', theirs: 19000, tier: 'high'),
        _row('budget', 'partial', theirs: 19000, credit: 0.5),
        _row('location', 'full', theirs: 'Vastrapur', tier: 'high'),
        _row('move_in', 'full', mine: '2027-01', theirs: '2027-01-09'),
        _row('food', 'full', mine: 'veg', theirs: false),
        _row('amenities', 'partial', mine: 4, credit: 0.5),
        _row(
          'household',
          'miss',
          mine: 'single',
          theirs: ['family'],
          hostRule: true,
          credit: 0,
        ),
        _row('pets', 'miss', mine: 'dog', theirs: false, hostRule: true),
        _row('pets', 'miss', mine: 'dog'),
        _row(
          'furnishing',
          'partial',
          mine: ['furnished'],
          theirs: 'unfurnished',
          credit: 0.5,
        ),
      ]);
      final lines = fit.factors.map(friendlyReason).toList();
      expect(
        lines,
        containsAll(<String>[
          'Comfortably within your rent',
          'Their budget is a little short of your rent',
          'Looking in Vastrapur, where your home is',
          'Plans to move in Jan 2027, right when your home is free',
          'Vegetarian, just as you prefer',
          "Your home has 2 of the 4 amenities they're after",
          "Doesn't meet one of your rules: you prefer families",
          "Doesn't meet one of your rules: no pets",
          "Has a dog, and your listing doesn't say pets are welcome",
          "Your home is less furnished than they'd like",
        ]),
      );
    });

    test('left-out rows say why, in plain words', () {
      final fit = _fit([
        _row('budget', 'gap', theirs: 19000, gapSide: 'seeker'),
        _row('amenities', 'gap', gapSide: 'home'),
        _row('bhk', 'gap', gapSide: 'both'),
        _row('household', 'gap', theirs: ['any'], gapSide: 'rule'),
        _row('commute', 'gap', gapSide: 'unknown'),
      ]);
      final byKey = {for (final f in fit.factors) f.key: _line(f)};
      expect(byKey['budget'], 'Not shared yet');
      expect(byKey['amenities'], 'Not on your listing yet');
      expect(byKey['bhk'], 'Not shared by either of you yet');
      expect(byKey['household'], 'Your home welcomes any household');
      expect(byKey['commute'], "We couldn't work this out yet");
      for (final f in fit.factors) {
        expect(friendlyReason(f), isNull);
        expect(isGapFactor(f), isTrue);
      }
    });

    test('a private value the database cut is not a gap for an owner', () {
      final fit = _fit([_row('budget', 'full', theirs: 19000)]);
      expect(isGapFactor(fit.factors.single), isFalse);
    });

    test('only the owner rules are called rules', () {
      final fit = _fit([
        _row('pets', 'miss', mine: 'dog', theirs: false, hostRule: true),
        _row('budget', 'miss', theirs: 30000),
      ]);
      expect(fit.mustMissLine, "Doesn't meet one of your rules: no pets");
      expect(fit.summaryLine, "Doesn't meet one of your rules: no pets");
      final none = _fit([_row('budget', 'miss', theirs: 30000)]);
      expect(none.mustMissLine, isNull);
      expect(none.summaryLine, 'Good match');
      expect(
        hostRuleMissPhrase(none.factors.single),
        isNull,
        reason: "a seeker's own must-have is never an owner rule",
      );
    });

    test('summary lines and weights', () {
      final capped = fitResultFromRow({
        'user_id': '22222222-2222-4222-8222-222222222222',
        'listing_id': '11111111-1111-4111-8111-111111111111',
        'score': 49,
        'band': 'misses_must',
        'estimated': true,
        'misses_must': true,
        'factors': [_row('budget', 'miss', tier: 'high')],
      }, kind: 'seeker')!;
      expect(capped.bandLabel, 'Misses something they need');
      expect(
        capped.estimateNote,
        'An early number: some answers are still missing.',
      );
      // The owner only gets a coarse tier, turned into an order.
      expect(capped.factors.single.weight, 30);
    });

    test('hostReasonLines splits fits from concerns, rule misses first', () {
      final fit = _fit([
        _row('budget', 'full'),
        _row('location', 'partial', theirs: 'Vastrapur'),
        _row('pets', 'miss', mine: 'dog', theirs: false, hostRule: true),
        _row('amenities', 'gap', gapSide: 'seeker'),
      ]);
      final lines = hostReasonLines(fit.factors);
      expect(lines.fits, ['Comfortably within your rent']);
      expect(lines.concerns, [
        "Doesn't meet one of your rules: no pets",
        'Looking in this city, but not in Vastrapur',
      ]);
    });

    test('no line carries a private figure', () {
      final fit = _fit([
        _row('budget', 'full', theirs: 19000),
        _row('commute', 'full'),
        _row('move_in', 'full', mine: '2027-01', theirs: '2027-01-09'),
      ]);
      for (final f in fit.factors) {
        final text = '${friendlyReason(f)}';
        expect(text, isNot(contains('19')), reason: text);
        expect(text, isNot(matches(RegExp(r'\d+ ?(min|km)'))), reason: text);
        expect(text, isNot(contains('2027-01')), reason: text);
      }
    });
  });

  testWidgets('HostFitCard shows rows, the owner rule and no weights', (
    tester,
  ) async {
    final fit = _fit([
      _row('budget', 'full', theirs: 19000, tier: 'high'),
      _row('pets', 'miss', mine: 'dog', theirs: false, hostRule: true),
      _row('amenities', 'gap', gapSide: 'seeker'),
    ]);
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SingleChildScrollView(
            child: HostFitCard(
              fit: SeekerHostFit(
                listingId: fit.id,
                listingTitle: 'Vastrapur flat',
                result: fit,
              ),
            ),
          ),
        ),
      ),
    );
    expect(find.text('Comfortably within your rent'), findsOneWidget);
    expect(find.text("Doesn't meet one of your rules: no pets"), findsWidgets);
    expect(find.text('Your rule'), findsOneWidget);
    expect(find.text('Not shared yet'), findsOneWidget);
    expect(find.text('Not counted'), findsOneWidget);
    expect(find.text('For your home: Vastrapur flat'), findsOneWidget);
  });
}
