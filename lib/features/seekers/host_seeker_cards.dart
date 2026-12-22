import 'package:homizi/core/ids/uuid_id.dart';
import 'package:homizi/core/media/avatar_ref.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// Card fields for a seeker an owner, PG owner or broker can already see,
/// from `host_seeker_cards`. Phone, email and date of birth never come back.
/// Brief fields (food, smoking, pets, move-in, budget) are null for a person
/// who only reached out about a home.
class HostSeekerCard {
  const HostSeekerCard({
    required this.userId,
    this.name = '',
    this.photoUrl = '',
    this.age,
    this.occupation = '',
    this.verified = false,
    this.food,
    this.smoking,
    this.pets,
    this.moveIn,
    this.budgetMinInr,
    this.budgetMaxInr,
  });

  final String userId;
  final String name;

  /// A displayable photo URL, or empty for none.
  final String photoUrl;

  /// Shown only when the person shows their age on their profile.
  final int? age;
  final String occupation;
  final bool verified;
  final String? food;
  final String? smoking;
  final String? pets;
  final DateTime? moveIn;
  final int? budgetMinInr;
  final int? budgetMaxInr;

  /// True when the person answered both food and smoking.
  bool get lifestyleKnown => food != null && smoking != null;

  bool get wantsNonVeg => food == 'non_veg' || food == 'eggetarian';

  bool get smokes => smoking == 'yes' || smoking == 'occasional';

  bool get hasPets => pets != null && pets != 'none' && pets!.isNotEmpty;
}

HostSeekerCard? hostSeekerCardFromRow(Map<String, dynamic> row) {
  final id = '${row['user_id'] ?? ''}'.trim();
  if (!isUuid(id)) {
    return null;
  }
  String? text(Object? value) {
    final out = value is String ? value.trim() : '';
    return out.isEmpty ? null : out;
  }

  int? whole(Object? value) => value is num ? value.round() : null;
  final age = whole(row['age']);
  return HostSeekerCard(
    userId: id,
    name: text(row['display_name']) ?? '',
    photoUrl: displayAvatarRef(text(row['avatar_path'])) ?? '',
    age: age != null && age >= 18 && age < 100 ? age : null,
    occupation: text(row['occupation']) ?? '',
    verified: row['id_verified'] == true,
    food: text(row['food']),
    smoking: text(row['smoking']),
    pets: text(row['pets']),
    moveIn: DateTime.tryParse(text(row['move_in_date']) ?? ''),
    budgetMinInr: whole(row['budget_min_inr']),
    budgetMaxInr: whole(row['budget_max_inr']),
  );
}

/// One `host_seeker_cards` call for [userIds], keyed by user id. Empty when
/// the function is not on the database yet or the call fails: the lists then
/// show what they showed before, never made-up fields.
Future<Map<String, HostSeekerCard>> loadHostSeekerCards(
  SupabaseClient client,
  Iterable<String> userIds,
) async {
  final ids = <String>{
    for (final id in userIds)
      if (isUuid(id.trim())) id.trim(),
  }.toList();
  if (ids.isEmpty) {
    return const {};
  }
  try {
    final raw = await client.rpc<dynamic>(
      'host_seeker_cards',
      params: {'p_user_ids': ids},
    );
    final out = <String, HostSeekerCard>{};
    for (final row in raw is List ? raw : const <dynamic>[]) {
      if (row is Map) {
        final card = hostSeekerCardFromRow(Map<String, dynamic>.from(row));
        if (card != null) {
          out[card.userId] = card;
        }
      }
    }
    return out;
  } on Object {
    return const {};
  }
}

/// Real seeker counts for the caller from `host_seeker_demand`: everyone
/// their lists can show, those who want a PG or shared room, and those who
/// joined this week. Null when the function is missing or the call fails,
/// so no count is shown.
class HostSeekerDemand {
  const HostSeekerDemand({
    required this.seekers,
    required this.pgSeekers,
    required this.newThisWeek,
  });

  final int seekers;
  final int pgSeekers;
  final int newThisWeek;
}

