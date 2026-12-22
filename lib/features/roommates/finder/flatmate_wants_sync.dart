import 'package:flutter/foundation.dart';
import 'package:homizi/core/ids/uuid_id.dart';
import 'package:homizi/features/roommates/finder/roommate_ask.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// "I want my roommate to be…" in the database, where flatmate_fit reads it:
///
/// * role_tenant_flatmate_wants holds the answers (private.mate_direction).
/// * match_preferences side 'flatmate' holds the order and must-haves.
///
/// Only rows the person answered are ranked. An unanswered row is written as
/// 'any' (the column default), so the engine leaves it out of the score.
abstract final class FlatmateWantsSync {
  /// The flatmate_fit factor for a requirement row. Null when the engine has
  /// no factor for it (it stays on the screen but is not ranked).
  static String? factorFor(RoommateAskId id) => switch (id) {
    RoommateAskId.budget => 'budget',
    RoommateAskId.city => 'location',
    RoommateAskId.moveIn => 'move_in',
    RoommateAskId.gender => 'flatmate_gender',
    RoommateAskId.age => 'age',
    RoommateAskId.food => 'food',
    RoommateAskId.smoking => 'smoking',
    RoommateAskId.drinking => 'drinking',
    RoommateAskId.pets => 'pets',
    RoommateAskId.sleep => 'sleep',
    RoommateAskId.guests => 'guests',
    RoommateAskId.cleanliness => 'cleanliness',
    RoommateAskId.schedule => 'work_style',
    RoommateAskId.languages => 'language',
    RoommateAskId.noise => 'noise',
    _ => null,
  };

  static RoommateAskId? idFor(String factor) {
    for (final id in RoommateAskId.values) {
      if (factorFor(id) == factor) {
        return id;
      }
    }
    return null;
  }

  /// True when [ask] holds a real answer for [id].
  static bool answered(RoommateAsk ask, RoommateAskId id) {
    final value = roommateAskValue(ask, id);
    return value != 'Not answered' && value != 'Not set';
  }

  /// The role_tenant_flatmate_wants columns for [want]. Values outside the
  /// table's checks become 'any', which the engine treats as no preference.
  static Map<String, Object?> wantsRow(RoommateAsk want) {
    String pick(String value, Map<String, String> map) => map[value] ?? 'any';
    final row = <String, Object?>{
      'gender': pick(want.gender, const {
        'women': 'women',
        'men': 'men',
        'same': 'same',
      }),
      'food': pick(want.food, const {
        'veg': 'veg_only',
        'jain': 'veg_only',
        'eggetarian': 'eggetarian_ok',
      }),
      'smoking': pick(want.smoking, const {
        'never': 'never',
        'sometimes': 'outside_only',
      }),
      'drinking': pick(want.drinking, const {
        'no': 'never',
        'occasional': 'occasional_ok',
      }),
      'pets': pick(want.pets, const {
        'none': 'no_pets',
        'ok': 'loves_pets',
        'has': 'loves_pets',
      }),
      'sleep': pick(want.sleep, const {
        'early': 'early_riser',
        'night': 'night_owl',
      }),
      'guests': pick(want.guests, const {
        'rare': 'rarely',
        'sometimes': 'occasionally',
      }),
      'work_style': pick(want.schedule, const {
        'office': 'office',
        'hybrid': 'hybrid',
        'home': 'home',
      }),
      'cleanliness_min': want.cleanliness >= 1 && want.cleanliness <= 5
          ? want.cleanliness
          : null,
    };
    final min = want.ageMin;
    final max = want.ageMax;
    final okMin = min >= 18 && min <= 80;
    final okMax = max >= 18 && max <= 80;
    row['age_min'] = okMin && (!okMax || min <= max) ? min : null;
    row['age_max'] = okMax && (!okMin || min <= max) ? max : null;
    return row;
  }

  /// Ranked factors and must-haves for the flatmate row. Only answered rows,
  /// in the person's order. Must-haves are always ranked.
  static ({List<String> ranked, List<String> must}) matchRow(RoommateAsk want) {
    final ranked = <String>[];
    for (final id in want.order) {
      final factor = factorFor(id);
      if (factor == null || !answered(want, id) || ranked.contains(factor)) {
        continue;
      }
      ranked.add(factor);
    }
    final top = ranked.take(15).toList();
    final must = <String>[];
    for (final id in want.order) {
      final factor = factorFor(id);
      if (want.isMust(id) &&
          factor != null &&
          top.contains(factor) &&
          !must.contains(factor)) {
        must.add(factor);
      }
    }
    return (ranked: top, must: must);
  }

