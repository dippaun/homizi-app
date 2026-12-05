import 'package:homizi/core/format/inr.dart';
import 'package:homizi/core/matching/match_bands.dart';
import 'package:homizi/core/matching/match_points.dart';
import 'package:homizi/features/discovery/domain/listing.dart';
import 'package:homizi/features/discovery/domain/listing_match.dart';
import 'package:homizi/features/roommates/roomie/roomie_models.dart';

/// The eight criteria on Set Your Priorities. Rank 1 is the highest.
enum PriorityCriterion {
  budget,
  occupancy,
  location,
  moveIn,
  gender,
  propertyType,
  lifestyle,
  furnishing,
}

const defaultPriorityRanks = <PriorityCriterion, int>{
  PriorityCriterion.budget: 1,
  PriorityCriterion.occupancy: 2,
  PriorityCriterion.location: 3,
  PriorityCriterion.moveIn: 4,
  PriorityCriterion.gender: 5,
  PriorityCriterion.propertyType: 6,
  PriorityCriterion.lifestyle: 7,
  PriorityCriterion.furnishing: 8,
};

const _months = <String>[
  'Jan',
  'Feb',
  'Mar',
  'Apr',
  'May',
  'Jun',
  'Jul',
  'Aug',
  'Sep',
  'Oct',
  'Nov',
  'Dec',
];

/// Ranked search criteria. Defaults match the priorities mockup.
class SearchPriorities {
  const SearchPriorities({
    this.saved = false,
    this.ranks = defaultPriorityRanks,
    this.budgetMinInr = 0,
    this.budgetMaxInr = 0,
    this.occupancy = '',
    this.locations = const [],
    this.city = '',
    this.moveInYear = 0,
    this.moveInMonth = 1,
    this.moveInDay = 1,
    this.gender = '',
    this.propertyTypes = const [],
    this.furnishing = '',
    this.smoking = '',
    this.drinking = '',
    this.food = '',
    this.pets = '',
    this.schedule = '',
    this.workStyle = '',
    this.tidy = '',
    this.guests = '',
    this.cooking = '',
    this.lifestyleNote = '',
    this.mustHave = const <PriorityCriterion>{},
    this.active,
  });

  final bool saved;

  /// Non-negotiable criteria. A miss on one caps the percent in the low band.
  final Set<PriorityCriterion> mustHave;

  /// Criteria the person ranked. Null means all eight count.
  final Set<PriorityCriterion>? active;
  final Map<PriorityCriterion, int> ranks;
  final int budgetMinInr;
  final int budgetMaxInr;

  /// single, shared, or any.
  final String occupancy;
  final List<String> locations;
  final String city;
  final int moveInYear;
  final int moveInMonth;
  final int moveInDay;

  /// any, women, men, or same.
  final String gender;

  /// flat, pg, shared_room.
  final List<String> propertyTypes;

  /// furnished, semi_furnished, or unfurnished.
  final String furnishing;

  /// yes, no, or undisclosed. Copied from the lifestyle form.
  final String smoking;

  /// yes, no, or undisclosed.
  final String drinking;

  /// vegetarian, non_vegetarian, both, or undisclosed.
  final String food;

  /// required, ok, avoid, or undisclosed. Empty is treated as undisclosed.
  final String pets;

  /// early, flexible, night, or undisclosed. The property-match schedule.
  final String schedule;

  /// office, hybrid, home, or undisclosed. The roommate work-style factor.
  final String workStyle;

  /// relaxed, average, tidy, or undisclosed. Maps to roommate cleanliness.
  final String tidy;

  /// frequently, occasionally, or rarely.
  final String guests;

  /// cook_myself, shared, or prefer_not.
  final String cooking;

  final String lifestyleNote;

  /// Year 0 means the person has not chosen a move-in day.
  bool get hasMoveIn => moveInYear >= 1970;

  DateTime get moveIn => DateTime.utc(
    hasMoveIn ? moveInYear : 1970,
    moveInMonth < 1 ? 1 : moveInMonth,
    moveInDay < 1 ? 1 : moveInDay,
  );

