import 'package:homizi/core/backend/registration_codec.dart';
import 'package:homizi/features/discovery/domain/listing.dart';
import 'package:homizi/features/discovery/domain/listing_match.dart';
import 'package:homizi/features/matching/match_engine.dart';
import 'package:homizi/features/office/office_location.dart';
import 'package:homizi/features/roommates/domain/roommate_traits.dart';
import 'package:homizi/features/roommates/finder/finder_models.dart';
import 'package:homizi/features/roommates/roomie/priority_match.dart';
import 'package:homizi/features/roommates/roomie/roomie_models.dart';
import 'package:homizi/features/search_properties/search_draft.dart';
import 'package:homizi/features/seekers/domain/host_property.dart';
import 'package:homizi/features/seekers/domain/seeker_profile.dart';

/// Turns a [MatchReport] into the card model the existing screens already paint.
ListingMatch listingMatchFromReport(MatchReport report) {
  if (!report.visible) {
    return ListingMatch.hidden(computedAt: report.computedAt);
  }
  return ListingMatch(
    score: report.total,
    factors: [
      for (final factor in report.factors)
        MatchFactor(
          label: factor.label,
          matched: factor.matched,
          detail: factor.detail,
          points: factor.points,
          maxPoints: factor.maxPoints,
          gap: factor.gap != MatchGap.none,
          focus: factor.focus,
        ),
    ],
    computedAt: report.computedAt,
    preferencesUsed: report.preferencesUsed,
    summary: report.summary,
    estimated: report.estimated,
    missesMustHave: report.missesMustHave,
    prompts: [
      for (final factor in report.factors)
        if (factor.gap == MatchGap.seeker &&
            factor.prompt != null &&
            factor.focus != null)
          MatchPrompt(text: factor.prompt!, focus: factor.focus!),
    ],
  );
}

/// Copies rank and must-haves onto [input] once priorities are saved.
///
/// Search fields stay as they are. A must-have the person has not filled is
/// a gap inside [scoreMatch], not a miss.
SeekerMatchInput frameSeeker(
  SeekerMatchInput input,
  SearchPriorities priorities,
) {
  if (!priorities.saved) {
    return input;
  }
  return SeekerMatchInput(
    budgetMinInr: input.budgetMinInr,
    budgetMaxInr: input.budgetMaxInr,
    occupancy: input.occupancy,
    propertyTypes: input.propertyTypes,
    city: input.city,
    localities: input.localities,
    officeLatitude: input.officeLatitude,
    officeLongitude: input.officeLongitude,
    officeLabel: input.officeLabel,
    moveIn: input.moveIn,
    smoking: input.smoking.isNotEmpty
        ? input.smoking
        : prioritySmoking(priorities),
    food: input.food.isNotEmpty ? input.food : priorityFood(priorities),
    pets: input.pets.isNotEmpty ? input.pets : priorityPets(priorities),
    gender: input.gender,
    schedule: input.schedule.isNotEmpty
        ? input.schedule
        : prioritySchedule(priorities),
    mustHave: mustHaveFactors(priorities),
    priorityRank: rankFactors(priorities),
  );
}

MatchFactorId? _factorFor(PriorityCriterion criterion) => switch (criterion) {
  PriorityCriterion.budget => MatchFactorId.budget,
  PriorityCriterion.location => MatchFactorId.commute,
  PriorityCriterion.occupancy => MatchFactorId.occupancy,
  PriorityCriterion.propertyType => MatchFactorId.propertyType,
  PriorityCriterion.moveIn => MatchFactorId.moveIn,
  PriorityCriterion.gender => MatchFactorId.gender,
  PriorityCriterion.lifestyle => MatchFactorId.smoking,
  PriorityCriterion.furnishing => null,
};

List<MatchFactorId?> rankFactors(SearchPriorities priorities) => [
  for (final criterion in priorities.activeOrdered)
    if (priorityCriterionAnswered(priorities, criterion)) _factorFor(criterion),
];

