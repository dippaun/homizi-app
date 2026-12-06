import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:homizi/core/backend/registration_codec.dart';
import 'package:homizi/core/backend/registration_repository.dart';
import 'package:homizi/features/profile_create/profile_create_draft.dart';
import 'package:homizi/features/profile_create/profile_create_store.dart';
import 'package:homizi/features/roommates/roomie/priority_match.dart';
import 'package:homizi/features/session/session_controller.dart';

/// Signup and edit-profile answers for one signed-in user.
///
/// Empty means that field was never answered. `undisclosed` is a real
/// "Prefer not to say". A chosen `any` is a real answer.
class PriorityAnswers {
  const PriorityAnswers({
    this.budgetMin,
    this.budgetMax,
    this.city = '',
    this.localities = const [],
    this.occupancy = '',
    this.propertyTypes = const [],
    this.furnishing = '',
    this.moveIn,
    this.gender = '',
    this.smoking = '',
    this.drinking = '',
    this.food = '',
    this.pets = '',
    this.schedule = '',
    this.workStyle = '',
    this.tidy = '',
    this.guests = '',
    this.cooking = '',
  });

  final int? budgetMin;
  final int? budgetMax;
  final String city;
  final List<String> localities;
  final String occupancy;
  final List<String> propertyTypes;
  final String furnishing;
  final DateTime? moveIn;
  final String gender;
  final String smoking;
  final String drinking;
  final String food;
  final String pets;
  final String schedule;
  final String workStyle;
  final String tidy;
  final String guests;
  final String cooking;

  bool get hasAny =>
      (budgetMin != null && budgetMax != null) ||
      city.trim().length >= 2 ||
      localities.isNotEmpty ||
      occupancy.isNotEmpty ||
      propertyTypes.isNotEmpty ||
      furnishing.isNotEmpty ||
      moveIn != null ||
      gender.isNotEmpty ||
      smoking.isNotEmpty ||
      drinking.isNotEmpty ||
      food.isNotEmpty ||
      pets.isNotEmpty ||
      schedule.isNotEmpty ||
      workStyle.isNotEmpty ||
      tidy.isNotEmpty ||
      guests.isNotEmpty ||
      cooking.isNotEmpty;
}

/// Loads the signed-in user's shared profile. A missing session yields blanks.
final priorityProfileProvider = FutureProvider<PriorityAnswers>((ref) async {
  final uid = ref.watch(sessionProvider.select((session) => session.userId));
  final lifestyle = await RegistrationRepository.ownLifestyle();
  final tenant = await RegistrationRepository.ownTenant();
  final identity = await RegistrationRepository.ownIdentity();
  final details = await RegistrationRepository.ownProfileDetails();
  if (ref.read(sessionProvider).userId != uid) {
    return const PriorityAnswers();
  }
  final store = ref.read(profileCreateStoreProvider);
  await store.restoreDevice();
  if (ref.read(sessionProvider).userId != uid) {
    return const PriorityAnswers();
  }
  return priorityAnswersFrom(
    lifestyle: lifestyle,
    tenant: tenant,
    identity: identity,
    details: details,
    draft: store.draft,
  );
});

