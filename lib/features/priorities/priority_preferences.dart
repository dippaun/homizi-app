import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:homizi/core/backend/registration_repository.dart';
import 'package:homizi/core/config/app_config_provider.dart';
import 'package:homizi/core/format/inr.dart';
import 'package:homizi/core/storage/device_string_store.dart';
import 'package:homizi/features/account/account_providers.dart';
import 'package:homizi/features/discovery/domain/listing_match.dart';
import 'package:homizi/features/matching/priority_keys.dart';
import 'package:homizi/features/roommates/roomie/priority_match.dart';
import 'package:homizi/features/search_properties/search_draft.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

const tenantPrioritiesKey = 'flutter.homizi.priorities_tenant';
const hostPrioritiesKey = 'flutter.homizi.priorities_host';

/// How many priorities a new list starts with (P1–P5).
const startingPriorityCount = 5;

// ---------------------------------------------------------------------------
// Tenant side: the values live on [SearchPriorities], which the shared
// listing scorer (#75) reads. These helpers only name, store and seed them.
// ---------------------------------------------------------------------------

String criterionWire(PriorityCriterion criterion) => switch (criterion) {
  PriorityCriterion.budget => 'budget',
  PriorityCriterion.occupancy => 'occupancy',
  PriorityCriterion.location => 'location',
  PriorityCriterion.moveIn => 'move_in',
  PriorityCriterion.gender => 'gender',
  PriorityCriterion.propertyType => 'property_type',
  PriorityCriterion.lifestyle => 'lifestyle',
  PriorityCriterion.furnishing => 'furnishing',
};

/// Query value from a match prompt, such as `location` or `lifestyle`.
PriorityCriterion? criterionForFocus(String raw) {
  final known = criterionFromWire(raw);
  if (known != null) {
    return known;
  }
  return switch (raw) {
    'commute' => PriorityCriterion.location,
    'smoking' || 'food' || 'pets' || 'schedule' => PriorityCriterion.lifestyle,
    _ => null,
  };
}

PriorityCriterion? criterionFromWire(String raw) {
  for (final criterion in PriorityCriterion.values) {
    if (criterionWire(criterion) == raw) {
      return criterion;
    }
  }
  return null;
}

/// Short row title, as on the priorities board.
String criterionTitle(PriorityCriterion criterion) => switch (criterion) {
  PriorityCriterion.budget => 'Budget range',
  PriorityCriterion.location => 'Location & commute',
  PriorityCriterion.occupancy => 'Occupancy type',
  PriorityCriterion.propertyType => 'Property type',
  PriorityCriterion.moveIn => 'Move-in date',
  PriorityCriterion.gender => 'Flatmate gender',
  PriorityCriterion.lifestyle => 'Lifestyle & habits',
  PriorityCriterion.furnishing => 'Furnishing',
};

/// Shown when a priority row has no saved answer.
const priorityUnsetLabel = 'Not set — tap to answer';

/// The value line under a row title.
String criterionValue(SearchPriorities p, PriorityCriterion criterion) {
  if (!priorityCriterionAnswered(p, criterion)) {
    return priorityUnsetLabel;
  }
  return switch (criterion) {
    PriorityCriterion.budget =>
      '${formatInr(p.budgetMinInr)} – ${formatInr(p.budgetMaxInr)}',
    PriorityCriterion.location =>
      p.locations.isEmpty
          ? 'Anywhere in ${p.city}'
          : [
              p.locations.join(', '),
              if (p.city.trim().isNotEmpty) p.city.trim(),
            ].join(', '),
    PriorityCriterion.occupancy => switch (p.occupancy) {
      'shared' => 'Shared occupancy',
      'any' => 'Single or shared',
      _ => 'Single occupancy',
    },
    PriorityCriterion.propertyType =>
      p.propertyTypes.map(propertyTypeLabel).join(' / '),
    PriorityCriterion.moveIn => 'From ${dayLabel(p.moveIn)}',
    PriorityCriterion.gender => switch (p.gender) {
      'women' => 'Women',
      'men' => 'Men',
      'same' => 'Same as me',
      _ => 'Any',
    },
    PriorityCriterion.lifestyle => lifestyleLine(p),
    PriorityCriterion.furnishing => switch (p.furnishing) {
      'semi_furnished' => 'Semi-furnished',
      'unfurnished' => 'Unfurnished',
      _ => 'Furnished',
    },
  };
}

String lifestyleLine(SearchPriorities p) {
  final parts = <String>[
    if (p.smoking == 'no') 'Non-smoker',
    if (p.smoking == 'yes') 'Smoker',
    if (p.smoking == 'occasional') 'Occasional smoker',
    if (p.drinking == 'no') 'Non-drinker',
    if (p.drinking == 'yes') 'Drinks',
    if (p.drinking == 'occasional') 'Occasional drinker',
    if (p.food == 'vegetarian') 'Vegetarian',
    if (p.food == 'non_vegetarian') 'Non-veg',
    if (p.food == 'both') 'Both',
    if (p.pets == 'avoid') 'No pets',
    if (p.pets == 'ok') 'Pets ok',
    if (p.pets == 'required') 'Has pets',
    if (p.schedule == 'early') 'Early schedule',
    if (p.schedule == 'flexible') 'Flexible schedule',
    if (p.schedule == 'night') 'Night schedule',
    if (p.workStyle == 'home') 'Works from home',
    if (p.workStyle == 'hybrid') 'Hybrid',
    if (p.workStyle == 'office') 'Office',
  ];
  return parts.isEmpty ? 'Not set' : parts.join(', ');
}