  int rankOf(PriorityCriterion criterion) => ranks[criterion] ?? 8;

  List<PriorityCriterion> get ordered {
    final copy = PriorityCriterion.values.toList();
    copy.sort((a, b) => rankOf(a).compareTo(rankOf(b)));
    return copy;
  }

  bool isActive(PriorityCriterion criterion) =>
      active == null || active!.contains(criterion);

  /// The ranked criteria that count, P1 first.
  List<PriorityCriterion> get activeOrdered => [
    for (final criterion in ordered)
      if (isActive(criterion)) criterion,
  ];

  bool isMustHave(PriorityCriterion criterion) =>
      isActive(criterion) && mustHave.contains(criterion);

  SearchPriorities copyWith({
    bool? saved,
    Map<PriorityCriterion, int>? ranks,
    int? budgetMinInr,
    int? budgetMaxInr,
    String? occupancy,
    List<String>? locations,
    String? city,
    int? moveInYear,
    int? moveInMonth,
    int? moveInDay,
    String? gender,
    List<String>? propertyTypes,
    String? furnishing,
    String? smoking,
    String? drinking,
    String? food,
    String? pets,
    String? schedule,
    String? workStyle,
    String? tidy,
    String? guests,
    String? cooking,
    String? lifestyleNote,
    Set<PriorityCriterion>? mustHave,
    Set<PriorityCriterion>? active,
    bool allActive = false,
  }) {
    return SearchPriorities(
      mustHave: mustHave ?? this.mustHave,
      active: allActive ? null : (active ?? this.active),
      saved: saved ?? this.saved,
      ranks: ranks ?? this.ranks,
      budgetMinInr: budgetMinInr ?? this.budgetMinInr,
      budgetMaxInr: budgetMaxInr ?? this.budgetMaxInr,
      occupancy: occupancy ?? this.occupancy,
      locations: locations ?? this.locations,
      city: city ?? this.city,
      moveInYear: moveInYear ?? this.moveInYear,
      moveInMonth: moveInMonth ?? this.moveInMonth,
      moveInDay: moveInDay ?? this.moveInDay,
      gender: gender ?? this.gender,
      propertyTypes: propertyTypes ?? this.propertyTypes,
      furnishing: furnishing ?? this.furnishing,
      smoking: smoking ?? this.smoking,
      drinking: drinking ?? this.drinking,
      food: food ?? this.food,
      pets: pets ?? this.pets,
      schedule: schedule ?? this.schedule,
      workStyle: workStyle ?? this.workStyle,
      tidy: tidy ?? this.tidy,
      guests: guests ?? this.guests,
      cooking: cooking ?? this.cooking,
      lifestyleNote: lifestyleNote ?? this.lifestyleNote,
    );
  }

  /// Each rank stays unique. The row that held [rank] takes this row's old rank.
  SearchPriorities withRank(PriorityCriterion criterion, int rank) {
    final next = Map<PriorityCriterion, int>.from(ranks);
    final previous = rankOf(criterion);
    PriorityCriterion? holder;
    for (final entry in next.entries) {
      if (entry.key != criterion && entry.value == rank) {
        holder = entry.key;
      }
    }
    next[criterion] = rank;
    if (holder != null) {
      next[holder] = previous;
    }
    return copyWith(ranks: next);
  }

  SearchPriorities reordered(int oldIndex, int newIndex) {
    final items = ordered;
    final moved = items.removeAt(oldIndex);
    items.insert(newIndex, moved);
    return copyWith(
      ranks: {
        for (var index = 0; index < items.length; index++)
          items[index]: index + 1,
      },
    );
  }

