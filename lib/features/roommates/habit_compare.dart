import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:homizi/core/config/app_config_provider.dart';
import 'package:homizi/core/ids/uuid_id.dart';
import 'package:homizi/features/account/account_providers.dart';
import 'package:homizi/features/session/sign_in_source.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// One habit both people answered: whether the answers match, and the
/// signed-in person's own answer (the raw saved value).
class HabitCompare {
  const HabitCompare({required this.same, required this.mine});

  final bool same;
  final String mine;
}

/// Reads `flatmate_habit_compare`: `{ "<key>": { "same": bool, "mine": text } }`.
Map<String, HabitCompare> habitCompareFromRpc(Object? raw) {
  if (raw is! Map) {
    return const {};
  }
  final out = <String, HabitCompare>{};
  for (final entry in raw.entries) {
    final value = entry.value;
    if (value is! Map) {
      continue;
    }
    final same = value['same'];
    final mine = value['mine'];
    if (same is! bool || mine is! String || mine.trim().isEmpty) {
      continue;
    }
    out['${entry.key}'] = HabitCompare(same: same, mine: mine.trim());
  }
  return out;
}

/// The profile's habit label for each server key. Only habits the
/// flatmate_fit score reads are compared (docs/matching_flatfit.md), so a
/// "Same as you" line never shows for something that does not move the %.
const habitCompareKeys = <String, String>{
  'Food': 'food',
  'Smoking': 'smoking',
  'Drinking': 'drinking',
  'Sleep': 'sleep',
  'Guests': 'guests',
  'Visitors': 'guests',
  'Work': 'wfh',
  'Cooking': 'cooking',
  'Tidiness': 'cleanliness',
  'Pets': 'pets',
  'Noise': 'noise',
};

/// "Same as you" per habit for a visited flatmate, from both people's saved
/// answers on the server. Empty when signed out, before the database has the
/// function, or when either side has not answered: the line is then hidden.
final flatmateHabitCompareProvider =
    FutureProvider.family<Map<String, HabitCompare>, String>((ref, id) async {
      final config = ref.watch(appConfigProvider);
      if (!isUuid(id) ||
          !config.connectsToSupabase ||
          ref.watch(forceDemoModeProvider) ||
          !ref.watch(signedInProvider)) {
        return const {};
      }
      try {
        final raw = await Supabase.instance.client.rpc<dynamic>(
          'flatmate_habit_compare',
          params: {'p_user': id},
        );
        return habitCompareFromRpc(raw);
      } on Object {
        return const {};
      }
    });