Future<HostSeekerDemand?> loadHostSeekerDemand(SupabaseClient client) async {
  try {
    final raw = await client.rpc<dynamic>('host_seeker_demand');
    final row = raw is List && raw.isNotEmpty && raw.first is Map
        ? Map<String, dynamic>.from(raw.first as Map)
        : raw is Map
        ? Map<String, dynamic>.from(raw)
        : null;
    if (row == null) {
      return null;
    }
    int count(Object? value) => value is num ? value.round() : 0;
    return HostSeekerDemand(
      seekers: count(row['seekers']),
      pgSeekers: count(row['pg_seekers']),
      newThisWeek: count(row['new_this_week']),
    );
  } on Object {
    return null;
  }
}

/// Details for one of the caller's own leads from `host_lead_extras`.
class HostLeadExtra {
  const HostLeadExtra({
    required this.leadId,
    this.message = '',
    this.messageAt,
    this.visitStatus = '',
    this.visitSlots = const [],
    this.photoUrl = '',
    this.age,
  });

  final String leadId;

  /// The person's latest chat message to the owner. Empty when they have not
  /// written, or the message held contact details.
  final String message;
  final DateTime? messageAt;
  final String visitStatus;

  /// The times the person asked for, earliest first, in local time.
  final List<DateTime> visitSlots;
  final String photoUrl;
  final int? age;

  /// The first asked-for time still ahead, else the latest one.
  DateTime? get visitAt {
    if (visitSlots.isEmpty) {
      return null;
    }
    final now = DateTime.now();
    for (final slot in visitSlots) {
      if (slot.isAfter(now)) {
        return slot;
      }
    }
    return visitSlots.last;
  }
}

HostLeadExtra? hostLeadExtraFromRow(Map<String, dynamic> row) {
  final id = '${row['lead_id'] ?? ''}'.trim();
  if (id.isEmpty) {
    return null;
  }
  final slots = <DateTime>[
    for (final item
        in row['visit_slots'] is List
            ? row['visit_slots'] as List
            : const <dynamic>[])
      ?DateTime.tryParse('$item')?.toLocal(),
  ]..sort();
  final age = row['age'];
  final message = row['message'];
  return HostLeadExtra(
    leadId: id,
    message: message is String ? message.trim() : '',
    messageAt: DateTime.tryParse('${row['message_at'] ?? ''}')?.toLocal(),
    visitStatus: '${row['visit_status'] ?? ''}'.trim(),
    visitSlots: slots,
    photoUrl: displayAvatarRef('${row['avatar_path'] ?? ''}') ?? '',
    age: age is num && age >= 18 && age < 100 ? age.round() : null,
  );
}

/// One `host_lead_extras` call for [leadIds], keyed by lead id. Empty when
/// the function is not on the database yet or the call fails.
Future<Map<String, HostLeadExtra>> loadHostLeadExtras(
  SupabaseClient client,
  Iterable<String> leadIds,
) async {
  final ids = <String>{
    for (final id in leadIds)
      if (isUuid(id.trim())) id.trim(),
  }.toList();
  if (ids.isEmpty) {
    return const {};
  }
  try {
    final raw = await client.rpc<dynamic>(
      'host_lead_extras',
      params: {'p_lead_ids': ids},
    );
    final out = <String, HostLeadExtra>{};
    for (final row in raw is List ? raw : const <dynamic>[]) {
      if (row is Map) {
        final extra = hostLeadExtraFromRow(Map<String, dynamic>.from(row));
        if (extra != null) {
          out[extra.leadId] = extra;
        }
      }
    }
    return out;
  } on Object {
    return const {};
  }
}

/// "Sat 21 Dec, 11:00 AM" for a visit time, in the phone's local time.
String leadVisitTimeLabel(DateTime when) {
  const days = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
  const months = [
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
  final local = when.toLocal();
  final hour = local.hour % 12 == 0 ? 12 : local.hour % 12;
  final minute = local.minute.toString().padLeft(2, '0');
  final half = local.hour < 12 ? 'AM' : 'PM';
  return '${days[local.weekday - 1]} ${local.day} ${months[local.month - 1]}, '
      '$hour:$minute $half';
}