  SearchPriorities applyBrief(RoomieBrief brief) {
    final places = brief.localities
        .map((item) => item.trim())
        .where((item) => item.isNotEmpty)
        .toList();
    return copyWith(
      budgetMinInr: brief.budgetLow,
      budgetMaxInr: brief.budgetHigh,
      locations: places.isEmpty ? locations : places,
      city: brief.city.trim().isEmpty ? city : brief.city.trim(),
      moveInYear: brief.moveIn.year,
      moveInMonth: brief.moveIn.month,
      moveInDay: brief.moveIn.day,
      gender: brief.genderPreference,
      smoking: brief.smoking,
      drinking: brief.drinking,
      food: brief.food,
      guests: brief.guests,
      cooking: brief.cooking,
      lifestyleNote: brief.lifestyleNote,
    );
  }
}

String priorityTitle(PriorityCriterion criterion) => switch (criterion) {
  PriorityCriterion.budget => 'Budget',
  PriorityCriterion.occupancy => 'Occupancy Required',
  PriorityCriterion.location => 'Preferred Location',
  PriorityCriterion.moveIn => 'Move-in Date',
  PriorityCriterion.gender => 'Flatmate Gender Preference',
  PriorityCriterion.propertyType => 'Property Type',
  PriorityCriterion.lifestyle => 'Lifestyle Preferences',
  PriorityCriterion.furnishing => 'Furnishing Preference',
};

String prioritySubtitle(
  SearchPriorities priorities,
  PriorityCriterion criterion, {
  String? lifestyleLabel,
}) {
  return switch (criterion) {
    PriorityCriterion.budget =>
      '${formatInr(priorities.budgetMinInr)} – ${formatInr(priorities.budgetMaxInr)}',
    PriorityCriterion.occupancy => switch (priorities.occupancy) {
      'shared' => 'Shared',
      'any' => 'Any',
      'single' => 'Single',
      _ => '',
    },
    PriorityCriterion.location => priorities.locations.join(', '),
    PriorityCriterion.moveIn => _dayLabel(priorities.moveIn),
    PriorityCriterion.gender => switch (priorities.gender) {
      'women' => 'Women',
      'men' => 'Men',
      'same' => 'Same as me',
      'any' => 'Any',
      _ => '',
    },
    PriorityCriterion.propertyType =>
      priorities.propertyTypes.map(_propertyLabel).join(' / '),
    PriorityCriterion.lifestyle =>
      lifestyleLabel ??
          lifestylePriorityLabel(
            smoking: priorities.smoking,
            drinking: priorities.drinking,
          ),
    PriorityCriterion.furnishing => switch (priorities.furnishing) {
      'semi_furnished' => 'Semi-furnished',
      'unfurnished' => 'Unfurnished',
      'furnished' => 'Furnished',
      _ => '',
    },
  };
}

String lifestylePriorityLabel({
  required String smoking,
  required String drinking,
}) {
  final parts = <String>[
    if (smoking == 'no') 'Non-smoker',
    if (smoking == 'yes') 'Smoker',
    if (drinking == 'no') 'Non-drinker',
    if (drinking == 'yes') 'Drinker',
  ];
  if (parts.isEmpty) {
    return '';
  }
  return parts.join(', ');
}

/// Rank 1 is worth 8 parts and rank 8 is worth 1. The parts sum to 36.
///
/// With [active], only those criteria count: the top one is worth as many
/// parts as there are active criteria and the last is worth 1.
int priorityWeightedPercent(
  Map<PriorityCriterion, double> fraction,
  Map<PriorityCriterion, int> ranks, {
  Set<PriorityCriterion>? active,
}) {
  final weights = priorityWeights(ranks, active: active);
  var earned = 0.0;
  var total = 0;
  for (final entry in weights.entries) {
    final part = (fraction[entry.key] ?? 0).clamp(0, 1);
    earned += entry.value * part;
    total += entry.value;
  }
  if (total <= 0) {
    return 0;
  }
  return (earned / total * 100).round().clamp(0, 100);
}

