import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:homizi/core/theme/homizi_colors.dart';
import 'package:homizi/core/theme/homizi_theme.dart';
import 'package:homizi/features/fit/factor_row.dart';
import 'package:homizi/features/fit/fit_result.dart';
import 'package:homizi/features/fit/match_badge.dart';
import 'package:homizi/features/fit/why_this_match_sheet.dart';

void main() {
  test('factor keys use the rules-engine labels', () {
    expect(factorLabel('budget'), 'Budget');
    expect(factorLabel('location'), 'Area');
    expect(factorLabel('commute'), 'Commute');
    expect(factorLabel('move_in'), 'Move-in');
    expect(factorLabel('property_type'), 'Type of home');
    expect(factorLabel('bhk'), 'Size');
    expect(factorLabel('furnishing'), 'Furnishing');
    expect(factorLabel('food'), 'Food');
    expect(factorLabel('pets'), 'Pets');
    expect(factorLabel('household'), 'House rule');
    expect(factorLabel('amenities'), 'Amenities');
    expect(factorLabel('verified'), 'Verified');
    expect(factorLabel('flatmate_gender'), 'Gender');
    expect(factorLabel('age'), 'Age');
    expect(factorLabel('smoking'), 'Smoking');
    expect(factorLabel('drinking'), 'Drinking');
    expect(factorLabel('sleep'), 'Sleep');
    expect(factorLabel('guests'), 'Guests');
    expect(factorLabel('cleanliness'), 'Tidiness');
    expect(factorLabel('work_style'), 'Works from');
    expect(factorLabel('cooking'), 'Cooking');
    expect(factorLabel('language'), 'Language');
  });

  test('learned captions follow the multiplier', () {
    expect(
      const FitFactor(
        key: 'budget',
        label: 'Budget',
        mine: '₹15,000',
        theirs: '₹12,000',
        state: 'full',
        must: false,
        inferred: false,
        learned: 1.3,
        weight: 10,
      ).learnedLine,
      'Matters more to you, going by what you like',
    );
    expect(
      const FitFactor(
        key: 'pets',
        label: 'Pets',
        mine: 'No pets',
        theirs: 'Has a dog',
        state: 'miss',
        must: false,
        inferred: false,
        learned: 0.7,
        weight: 4,
      ).learnedLine,
      "Matters a little less to you, going by what you've passed on",
    );
    expect(
      const FitFactor(
        key: 'food',
        label: 'Food',
        mine: 'Veg',
        theirs: 'Veg',
        state: 'full',
        must: false,
        inferred: false,
        learned: 1,
        weight: 6,
      ).learnedLine,
      isNull,
    );
  });

  test('a flat_fit row keeps the server score, band, and factor order', () {
    final fit = fitResultFromRow({
      'listing_id': '11111111-1111-4111-8111-111111111111',
      'score': 82,
      'band': 'good',
      'estimated': true,
      'misses_must': false,
      'factors': [
        {
          'key': 'pets',
          'weight': 4,
          'state': 'miss',
          'must': false,
          'mine': 'no_pets',
          'theirs': 'has_dog',
          'learned': 1,
        },
        {
          'key': 'budget',
          'weight': 26,
          'state': 'full',
          'must': true,
          'mine': [15000, 25000],
          'theirs': 18000,
          'learned': 1.3,
          'inferred': false,
        },
      ],
    }, kind: 'listing');
    expect(fit, isNotNull);
    expect(fit!.percentLabel, '~82%');
    expect(fit.bandLabel, 'Good match');
    expect(fit.factors.first.key, 'budget');
    expect(fit.factors.first.must, isTrue);
    expect(
      fit.factors.first.learnedLine,
      'Matters more to you, going by what you like',
    );
  });

  testWidgets(
    'MatchBadge shows a tilde when estimated and the must-have line',
    (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: HomiziTheme.light(),
          home: Scaffold(
            body: Column(
              children: [
                MatchBadge(fit: _fit(score: 82, estimated: true, band: 'good')),
                MatchBadge(
                  fit: _fit(score: 49, band: 'misses_must', missesMust: true),
                ),
              ],
            ),
          ),
        ),
      );
      expect(find.text('~82%'), findsOneWidget);
      expect(find.text('Good match'), findsOneWidget);
      expect(find.text('49%'), findsOneWidget);
      expect(find.text("Doesn't meet a must-have"), findsOneWidget);
      expect(find.text('Great match'), findsNothing);
    },
  );

  testWidgets('FactorRow maps state, must-have, assumed, and learned lines', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: HomiziTheme.light(),
        home: Scaffold(
          body: Column(
            children: [
              FactorRow(
                factor: FitFactor(
                  key: 'budget',
                  label: factorLabel('budget'),
                  mine: '₹15,000 – ₹25,000',
                  theirs: '₹18,000',
                  state: 'full',
                  must: true,
                  inferred: false,
                  learned: 1.3,
                  weight: 26,
                ),
              ),
              FactorRow(
                factor: FitFactor(
                  key: 'sleep',
                  label: factorLabel('sleep'),
                  mine: 'Not answered',
                  theirs: 'Not answered',
                  state: 'gap',
                  must: false,
                  inferred: true,
                  learned: 0.8,
                  weight: 3,
                ),
              ),
            ],
          ),
        ),
      ),
    );
    expect(find.text('Budget'), findsOneWidget);
    expect(find.text('You want ₹15,000 – ₹25,000'), findsOneWidget);
    expect(find.text('They have ₹18,000'), findsOneWidget);
    expect(find.text('Must-have'), findsOneWidget);
    expect(
      find.text('Matters more to you, going by what you like'),
      findsOneWidget,
    );
    expect(find.text('Sleep'), findsOneWidget);
    expect(find.text('Not counted'), findsOneWidget);
    expect(find.text('Neither side has said yet'), findsOneWidget);
    expect(
      find.text('Based on your own habits, since you left this open'),
      findsOneWidget,
    );
    expect(
      find.text("Matters a little less to you, going by what you've passed on"),
      findsOneWidget,
    );
  });

  testWidgets('Why this match sorts factors by weight and hides their wishes', (
    tester,
  ) async {
    const fit = FitResult(
      id: 'person',
      kind: 'flatmate',
      score: 70,
      band: 'good',
      estimated: false,
      missesMust: false,
      factors: [
        FitFactor(
          key: 'pets',
          label: 'Pets',
          mine: 'No pets',
          theirs: 'None',
          state: 'full',
          must: false,
          inferred: false,
          learned: 1,
          weight: 3,
        ),
        FitFactor(
          key: 'budget',
          label: 'Budget',
          mine: '₹20,000',
          theirs: '₹18,000',
          state: 'full',
          must: false,
          inferred: false,
          learned: 1,
          weight: 20,
        ),
      ],
    );
    await tester.pumpWidget(
      MaterialApp(
        theme: HomiziTheme.light(),
        home: const Scaffold(body: WhyThisMatchSheet(fit: fit)),
      ),
    );
    expect(find.text('70%'), findsWidgets);
    expect(
      find.text('Based on what you asked for. Their own wishes stay private.'),
      findsOneWidget,
    );
    final budget = tester.getTopLeft(find.text('Budget'));
    final pets = tester.getTopLeft(find.text('Pets'));
    expect(budget.dy, lessThan(pets.dy));
    expect(fitBandColors(fit).background, HomiziColors.successWash);
  });
}

FitResult _fit({
  required int score,
  required String band,
  bool estimated = false,
  bool missesMust = false,
}) {
  return FitResult(
    id: 'home',
    kind: 'listing',
    score: score,
    band: band,
    estimated: estimated,
    missesMust: missesMust,
    factors: const [],
  );
}