String propertyTypeLabel(String value) => switch (value) {
  'flat' => 'Flat / BHK',
  'pg' => 'PG',
  'shared_room' => 'Shared room',
  _ => value,
};

const _monthNames = [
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

String dayLabel(DateTime day) =>
    '${day.day} ${_monthNames[day.month - 1]} ${day.year}';

/// A row counts as ready when it has a value that can be scored.
bool criterionReady(SearchPriorities p, PriorityCriterion criterion) =>
    priorityCriterionAnswered(p, criterion);

/// Share of ranked rows that are ready, 0–100.
int matchReadiness(SearchPriorities p) {
  final rows = p.activeOrdered;
  if (rows.isEmpty) {
    return 0;
  }
  final ready = rows.where((c) => criterionReady(p, c)).length;
  return (ready * 100 / rows.length).round();
}

/// Moves [criterion] into the ranked list, just after the last ranked row.
SearchPriorities addCriterion(SearchPriorities p, PriorityCriterion criterion) {
  if (p.isActive(criterion)) {
    return p;
  }
  final active = [...p.activeOrdered, criterion];
  return withActiveOrder(p, active);
}

/// Takes [criterion] out of the ranked list.
SearchPriorities removeCriterion(
  SearchPriorities p,
  PriorityCriterion criterion,
) {
  final active = [
    for (final item in p.activeOrdered)
      if (item != criterion) item,
  ];
  return withActiveOrder(
    p,
    active,
  ).copyWith(mustHave: {...p.mustHave}..remove(criterion));
}

/// Ranked rows take P1…Pn in [active] order; the rest follow.
SearchPriorities withActiveOrder(
  SearchPriorities p,
  List<PriorityCriterion> active,
) {
  final rest = [
    for (final item in p.ordered)
      if (!active.contains(item)) item,
  ];
  final all = [...active, ...rest];
  return p.copyWith(
    ranks: {for (var i = 0; i < all.length; i++) all[i]: i + 1},
    active: active.toSet(),
  );
}

SearchPriorities reorderActive(SearchPriorities p, int oldIndex, int newIndex) {
  final active = [...p.activeOrdered];
  if (oldIndex < 0 || oldIndex >= active.length) {
    return p;
  }
  final moved = active.removeAt(oldIndex);
  var target = newIndex > oldIndex ? newIndex - 1 : newIndex;
  target = target.clamp(0, active.length);
  active.insert(target, moved);
  return withActiveOrder(p, active);
}

SearchPriorities toggleMustHave(
  SearchPriorities p,
  PriorityCriterion criterion,
) {
  final next = {...p.mustHave};
  if (!next.remove(criterion)) {
    next.add(criterion);
  }
  return p.copyWith(mustHave: next);
}

/// The legacy rank list (`priority_rank`, [SavedRanks]) for the same order.
List<PriorityKey> legacyTenantOrder(SearchPriorities p) {
  final keys = <PriorityKey>[];
  for (final criterion in p.activeOrdered) {
    final key = switch (criterion) {
      PriorityCriterion.budget => PriorityKey.budget,
      PriorityCriterion.location => PriorityKey.location,
      PriorityCriterion.occupancy => PriorityKey.occupancy,
      PriorityCriterion.propertyType => PriorityKey.propertyType,
      PriorityCriterion.gender => PriorityKey.gender,
      PriorityCriterion.lifestyle => PriorityKey.lifestyle,
      PriorityCriterion.furnishing => PriorityKey.furnishing,
      PriorityCriterion.moveIn => null,
    };
    if (key != null) {
      keys.add(key);
    }
  }
  for (final key in tenantPriorityOrder) {
    if (!keys.contains(key)) {
      keys.add(key);
    }
  }
  return keys;
}

/// A first list built from what the person already asked for: the last
/// search (#80/#82) and the saved requirement. Nothing is made up; a value
/// the person never gave keeps the neutral starting value.
/// Five ranked rows, with no sample budget, city, or habit filled in.
SearchPriorities blankTenantPriorities() {
  return const SearchPriorities(active: <PriorityCriterion>{});
}

/// Ranks only criteria the person already answered. Invented sample
/// values stay off the list until they add a row.
SearchPriorities activateAnsweredPriorities(SearchPriorities p) {
  if (p.saved && p.active != null && p.active!.isNotEmpty) {
    return p;
  }
  if (p.active != null && p.active!.isNotEmpty) {
    return p;
  }
  const prefer = [
    PriorityCriterion.budget,
    PriorityCriterion.location,
    PriorityCriterion.occupancy,
    PriorityCriterion.propertyType,
    PriorityCriterion.moveIn,
    PriorityCriterion.gender,
    PriorityCriterion.lifestyle,
    PriorityCriterion.furnishing,
  ];
  final ranked = [
    for (final c in prefer)
      if (priorityCriterionAnswered(p, c)) c,
  ];
  if (ranked.isEmpty) {
    return p.copyWith(active: const <PriorityCriterion>{});
  }
  return withActiveOrder(p, ranked);
}

SearchPriorities seedTenantPriorities({
  required DetailedRequirement requirement,
  PropertySearch? search,
}) {
  var p = blankTenantPriorities();
  final min = requirement.budgetMinInr;
  final max = requirement.budgetMaxInr;
  if (min != null && max != null && min > 0 && max >= min) {
    p = p.copyWith(budgetMinInr: min, budgetMaxInr: max);
  }
  final places = [
    for (final place in requirement.localities)
      if (place.trim().isNotEmpty) place.trim(),
  ];
  if (places.isNotEmpty) {
    p = p.copyWith(locations: places);
  }
  if (requirement.city.trim().length >= 2) {
    p = p.copyWith(city: requirement.city.trim());
  }
  final moveIn = requirement.moveInDate;
  if (moveIn != null) {
    p = p.copyWith(
      moveInYear: moveIn.year,
      moveInMonth: moveIn.month,
      moveInDay: moveIn.day,
    );
  }
  final furnishing = requirement.furnishing;
  if (furnishing == 'furnished' ||
      furnishing == 'semi_furnished' ||
      furnishing == 'unfurnished') {
    p = p.copyWith(furnishing: furnishing);
  }
  if (search != null) {
    p = applySearch(p, search);
  }
  const prefer = [
    PriorityCriterion.budget,
    PriorityCriterion.location,
    PriorityCriterion.occupancy,
    PriorityCriterion.propertyType,
    PriorityCriterion.moveIn,
    PriorityCriterion.gender,
    PriorityCriterion.lifestyle,
    PriorityCriterion.furnishing,
  ];
  final ranked = [
    for (final c in prefer)
      if (priorityCriterionAnswered(p, c)) c,
  ];
  if (ranked.isNotEmpty) {
    p = withActiveOrder(p, ranked);
  }
  return p;
}

/// The values from a saved search, keeping ranks and must-haves.
SearchPriorities applySearch(SearchPriorities p, PropertySearch search) {
  final asked = search.toRequirement();
  final place = search.placeQuery.trim();
  final moveIn = asked.moveInDate;
  return p.copyWith(
    budgetMinInr: search.budgetMinInr > 0 ? search.budgetMinInr : null,
    budgetMaxInr: search.budgetMaxInr > 0 ? search.budgetMaxInr : null,
    locations: place.isNotEmpty
        ? [place.split(',').first.trim()]
        : (asked.localities.isNotEmpty ? asked.localities : null),
    city: asked.city.trim().isNotEmpty ? asked.city.trim() : null,
    occupancy: switch (search.occupancy) {
      OccupancyChoice.sharedRoom => 'shared',
      OccupancyChoice.anyBudget => 'any',
      _ => 'single',
    },
    moveInYear: moveIn?.year,
    moveInMonth: moveIn?.month,
    moveInDay: moveIn?.day,
    gender: switch (search.gender) {
      FlatmateGender.male => 'men',
      FlatmateGender.female => 'women',
      _ => null,
    },
    smoking: switch (search.smoking) {
      LifestyleChoice.yes => 'yes',
      LifestyleChoice.occasional => 'occasional',
      LifestyleChoice.no => 'no',
      LifestyleChoice.noPreference => null,
    },
    drinking: switch (search.drinking) {
      LifestyleChoice.yes => 'yes',
      LifestyleChoice.occasional => 'occasional',
      LifestyleChoice.no => 'no',
      LifestyleChoice.noPreference => null,
    },
    food: switch (search.food) {
      FoodChoice.veg => 'vegetarian',
      FoodChoice.nonVeg => 'non_vegetarian',
      FoodChoice.both => 'both',
      FoodChoice.noPreference => null,
    },
    furnishing: switch (search.furnishing) {
      FurnishingChoice.semi => 'semi_furnished',
      FurnishingChoice.unfurnished => 'unfurnished',
      FurnishingChoice.furnished => 'furnished',
      FurnishingChoice.anyBudget => null,
    },
  );
}

/// True when the last search asked for a different budget or place.
bool searchDiffers(SearchPriorities p, PropertySearch search) {
  final next = applySearch(p, search);
  return next.budgetMinInr != p.budgetMinInr ||
      next.budgetMaxInr != p.budgetMaxInr ||
      next.locations.join('|') != p.locations.join('|');
}

Map<String, Object?> tenantPrioritiesToJson(SearchPriorities p) => {
  'order': [for (final c in p.ordered) criterionWire(c)],
  'active': [for (final c in p.activeOrdered) criterionWire(c)],
  'must_have': [
    for (final c in p.activeOrdered)
      if (p.isMustHave(c)) criterionWire(c),
  ],
  'budget_min_inr': p.budgetMinInr,
  'budget_max_inr': p.budgetMaxInr,
  'occupancy': p.occupancy,
  'locations': p.locations,
  'city': p.city,
  if (p.hasMoveIn) 'move_in': _date(p.moveIn),
  'gender': p.gender,
  'property_types': p.propertyTypes,
  'furnishing': p.furnishing,
  'smoking': p.smoking,
  'drinking': p.drinking,
  'food': p.food,
  'pets': p.pets,
  'schedule': p.schedule,
  'work_style': p.workStyle,
  'tidy': p.tidy,
  'guests': p.guests,
  'cooking': p.cooking,
};

SearchPriorities? tenantPrioritiesFromJson(Object? raw) {
  if (raw is! Map) {
    return null;
  }
  final map = Map<String, Object?>.from(raw);
  // Rows from the database may carry a text or numeric value where a list or
  // a number is expected. A cast here used to throw and leave the priorities
  // page loading forever, so every read is tolerant.
  List<String> strings(String key) {
    final raw = map[key];
    return [
      for (final item in (raw is List ? raw : const <Object?>[])) '$item',
    ];
  }

  final order = [
    for (final wire in strings('order'))
      if (criterionFromWire(wire) != null) criterionFromWire(wire)!,
  ];
  for (final c in PriorityCriterion.values) {
    if (!order.contains(c)) {
      order.add(c);
    }
  }
  final active = <PriorityCriterion>{
    for (final wire in strings('active'))
      if (criterionFromWire(wire) != null) criterionFromWire(wire)!,
  };
  final must = <PriorityCriterion>{
    for (final wire in strings('must_have'))
      if (criterionFromWire(wire) != null) criterionFromWire(wire)!,
  };
  final moveIn = DateTime.tryParse('${map['move_in'] ?? ''}');
  int? number(String key) {
    final value = map[key];
    if (value is num) {
      return value.toInt();
    }
    return value is String ? num.tryParse(value)?.toInt() : null;
  }

  String text(String key, String fallback) {
    final value = map[key];
    return value is String && value.isNotEmpty ? value : fallback;
  }

  const base = SearchPriorities();
  return SearchPriorities(
    saved: true,
    ranks: {for (var i = 0; i < order.length; i++) order[i]: i + 1},
    active: map.containsKey('active') ? active : null,
    mustHave: must,
    budgetMinInr: number('budget_min_inr') ?? base.budgetMinInr,
    budgetMaxInr: number('budget_max_inr') ?? base.budgetMaxInr,
    occupancy: text('occupancy', base.occupancy),
    locations: strings('locations'),
    city: text('city', ''),
    moveInYear: moveIn?.year ?? base.moveInYear,
    moveInMonth: moveIn?.month ?? base.moveInMonth,
    moveInDay: moveIn?.day ?? base.moveInDay,
    gender: text('gender', base.gender),
    propertyTypes: strings('property_types'),
    furnishing: text('furnishing', base.furnishing),
    smoking: text('smoking', base.smoking),
    drinking: text('drinking', base.drinking),
    food: text('food', base.food),
    pets: text('pets', base.pets),
    schedule: text('schedule', base.schedule),
    workStyle: text('work_style', base.workStyle),
    tidy: text('tidy', base.tidy),
    guests: text('guests', base.guests),
    cooking: text('cooking', base.cooking),
  );
}

String _date(DateTime day) =>
    '${day.year.toString().padLeft(4, '0')}-'
    '${day.month.toString().padLeft(2, '0')}-'
    '${day.day.toString().padLeft(2, '0')}';

// ---------------------------------------------------------------------------
// Host side: the preferred tenant profile.
// ---------------------------------------------------------------------------

enum HostCriterion {
  budget,
  moveIn,
  workingProfessional,
  vegetarian,
  genderAge,
  nonSmoker,
  nonDrinker,
  longStay,
}

const hostCriterionStartingOrder = HostCriterion.values;

String hostCriterionWire(HostCriterion c) => switch (c) {
  HostCriterion.budget => 'budget',
  HostCriterion.moveIn => 'move_in',
  HostCriterion.workingProfessional => 'working_professional',
  HostCriterion.vegetarian => 'vegetarian',
  HostCriterion.genderAge => 'gender_age',
  HostCriterion.nonSmoker => 'non_smoker',
  HostCriterion.nonDrinker => 'non_drinker',
  HostCriterion.longStay => 'long_stay',
};

HostCriterion? hostCriterionFromWire(String raw) {
  for (final c in HostCriterion.values) {
    if (hostCriterionWire(c) == raw) {
      return c;
    }
  }
  return null;
}

String hostCriterionTitle(HostCriterion c) => switch (c) {
  HostCriterion.budget => 'Tenant budget',
  HostCriterion.moveIn => 'Move-in date',
  HostCriterion.workingProfessional => 'Working professional',
  HostCriterion.vegetarian => 'Vegetarian',
  HostCriterion.genderAge => 'Gender & age',
  HostCriterion.nonSmoker => 'Non-smoker',
  HostCriterion.nonDrinker => 'Non-drinker',
  HostCriterion.longStay => 'Long stay (11+ months)',
};

String hostCriterionHint(HostCriterion c) => switch (c) {
  HostCriterion.budget => 'Preferred rent range',
  HostCriterion.moveIn => 'When they can join',
  HostCriterion.workingProfessional => 'Employed / full-time',
  HostCriterion.vegetarian => 'Veg lifestyle',
  HostCriterion.genderAge => 'Preferred gender and age range',
  HostCriterion.nonSmoker => 'Does not smoke',
  HostCriterion.nonDrinker => 'Does not drink',
  HostCriterion.longStay => 'Stays 11 months or more',
};

class HostTenantPriorities {
  const HostTenantPriorities({
    this.order = hostCriterionStartingOrder,
    this.active = const <HostCriterion>{},
    this.mustHave = const <HostCriterion>{},
    this.budgetMinInr = 0,
    this.budgetMaxInr = 0,
    this.moveInFrom,
    this.moveInTo,
    this.gender = 'any',
    this.ageMin = 0,
    this.ageMax = 0,
    this.propertyId,
    this.propertyLabel = '',
    this.saved = false,
  });

  final List<HostCriterion> order;
  final Set<HostCriterion> active;
  final Set<HostCriterion> mustHave;
  final int budgetMinInr;
  final int budgetMaxInr;
  final DateTime? moveInFrom;
  final DateTime? moveInTo;

  /// any, male, or female.
  final String gender;
  final int ageMin;
  final int ageMax;
  final String? propertyId;
  final String propertyLabel;
  final bool saved;

  List<HostCriterion> get activeOrdered => [
    for (final c in order)
      if (active.contains(c)) c,
  ];

  bool isMustHave(HostCriterion c) =>
      active.contains(c) && mustHave.contains(c);

  HostTenantPriorities copyWith({
    List<HostCriterion>? order,
    Set<HostCriterion>? active,
    Set<HostCriterion>? mustHave,
    int? budgetMinInr,
    int? budgetMaxInr,
    DateTime? moveInFrom,
    DateTime? moveInTo,
    String? gender,
    int? ageMin,
    int? ageMax,
    String? propertyId,
    String? propertyLabel,
    bool? saved,
  }) {
    return HostTenantPriorities(
      order: order ?? this.order,
      active: active ?? this.active,
      mustHave: mustHave ?? this.mustHave,
      budgetMinInr: budgetMinInr ?? this.budgetMinInr,
      budgetMaxInr: budgetMaxInr ?? this.budgetMaxInr,
      moveInFrom: moveInFrom ?? this.moveInFrom,
      moveInTo: moveInTo ?? this.moveInTo,
      gender: gender ?? this.gender,
      ageMin: ageMin ?? this.ageMin,
      ageMax: ageMax ?? this.ageMax,
      propertyId: propertyId ?? this.propertyId,
      propertyLabel: propertyLabel ?? this.propertyLabel,
      saved: saved ?? this.saved,
    );
  }

  /// Ranked rows first, in their order; the rest after.
  HostTenantPriorities withActiveOrder(List<HostCriterion> ranked) {
    return copyWith(
      order: [
        ...ranked,
        for (final c in order)
          if (!ranked.contains(c)) c,
      ],
      active: ranked.toSet(),
    );
  }

  HostTenantPriorities reorder(int oldIndex, int newIndex) {
    final ranked = [...activeOrdered];
    if (oldIndex < 0 || oldIndex >= ranked.length) {
      return this;
    }
    final moved = ranked.removeAt(oldIndex);
    var target = newIndex > oldIndex ? newIndex - 1 : newIndex;
    target = target.clamp(0, ranked.length);
    ranked.insert(target, moved);
    return withActiveOrder(ranked);
  }

  HostTenantPriorities add(HostCriterion c) =>
      active.contains(c) ? this : withActiveOrder([...activeOrdered, c]);

  HostTenantPriorities remove(HostCriterion c) {
    final ranked = [
      for (final item in activeOrdered)
        if (item != c) item,
    ];
    return withActiveOrder(ranked).copyWith(mustHave: {...mustHave}..remove(c));
  }

  HostTenantPriorities toggleMustHave(HostCriterion c) {
    final next = {...mustHave};
    if (!next.remove(c)) {
      next.add(c);
    }
    return copyWith(mustHave: next);
  }

  /// Ties the list to one of the host's own homes. Never invents answers.
  HostTenantPriorities forProperty({
    required String id,
    required String label,
    required int rentInr,
    DateTime? availableFrom,
    DateTime? today,
  }) {
    return copyWith(propertyId: id, propertyLabel: label);
  }

  /// The legacy host rank list (`priority_rank`, [SavedRanks]).
  List<PriorityKey> get legacyOrder {
    final keys = <PriorityKey>[];
    for (final c in activeOrdered) {
      final key = switch (c) {
        HostCriterion.budget => PriorityKey.budget,
        HostCriterion.workingProfessional => PriorityKey.tenantProfile,
        HostCriterion.vegetarian => PriorityKey.lifestyle,
        HostCriterion.genderAge => PriorityKey.gender,
        HostCriterion.moveIn || HostCriterion.longStay => PriorityKey.lease,
        HostCriterion.nonSmoker ||
        HostCriterion.nonDrinker => PriorityKey.rules,
      };
      if (!keys.contains(key)) {
        keys.add(key);
      }
    }
    for (final key in hostPriorityOrder) {
      if (!keys.contains(key)) {
        keys.add(key);
      }
    }
    return keys;
  }

  String valueLine(HostCriterion c) {
    return switch (c) {
      HostCriterion.budget =>
        budgetMaxInr <= 0
            ? 'Not set'
            : '${formatInr(budgetMinInr)} – ${formatInr(budgetMaxInr)} / month',
      HostCriterion.moveIn =>
        moveInFrom == null
            ? 'Not set'
            : '${dayLabel(moveInFrom!)} – ${dayLabel(moveInTo ?? moveInFrom!)}',
      HostCriterion.workingProfessional => 'Employed or full-time',
      HostCriterion.vegetarian => 'Vegetarian tenants',
      HostCriterion.genderAge =>
        (ageMin <= 0 || ageMax <= 0)
            ? 'Not set'
            : '${switch (gender) {
                'male' => 'Male',
                'female' => 'Female',
                _ => 'Any gender',
              }}, $ageMin–$ageMax years',
      HostCriterion.nonSmoker => 'Does not smoke',
      HostCriterion.nonDrinker => 'Does not drink',
      HostCriterion.longStay => '11 months or more',
    };
  }

  Map<String, Object?> toJson() => {
    'order': [for (final c in order) hostCriterionWire(c)],
    'active': [for (final c in activeOrdered) hostCriterionWire(c)],
    'must_have': [
      for (final c in activeOrdered)
        if (isMustHave(c)) hostCriterionWire(c),
    ],
    'budget_min_inr': budgetMinInr,
    'budget_max_inr': budgetMaxInr,
    'move_in_from': moveInFrom == null ? null : _date(moveInFrom!),
    'move_in_to': moveInTo == null ? null : _date(moveInTo!),
    'gender': gender,
    'age_min': ageMin,
    'age_max': ageMax,
    'property_id': propertyId,
    'property_label': propertyLabel,
  };

  static HostTenantPriorities? fromJson(Object? raw) {
    if (raw is! Map) {
      return null;
    }
    final map = Map<String, Object?>.from(raw);
    List<HostCriterion> list(String key) => [
      for (final item in (map[key] as List?) ?? const [])
        if (hostCriterionFromWire('$item') != null)
          hostCriterionFromWire('$item')!,
    ];
    final order = list('order');
    for (final c in HostCriterion.values) {
      if (!order.contains(c)) {
        order.add(c);
      }
    }
    final active = list('active').toSet();
    int number(String key, int fallback) =>
        (map[key] as num?)?.toInt() ?? fallback;
    return HostTenantPriorities(
      order: order,
      active: active,
      mustHave: list('must_have').toSet(),
      budgetMinInr: number('budget_min_inr', 0),
      budgetMaxInr: number('budget_max_inr', 0),
      moveInFrom: DateTime.tryParse('${map['move_in_from'] ?? ''}'),
      moveInTo: DateTime.tryParse('${map['move_in_to'] ?? ''}'),
      gender: '${map['gender'] ?? 'any'}',
      ageMin: number('age_min', 0),
      ageMax: number('age_max', 0),
      propertyId: map['property_id'] as String?,
      propertyLabel: '${map['property_label'] ?? ''}',
      saved: true,
    );
  }
}