/// Weight per counted criterion. All eight: 9 - rank.
Map<PriorityCriterion, int> priorityWeights(
  Map<PriorityCriterion, int> ranks, {
  Set<PriorityCriterion>? active,
}) {
  final counted = [
    for (final criterion in PriorityCriterion.values)
      if (active == null || active.contains(criterion)) criterion,
  ]..sort((a, b) => (ranks[a] ?? 8).compareTo(ranks[b] ?? 8));
  if (active == null) {
    return {for (final c in counted) c: 9 - (ranks[c] ?? 8)};
  }
  return {
    for (var i = 0; i < counted.length; i++) counted[i]: counted.length - i,
  };
}

/// One non-negotiable miss caps the percent at 39. Each extra one lowers
/// the cap by 8, the same rule the host side uses.
int capForMustHaveMisses(int percent, int misses) {
  if (misses <= 0) {
    return percent;
  }
  final cap = (39 - (misses - 1) * 8).clamp(0, 39);
  return percent < cap ? percent : cap;
}

String priorityMatchLine(
  Map<PriorityCriterion, double> fraction,
  Map<PriorityCriterion, int> ranks,
) {
  var matched = 0;
  for (final criterion in PriorityCriterion.values) {
    final rank = ranks[criterion] ?? 8;
    if (rank <= 5 && (fraction[criterion] ?? 0) >= 0.99) {
      matched += 1;
    }
  }
  if (matched >= 5) {
    return 'Matches your top 5 priorities';
  }
  if (matched >= 3) {
    return 'Some preferences differ';
  }
  return 'Major preferences not matched';
}

String matchLineForScore(int score) {
  // A percent alone cannot prove the top five matched.
  if (score >= matchStrongFloor) {
    return 'Most of your saved preferences match';
  }
  if (score >= matchPartialFloor) {
    return 'Some preferences differ';
  }
  return 'Major preferences not matched';
}

/// True when [priorities] holds a real answer for [criterion].
///
/// Empty, and "prefer not to say", are not answers. A chosen Any is.
bool priorityCriterionAnswered(
  SearchPriorities priorities,
  PriorityCriterion criterion,
) {
  bool habit(String value) {
    final key = value.trim().toLowerCase();
    return key.isNotEmpty && key != 'undisclosed' && key != 'no_preference';
  }

  return switch (criterion) {
    PriorityCriterion.budget =>
      priorities.budgetMinInr > 0 &&
          priorities.budgetMaxInr >= priorities.budgetMinInr,
    PriorityCriterion.location =>
      priorities.locations.any((place) => place.trim().isNotEmpty) ||
          priorities.city.trim().length >= 2,
    PriorityCriterion.occupancy =>
      priorities.occupancy == 'single' ||
          priorities.occupancy == 'shared' ||
          priorities.occupancy == 'any',
    PriorityCriterion.propertyType => priorities.propertyTypes.any(
      (type) => type.trim().isNotEmpty,
    ),
    PriorityCriterion.moveIn => priorities.hasMoveIn,
    PriorityCriterion.gender =>
      priorities.gender == 'any' ||
          priorities.gender == 'women' ||
          priorities.gender == 'men' ||
          priorities.gender == 'same',
    PriorityCriterion.furnishing =>
      priorities.furnishing == 'furnished' ||
          priorities.furnishing == 'semi_furnished' ||
          priorities.furnishing == 'unfurnished',
    PriorityCriterion.lifestyle =>
      habit(priorities.smoking) ||
          habit(priorities.drinking) ||
          habit(priorities.food) ||
          habit(priorities.pets) ||
          habit(priorities.schedule) ||
          habit(priorities.workStyle) ||
          habit(priorities.tidy),
  };
}

