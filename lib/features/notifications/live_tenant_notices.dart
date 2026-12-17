import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:homizi/core/config/app_config_provider.dart';
import 'package:homizi/core/ids/uuid_id.dart';
import 'package:homizi/core/routing/route_paths.dart';
import 'package:homizi/features/account/account_providers.dart';
import 'package:homizi/features/browse/browse_place.dart';
import 'package:homizi/features/notifications/domain/notice_category.dart';
import 'package:homizi/features/roommates/finder/finder_controller.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// A roommate notice says "good match" only at this score or above.
const goodRoommateMatch = 70;

/// A tenant alert built from listings, roommates, likes, and messages.
class TenantLiveNotice {
  const TenantLiveNotice({
    required this.id,
    required this.title,
    required this.detail,
    required this.createdAt,
    this.demo = false,
    this.category = NoticeCategory.system,
    this.route,
  });

  final String id;
  final String title;
  final String detail;
  final DateTime createdAt;
  final bool demo;

  /// The inbox tab this alert belongs to (Matches, Homes, ...).
  final NoticeCategory category;

  /// Where a tap goes: the home, the person, Likes or Chats. Null for samples.
  final String? route;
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
      category: NoticeCategory.listings,
    ),
    TenantLiveNotice(
      id: 'demo-live-roommate',
      title: 'New roommate with a good match',
      detail: 'A roommate profile lines up with your budget and lifestyle.',
      createdAt: now.subtract(const Duration(hours: 2)),
      demo: true,
      category: NoticeCategory.matches,
    ),
    TenantLiveNotice(
      id: 'demo-live-interest',
      title: 'New interest',
      detail: 'Someone liked a home you saved.',
      createdAt: now.subtract(const Duration(hours: 5)),
      demo: true,
      category: NoticeCategory.matches,
    ),
    TenantLiveNotice(
      id: 'demo-live-message',
      title: 'New message',
      detail: 'You have a new message on a match.',
      createdAt: now.subtract(const Duration(days: 1)),
      demo: true,
      category: NoticeCategory.chat,
    ),
  ];
}

/// Reads live rows the signed-in tenant can already see. No new table.
Future<List<TenantLiveNotice>> loadTenantLiveNotices(WidgetRef ref) async {
  final config = ref.read(appConfigProvider);
  final demo = !config.connectsToSupabase || ref.read(forceDemoModeProvider);
  if (demo) {
    return demoTenantNotices();
  }
  final areas = await _areas(ref);
  final live = <TenantLiveNotice>[];
  try {
    final client = Supabase.instance.client;
    final user = client.auth.currentUser;
    if (user == null) {
      return demoTenantNotices();
    }
    live.addAll(await _postings(client, areas));
    live.addAll(await _roommates(ref, user.id));
    live.addAll(await _likes(client, user.id));
    live.addAll(await _messages(client, user.id));
  } on Object {
    return demoTenantNotices();
  }
  live.sort((a, b) => b.createdAt.compareTo(a.createdAt));
  if (live.isEmpty) {
    return demoTenantNotices();
  }
  return live;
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
        category: NoticeCategory.listings,
        route: RoutePaths.listing(id),
      ),
    );
  }
  return notices.take(8).toList();
}

/// Roommates the finder really scored as a good match for this account, in
/// its city, that it has not liked or passed yet. Before this, any 12 member
/// rows were listed as "good match" and a tap did nothing.
Future<List<TenantLiveNotice>> _roommates(WidgetRef ref, String userId) async {
  final finder = ref.read(finderProvider.notifier);
  await finder.ensureLoaded();
  final snapshot = ref.read(finderProvider);
  if (snapshot.sample) {
    return const [];
  }
  final city = ref.read(feedCityProvider).trim();
  final notices = <TenantLiveNotice>[];
  for (final person in snapshot.suggestions) {
    final seeker = person.seeker;
    if (!isUuid(seeker.id) ||
        seeker.id == userId ||
        seeker.score < goodRoommateMatch ||
        snapshot.interested.contains(seeker.id) ||
        snapshot.passed.contains(seeker.id) ||
        (city.isNotEmpty && !samePlaceCity(city, seeker.traits.city))) {
      continue;
    }
    final name = seeker.name.trim();
    notices.add(
      TenantLiveNotice(
        id: 'roommate-${seeker.id}',
        title: 'New roommate with a good match',
        detail: [
          if (name.isNotEmpty) name,
          '${seeker.score}% match',
        ].join(' · '),
        createdAt: DateTime.now().toUtc(),
        category: NoticeCategory.matches,
        route: RoutePaths.flatmatePerson(seeker.id),
      ),
    );
  }
  return notices.take(6).toList();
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
        category: NoticeCategory.matches,
        route: RoutePaths.likes,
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
        category: NoticeCategory.chat,
        route: RoutePaths.chats,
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

/// Live alerts this account dismissed, from `notice_dismissals`. Empty when
/// the table is not there yet or the read fails, so the inbox still opens.
Future<Set<String>> loadDismissedLiveNotices(WidgetRef ref) async {
  final config = ref.read(appConfigProvider);
  if (!config.connectsToSupabase || ref.read(forceDemoModeProvider)) {
    return const {};
  }
  try {
    final client = Supabase.instance.client;
    final user = client.auth.currentUser;
    if (user == null) {
      return const {};
    }
    final raw = await client
        .from('notice_dismissals')
        .select('notice_key')
        .eq('user_id', user.id)
        .limit(1000);
    return {
      for (final row in _rows(raw))
        if (_text(row['notice_key']).isNotEmpty) _text(row['notice_key']),
    };
  } on Object {
    return const {};
  }
}

/// Saves one dismissed live alert to the account.
Future<void> dismissLiveNotice(WidgetRef ref, String noticeKey) async {
  final config = ref.read(appConfigProvider);
  if (!config.connectsToSupabase || ref.read(forceDemoModeProvider)) {
    return;
  }
  try {
    final client = Supabase.instance.client;
    final user = client.auth.currentUser;
    if (user == null) {
      return;
    }
    await client.from('notice_dismissals').upsert({
      'user_id': user.id,
      'notice_key': noticeKey,
    }, onConflict: 'user_id,notice_key');
  } on Object {
    // Hidden for this visit; the next load shows it again.
  }
}
