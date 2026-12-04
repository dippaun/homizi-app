/// Maps the values the app already collects onto the central-registration
/// CHECK lists. The same mapping is used by `private.regen_sync_user`.
abstract final class RegistrationCodec {
  static const smokeValues = ['yes', 'no', 'occasional', 'undisclosed'];
  static const foodValues = [
    'veg',
    'eggetarian',
    'non_veg',
    'vegan',
    'undisclosed',
  ];
  static const sleepValues = ['early_riser', 'night_owl', 'flexible'];
  static const guestValues = ['frequently', 'occasionally', 'rarely'];
  static const cookValues = ['cook_myself', 'shared', 'prefer_not'];
  static const wfhValues = ['always', 'hybrid', 'never'];
  static const lookingForValues = [
    'entire_home',
    'private_room',
    'shared_room',
    'pg',
    'flatmate',
  ];
  static const transportValues = [
    'car',
    'two_wheeler',
    'public_transport',
    'walk',
  ];
  static const commuteMinutes = [15, 30, 45, 60];
  static const factorKeys = [
    'budget',
    'location',
    'commute',
    'move_in',
    'property_type',
    'furnishing',
    'lifestyle',
    'food',
    'smoking',
    'drinking',
    'pets',
    'flatmate_gender',
    'occupation',
    'verified',
    'response_time',
  ];

  static String? gender(String? raw) {
    return switch (_norm(raw)) {
      'man' || 'male' => 'man',
      'woman' || 'female' => 'woman',
      'non_binary' || 'nonbinary' => 'non_binary',
      'undisclosed' ||
      'prefer_not_to_say' ||
      'prefer_not_to_say.' => 'undisclosed',
      _ => null,
    };
  }

  /// Seeker rows say `nonbinary`. The registration table says `non_binary`.
  static String? seekerGender(String? raw) {
    return switch (gender(raw)) {
      'man' => 'man',
      'woman' => 'woman',
      'non_binary' => 'nonbinary',
      'undisclosed' => 'undisclosed',
      _ => null,
    };
  }

  /// Profile chips still use Woman / Man / Non-binary / Prefer not to say.
  static String? genderLabel(String? stored) {
    return switch (gender(stored)) {
      'man' => 'Man',
      'woman' => 'Woman',
      'non_binary' => 'Non-binary',
      'undisclosed' => 'Prefer not to say',
      _ => null,
    };
  }

  static String? smoke(String? raw) {
    return switch (_norm(raw)) {
      'yes' || 'regularly' || 'often' => 'yes',
      'no' || 'never' => 'no',
      'occasional' ||
      'occasionally' ||
      'sometimes' ||
      'socially' => 'occasional',
      'undisclosed' || 'prefer_not_to_say' => 'undisclosed',
      _ => null,
    };
  }

  /// Same chip text the old `never` / `sometimes` / `regularly` values used.
  static String smokeChipLabel(String? raw) {
    return switch (smoke(raw)) {
      'no' => 'Non-Smoker',
      'occasional' => 'Occasional Smoker',
      'yes' => 'Smoker',
      _ => '',
    };
  }

  /// Short chip used on the finder deck for non-smoker and occasional.
  static String smokeShortChip(String? raw) {
    return switch (smoke(raw)) {
      'no' => 'Non-Smoker',
      'occasional' => 'Occasional',
      _ => '',
    };
  }

  static String? smokeLabel(String? stored) {
    return switch (smoke(stored)) {
      'yes' => 'Yes',
      'no' => 'No',
      'occasional' => 'Occasional',
      'undisclosed' => 'Prefer not to say',
      _ => null,
    };
  }

  static String? food(String? raw) {
    return switch (_norm(raw)) {
      'veg' || 'vegetarian' => 'veg',
      'eggetarian' => 'eggetarian',
      'non_veg' || 'nonveg' || 'non_vegetarian' => 'non_veg',
      'vegan' => 'vegan',
      'both' => 'both',
      'undisclosed' || 'prefer_not_to_say' || 'any' => 'undisclosed',
      _ => null,
    };
  }

  /// Same food chip text the finder already shows.
  static String foodChipLabel(String? raw) {
    return switch (food(raw)) {
      'veg' => 'Veg',
      'vegan' => 'Veg',
      'eggetarian' => 'Eggetarian',
      'non_veg' => 'Non-Veg',
      'both' => 'Both',
      _ => '',
    };
  }

  static String? foodLabel(String? stored) {
    return switch (food(stored)) {
      'veg' || 'eggetarian' || 'vegan' => 'Veg',
      'non_veg' => 'Non-Veg',
      'both' => 'Both',
      'undisclosed' => 'Prefer not to say',
      _ => null,
    };
  }

  static String? sleep(String? raw) {
    return switch (_norm(raw)) {
      'early' || 'early_riser' => 'early_riser',
      'night' || 'night_owl' => 'night_owl',
      'flexible' => 'flexible',
      _ => null,
    };
  }

  /// Same drinker chip text the old `no` / `occasional` / `yes` values used.
  static String drinkChipLabel(String? raw) {
    return switch (smoke(raw)) {
      'no' => 'Non-Drinker',
      'occasional' => 'Occasional Drinker',
      'yes' => 'Drinker',
      _ => '',
    };
  }

  static String drinkShortChip(String? raw) {
    return switch (smoke(raw)) {
      'no' => 'Non-Drinker',
      'occasional' => 'Occasional',
      _ => '',
    };
  }

  static bool sameSmoke(String? a, String? b) {
    final left = smoke(a);
    final right = smoke(b);
    return left != null && left == right;
  }

