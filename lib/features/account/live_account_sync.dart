import 'package:homizi/core/backend/registration_repository.dart';
import 'package:homizi/core/ids/uuid_id.dart';
import 'package:homizi/features/discovery/domain/discovery_parse.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// Best-effort writes for a real signed-in account.
///
/// A missing session, a demo id, or a table that is not applied yet leaves
/// the device copy in place. Nothing here sends a non-uuid to Postgres.
abstract final class LiveAccountSync {
  static Future<String?> _userId() async {
    try {
      final id = Supabase.instance.client.auth.currentUser?.id ?? '';
      if (!isUuid(id)) {
        return null;
      }
      return id;
    } on Object {
      return null;
    }
  }

  /// The roommate brief's own answers (city, areas, budget, habits) go to
  /// the shared profile rows. "I want my roommate to be…" is saved by
  /// FlatmateWantsSync into role_tenant_flatmate_wants + match_preferences.
  /// Blank answers are skipped, never written as a starting value.
  static Future<void> roommateBrief(Map<String, dynamic> json) async {
    final userId = await _userId();
    if (userId == null) {
      return;
    }
    final city = json['city'] is String ? (json['city'] as String).trim() : '';
    final places = _places(json['localities']);
    final food = json['food'] == 'jain' ? 'veg' : json['food'];
    String? text(Object? raw) {
      final value = raw?.toString().trim() ?? '';
      return value.isEmpty ? null : value;
    }

    await RegistrationRepository.mirrorTenant(
      city: city.isEmpty ? null : city,
      budgetMin: _positive(json['budgetMin']),
      budgetMax: _positive(json['budgetMax']),
      localities: places,
      moveInDate: _moveDate(json),
    );
    await RegistrationRepository.mirrorLifestyle(
      smoking: text(json['smoking']),
      drinking: text(json['drinking']),
      food: text(food),
      sleep: text(json['sleep']),
      guests: text(json['guests']),
      work: text(json['schedule']),
      cleanliness: _clean(json['cleanliness']),
    );
    await RegistrationRepository.mirrorNoise(text(json['noise']));
    if (json['profilePosted'] is bool && json['postAsked'] == true) {
      await RegistrationRepository.setRoommateSeeker(
        json['profilePosted'] == true,
      );
    }
  }

  /// The person's own saved answers for the roommate screens, read from the
  /// database: role_tenant (city, areas, budget, move-in, Post my profile)
  /// and their lifestyle. Null when there is no tenant row yet.
  static Future<Map<String, dynamic>?> loadRoommateBrief() async {
    final userId = await _userId();
    if (userId == null) {
      return null;
    }
    final tenant = await RegistrationRepository.ownTenant();
    if (tenant == null) {
      return null;
    }
    final next = <String, dynamic>{};
    final posted = tenant['discoverable_as_flatmate'];
    if (posted is bool) {
      next['profilePosted'] = posted;
      next['postAsked'] = true;
    }
    final city = tenant['search_city'];
    if (city is String && city.trim().isNotEmpty) {
      next['city'] = city.trim();
    }
    final places = _places(tenant['preferred_localities']);
    if (places.isNotEmpty) {
      next['localities'] = places.join(', ');
    }
    final min = _positive(tenant['budget_min_inr']);
    final max = _positive(tenant['budget_max_inr']);
    if (min != null) {
      next['budgetMin'] = min;
    }
    if (max != null) {
      next['budgetMax'] = max;
    }
    final rawMove = tenant['move_in_date'];
    final moveIn = rawMove == null ? null : DateTime.tryParse('$rawMove');
    if (moveIn != null) {
      next['moveYear'] = moveIn.year;
      next['moveMonth'] = moveIn.month;
      next['moveDay'] = moveIn.day;
    }
    final lifestyle = await RegistrationRepository.ownLifestyle();
    if (lifestyle != null) {
      void put(String key, Object? value) {
        if (value is String && value.trim().isNotEmpty) {
          next[key] = value.trim();
        }
      }

      put('smoking', lifestyle['smoking']);
      put('drinking', lifestyle['drinking']);
      put('food', lifestyle['food']);
      put('sleep', lifestyle['sleep_schedule']);
      put('guests', lifestyle['guests']);
      put('schedule', lifestyle['work_from_home']);
      put('cooking', lifestyle['cooking']);
      put('noise', lifestyle['noise_level']);
    }
    return next;
  }

