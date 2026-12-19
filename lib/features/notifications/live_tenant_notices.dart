import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:homizi/core/config/app_config_provider.dart';
import 'package:homizi/features/account/account_providers.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// A tenant alert built from listings, roommates, likes, and messages.
class TenantLiveNotice {
  const TenantLiveNotice({
    required this.id,
    required this.title,
    required this.detail,
    required this.createdAt,
    this.demo = false,
  });

  final String id;
  final String title;
  final String detail;
  final DateTime createdAt;
  final bool demo;
}

/// Sample alerts so the inbox can be tried before live rows exist.
List<TenantLiveNotice> demoTenantNotices() {
  final now = DateTime.now().toUtc();
  return [
    TenantLiveNotice(
      id: 'demo-live-posting',
      title: 'New posting in your area',
      detail: 'A home was just listed in a locality you prefer.',
      createdAt: now.subtract(const Duration(minutes: 12)),
      demo: true,
    ),
    TenantLiveNotice(
      id: 'demo-live-roommate',
      title: 'New roommate with a good match',
      detail: 'A roommate profile lines up with your budget and lifestyle.',
      createdAt: now.subtract(const Duration(hours: 2)),
      demo: true,
    ),
    TenantLiveNotice(
      id: 'demo-live-interest',
      title: 'New interest',
      detail: 'Someone liked a home you saved.',
      createdAt: now.subtract(const Duration(hours: 5)),
      demo: true,
    ),
    TenantLiveNotice(
      id: 'demo-live-message',
      title: 'New message',
      detail: 'You have a new message on a match.',
      createdAt: now.subtract(const Duration(days: 1)),
      demo: true,
    ),
  ];
}

/// Reads live rows the signed-in tenant can already see. No new table.
///
/// Sample alerts show only in demo mode. A signed-in tenant with no live
/// rows, or whose reads fail, gets an empty list so the inbox shows its
/// real empty state instead of made-up alerts.
Future<List<TenantLiveNotice>> loadTenantLiveNotices(WidgetRef ref) async {
  final config = ref.read(appConfigProvider);
  final demo = !config.connectsToSupabase || ref.read(forceDemoModeProvider);
  if (demo) {
    return demoTenantNotices();
  }
  final client = Supabase.instance.client;
  final user = client.auth.currentUser;
  final areas = user == null ? const <String>[] : await _areas(ref);
  return resolveTenantNotices(
    demo: false,
    signedIn: user != null,
    fetch: () async => [
      ...await _postings(client, areas),
      ...await _roommates(client, user!.id, areas),
      ...await _likes(client, user.id),
      ...await _messages(client, user.id),
    ],
  );
}

/// Picks what the "For you" list shows: samples in demo mode only,
/// otherwise the live rows newest first, or nothing.
@visibleForTesting
Future<List<TenantLiveNotice>> resolveTenantNotices({
  required bool demo,
  required bool signedIn,
  required Future<List<TenantLiveNotice>> Function() fetch,
}) async {
  if (demo) {
    return demoTenantNotices();
  }
  if (!signedIn) {
    return const [];
  }
  try {
    final live = [...await fetch()]
      ..sort((a, b) => b.createdAt.compareTo(a.createdAt));
    return live;
  } on Object {
    return const [];
  }
}

Future<List<String>> _areas(WidgetRef ref) async {
  try {
    final profile = await ref.read(accountGatewayProvider).loadTenantProfile();
    return [
      for (final place in [
        profile.preferences.city,
        ...profile.preferences.localities,
      ])
        if (place.trim().isNotEmpty) place.trim().toLowerCase(),
    ];
  } on Object {
    return const [];
  }
}

Future<List<TenantLiveNotice>> _postings(
  SupabaseClient client,
  List<String> areas,
) async {
  final raw = await client
      .from('properties')
      .select('id, title, locality, city, status, created_at')
      .eq('status', 'published')
      .order('created_at', ascending: false)
      .limit(24);
  final notices = <TenantLiveNotice>[];
  for (final row in _rows(raw)) {
    final locality = _text(row['locality']);
    final city = _text(row['city']);
    final haystack = '${locality.toLowerCase()} ${city.toLowerCase()}';
    final preferred =
        areas.isEmpty || areas.any((area) => haystack.contains(area));
    if (!preferred) {
      continue;
    }
    final id = _text(row['id']);
    if (id.isEmpty) {
      continue;
    }
    final title = _text(row['title']);
    final place = [
      if (locality.isNotEmpty) locality,
      if (city.isNotEmpty) city,
    ].join(', ');
    notices.add(
      TenantLiveNotice(
        id: 'posting-$id',
        title: 'New posting in your area',
        detail: place.isEmpty ? title : '$title · $place',
        createdAt: _time(row['created_at']),
      ),
    );
  }
  return notices.take(8).toList();
}