Set<MatchFactorId> mustHaveFactors(SearchPriorities priorities) {
  final ids = <MatchFactorId>{};
  for (final criterion in priorities.activeOrdered) {
    if (!priorities.isMustHave(criterion) ||
        !priorityCriterionAnswered(priorities, criterion)) {
      continue;
    }
    final id = _factorFor(criterion);
    if (id == null) {
      continue;
    }
    ids.add(id);
    if (criterion == PriorityCriterion.lifestyle) {
      ids.add(MatchFactorId.food);
    }
  }
  return ids;
}

/// Smoking, food, and move-in saved on the person who posted the home.
class HostMatchFacts {
  const HostMatchFacts({this.smoking = '', this.moveIn});

  final String smoking;
  final DateTime? moveIn;
}

MatchSubject matchSubjectFromListing(Listing listing, {HostMatchFacts? host}) {
  final listedSmoke = _listingSmoking(listing);
  final listedFood = listing.nonVegAllowed ? 'non_veg' : 'veg';
  return MatchSubject(
    rentInr: listing.rentInr,
    propertyType: listing.propertyType,
    bedrooms: listing.bedrooms,
    occupancyMax: listing.occupancyMax,
    city: listing.city,
    locality: listing.locality,
    latitude: listing.approxLatitude,
    longitude: listing.approxLongitude,
    availableOn: listing.availableOn ?? host?.moveIn,
    smoking: listedSmoke.isEmpty ? (host?.smoking ?? '') : listedSmoke,
    food: listedFood,
    pets: listing.petsAllowed ? 'allowed' : 'none',
    acceptedGenders: listing.preferredTenants,
    schedule: _listingSchedule(listing),
  );
}

/// Signup answers the match sheet should use when a search left them blank.
class SavedMatchAnswers {
  const SavedMatchAnswers({
    this.city = '',
    this.smoking = '',
    this.food = '',
    this.pets = '',
    this.moveIn,
    this.propertyTypes = const [],
  });

  final String city;
  final String smoking;
  final String food;
  final String pets;
  final DateTime? moveIn;
  final List<String> propertyTypes;

  static SavedMatchAnswers fromRows({
    Map<String, dynamic>? identity,
    Map<String, dynamic>? tenant,
    Map<String, dynamic>? lifestyle,
    String? pets,
    String? moveInLabel,
    List<String> lookingFor = const [],
  }) {
    final city =
        _savedText(identity?['current_city']) ??
        _savedText(tenant?['search_city']) ??
        '';
    final looking = lookingFor.isNotEmpty
        ? lookingFor
        : [for (final item in _savedList(tenant?['looking_for'])) item];
    return SavedMatchAnswers(
      city: city,
      smoking: savedSmoke(lifestyle?['smoking']?.toString()),
      food: savedFood(lifestyle?['food']?.toString()),
      pets: savedPets(pets),
      moveIn: _savedDay(tenant?['move_in_date']) ?? _savedDay(moveInLabel),
      propertyTypes: savedPropertyTypes(looking),
    );
  }
}

SeekerMatchInput applySavedAnswers(
  SeekerMatchInput input,
  SavedMatchAnswers saved,
) {
  final types = input.propertyTypes.where((type) => type.trim().isNotEmpty);
  return SeekerMatchInput(
    budgetMinInr: input.budgetMinInr,
    budgetMaxInr: input.budgetMaxInr,
    occupancy: input.occupancy,
    propertyTypes: types.isEmpty ? saved.propertyTypes : input.propertyTypes,
    city: input.city.trim().isEmpty ? saved.city : input.city,
    localities: input.localities,
    officeLatitude: input.officeLatitude,
    officeLongitude: input.officeLongitude,
    officeLabel: input.officeLabel,
    moveIn: input.moveIn ?? saved.moveIn,
    smoking: input.smoking.isEmpty ? saved.smoking : input.smoking,
    food: input.food.isEmpty ? saved.food : input.food,
    pets: input.pets.isEmpty ? saved.pets : input.pets,
    gender: input.gender,
    schedule: input.schedule,
    mustHave: input.mustHave,
    priorityRank: input.priorityRank,
  );
}