  static bool sameFood(String? a, String? b) {
    final left = food(a);
    final right = food(b);
    return left != null && left != 'undisclosed' && left == right;
  }

  static bool sameSleep(String? a, String? b) {
    final left = sleep(a);
    final right = sleep(b);
    return left != null && left == right;
  }

  static bool sameGuests(String? a, String? b) {
    final left = guests(a);
    final right = guests(b);
    return left != null && left == right;
  }

  static bool sameWork(String? a, String? b) {
    final left = workFromHome(a);
    final right = workFromHome(b);
    return left != null && left == right;
  }

  static String? guests(String? raw) {
    return switch (_norm(raw)) {
      'frequently' || 'often' => 'frequently',
      'occasionally' || 'sometimes' => 'occasionally',
      'rarely' || 'rare' => 'rarely',
      _ => null,
    };
  }

  static String? cooking(String? raw) {
    return switch (_norm(raw)) {
      'cook_myself' || 'myself' => 'cook_myself',
      'shared' || 'shared_cooking' => 'shared',
      'prefer_not' ||
      'prefer_to_hire_a_cook' ||
      'hire_cook' ||
      'hire' => 'prefer_not',
      _ => null,
    };
  }

  static String? cookingLabel(String? stored) {
    return switch (cooking(stored)) {
      'cook_myself' => 'Cook myself',
      'shared' => 'Shared cooking',
      'prefer_not' => 'Prefer to hire a cook',
      _ => null,
    };
  }

  static String? cleaningLabel(String? raw) {
    return switch (_norm(raw)) {
      'myself' => 'Myself',
      'shared' || 'shared_cleaning' => 'Shared cleaning',
      'prefer_to_hire_a_house_help' ||
      'hire_help' ||
      'hire' => 'Prefer to hire a house help',
      _ => null,
    };
  }

  static String? workFromHome(String? raw) {
    return switch (_norm(raw)) {
      'always' || 'home' => 'always',
      'hybrid' => 'hybrid',
      'never' || 'office' => 'never',
      _ => null,
    };
  }

  static String? lookingFor(String? raw) {
    return switch (_norm(raw)) {
      'entire_home' || 'flat' || 'apartment' || 'full_house' => 'entire_home',
      'private_room' => 'private_room',
      'shared_room' || 'shared' => 'shared_room',
      'pg' => 'pg',
      'flatmate' || 'roommate' => 'flatmate',
      _ => null,
    };
  }

  static List<String> lookingForAll(Iterable<String> raw) {
    final out = <String>[];
    for (final item in raw) {
      final mapped = lookingFor(item);
      if (mapped != null && !out.contains(mapped)) {
        out.add(mapped);
      }
    }
    return out;
  }

  static String? occupation(String? raw) {
    final value = _norm(raw);
    if (value == null) {
      return null;
    }
    return switch (value) {
      'student' => 'student',
      'salaried' ||
      'working_professional' ||
      'workingprofessional' => 'working_professional',
      'business' || 'freelancer' || 'self_employed' => 'self_employed',
      'homemaker' => 'homemaker',
      'retired' => 'retired',
      'other' => 'other',
      // Free text from the Other tile. The enum has no label column.
      _ => 'other',
    };
  }

  static String? transport(String? raw) {
    return switch (_norm(raw)) {
      'car' => 'car',
      'two_wheeler' || 'bike' || 'scooter' => 'two_wheeler',
      'public_transport' ||
      'bus' ||
      'metro' ||
      'train' ||
      'transit' => 'public_transport',
      'walk' || 'walking' => 'walk',
      _ => null,
    };
  }

  static int commuteMinutesFor(int? minutes) {
    final value = minutes ?? 30;
    if (value <= 15) {
      return 15;
    }
    if (value <= 30) {
      return 30;
    }
    if (value <= 45) {
      return 45;
    }
    return 60;
  }

  static String? factor(String? raw) {
    final value = _norm(raw);
    if (value == null) {
      return null;
    }
    if (factorKeys.contains(value)) {
      return value;
    }
    return switch (value) {
      'gender' || 'gender_age' => 'flatmate_gender',
      'working_professional' || 'tenant_profile' => 'occupation',
      'vegetarian' => 'food',
      _ => null,
    };
  }

  static List<String> factors(Iterable<Object?> raw, {int max = 10}) {
    final out = <String>[];
    for (final item in raw) {
      final mapped = factor(item?.toString());
      if (mapped != null && !out.contains(mapped)) {
        out.add(mapped);
      }
      if (out.length >= max) {
        break;
      }
    }
    return out;
  }

  static String? registrationRole(String? wire) {
    return switch (_norm(wire)) {
      'tenant' || 'finder' || 'roommate' || 'sharer' => 'tenant',
      'host' || 'owner' => 'owner',
      'pg' || 'pg_owner' => 'pg_owner',
      'broker' || 'partner' => 'broker',
      _ => null,
    };
  }

  static String? languageCode(String? raw) {
    final value = raw?.trim() ?? '';
    if (value.isEmpty) {
      return null;
    }
    return value.toLowerCase();
  }

  static String? languageLabel(String? stored) {
    final value = stored?.trim() ?? '';
    if (value.isEmpty) {
      return null;
    }
    return value[0].toUpperCase() + value.substring(1);
  }

  static String? _norm(String? raw) {
    final value = raw?.trim().toLowerCase().replaceAll(RegExp(r'[\s-]+'), '_');
    if (value == null || value.isEmpty) {
      return null;
    }
    return value;
  }
}
