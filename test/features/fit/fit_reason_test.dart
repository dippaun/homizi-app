import 'package:flutter_test/flutter_test.dart';
import 'package:homizi/features/fit/fit_reason.dart';
import 'package:homizi/features/fit/fit_result.dart';

/// Rows are real flat_fit / flatmate_fit factors from the HOMIZI database
/// (qa+t65ten against Pune homes, qa+t65fm against flatmates).
FitFactor _f(
  String key,
  String state,
  Object? mine,
  Object? theirs, {
  bool must = false,
  bool inferred = false,
  bool flatmate = false,
  double? credit,
}) {
  return FitFactor(
    key: key,
    label: factorLabel(key),
    mine: fitValueText(key, mine),
    theirs: fitValueText(key, theirs),
    state: state,
    must: must,
    inferred: inferred,
    learned: 1,
    weight: 1,
    credit: credit,
    rawMine: mine,
    rawTheirs: theirs,
    flatmate: flatmate,
  );
}

void main() {
  group('home reasons', () {
    test('budget uses the real rupee gap', () {
      expect(
        friendlyReason(_f('budget', 'full', [null, 25000], 14500)),
        'Fits your budget with ₹10,500 to spare',
      );
      expect(
        friendlyReason(_f('budget', 'full', [null, 25000], 25000)),
        'Right on your budget',
      );
      expect(
        friendlyReason(_f('budget', 'full', [null, 25000], 24000)),
        'Just within your budget',
      );
      expect(
        friendlyReason(_f('budget', 'partial', [null, 25000], 26000)),
        'Just ₹1,000 over your budget',
      );
      expect(
        friendlyReason(_f('budget', 'miss', [null, 25000], 31000)),
        '₹6,000 over your budget',
      );
    });

    test('location, commute and move-in', () {
      expect(
        friendlyReason(_f('location', 'full', ['Kothrud'], 'Kothrud')),
        'Right in Kothrud, one of your picks',
      );
      expect(
        friendlyReason(_f('location', 'partial', ['Kothrud'], 'Baner')),
        'In Baner, a little outside your chosen areas',
      );
      expect(
        friendlyReason(_f('commute', 'full', 30, 20)),
        'About 20 minutes from your office',
      );
      expect(
        friendlyReason(_f('commute', 'partial', 30, 35)),
        'Just 5 minutes more than your commute limit',
      );
      expect(
        friendlyReason(_f('commute', 'miss', 30, 55)),
        "25 minutes more than you'd like to travel",
      );
      expect(
        friendlyReason(_f('move_in', 'full', '2027-01-15', '2026-12-22')),
        'Ready when you want to move in',
      );
      expect(
        friendlyReason(_f('move_in', 'partial', '2027-01-15', '2027-02-05')),
        'Ready 21 days after your date, a little late for you',
      );
    });

    test('type, size, furnishing, food, pets, house rule, amenities', () {
      expect(
        friendlyReason(
          _f('property_type', 'full', ['entire_home'], 'apartment'),
        ),
        "A flat, just what you're after",
      );
      expect(
        friendlyReason(_f('property_type', 'miss', ['entire_home'], 'pg')),
        "A PG, but you're after something different",
      );
      expect(
        friendlyReason(_f('bhk', 'partial', ['2bhk'], 3, credit: 0.75)),
        '3 BHK, one room bigger than you wanted',
      );
      expect(
        friendlyReason(
          _f('furnishing', 'full', ['semi_furnished'], 'furnished'),
        ),
        'Comes furnished, a nice extra',
      );
      expect(
        friendlyReason(_f('food', 'miss', 'non_veg', false)),
        "This home doesn't allow non-veg",
      );
      expect(
        friendlyReason(_f('pets', 'miss', 'dog', false)),
        "This home doesn't allow pets, and you have a dog",
      );
      expect(
        friendlyReason(_f('pets', 'full', 'dog', true)),
        'Your dog is welcome here',
      );
      expect(
        friendlyReason(
          _f('household', 'miss', 'single', ['family'], must: true),
        ),
        "The owner prefers families, and you're single",
      );
      expect(
        friendlyReason(
          _f('household', 'full', 'single', ['family', 'bachelors']),
        ),
        'Welcomes bachelors, like you',
      );
      expect(
        friendlyReason(
          _f('amenities', 'partial', ['wifi', 'gym'], null, credit: 0.5),
        ),
        "Has 1 of the 2 amenities you're after",
      );
    });
  });

  group('flatmate reasons', () {
    test('budget, area, move-in, language', () {
      expect(
        friendlyReason(
          _f('budget', 'full', [null, 50000], [9000, 14000], flatmate: true),
        ),
        'Budgets overlap at ₹9,000–₹14,000',
      );
      expect(
        friendlyReason(
          _f(
            'location',
            'full',
            ['Kothrud'],
            ['kothrud'],
            flatmate: true,
            credit: 1,
          ),
        ),
        'You both want kothrud',
      );
      expect(
        friendlyReason(
          _f('move_in', 'full', '2026-12-15', '2026-12-20', flatmate: true),
        ),
        'Move-ins just 5 days apart',
      );
      expect(
        friendlyReason(
          _f(
            'language',
            'full',
            ['english', 'hindi'],
            ['marathi', 'hindi', 'english'],
            flatmate: true,
          ),
        ),
        'You both speak Hindi and English',
      );
    });

    test('habits, with and without "based on your own habits"', () {
      expect(
        friendlyReason(
          _f(
            'sleep',
            'full',
            'early_riser',
            'early_riser',
            inferred: true,
            flatmate: true,
          ),
        ),
        "You're both early risers",
      );
      expect(
        friendlyReason(
          _f('sleep', 'full', 'early_riser', 'early_riser', flatmate: true),
        ),
        'An early riser, as you wanted',
      );
      expect(
        friendlyReason(
          _f('sleep', 'partial', 'early_riser', 'flexible', flatmate: true),
        ),
        'A flexible sleeper, you wanted an early riser',
      );
      expect(
        friendlyReason(_f('smoking', 'full', 'never', 'no', flatmate: true)),
        "Doesn't smoke",
      );
      expect(
        friendlyReason(
          _f('smoking', 'partial', 'never', 'occasional', flatmate: true),
        ),
        'Smokes occasionally, you wanted none',
      );
      expect(
        friendlyReason(
          _f('food', 'miss', 'veg_only', 'non_veg', flatmate: true),
        ),
        'Eats non-veg, you wanted veg only',
      );
      expect(
        friendlyReason(_f('cleanliness', 'partial', 5, 4, flatmate: true)),
        'Tidiness 4/5, just under your 5/5 bar',
      );
      expect(
        friendlyReason(
          _f('work_style', 'partial', 'office', 'hybrid', flatmate: true),
        ),
        'Works hybrid, you wanted the office',
      );
    });
  });

  group('gaps, must-haves and estimates', () {
    test('a gap row never gets an invented reason', () {
      final gap = _f('smoking', 'gap', 'any', 'no', flatmate: true);
      expect(friendlyReason(gap), isNull);
      expect(
        gapReason(gap, mineMissing: false, theirsMissing: false),
        'You said anything works',
      );
      expect(
        gapReason(
          _f('bhk', 'gap', ['2bhk'], null),
          mineMissing: false,
          theirsMissing: true,
        ),
        "The owner hasn't said yet",
      );
    });

    test('must-have miss names the real reason', () {
      final fit = fitResultFromRow({
        'listing_id': '11111111-1111-4111-8111-111111111111',
        'score': 49,
        'band': 'misses_must',
        'estimated': true,
        'misses_must': true,
        'factors': [
          {
            'key': 'pets',
            'weight': 5,
            'state': 'miss',
            'must': true,
            'credit': 0,
            'mine': 'dog',
            'theirs': false,
          },
        ],
      }, kind: 'listing')!;
      expect(fit.mustMissLine, "Doesn't meet a must-have: no pets allowed");
      expect(fit.summaryLine, "Doesn't meet a must-have: no pets allowed");
      expect(fit.bandLabel, "Doesn't meet a must-have");
      expect(fit.estimateNote, isNotNull);
      expect(fit.percentLabel, '~49%');
    });

    test('no must-have miss line when the engine did not flag one', () {
      final fit = fitResultFromRow({
        'listing_id': '11111111-1111-4111-8111-111111111111',
        'score': 82,
        'band': 'good',
        'estimated': false,
        'misses_must': false,
        'factors': [
          {'key': 'pets', 'state': 'miss', 'must': false, 'credit': 0},
        ],
      }, kind: 'listing')!;
      expect(fit.mustMissLine, isNull);
      expect(fit.summaryLine, 'Good match');
      expect(fit.estimateNote, isNull);
    });

    test('learned weights read in percent', () {
      expect(
        const LearnedWeight(
          side: 'home',
          factor: 'budget',
          multiplier: 1.3,
          evidence: 8,
        ).line,
        'Budget counts 30% more · from 8 likes and passes',
      );
      expect(
        const LearnedWeight(
          side: 'home',
          factor: 'pets',
          multiplier: 0.8,
          evidence: 5,
        ).line,
        'Pets counts 20% less · from 5 likes and passes',
      );
    });
  });

  test('other states used in the copy sheet', () {
    expect(
      friendlyReason(_f('parking', 'partial', 'both', 'bike', credit: 0.3)),
      'Only bike parking, and you wanted a car and bike spot',
    );
    expect(
      friendlyReason(_f('parking', 'full', 'car', 'both')),
      'Parking for your car',
    );
    expect(
      friendlyReason(_f('move_in', 'full', '2027-01-15', '2027-01-22')),
      'Ready 7 days after your move-in date',
    );
    expect(
      friendlyReason(_f('move_in', 'miss', '2027-01-15', '2027-03-15')),
      'Ready 59 days after your date, too late for you',
    );
    expect(
      friendlyReason(_f('bhk', 'partial', ['2bhk'], 1, credit: 0.4)),
      '1 BHK, one room smaller than you wanted',
    );
    expect(
      friendlyReason(_f('bhk', 'miss', ['2bhk'], 4)),
      '4 BHK, and you wanted 2 BHK',
    );
    expect(
      friendlyReason(
        _f('furnishing', 'partial', ['furnished'], 'unfurnished', credit: 0.5),
      ),
      'Only unfurnished, a step below what you wanted',
    );
    expect(
      friendlyReason(_f('amenities', 'full', ['wifi', 'gym', 'lift'], null)),
      "Has all 3 amenities you're after",
    );
    expect(
      friendlyReason(_f('amenities', 'miss', ['wifi', 'gym'], null, credit: 0)),
      "None of the 2 amenities you're after",
    );
    expect(
      friendlyReason(_f('verified', 'miss', null, false)),
      'Not verified yet',
    );
    expect(
      friendlyReason(
        _f('drinking', 'partial', 'occasional_ok', 'yes', flatmate: true),
      ),
      'Drinks, you wanted just occasional',
    );
    expect(
      friendlyReason(
        _f('smoking', 'partial', 'outside_only', 'yes', flatmate: true),
      ),
      'Smokes, you wanted outside only',
    );
    expect(
      friendlyReason(
        _f('guests', 'miss', 'rarely', 'frequently', flatmate: true),
      ),
      'Often has guests, you wanted rarely',
    );
    expect(
      friendlyReason(_f('age', 'miss', [18, 24], 31, flatmate: true)),
      'Age 31, outside your 18–24 range',
    );
    expect(
      friendlyReason(
        _f('flatmate_gender', 'full', 'women', 'woman', flatmate: true),
      ),
      'A woman, as you wanted',
    );
    expect(
      friendlyReason(
        _f('budget', 'miss', [null, 20000], [30000, 40000], flatmate: true),
      ),
      'Budgets ₹10,000 apart',
    );
  });

  test('every example stays short', () {
    final lines = <String?>[
      friendlyReason(_f('budget', 'full', [null, 25000], 14500)),
      friendlyReason(_f('furnishing', 'full', ['semi_furnished'], 'furnished')),
      friendlyReason(
        _f('sleep', 'partial', 'early_riser', 'flexible', flatmate: true),
      ),
      friendlyReason(_f('household', 'miss', 'single', ['family'], must: true)),
    ];
    for (final line in lines) {
      expect(line, isNotNull);
      expect(line!.length, lessThanOrEqualTo(48), reason: line);
    }
  });
}