// ---------------------------------------------------------------------------
// Storage: a signed-in account reads and writes the database only
// (priority_preferences + match_preferences). Demo sessions keep a copy
// on the device.
// ---------------------------------------------------------------------------

abstract interface class PriorityLocal {
  Future<String?> read(String key);

  Future<void> write(String key, String value);
}

class MemoryPriorityLocal implements PriorityLocal {
  final values = <String, String>{};

  @override
  Future<String?> read(String key) async => values[key];

  @override
  Future<void> write(String key, String value) async {
    values[key] = value;
  }
}

class DevicePriorityLocal implements PriorityLocal {
  const DevicePriorityLocal();

  @override
  Future<String?> read(String key) => readDeviceString(key);

  @override
  Future<void> write(String key, String value) async {
    await writeDeviceString(key, value);
  }
}

abstract interface class PriorityRemote {
  /// True when the row reached the server.
  Future<bool> save(String side, Map<String, Object?> json);

  Future<Map<String, Object?>?> load(String side);
}

class SkippingPriorityRemote implements PriorityRemote {
  const SkippingPriorityRemote();

  @override
  Future<bool> save(String side, Map<String, Object?> json) async => false;

  @override
  Future<Map<String, Object?>?> load(String side) async => null;
}

/// Reads and writes the database only.
///
/// * match_preferences is what the rules engine reads (flat_fit_as,
///   mate_direction). Each factor goes to the side that accepts it
///   ([RegistrationRepository.mirrorMatch]), with the real must-haves.
/// * priority_preferences keeps the screen's own rows (occupancy, lifestyle,
///   the full order) so the list comes back exactly as saved after a reload.
class SupabasePriorityRemote implements PriorityRemote {
  const SupabasePriorityRemote();