String savedSmoke(String? raw) {
  return switch (RegistrationCodec.smoke(raw)) {
    'no' => 'never',
    'occasional' => 'sometimes',
    'yes' => 'regularly',
    _ => '',
  };
}

String savedFood(String? raw) {
  return switch (RegistrationCodec.food(raw)) {
    'veg' || 'vegan' => 'veg',
    'eggetarian' => 'eggetarian',
    'non_veg' => 'non_veg',
    _ => '',
  };
}

/// Allowed and "prefer not to say" are fine either way. Not allowed is avoid.
String savedPets(String? raw) {
  final key = (raw ?? '').trim().toLowerCase();
  if (key.isEmpty) {
    return '';
  }
  if (key.contains('not allowed') || key == 'avoid' || key == 'no') {
    return 'avoid';
  }
  if (key.contains('required') || key == 'has') {
    return 'required';
  }
  if (key.contains('allowed') ||
      key.contains('prefer not') ||
      key == 'ok' ||
      key == 'undisclosed') {
    return 'ok';
  }
  return '';
}

List<String> savedPropertyTypes(List<String> looking) {
  final types = <String>[];
  for (final raw in looking) {
    final key = RegistrationCodec.lookingFor(raw) ?? raw.trim().toLowerCase();
    final type = switch (key) {
      'entire_home' || 'apartment' || 'flat' => 'apartment',
      'private_room' => 'private_room',
      'shared_room' => 'shared_room',
      'pg' => 'pg',
      _ => '',
    };
    if (type.isNotEmpty && !types.contains(type)) {
      types.add(type);
    }
  }
  return types;
}

String? _savedText(Object? value) {
  if (value is! String) {
    return null;
  }
  final text = value.trim();
  return text.length >= 2 ? text : null;
}

List<String> _savedList(Object? value) {
  if (value is! List) {
    return const [];
  }
  return [
    for (final item in value)
      if (item.toString().trim().isNotEmpty) item.toString().trim(),
  ];
}

DateTime? _savedDay(Object? value) {
  final text = value?.toString().trim() ?? '';
  if (text.length < 8) {
    return null;
  }
  return DateTime.tryParse(text.length >= 10 ? text.substring(0, 10) : text);
}

HostMatchFacts hostFactsFromCard(Map<String, dynamic> card) {
  final lifestyle = card['lifestyle'] is Map
      ? Map<String, dynamic>.from(card['lifestyle'] as Map)
      : const <String, dynamic>{};
  return HostMatchFacts(
    smoking: savedSmoke(
      lifestyle['smoking']?.toString() ?? card['smoking']?.toString(),
    ),
    moveIn: _savedDay(card['move_in_date']),
  );
}

SeekerMatchInput seekerFromRequirement(
  DetailedRequirement requirement, {
  OfficeLocation? office,
  RoomieBrief? brief,
}) {
  return _withOffice(
    SeekerMatchInput(
      budgetMinInr: requirement.budgetMinInr,
      budgetMaxInr: requirement.budgetMaxInr,
      propertyTypes: requirement.propertyTypes,
      city: requirement.city,
      localities: requirement.localities,
      moveIn: requirement.moveInDate,
      food: switch (requirement.foodRule) {
        'veg_only' => 'veg',
        'non_veg_ok' => 'non_veg',
        _ => '',
      },
      pets: switch (requirement.petsRule) {
        'required' => 'required',
        'avoid' => 'avoid',
        _ => '',
      },
      gender: requirement.householdRule ?? '',
    ),
    office,
    brief,
  );
}