/// Property fit using the saved priority ranks and values.
///
/// A criterion with no saved answer is left out of the percent.
ListingMatch scoreListingWithPriorities(
  SearchPriorities priorities,
  Listing listing, {
  String? smoking,
  String? drinking,
}) {
  final smoke = smoking ?? priorities.smoking;
  final drink = drinking ?? priorities.drinking;
  final habits = lifestylePriorityLabel(smoking: smoke, drinking: drink);
  bool counts(PriorityCriterion criterion) {
    if (!priorityCriterionAnswered(priorities, criterion)) {
      return false;
    }
    return switch (criterion) {
      PriorityCriterion.moveIn => listing.availableOn != null,
      PriorityCriterion.lifestyle => listing.restrictions.any(
        (rule) => rule.trim().isNotEmpty,
      ),
      PriorityCriterion.gender =>
        priorities.gender == 'any' ||
            priorities.gender == 'same' ||
            listing.preferredTenants.any((item) => item.trim().isNotEmpty),
      _ => true,
    };
  }

  final fraction = <PriorityCriterion, double>{
    PriorityCriterion.budget: _budgetFraction(priorities, listing.rentInr),
    PriorityCriterion.occupancy: _occupancyFraction(
      priorities.occupancy,
      listing.occupancyMax,
    ),
    PriorityCriterion.location: _locationFraction(priorities, listing),
    PriorityCriterion.moveIn: priorities.hasMoveIn
        ? _moveInFraction(priorities.moveIn, listing)
        : 0,
    PriorityCriterion.gender: _genderFraction(
      priorities.gender,
      listing.preferredTenants,
    ),
    PriorityCriterion.propertyType: _propertyFraction(
      priorities.propertyTypes,
      listing.propertyType,
    ),
    PriorityCriterion.lifestyle: _lifestyleFraction(
      smoking: smoke,
      drinking: drink,
      restrictions: listing.restrictions,
    ),
    PriorityCriterion.furnishing: _furnishingFraction(
      priorities.furnishing,
      listing.furnishing,
    ),
  };
  final ordered = [
    for (final criterion in priorities.activeOrdered)
      if (counts(criterion)) criterion,
  ];
  if (ordered.isEmpty) {
    return const ListingMatch.hidden();
  }
  final weights = priorityWeights(priorities.ranks, active: ordered.toSet());
  final missedMust = [
    for (final criterion in ordered)
      if (priorities.isMustHave(criterion) && (fraction[criterion] ?? 0) < 0.5)
        criterion,
  ];
  final score = capForMustHaveMisses(
    priorityWeightedPercent(
      fraction,
      priorities.ranks,
      active: ordered.toSet(),
    ),
    missedMust.length,
  );
  // Each factor's share of the headline percent; the shares add up to it.
  final points = apportionPoints([
    for (final criterion in ordered)
      (fraction[criterion] ?? 0).clamp(0.0, 1.0) * (weights[criterion] ?? 0),
  ], score);
  final factors = [
    for (var i = 0; i < ordered.length; i++)
      MatchFactor(
        label: priorityTitle(ordered[i]),
        matched: (fraction[ordered[i]] ?? 0) >= 0.99,
        detail:
            '${priorities.isMustHave(ordered[i]) ? 'Must have · ' : ''}'
            '${prioritySubtitle(priorities, ordered[i], lifestyleLabel: habits)}',
        points: points[i],
      ),
  ];
  return ListingMatch(
    score: score,
    factors: factors,
    summary: missedMust.isEmpty
        ? priorityMatchLine(
            {
              for (final criterion in ordered)
                criterion: fraction[criterion] ?? 0,
            },
            {for (var i = 0; i < ordered.length; i++) ordered[i]: i + 1},
          )
        : 'Misses a must-have: ${missedMust.map(priorityTitle).join(', ')}',
  );
}

double _budgetFraction(SearchPriorities priorities, int rent) {
  final low = priorities.budgetMinInr <= priorities.budgetMaxInr
      ? priorities.budgetMinInr
      : priorities.budgetMaxInr;
  final high = priorities.budgetMinInr <= priorities.budgetMaxInr
      ? priorities.budgetMaxInr
      : priorities.budgetMinInr;
  if (rent >= low && rent <= high) {
    return 1;
  }
  final bound = rent < low ? low : high;
  if (bound > 0 && (rent - bound).abs() * 5 <= bound) {
    return 0.5;
  }
  return 0;
}