  @override
  Future<bool> save(String side, Map<String, Object?> json) async {
    final client = Supabase.instance.client;
    final userId = client.auth.currentUser?.id;
    if (userId == null || userId.isEmpty) {
      return false;
    }
    final row = priorityRowFromJson(json);
    try {
      await RegistrationRepository.mirrorMatch(
        side: side,
        ranked: row.ranked,
        mustHave: row.mustHave,
        flexible: row.flexible,
      );
    } on Object catch (error) {
      debugPrint('match_preferences: $error');
      return false;
    }
    try {
      if (row.ranked.every((key) => key == priorityAmenitiesWire)) {
        await client
            .from('priority_preferences')
            .delete()
            .eq('user_id', userId)
            .eq('side', side);
      } else {
        await client.from('priority_preferences').upsert({
          'user_id': userId,
          'side': side,
          'ranked': [
            for (final key in row.ranked)
              if (key != priorityAmenitiesWire) key,
          ],
          'must_have': [
            for (final key in row.mustHave)
              if (key != priorityAmenitiesWire) key,
          ],
          'order_all': row.order,
          'prefs': const <String, Object?>{},
        });
      }
    } on Object catch (error) {
      // The engine row above is what matching reads. This row only keeps
      // the screen order, so a failure here is logged, not fatal.
      debugPrint('priority_preferences: $error');
    }
    return true;
  }