PriorityAnswers priorityAnswersFrom({
  Map<String, dynamic>? lifestyle,
  Map<String, dynamic>? tenant,
  Map<String, dynamic>? identity,
  Map<String, dynamic>? details,
  ProfileCreateDraft? draft,
}) {
  String first(List<String?> values) {
    for (final value in values) {
      final text = value?.trim() ?? '';
      if (text.isNotEmpty) {
        return text;
      }
    }
    return '';
  }

  final smoke = prioritySmoke(
    first([
      lifestyle?['smoking']?.toString(),
      details?['smoking']?.toString(),
      draft?.smoking,
    ]),
  );
  var food = priorityFood(
    first([
      lifestyle?['food']?.toString(),
      details?['food']?.toString(),
      draft?.food,
    ]),
  );
  if (food == 'undisclosed' && priorityFood(draft?.food) == 'both') {
    food = 'both';
  }
  final sleepRaw = first([
    lifestyle?['sleep_schedule']?.toString(),
    profileTagged(draft?.tags ?? const [], 'sleep'),
  ]);
  final guestRaw = first([
    lifestyle?['guests']?.toString(),
    profileTagged(draft?.tags ?? const [], 'guests'),
  ]);
  final workRaw = first([
    lifestyle?['work_from_home']?.toString(),
    profileTagged(draft?.tags ?? const [], 'work'),
  ]);
  final looking = <String>[
    ..._strings(tenant?['looking_for']),
    ..._strings(details?['looking_for']),
    ...?draft?.lookingFor,
  ];
  final places = <String>[
    ..._strings(tenant?['preferred_localities']),
    ..._strings(details?['localities']),
    ...?draft?.localities,
  ];
  final budgetMin =
      _money(tenant?['budget_min_inr']) ??
      _money(details?['budget_min_inr']) ??
      draft?.budgetMin;
  final budgetMax =
      _money(tenant?['budget_max_inr']) ??
      _money(details?['budget_max_inr']) ??
      draft?.budgetMax;
  final moveIn =
      _day(tenant?['move_in_date']) ??
      _day(details?['move_in_label']) ??
      _day(draft?.moveInLabel);
  final city = first([
    tenant?['search_city']?.toString(),
    identity?['current_city']?.toString(),
    details?['city']?.toString(),
    draft?.city,
  ]);
  return PriorityAnswers(
    budgetMin: budgetMin != null && budgetMin > 0 ? budgetMin : null,
    budgetMax: budgetMax != null && budgetMax > 0 ? budgetMax : null,
    city: city.trim().length >= 2 ? city.trim() : '',
    localities: _unique(places),
    occupancy: priorityOccupancy(
      stored:
          tenant?['flatmate_occupancy']?.toString() ??
          lifestyle?['flatmate_occupancy']?.toString(),
      lookingFor: looking,
    ),
    propertyTypes: priorityPropertyTypes(looking),
    furnishing: priorityFurnishing(_strings(tenant?['furnishing_preference'])),
    moveIn: moveIn,
    gender: priorityFlatmateGender(
      lifestyle?['flatmate_gender_pref']?.toString(),
    ),
    smoking: smoke,
    drinking: prioritySmoke(
      first([
        lifestyle?['drinking']?.toString(),
        details?['drinking']?.toString(),
        draft?.drinking,
      ]),
    ),
    food: food,
    pets: priorityPets(
      tenantPets: tenant?['pets']?.toString(),
      welcome: lifestyle?['pets_welcome'] == true
          ? true
          : lifestyle?['pets_welcome'] == false
          ? false
          : null,
      label: first([details?['pets']?.toString(), draft?.pets]),
    ),
    schedule: prioritySchedule(sleepRaw),
    workStyle: priorityWork(workRaw),
    tidy: priorityTidy(lifestyle?['cleanliness']),
    guests: priorityGuests(guestRaw),
    cooking: priorityCooking(
      first([
        lifestyle?['cooking']?.toString(),
        details?['cooking']?.toString(),
        draft?.cooking,
      ]),
    ),
  );
}