  /// Tenant home form. Localities and occupancy use existing columns.
  /// The full form is `intake` after the persistence migration.
  static Future<void> tenantIntake(Map<String, dynamic> json) async {
    final userId = await _userId();
    if (userId == null) {
      return;
    }
    final rooms = _money(json['rooms']) ?? 1;
    final occupancy = rooms < 1 ? 1 : (rooms > 20 ? 20 : rooms);
    final places = _places(json['address']);
    final base = <String, dynamic>{
      'user_id': userId,
      'localities': places,
      'occupancy': occupancy,
    };
    await _upsertPreferences(userId, base, extra: {'intake': json});
  }

  static Future<void> browseLocalities(List<String> localities) async {
    final userId = await _userId();
    if (userId == null) {
      return;
    }
    final places = [
      for (final name in localities)
        if (name.trim().isNotEmpty) name.trim(),
    ];
    if (places.isEmpty) {
      return;
    }
    await _upsertPreferences(userId, {'user_id': userId, 'localities': places});
  }

  /// Host shortlist and dismiss. `save` and `pass` already exist on interests.
  static Future<void> seekerStance({
    required String targetId,
    required String action,
  }) async {
    if (!isUuid(targetId)) {
      return;
    }
    if (action != 'save' && action != 'pass' && action != 'like') {
      return;
    }
    final userId = await _userId();
    if (userId == null || userId == targetId) {
      return;
    }
    try {
      await Supabase.instance.client.rpc<dynamic>(
        'create_interest',
        params: interestParams(
          targetId: targetId,
          action: action,
          targetType: 'user',
        ),
      );
    } on Object {
      // The deck on this device still records the tap.
    }
  }

  /// In-app "more" note. Topic must be one the support table allows.
  static Future<void> supportNote({
    required String topic,
    required String message,
  }) async {
    const allowed = {'renting', 'flatmates', 'safety', 'payments', 'other'};
    final cleanTopic = allowed.contains(topic) ? topic : 'other';
    final text = message.trim();
    if (text.length < 10 || text.length > 1000) {
      return;
    }
    if (text.contains('@') || RegExp(r'[0-9]{10}').hasMatch(text)) {
      return;
    }
    final userId = await _userId();
    if (userId == null) {
      return;
    }
    try {
      await Supabase.instance.client.from('support_tickets').insert({
        'user_id': userId,
        'topic': cleanTopic,
        'message': text,
      });
    } on Object {
      // Local list remains.
    }
  }

  static Future<void> _upsertPreferences(
    String userId,
    Map<String, dynamic> row, {
    Map<String, dynamic> extra = const {},
  }) async {
    try {
      await RegistrationRepository.mirrorTenant(
        city: row['city']?.toString(),
        budgetMin: _money(row['budget_min_inr']),
        budgetMax: _money(row['budget_max_inr']),
        localities: _places(row['localities']),
        lookingFor: _places(row['property_types']),
      );
    } on Object {
      return;
    }
  }

  static List<String> _places(Object? raw) {
    if (raw is List) {
      return [
        for (final item in raw)
          if ('$item'.trim().isNotEmpty) '$item'.trim(),
      ];
    }
    if (raw is String && raw.trim().isNotEmpty) {
      return [raw.trim()];
    }
    return const [];
  }

  static int? _positive(Object? raw) {
    final value = _money(raw);
    return value == null || value <= 0 ? null : value;
  }

  static int? _money(Object? raw) {
    if (raw is int) {
      return raw;
    }
    if (raw is num) {
      return raw.round();
    }
    return null;
  }

  static int? _clean(Object? raw) {
    final value = _money(raw);
    if (value == null || value < 1 || value > 5) {
      return null;
    }
    return value;
  }

  static String? _moveDate(Map<String, dynamic> json) {
    final year = _money(json['moveYear']);
    final month = _money(json['moveMonth']);
    final day = _money(json['moveDay']);
    if (year == null || month == null || day == null) {
      return null;
    }
    if (month < 1 || month > 12 || day < 1 || day > 31) {
      return null;
    }
    final mm = month.toString().padLeft(2, '0');
    final dd = day.toString().padLeft(2, '0');
    return '$year-$mm-$dd';
  }
}