  @override
  Future<Map<String, Object?>?> load(String side) async {
    try {
      final client = Supabase.instance.client;
      final userId = client.auth.currentUser?.id;
      if (userId == null || userId.isEmpty) {
        return null;
      }
      final saved = await client
          .from('priority_preferences')
          .select('ranked, must_have, order_all')
          .eq('user_id', userId)
          .eq('side', side)
          .maybeSingle();
      if (saved != null) {
        return priorityJsonFromRow(saved);
      }
      final match = await RegistrationRepository.loadMatch(side);
      if (match == null) {
        return null;
      }
      if (side == 'host') {
        return {
          'order': match['ranked'],
          'active': match['ranked'],
          'must_have': match['must_have'],
          if (match['flexible'] != null) 'flexible': match['flexible'],
        };
      }
      final mate = await RegistrationRepository.loadMatch('flatmate');
      return tenantPriorityJsonFromEngine(tenant: match, flatmate: mate);
    } on Object {
      return null;
    }
  }
}

/// The ranked list, must-haves and full order to store, from the screen JSON.
/// Must-haves are always ranked rows; flexible never repeats a must-have
/// (match_preferences check mp_no_overlap).
({
  List<String> ranked,
  List<String> mustHave,
  List<String> flexible,
  List<String> order,
})
priorityRowFromJson(Map<String, Object?> json) {
  List<String> strings(Object? raw) => [
    for (final item in (raw is List ? raw : const <Object?>[]))
      if ('$item'.trim().isNotEmpty) '$item'.trim(),
  ];
  final ranked = <String>[];
  for (final key in strings(json['active'])) {
    if (!ranked.contains(key)) {
      ranked.add(key);
    }
  }
  // Must-have amenities ride after the screen rows; they are an engine
  // factor (flat_fit 'amenities'), not a screen row, so they never push a
  // ranked row out of the top eight.
  final top = [
    ...ranked.where((key) => key != priorityAmenitiesWire).take(8),
    if (ranked.contains(priorityAmenitiesWire)) priorityAmenitiesWire,
  ];
  final must = <String>[];
  for (final key in strings(json['must_have'])) {
    if (top.contains(key) && !must.contains(key)) {
      must.add(key);
    }
  }
  final flexible = [
    for (final key in strings(json['flexible']))
      if (!must.contains(key)) key,
  ];
  final order = <String>[
    for (final key in top)
      if (key != priorityAmenitiesWire) key,
  ];
  for (final key in strings(json['order'])) {
    if (!order.contains(key) && key != priorityAmenitiesWire) {
      order.add(key);
    }
  }
  return (
    ranked: top,
    mustHave: must,
    flexible: flexible,
    order: order.take(8).toList(),
  );
}