SeekerMatchInput seekerFromSearch(
  PropertySearch search, {
  OfficeLocation? office,
  RoomieBrief? brief,
}) {
  final filters = search.toListingFilters();
  return _withOffice(
    SeekerMatchInput(
      budgetMinInr: search.budgetMinInr,
      budgetMaxInr: search.budgetMaxInr,
      occupancy: switch (search.occupancy) {
        OccupancyChoice.entire => 'entire',
        OccupancyChoice.sharedRoom => 'shared',
        OccupancyChoice.separateRoom || OccupancyChoice.masterWc => 'single',
        OccupancyChoice.anyBudget => '',
      },
      propertyTypes: [
        switch (search.propertyKind) {
          PropertyKindChoice.individualHouse => 'independent_house',
          PropertyKindChoice.rk1 => '1rk',
          PropertyKindChoice.bhk1 => '1bhk',
          PropertyKindChoice.bhk2 => '2bhk',
          PropertyKindChoice.bhk3 => '3bhk',
          PropertyKindChoice.anyBudget => '',
        },
        if (filters.propertyType != null) filters.propertyType!,
      ],
      city: filters.city ?? '',
      localities: [if (filters.locality != null) filters.locality!],
      officeLatitude: search.placeLatitude,
      officeLongitude: search.placeLongitude,
      officeLabel: search.placeQuery,
      moveIn: filters.moveInBy,
      smoking: switch (search.smoking) {
        LifestyleChoice.no => 'never',
        LifestyleChoice.occasional => 'sometimes',
        LifestyleChoice.yes => 'regularly',
        LifestyleChoice.noPreference => '',
      },
      food: switch (search.food) {
        FoodChoice.veg => 'veg',
        FoodChoice.nonVeg => 'non_veg',
        FoodChoice.both || FoodChoice.noPreference => '',
      },
      pets: search.rules.contains('Pets allowed') ? 'required' : '',
      gender: switch (search.gender) {
        FlatmateGender.female => 'female',
        FlatmateGender.male => 'male',
        FlatmateGender.lgbtqFriendly => '',
      },
    ),
    search.useOffice ? office : null,
    brief,
  );
}

SeekerMatchInput seekerFromPriorities(
  SearchPriorities priorities, {
  OfficeLocation? office,
  RoomieBrief? brief,
}) {
  return _withOffice(
    SeekerMatchInput(
      budgetMinInr: priorities.budgetMinInr > 0
          ? priorities.budgetMinInr
          : null,
      budgetMaxInr: priorities.budgetMaxInr > 0
          ? priorities.budgetMaxInr
          : null,
      occupancy:
          priorityCriterionAnswered(priorities, PriorityCriterion.occupancy)
          ? priorities.occupancy
          : '',
      propertyTypes: [
        for (final type in priorities.propertyTypes)
          if (type.trim().isNotEmpty)
            if (type == 'flat') 'apartment' else type,
      ],
      city: priorities.city.trim().length >= 2 ? priorities.city.trim() : '',
      localities: [
        for (final place in priorities.locations)
          if (place.trim().isNotEmpty) place.trim(),
      ],
      moveIn: priorities.hasMoveIn
          ? DateTime(
              priorities.moveInYear,
              priorities.moveInMonth,
              priorities.moveInDay,
            )
          : null,
      smoking: prioritySmoking(priorities),
      food: priorityFood(priorities),
      pets: priorityPets(priorities),
      schedule: prioritySchedule(priorities),
      gender: priorityCriterionAnswered(priorities, PriorityCriterion.gender)
          ? priorities.gender
          : '',
      mustHave: mustHaveFactors(priorities),
      priorityRank: rankFactors(priorities),
    ),
    office,
    brief,
  );
}

SeekerMatchInput seekerFromFinder(FinderRequirements requirements) {
  return SeekerMatchInput(
    budgetMinInr: requirements.budgetMin,
    budgetMaxInr: requirements.budgetMax,
    propertyTypes: [_lookingType(requirements.lookingFor)],
    city: requirements.city,
    localities: [
      if (requirements.locality.trim().isNotEmpty) requirements.locality.trim(),
    ],
    moveIn: requirements.moveIn,
    smoking: requirements.smoking,
    food: requirements.diet,
    pets: requirements.petFriendly ? 'ok' : 'avoid',
    gender: requirements.genderPreference,
  );
}