/// Puts [answers] on [base]. A field the profile never answered stays blank,
/// including a sample value that was only a screen default.
SearchPriorities prioritiesWithProfile(
  SearchPriorities base,
  PriorityAnswers answers,
) {
  final budget = _budget(base, answers);
  final places = answers.localities.isNotEmpty
      ? answers.localities
      : (_sampleLocations(base.locations) ? const <String>[] : base.locations);
  final city = answers.city.trim().length >= 2
      ? answers.city.trim()
      : (_sampleCity(base.city, base.locations) ? '' : base.city);
  final moveIn =
      answers.moveIn ??
      (base.hasMoveIn && !_sampleMoveIn(base) ? base.moveIn : null);
  return SearchPriorities(
    saved: base.saved,
    ranks: base.ranks,
    active: base.active,
    mustHave: base.mustHave,
    lifestyleNote: base.lifestyleNote,
    budgetMinInr: budget.$1,
    budgetMaxInr: budget.$2,
    occupancy: _keep(answers.occupancy, base.occupancy, const {'single'}),
    locations: places,
    city: city,
    moveInYear: moveIn?.year ?? 0,
    moveInMonth: moveIn?.month ?? 1,
    moveInDay: moveIn?.day ?? 1,
    gender: _keep(answers.gender, base.gender, const {'any'}),
    propertyTypes: answers.propertyTypes.isNotEmpty
        ? answers.propertyTypes
        : (_sampleTypes(base.propertyTypes)
              ? const <String>[]
              : base.propertyTypes),
    furnishing: _keep(answers.furnishing, base.furnishing, const {'furnished'}),
    smoking: _keep(answers.smoking, base.smoking, const {'no', 'undisclosed'}),
    drinking: _keep(answers.drinking, base.drinking, const {
      'no',
      'undisclosed',
    }),
    food: _keep(answers.food, base.food, const {'vegetarian', 'undisclosed'}),
    pets: _keep(answers.pets, base.pets, const {'undisclosed'}),
    schedule: _keep(answers.schedule, base.schedule, const {'undisclosed'}),
    workStyle: _keep(answers.workStyle, base.workStyle, const {'undisclosed'}),
    tidy: _keep(answers.tidy, base.tidy, const {'undisclosed'}),
    guests: _keep(answers.guests, base.guests, const {'rarely'}),
    cooking: _keep(answers.cooking, base.cooking, const {'cook_myself'}),
  );
}

String prioritySmoke(String? raw) {
  return switch (RegistrationCodec.smoke(raw)) {
    'no' => 'no',
    'yes' => 'yes',
    'occasional' => 'occasional',
    'undisclosed' => 'undisclosed',
    _ => '',
  };
}

String priorityFood(String? raw) {
  final norm = raw?.trim().toLowerCase().replaceAll(RegExp(r'[\s-]+'), '_');
  if (norm == 'both') {
    return 'both';
  }
  return switch (RegistrationCodec.food(raw)) {
    'veg' || 'eggetarian' || 'vegan' => 'vegetarian',
    'non_veg' => 'non_vegetarian',
    'both' => 'both',
    'undisclosed' => 'undisclosed',
    _ => '',
  };
}

String priorityPets({String? tenantPets, bool? welcome, String? label}) {
  final pets = tenantPets?.trim().toLowerCase() ?? '';
  if (pets == 'dog' || pets == 'cat' || pets == 'other' || pets == 'has') {
    return 'required';
  }
  if (pets == 'none' || pets == 'no_pets') {
    return 'avoid';
  }
  if (welcome == true) {
    return 'ok';
  }
  if (welcome == false) {
    return 'avoid';
  }
  final norm = label?.trim().toLowerCase().replaceAll(RegExp(r'[\s-]+'), '_');
  return switch (norm) {
    'allowed' || 'ok' || 'pets_are_fine' => 'ok',
    'not_allowed' || 'avoid' || 'no_pets' || 'none' => 'avoid',
    'i_have_pets' || 'required' || 'has' => 'required',
    'prefer_not_to_say' || 'undisclosed' => 'undisclosed',
    _ => '',
  };
}

String prioritySchedule(String? raw) {
  return switch (RegistrationCodec.sleep(raw)) {
    'early_riser' => 'early',
    'night_owl' => 'night',
    'flexible' => 'flexible',
    _ => '',
  };
}

String priorityWork(String? raw) {
  final direct = raw?.trim().toLowerCase().replaceAll(RegExp(r'[\s-]+'), '_');
  if (direct == 'office' || direct == 'hybrid' || direct == 'home') {
    return direct!;
  }
  return switch (RegistrationCodec.workFromHome(raw)) {
    'always' => 'home',
    'hybrid' => 'hybrid',
    'never' => 'office',
    _ => '',
  };
}