/// The engine factor for the tenant's must-have amenities
/// (role_tenant.wanted_amenities). Saved to match_preferences only;
/// priority_preferences keeps the screen rows.
const priorityAmenitiesWire = 'amenities';

/// A priority_preferences row as the screen JSON.
Map<String, Object?> priorityJsonFromRow(Map<String, dynamic> row) {
  List<String> strings(Object? raw) => [
    for (final item in (raw is List ? raw : const <Object?>[])) '$item',
  ];
  final ranked = strings(row['ranked']);
  final order = <String>[...ranked];
  for (final key in strings(row['order_all'])) {
    if (!order.contains(key)) {
      order.add(key);
    }
  }
  return {
    'order': order,
    'active': ranked,
    'must_have': strings(row['must_have']),
  };
}

/// Older accounts only have the engine rows. Maps the tenant (home) row and
/// the flatmate row back to the screen rows. Factors with no screen row are
/// left out; nothing is added that the person did not rank.
Map<String, Object?> tenantPriorityJsonFromEngine({
  required Map<String, dynamic> tenant,
  Map<String, dynamic>? flatmate,
}) {
  String? screenKey(String engine) => switch (engine) {
    'budget' => 'budget',
    'location' || 'commute' => 'location',
    'move_in' => 'move_in',
    'property_type' || 'bhk' => 'property_type',
    'furnishing' => 'furnishing',
    'flatmate_gender' => 'gender',
    'smoking' || 'drinking' || 'cooking' || 'cleanliness' => 'lifestyle',
    _ => null,
  };
  List<String> mapped(Iterable<Object?> raw, {required bool mate}) {
    final out = <String>[];
    for (final item in raw) {
      final key = screenKey('$item');
      if (key == null) {
        continue;
      }
      final mateKey = key == 'gender' || key == 'lifestyle';
      if (mateKey != mate || out.contains(key)) {
        continue;
      }
      out.add(key);
    }
    return out;
  }

  List<Object?> list(Map<String, dynamic>? row, String key) {
    final value = row?[key];
    return value is List ? value : const <Object?>[];
  }

  final ranked = [
    ...mapped(list(tenant, 'ranked'), mate: false),
    ...mapped(list(flatmate, 'ranked'), mate: true),
  ];
  final must = [
    ...mapped(list(tenant, 'must_have'), mate: false),
    ...mapped(list(flatmate, 'must_have'), mate: true),
  ];
  return {
    'order': ranked,
    'active': ranked,
    'must_have': [
      for (final key in must)
        if (ranked.contains(key)) key,
    ],
  };
}