  /// Applies a saved wants row and flatmate order to [base]. 'any' counts as
  /// an answer only when the person ranked that row.
  static RoommateAsk wantFromRows(
    RoommateAsk base, {
    Map<String, dynamic>? wants,
    Map<String, dynamic>? match,
  }) {
    List<String> strings(Object? raw) => [
      for (final item in (raw is List ? raw : const <Object?>[])) '$item',
    ];
    final ranked = strings(match?['ranked']);
    final mustKeys = strings(match?['must_have']);
    bool rankedRow(RoommateAskId id) => ranked.contains(factorFor(id));
    String back(
      RoommateAskId id,
      Object? raw,
      Map<String, String> map, {
      bool anyIsAnswer = false,
    }) {
      final value = raw == null ? '' : raw.toString();
      final known = map[value];
      if (known != null) {
        return known;
      }
      if (value == 'any' && anyIsAnswer && rankedRow(id)) {
        return 'any';
      }
      return '';
    }

    int number(Object? raw) => raw is num ? raw.toInt() : 0;
    final order = <RoommateAskId>[for (final key in ranked) ?idFor(key)];
    for (final id in RoommateAsk.wantOrder) {
      if (!order.contains(id)) {
        order.add(id);
      }
    }
    return base.copyWith(
      order: order,
      must: {for (final key in mustKeys) ?idFor(key)},
      gender: back(RoommateAskId.gender, wants?['gender'], const {
        'women': 'women',
        'men': 'men',
        'same': 'same',
      }, anyIsAnswer: true),
      food: back(RoommateAskId.food, wants?['food'], const {
        'veg_only': 'veg',
        'eggetarian_ok': 'eggetarian',
      }, anyIsAnswer: true),
      smoking: back(RoommateAskId.smoking, wants?['smoking'], const {
        'never': 'never',
        'outside_only': 'sometimes',
      }, anyIsAnswer: true),
      drinking: back(RoommateAskId.drinking, wants?['drinking'], const {
        'never': 'no',
        'occasional_ok': 'occasional',
      }, anyIsAnswer: true),
      pets: back(RoommateAskId.pets, wants?['pets'], const {
        'no_pets': 'none',
        'loves_pets': 'ok',
      }),
      sleep: back(RoommateAskId.sleep, wants?['sleep'], const {
        'early_riser': 'early',
        'night_owl': 'night',
      }),
      guests: back(RoommateAskId.guests, wants?['guests'], const {
        'rarely': 'rare',
        'occasionally': 'sometimes',
      }),
      schedule: back(RoommateAskId.schedule, wants?['work_style'], const {
        'office': 'office',
        'hybrid': 'hybrid',
        'home': 'home',
      }),
      noise: back(RoommateAskId.noise, wants?['noise'], const {
        'quiet': 'quiet',
        'balanced': 'balanced',
        'social': 'social',
      }),
      cleanliness: number(wants?['cleanliness_min']),
      ageMin: number(wants?['age_min']),
      ageMax: number(wants?['age_max']),
      keepWant: false,
    );
  }

  static String? _userId() {
    try {
      final id = Supabase.instance.client.auth.currentUser?.id ?? '';
      return isUuid(id) ? id : null;
    } on Object {
      return null;
    }
  }

  /// True for a real signed-in account. Demo sessions keep a device copy.
  static bool get signedIn => _userId() != null;

  /// Saves [want]. True when the rows reached the database.
  static Future<bool> save(RoommateAsk want) async {
    final userId = _userId();
    if (userId == null) {
      return false;
    }
    final client = Supabase.instance.client;
    final match = matchRow(want);
    try {
      await client.from('role_tenant_flatmate_wants').upsert({
        'user_id': userId,
        ...wantsRow(want),
      });
      await _saveNoise(client, userId, want);
      if (match.ranked.isNotEmpty) {
        try {
          await _saveMatch(client, userId, match.ranked, match.must);
        } on Object {
          // Before the noise factor is on the server, save the rest.
          await _saveMatch(
            client,
            userId,
            [
              for (final key in match.ranked)
                if (key != 'noise') key,
            ],
            [
              for (final key in match.must)
                if (key != 'noise') key,
            ],
          );
        }
      }
      return true;
    } on Object catch (error) {
      debugPrint('flatmate wants: $error');
      return false;
    }
  }

  /// The role_tenant_flatmate_wants noise column ('any' = no preference).
  static String noiseWant(RoommateAsk want) =>
      const {'quiet', 'balanced', 'social'}.contains(want.noise)
      ? want.noise
      : 'any';

  /// Noise is written on its own, so a database without the column still
  /// saves every other answer.
  static Future<void> _saveNoise(
    SupabaseClient client,
    String userId,
    RoommateAsk want,
  ) async {
    try {
      await client
          .from('role_tenant_flatmate_wants')
          .update({'noise': noiseWant(want)})
          .eq('user_id', userId);
    } on Object catch (error) {
      debugPrint('flatmate wants noise: $error');
    }
  }

  static Future<void> _saveMatch(
    SupabaseClient client,
    String userId,
    List<String> ranked,
    List<String> must,
  ) {
    return client.from('match_preferences').upsert({
      'user_id': userId,
      'side': 'flatmate',
      'ranked': ranked,
      'must_have': must,
      'flexible': const <String>[],
    });
  }

  /// The saved "I want my roommate to be…" list, or null when nothing was
  /// saved yet.
  static Future<RoommateAsk?> load(RoommateAsk base) async {
    final userId = _userId();
    if (userId == null) {
      return null;
    }
    try {
      final client = Supabase.instance.client;
      final wants = await client
          .from('role_tenant_flatmate_wants')
          .select()
          .eq('user_id', userId)
          .maybeSingle();
      final match = await client
          .from('match_preferences')
          .select('ranked, must_have')
          .eq('user_id', userId)
          .eq('side', 'flatmate')
          .maybeSingle();
      if (wants == null && match == null) {
        return null;
      }
      return wantFromRows(base, wants: wants, match: match);
    } on Object catch (error) {
      debugPrint('flatmate wants: $error');
      return null;
    }
  }
}