MatchSubject matchSubjectFromFinderPerson(FinderPerson person) {
  final traits = person.traits;
  final place = traits.localities.isEmpty ? '' : traits.localities.first;
  final pin = finderAreaPoint(traits.city, place);
  return MatchSubject(
    budgetMinInr: traits.budgetMinInr,
    budgetMaxInr: traits.budgetMaxInr,
    propertyType: _lookingType(person.lookingFor),
    bedrooms: _rooms(person.lookingFor),
    occupancy: traits.occupancy ?? '',
    city: traits.city,
    locality: place,
    latitude: pin?.latitude,
    longitude: pin?.longitude,
    availableOn: traits.moveIn,
    smoking: traits.smoking ?? '',
    food: traits.food ?? '',
    pets: traits.pets ?? '',
    gender: traits.gender ?? '',
    schedule: traits.sleep ?? traits.wfh ?? '',
  );
}

SeekerMatchInput seekerFromTraits(RoommateTraits traits) {
  return SeekerMatchInput(
    budgetMinInr: traits.budgetMinInr,
    budgetMaxInr: traits.budgetMaxInr,
    occupancy: traits.occupancy ?? '',
    city: traits.city,
    localities: traits.localities,
    moveIn: traits.moveIn,
    smoking: traits.smoking ?? '',
    food: traits.food ?? '',
    pets: traits.pets ?? '',
    gender: traits.genderPreference ?? '',
    schedule: traits.sleep ?? traits.wfh ?? '',
  );
}

MatchSubject matchSubjectFromTraits(RoommateTraits traits) {
  return MatchSubject(
    budgetMinInr: traits.budgetMinInr,
    budgetMaxInr: traits.budgetMaxInr,
    occupancy: traits.occupancy ?? '',
    city: traits.city,
    locality: traits.localities.isEmpty ? '' : traits.localities.first,
    availableOn: traits.moveIn,
    smoking: traits.smoking ?? '',
    food: traits.food ?? '',
    pets: traits.pets ?? '',
    gender: traits.gender ?? '',
    schedule: traits.sleep ?? traits.wfh ?? '',
  );
}

SeekerMatchInput seekerFromPublicProfile(SeekerPublicProfile profile) {
  return SeekerMatchInput(
    budgetMinInr: profile.budgetMinInr,
    budgetMaxInr: profile.budgetMaxInr,
    propertyTypes: [_lookingType(profile.roomType)],
    city: profile.city,
    localities: profile.localities,
    moveIn: profile.moveIn,
    smoking: !profile.lifestyleKnown
        ? ''
        : (profile.smokes ? 'regularly' : 'never'),
    food: !profile.lifestyleKnown
        ? ''
        : (profile.wantsNonVeg ? 'non_veg' : 'veg'),
    pets: !profile.lifestyleKnown ? '' : (profile.hasPets ? 'has' : 'avoid'),
  );
}

MatchSubject matchSubjectFromHostProperty(HostProperty property) {
  return MatchSubject(
    rentInr: property.rentInr,
    propertyType: property.propertyType,
    city: property.city,
    locality: property.locality,
    availableOn: property.availableFrom,
    smoking: property.noSmoking ? 'never' : '',
    food: property.nonVegAllowed ? 'non_veg' : 'veg',
    pets: property.petsAllowed ? 'allowed' : 'none',
  );
}

/// Pins the saved workplace onto [input] when the seeker has not set one.
SeekerMatchInput seekerWithSavedOffice(
  SeekerMatchInput input,
  OfficeLocation? office, {
  RoomieBrief? brief,
}) => _withOffice(input, office, brief);