/// Where a save landed, for the confirmation copy.
/// failed: a signed-in save that did not reach the database.
enum PrioritySync { device, account, failed }

class PriorityRepository {
  const PriorityRepository({
    required this.local,
    required this.remote,
    this.deviceCopy = false,
  });

  final PriorityLocal local;
  final PriorityRemote remote;

  /// Demo sessions keep a device copy. A signed-in account uses
  /// match_preferences only.
  final bool deviceCopy;

  Future<SearchPriorities?> readTenant() async {
    final remoteRow = tenantPrioritiesFromJson(await remote.load('tenant'));
    if (remoteRow != null || !deviceCopy) {
      return remoteRow;
    }
    final raw = await local.read(tenantPrioritiesKey);
    return _decode(raw, tenantPrioritiesFromJson);
  }

  /// [mustAmenities]: the person ticked must-have amenities, so the engine
  /// row also ranks the 'amenities' factor as a must-have, after the rows.
  Future<PrioritySync> saveTenant(
    SearchPriorities p, {
    bool mustAmenities = false,
  }) async {
    final json = tenantPrioritiesToJson(p);
    if (mustAmenities) {
      json['active'] = [
        ...?json['active'] as List<Object?>?,
        priorityAmenitiesWire,
      ];
      json['must_have'] = [
        ...?json['must_have'] as List<Object?>?,
        priorityAmenitiesWire,
      ];
    }
    if (await remote.save('tenant', json)) {
      return PrioritySync.account;
    }
    if (!deviceCopy) {
      return PrioritySync.failed;
    }
    await local.write(tenantPrioritiesKey, jsonEncode(json));
    return PrioritySync.device;
  }