String priorityGuests(String? raw) => RegistrationCodec.guests(raw) ?? '';

String priorityCooking(String? raw) => RegistrationCodec.cooking(raw) ?? '';

String priorityTidy(Object? cleanliness) {
  final number = cleanliness is num
      ? cleanliness.toInt()
      : int.tryParse('${cleanliness ?? ''}');
  if (number == null || number < 1 || number > 5) {
    return '';
  }
  if (number <= 2) {
    return 'relaxed';
  }
  if (number == 3) {
    return 'average';
  }
  return 'tidy';
}

String priorityOccupancy({String? stored, List<String> lookingFor = const []}) {
  final direct = stored?.trim().toLowerCase() ?? '';
  if (direct == 'single' || direct == 'shared' || direct == 'any') {
    return direct;
  }
  final wants = {
    for (final item in lookingFor)
      if ((RegistrationCodec.lookingFor(item) ?? item.trim()).isNotEmpty)
        RegistrationCodec.lookingFor(item) ?? item.trim(),
  };
  // "Looking for a flatmate" is not an occupancy answer. Only a picked
  // room type counts.
  final shared = wants.contains('shared_room');
  final single =
      wants.contains('private_room') || wants.contains('entire_home');
  if (shared && single) {
    return 'any';
  }
  if (shared) {
    return 'shared';
  }
  if (single) {
    return 'single';
  }
  return '';
}

List<String> priorityPropertyTypes(List<String> lookingFor) {
  final out = <String>[];
  for (final raw in lookingFor) {
    final mapped = RegistrationCodec.lookingFor(raw) ?? raw.trim();
    final type = switch (mapped) {
      'entire_home' || 'apartment' || 'flat' => 'flat',
      'pg' => 'pg',
      'shared_room' => 'shared_room',
      _ => '',
    };
    if (type.isNotEmpty && !out.contains(type)) {
      out.add(type);
    }
  }
  return out;
}

String priorityFurnishing(List<String> values) {
  for (final raw in values) {
    final key = raw.trim().toLowerCase();
    if (key == 'furnished' || key == 'semi_furnished' || key == 'unfurnished') {
      return key;
    }
  }
  return '';
}

String priorityFlatmateGender(String? raw) {
  final key =
      raw?.trim().toLowerCase().replaceAll(RegExp(r'[\s-]+'), '_') ?? '';
  return switch (key) {
    'any' => 'any',
    'women' || 'woman' || 'female' => 'women',
    'men' || 'man' || 'male' => 'men',
    'same' => 'same',
    _ => '',
  };
}

/// Writes the priorities that were actually chosen back onto the shared
/// profile, then the per-user profile draft.
Future<void> savePriorityProfile(
  WidgetRef ref,
  SearchPriorities priorities,
) async {
  final uid = ref.read(sessionProvider).userId;
  final store = ref.read(profileCreateStoreProvider);
  final next = applyPrioritiesToDraft(store.draft, priorities);
  if (ref.read(sessionProvider).userId != uid) {
    return;
  }
  await store.save(next);
  if (ref.read(sessionProvider).userId != uid) {
    return;
  }
  final looking = <String>[
    for (final type in priorities.propertyTypes)
      switch (type) {
        'flat' => 'entire_home',
        'pg' => 'pg',
        'shared_room' => 'shared_room',
        _ => '',
      },
  ].where((item) => item.isNotEmpty).toList();
  if (priorities.occupancy == 'shared' && !looking.contains('shared_room')) {
    looking.add('shared_room');
  }
  if (priorities.occupancy == 'single' && looking.isEmpty) {
    looking.add('private_room');
  }
  String? pets;
  bool? welcome;
  switch (priorities.pets) {
    case 'avoid':
      pets = 'none';
      welcome = false;
    case 'ok':
      welcome = true;
    case 'required':
      pets = 'other';
      welcome = true;
  }
  final tidy = switch (priorities.tidy) {
    'relaxed' => 2,
    'average' => 3,
    'tidy' => 5,
    _ => null,
  };
  await RegistrationRepository.mirrorTenant(
    city: priorities.city.trim().length >= 2 ? priorities.city.trim() : null,
    budgetMin: priorities.budgetMinInr > 0 ? priorities.budgetMinInr : null,
    budgetMax: priorities.budgetMaxInr > 0 ? priorities.budgetMaxInr : null,
    localities: priorities.locations,
    lookingFor: looking,
    moveInDate: priorities.hasMoveIn ? _iso(priorities.moveIn) : null,
    furnishing: priorities.furnishing.isEmpty
        ? const []
        : [priorities.furnishing],
    pets: pets,
  );
  await RegistrationRepository.mirrorLifestyle(
    smoking: _orNull(priorities.smoking),
    drinking: _orNull(priorities.drinking),
    food: _foodWire(priorities.food),
    cooking: _orNull(priorities.cooking),
    sleep: _orNull(priorities.schedule),
    guests: _orNull(priorities.guests),
    work: _orNull(priorities.workStyle),
    cleanliness: tidy,
    flatmateGender: _orNull(priorities.gender),
    occupancy: _orNull(priorities.occupancy),
    petsWelcome: welcome,
  );
}