double _occupancyFraction(String occupancy, int maxPeople) {
  if (occupancy == 'any') {
    return 1;
  }
  if (occupancy == 'single') {
    return maxPeople <= 1 ? 1 : 0;
  }
  if (occupancy == 'shared') {
    return maxPeople >= 2 ? 1 : 0;
  }
  return 0;
}

double _locationFraction(SearchPriorities priorities, Listing listing) {
  final wanted = priorities.locations
      .map((item) => item.trim().toLowerCase())
      .where((item) => item.isNotEmpty);
  final place = listing.locality.trim().toLowerCase();
  for (final item in wanted) {
    if (place.contains(item) || item.contains(place)) {
      return 1;
    }
  }
  if (priorities.city.trim().isNotEmpty &&
      priorities.city.trim().toLowerCase() ==
          listing.city.trim().toLowerCase()) {
    return 0.5;
  }
  return 0;
}

double _moveInFraction(DateTime wanted, Listing listing) {
  final available = listing.availableOn;
  if (available == null) {
    return 0;
  }
  if (!available.isAfter(wanted)) {
    return 1;
  }
  final days = available.difference(wanted).inDays;
  if (days <= 30) {
    return 0.5;
  }
  return 0;
}

double _genderFraction(String gender, List<String> accepted) {
  if (gender == 'any' || gender == 'same') {
    return 1;
  }
  if (gender.trim().isEmpty) {
    return 0;
  }
  if (accepted.isEmpty) {
    return 0;
  }
  if (accepted.contains('any')) {
    return 1;
  }
  final wanted = gender == 'women' ? 'female' : 'bachelors';
  if (accepted.contains(wanted) || accepted.contains(gender)) {
    return 1;
  }
  return 0;
}

double _propertyFraction(List<String> wanted, String propertyType) {
  if (wanted.isEmpty) {
    return 0;
  }
  final type = propertyType.trim().toLowerCase();
  for (final item in wanted) {
    final key = item.trim().toLowerCase();
    if (key == 'flat' &&
        (type == 'apartment' ||
            type == 'studio' ||
            type == 'independent_house' ||
            type == 'villa')) {
      return 1;
    }
    if (key == 'pg' && type == 'pg') {
      return 1;
    }
    if (key == 'shared_room' &&
        (type == 'shared_room' || type == 'private_room')) {
      return 1;
    }
    if (key == type) {
      return 1;
    }
  }
  return 0;
}

double _lifestyleFraction({
  required String smoking,
  required String drinking,
  required List<String> restrictions,
}) {
  final text = restrictions.join(' ').toLowerCase();
  final smoke = smoking.trim().toLowerCase();
  final drink = drinking.trim().toLowerCase();
  final answered =
      smoke == 'yes' ||
      smoke == 'no' ||
      smoke == 'occasional' ||
      drink == 'yes' ||
      drink == 'no' ||
      drink == 'occasional';
  if (!answered || text.isEmpty) {
    return 0;
  }
  if (smoking == 'no' && text.contains('smoking allowed')) {
    return 0;
  }
  if (smoking == 'yes' && text.contains('no smoking')) {
    return 0;
  }
  if (drinking == 'no' && text.contains('alcohol allowed')) {
    return 0;
  }
  if (drinking == 'yes' && text.contains('no alcohol')) {
    return 0;
  }
  return 1;
}

double _furnishingFraction(String wanted, String actual) {
  if (wanted.trim().toLowerCase() == actual.trim().toLowerCase()) {
    return 1;
  }
  const order = ['unfurnished', 'semi_furnished', 'furnished'];
  final left = order.indexOf(wanted.trim().toLowerCase());
  final right = order.indexOf(actual.trim().toLowerCase());
  if (left < 0 || right < 0) {
    return 0;
  }
  if ((left - right).abs() == 1) {
    return 0.5;
  }
  return 0;
}

String _propertyLabel(String value) => switch (value) {
  'flat' => 'Flat',
  'pg' => 'PG',
  'shared_room' => 'Shared Room',
  _ => value,
};

String _dayLabel(DateTime day) =>
    '${day.day} ${_months[day.month - 1]} ${day.year}';