SeekerMatchInput _withOffice(
  SeekerMatchInput input,
  OfficeLocation? office,
  RoomieBrief? brief,
) {
  final hasPin = input.officeLatitude != null && input.officeLongitude != null;
  final pin = !hasPin && office != null && office.hasCoordinates;
  return SeekerMatchInput(
    budgetMinInr: input.budgetMinInr,
    budgetMaxInr: input.budgetMaxInr,
    occupancy: input.occupancy,
    propertyTypes: input.propertyTypes,
    city: input.city,
    localities: input.localities,
    officeLatitude: pin ? office.latitude : input.officeLatitude,
    officeLongitude: pin ? office.longitude : input.officeLongitude,
    officeLabel: pin ? office.label : input.officeLabel,
    moveIn: input.moveIn,
    smoking: input.smoking.isEmpty ? _briefSmoking(brief) : input.smoking,
    food: input.food.isEmpty ? _briefFood(brief) : input.food,
    pets: input.pets,
    gender: input.gender.isEmpty ? _briefGender(brief) : input.gender,
    schedule: input.schedule,
  );
}

String _briefSmoking(RoomieBrief? brief) {
  return switch (brief?.smoking) {
    'no' => 'never',
    'yes' => 'regularly',
    'occasional' => 'sometimes',
    _ => '',
  };
}

String _briefFood(RoomieBrief? brief) {
  return switch (brief?.food) {
    'vegetarian' => 'veg',
    'non_vegetarian' => 'non_veg',
    _ => '',
  };
}

String prioritySmoking(SearchPriorities priorities) =>
    switch (priorities.smoking) {
      'no' => 'never',
      'yes' => 'regularly',
      'occasional' => 'sometimes',
      _ => '',
    };

String priorityFood(SearchPriorities priorities) => switch (priorities.food) {
  'vegetarian' => 'veg',
  'non_vegetarian' => 'non_veg',
  'both' => 'both',
  _ => '',
};

String priorityPets(SearchPriorities priorities) => switch (priorities.pets) {
  'required' => 'required',
  'ok' => 'ok',
  'avoid' => 'avoid',
  _ => '',
};

String prioritySchedule(SearchPriorities priorities) =>
    switch (priorities.schedule) {
      'early' || 'flexible' || 'night' => priorities.schedule,
      _ => '',
    };

String _briefGender(RoomieBrief? brief) {
  final value = brief?.genderPreference.trim().toLowerCase() ?? '';
  if (value.isEmpty || value == 'any' || value == 'undisclosed') {
    return '';
  }
  return value;
}

String _listingSmoking(Listing listing) {
  final text = listing.restrictions.join(' ').toLowerCase();
  if (text.contains('no smoking')) {
    return 'never';
  }
  if (text.contains('smoking allowed') || text.contains('smokers ok')) {
    return 'regularly';
  }
  return '';
}

String _listingSchedule(Listing listing) {
  final text =
      '${listing.restrictions.join(' ')} ${listing.suitability.join(' ')}'
          .toLowerCase();
  if (text.contains('night')) {
    return 'night';
  }
  if (text.contains('early')) {
    return 'early';
  }
  if (text.contains('flexible') ||
      text.contains('wfh') ||
      text.contains('work from home')) {
    return 'flexible';
  }
  return '';
}

String _lookingType(String raw) {
  final key = raw.trim().toLowerCase().replaceAll(RegExp(r'[^a-z0-9]'), '');
  return switch (key) {
    '1rk' || 'rk1' || 'studio' => '1rk',
    '1bhk' => '1bhk',
    '2bhk' => '2bhk',
    '3bhk' => '3bhk',
    '4bhk' => '4bhk',
    'pg' => 'pg',
    'shared' || 'sharedroom' => 'shared_room',
    'private' || 'privateroom' => 'private_room',
    'house' || 'individualhouse' => 'independent_house',
    _ => raw.trim(),
  };
}

int _rooms(String looking) {
  final key = looking.toLowerCase();
  if (key.contains('1')) {
    return 1;
  }
  if (key.contains('2')) {
    return 2;
  }
  if (key.contains('3')) {
    return 3;
  }
  if (key.contains('4')) {
    return 4;
  }
  return 0;
}