ProfileCreateDraft applyPrioritiesToDraft(
  ProfileCreateDraft draft,
  SearchPriorities priorities,
) {
  String? smoke(String value) => switch (value) {
    'yes' => 'Yes',
    'no' => 'No',
    'occasional' => 'Occasional',
    'undisclosed' => 'Prefer not to say',
    _ => null,
  };
  String? food(String value) => switch (value) {
    'vegetarian' => 'Veg',
    'non_vegetarian' => 'Non-Veg',
    'both' => 'Both',
    'undisclosed' => 'Prefer not to say',
    _ => null,
  };
  String? pets(String value) => switch (value) {
    'ok' => 'Allowed',
    'avoid' => 'Not Allowed',
    'undisclosed' => 'Prefer not to say',
    _ => null,
  };
  var tags = draft.tags;
  if (priorities.schedule == 'early' ||
      priorities.schedule == 'flexible' ||
      priorities.schedule == 'night') {
    tags = profileWithTag(tags, 'sleep', priorities.schedule);
  }
  if (priorities.guests == 'rarely' ||
      priorities.guests == 'occasionally' ||
      priorities.guests == 'frequently') {
    tags = profileWithTag(tags, 'guests', priorities.guests);
  }
  if (priorities.workStyle == 'office' ||
      priorities.workStyle == 'hybrid' ||
      priorities.workStyle == 'home') {
    tags = profileWithTag(tags, 'work', priorities.workStyle);
  }
  final looking = <String>[
    for (final type in priorities.propertyTypes)
      switch (type) {
        'flat' => 'entire_home',
        'pg' => 'pg',
        'shared_room' => 'shared_room',
        _ => '',
      },
  ].where((item) => item.isNotEmpty).toList();
  return draft.copyWith(
    smoking: smoke(priorities.smoking) ?? draft.smoking,
    drinking: smoke(priorities.drinking) ?? draft.drinking,
    food: food(priorities.food) ?? draft.food,
    pets: pets(priorities.pets) ?? draft.pets,
    cooking: switch (priorities.cooking) {
      'cook_myself' => 'Cook myself',
      'shared' => 'Shared cooking',
      'prefer_not' => 'Prefer to hire a cook',
      _ => draft.cooking,
    },
    city: priorities.city.trim().length >= 2
        ? priorities.city.trim()
        : draft.city,
    budgetMin: priorities.budgetMinInr > 0
        ? priorities.budgetMinInr
        : draft.budgetMin,
    budgetMax: priorities.budgetMaxInr > 0
        ? priorities.budgetMaxInr
        : draft.budgetMax,
    localities: priorities.locations.isNotEmpty
        ? priorities.locations
        : draft.localities,
    lookingFor: looking.isNotEmpty ? looking : draft.lookingFor,
    moveInLabel: priorities.hasMoveIn
        ? _iso(priorities.moveIn)
        : draft.moveInLabel,
    tags: tags,
  );
}