  Future<HostTenantPriorities?> readHost() async {
    final remoteRow = HostTenantPriorities.fromJson(await remote.load('host'));
    if (remoteRow != null || !deviceCopy) {
      return remoteRow;
    }
    final raw = await local.read(hostPrioritiesKey);
    return _decode(raw, HostTenantPriorities.fromJson);
  }

  Future<PrioritySync> saveHost(HostTenantPriorities p) async {
    final json = p.toJson();
    if (await remote.save('host', json)) {
      return PrioritySync.account;
    }
    if (!deviceCopy) {
      return PrioritySync.failed;
    }
    await local.write(hostPrioritiesKey, jsonEncode(json));
    return PrioritySync.device;
  }
}

T? _decode<T>(String? raw, T? Function(Object?) parse) {
  if (raw == null || raw.isEmpty) {
    return null;
  }
  try {
    return parse(jsonDecode(raw));
  } on FormatException {
    return null;
  }
}

final priorityRepositoryProvider = Provider<PriorityRepository>((ref) {
  final config = ref.watch(appConfigProvider);
  final demo = ref.watch(forceDemoModeProvider);
  final live = config.connectsToSupabase && !demo;
  return PriorityRepository(
    local: const DevicePriorityLocal(),
    remote: live
        ? const SupabasePriorityRemote()
        : const SkippingPriorityRemote(),
    deviceCopy: !live,
  );
});

/// Where the last save landed. Null before the first save this session.
final prioritySyncProvider =
    NotifierProvider<PrioritySyncController, PrioritySync?>(
      PrioritySyncController.new,
    );

class PrioritySyncController extends Notifier<PrioritySync?> {
  @override
  PrioritySync? build() => null;

  void set(PrioritySync? value) => state = value;
}

/// The host's saved preferred tenant profile. Loads the saved copy once.
final hostTenantPrioritiesProvider =
    NotifierProvider<HostTenantPrioritiesController, HostTenantPriorities>(
      HostTenantPrioritiesController.new,
    );

class HostTenantPrioritiesController extends Notifier<HostTenantPriorities> {
  var _touched = false;

  @override
  HostTenantPriorities build() {
    ref.keepAlive();
    Future<void>.microtask(_restore);
    return const HostTenantPriorities();
  }

  Future<void> _restore() async {
    final saved = await ref.read(priorityRepositoryProvider).readHost();
    if (saved != null && !_touched) {
      state = saved;
    }
  }

  Future<PrioritySync> save(HostTenantPriorities next) async {
    _touched = true;
    state = next.copyWith(saved: true);
    SavedRanks.host = state.legacyOrder;
    return ref.read(priorityRepositoryProvider).saveHost(state);
  }
}