Future<List<TenantLiveNotice>> _roommates(
  SupabaseClient client,
  String userId,
  List<String> areas,
) async {
  // roommate_card holds only tenants who opted in to flatmate search.
  // It has no timestamp column, so these rows are stamped at read time.
  final raw = await client
      .from('roommate_card')
      .select('user_id, public_name, occupation_type, city')
      .limit(12);
  return roommateNoticesFromRows(
    _rows(raw),
    userId: userId,
    areas: areas,
    now: DateTime.now().toUtc(),
  );
}

/// Builds roommate alerts from `roommate_card` rows: public_name,
/// occupation_type and city. Skips the tenant's own row and, when the
/// tenant has a city or localities, people searching elsewhere.
@visibleForTesting
List<TenantLiveNotice> roommateNoticesFromRows(
  List<Map<String, Object?>> rows, {
  required String userId,
  required List<String> areas,
  required DateTime now,
}) {
  final notices = <TenantLiveNotice>[];
  for (final row in rows) {
    final id = _text(row['user_id']);
    if (id.isEmpty || id == userId) {
      continue;
    }
    final city = _text(row['city']).toLowerCase();
    if (areas.isNotEmpty &&
        city.isNotEmpty &&
        !areas.any((area) => city.contains(area) || area.contains(city))) {
      continue;
    }
    final name = _text(row['public_name']);
    final job = _occupation(_text(row['occupation_type']));
    notices.add(
      TenantLiveNotice(
        id: 'roommate-$id',
        title: 'New roommate in your area',
        detail: [
          if (name.isNotEmpty) name,
          if (job.isNotEmpty) job,
          if (name.isEmpty && job.isEmpty) 'A roommate profile is new',
        ].join(' · '),
        createdAt: now,
      ),
    );
  }
  return notices.take(6).toList();
}

String _occupation(String raw) {
  final words = raw.replaceAll('_', ' ').trim();
  if (words.isEmpty) {
    return '';
  }
  return words[0].toUpperCase() + words.substring(1);
}

Future<List<TenantLiveNotice>> _likes(
  SupabaseClient client,
  String userId,
) async {
  final raw = await client
      .from('interests')
      .select('id, actor_user_id, action, created_at')
      .eq('action', 'like')
      .order('created_at', ascending: false)
      .limit(16);
  final notices = <TenantLiveNotice>[];
  for (final row in _rows(raw)) {
    final actor = _text(row['actor_user_id']);
    if (actor.isEmpty || actor == userId) {
      continue;
    }
    final id = _text(row['id']);
    if (id.isEmpty) {
      continue;
    }
    notices.add(
      TenantLiveNotice(
        id: 'like-$id',
        title: 'New interest',
        detail: 'Someone liked a home.',
        createdAt: _time(row['created_at']),
      ),
    );
  }
  return notices.take(6).toList();
}

Future<List<TenantLiveNotice>> _messages(
  SupabaseClient client,
  String userId,
) async {
  final raw = await client
      .from('messages')
      .select('id, sender_id, created_at')
      .order('created_at', ascending: false)
      .limit(16);
  final notices = <TenantLiveNotice>[];
  for (final row in _rows(raw)) {
    final sender = _text(row['sender_id']);
    if (sender.isEmpty || sender == userId) {
      continue;
    }
    final id = _text(row['id']);
    if (id.isEmpty) {
      continue;
    }
    notices.add(
      TenantLiveNotice(
        id: 'message-$id',
        title: 'New message',
        detail: 'You have a new message.',
        createdAt: _time(row['created_at']),
      ),
    );
  }
  return notices.take(6).toList();
}

List<Map<String, Object?>> _rows(Object? raw) {
  if (raw is! List) {
    return const [];
  }
  return [
    for (final item in raw)
      if (item is Map)
        item.map((key, value) => MapEntry(key.toString(), value)),
  ];
}

String _text(Object? value) => value is String ? value.trim() : '';

DateTime _time(Object? value) {
  if (value is String) {
    return DateTime.tryParse(value)?.toUtc() ?? DateTime.now().toUtc();
  }
  return DateTime.now().toUtc();
}