String _keep(String incoming, String current, Set<String> defaults) {
  if (incoming.isNotEmpty) {
    return incoming;
  }
  if (current.isEmpty || defaults.contains(current)) {
    return '';
  }
  return current;
}

(int, int) _budget(SearchPriorities base, PriorityAnswers answers) {
  final min = answers.budgetMin;
  final max = answers.budgetMax;
  if (min != null && max != null && min > 0 && max >= min) {
    return (min, max);
  }
  if (_sampleBudget(base.budgetMinInr, base.budgetMaxInr)) {
    return (0, 0);
  }
  return (base.budgetMinInr, base.budgetMaxInr);
}

bool _sampleBudget(int min, int max) =>
    (min == 8000 && max == 15000) ||
    (min == 10000 && max == 20000) ||
    (min == 18000 && max == 28000);

bool _sampleLocations(List<String> locations) {
  bool same(List<String> sample) {
    if (locations.length != sample.length) {
      return false;
    }
    for (var i = 0; i < sample.length; i++) {
      if (locations[i].trim().toLowerCase() != sample[i].toLowerCase()) {
        return false;
      }
    }
    return true;
  }

  return same(const ['Bandra', 'Khar', 'Santacruz']) ||
      same(const ['Koramangala', 'Whitefield', 'HSR Layout']);
}

bool _sampleCity(String city, List<String> locations) {
  final name = city.trim().toLowerCase();
  if (name == 'mumbai' &&
      (locations.isEmpty ||
          _sampleLocations(locations) &&
              locations.first.toLowerCase() == 'bandra')) {
    return true;
  }
  return name == 'bengaluru' && _sampleLocations(locations);
}

bool _sampleMoveIn(SearchPriorities priorities) =>
    (priorities.moveInYear == 2026 &&
        priorities.moveInMonth == 5 &&
        priorities.moveInDay == 1) ||
    (priorities.moveInYear == 2026 &&
        priorities.moveInMonth == 11 &&
        priorities.moveInDay == 20);

bool _sampleTypes(List<String> types) {
  if (types.length != 3) {
    return false;
  }
  final keys = types.map((type) => type.trim()).toSet();
  return keys.contains('flat') &&
      keys.contains('pg') &&
      keys.contains('shared_room');
}

String? _orNull(String value) => value.isEmpty ? null : value;

String? _foodWire(String value) => switch (value) {
  'vegetarian' => 'veg',
  'non_vegetarian' => 'non_veg',
  'both' => 'both',
  'undisclosed' => 'undisclosed',
  _ => null,
};

String _iso(DateTime day) =>
    '${day.year.toString().padLeft(4, '0')}-'
    '${day.month.toString().padLeft(2, '0')}-'
    '${day.day.toString().padLeft(2, '0')}';

int? _money(Object? value) {
  if (value is int) {
    return value;
  }
  if (value is num) {
    return value.toInt();
  }
  return int.tryParse('${value ?? ''}');
}

DateTime? _day(Object? value) {
  final text = value?.toString().trim() ?? '';
  if (text.length < 8) {
    return null;
  }
  return DateTime.tryParse(text.length >= 10 ? text.substring(0, 10) : text);
}

List<String> _strings(Object? value) {
  if (value is! List) {
    return const [];
  }
  return [
    for (final item in value)
      if (item.toString().trim().isNotEmpty) item.toString().trim(),
  ];
}

List<String> _unique(List<String> values) {
  final out = <String>[];
  final seen = <String>{};
  for (final value in values) {
    final trimmed = value.trim();
    if (trimmed.isEmpty || !seen.add(trimmed.toLowerCase())) {
      continue;
    }
    out.add(trimmed);
  }
  return out;
}
