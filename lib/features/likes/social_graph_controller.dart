import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:homizi/core/config/app_config_provider.dart';
import 'package:homizi/core/ids/uuid_id.dart';
import 'package:homizi/core/media/avatar_ref.dart';
import 'package:homizi/core/supabase/live_social.dart';
import 'package:homizi/core/supabase/supabase_ready.dart';
import 'package:homizi/features/account/account_providers.dart';
import 'package:homizi/features/browse/browse_place.dart';
import 'package:homizi/features/likes/like_repository.dart';
import 'package:homizi/features/likes/match_pair.dart';
import 'package:homizi/features/likes/social_prompt.dart';
import 'package:homizi/features/likes/social_snapshot.dart';
import 'package:homizi/features/session/session_controller.dart';
import 'package:homizi/features/session/session_state.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

final socialGraphProvider =
    AsyncNotifierProvider<SocialGraphController, SocialSnapshot>(
      SocialGraphController.new,
    );

class SocialGraphController extends AsyncNotifier<SocialSnapshot> {
  Timer? _reload;
  RealtimeChannel? _channel;
  DateTime _armedAt = DateTime.now().toUtc();
  ResumeRefresh? _resume;

  @override
  Future<SocialSnapshot> build() async {
    // Rebuild when the session becomes ready too, not only when the user id
    // appears. The id arrives first; a read made before the session was
    // ready returned the empty, not-live graph and was never retried, so
    // Likes showed the phone's own list instead of the database.
    ref.watch(
      sessionProvider.select(
        (session) => (session.userId, session.phase == SessionPhase.ready),
      ),
    );
    ref.watch(appConfigProvider);
    ref.watch(forceDemoModeProvider);
    _resume ??= ResumeRefresh(() {
      if (ref.mounted) {
        _scheduleReload();
      }
    });
    WidgetsBinding.instance.addObserver(_resume!);
    ref.onDispose(() {
      _reload?.cancel();
      final channel = _channel;
      _channel = null;
      if (channel != null && _supabaseReady) {
        unawaited(Supabase.instance.client.removeChannel(channel));
      }
      final resume = _resume;
      if (resume != null) {
        WidgetsBinding.instance.removeObserver(resume);
      }
    });
    _armedAt = DateTime.now().toUtc();
    _listen();
    return _fetch();
  }

  Future<String?> likePerson(String userId) {
    return _writeInterest(userId, 'like');
  }

  Future<String?> passPerson(String userId) {
    return _writeInterest(userId, 'pass');
  }

  Future<String?> _writeInterest(String userId, String action) async {
    if (!_supabaseReady) {
      return 'That profile is not available.';
    }
    final likes = LikeRepository(
      call: (name, params) =>
          Supabase.instance.client.rpc<dynamic>(name, params: params),
      onError: debugLikeFailure,
      viewerId: Supabase.instance.client.auth.currentUser?.id,
    );
    final result = action == 'pass'
        ? await likes.passUser(userId)
        : await likes.likeUser(userId);
    if (!result.ok) {
      return result.message;
    }
    _scheduleReload();
    return null;
  }

  void _listen() {
    final previous = _channel;
    _channel = null;
    if (previous != null && _supabaseReady) {
      unawaited(Supabase.instance.client.removeChannel(previous));
    }
    if (!_connected) {
      return;
    }
    final client = Supabase.instance.client;
    final channel = client.channel(
      'homizi-social-${client.auth.currentUser?.id}',
    );
    channel
        .onPostgresChanges(
          event: PostgresChangeEvent.all,
          schema: 'public',
          table: 'interests',
          callback: (payload) {
            unawaited(_onInterest(payload));
            _scheduleReload();
          },
        )
        .onPostgresChanges(
          event: PostgresChangeEvent.all,
          schema: 'public',
          table: 'matches',
          callback: (payload) {
            unawaited(_onMatch(payload));
            _scheduleReload();
          },
        )
        .subscribe();
    _channel = channel;
  }

  bool get _supabaseReady => supabaseReady();

  bool get _connected {
    final config = ref.read(appConfigProvider);
    if (!config.connectsToSupabase || ref.read(forceDemoModeProvider)) {
      return false;
    }
    if (!_supabaseReady) {
      return false;
    }
    final session = ref.read(sessionProvider);
    return session.phase == SessionPhase.ready &&
        (session.userId ?? '').isNotEmpty;
  }

  void _scheduleReload() {
    _reload?.cancel();
    _reload = Timer(const Duration(milliseconds: 350), () {
      if (ref.mounted) {
        unawaited(_reloadNow());
      }
    });
  }

  Future<void> _reloadNow() async {
    final next = await _fetch(keep: state.asData?.value);
    if (ref.mounted) {
      state = AsyncData(next);
    }
  }

  Future<void> _onInterest(PostgresChangePayload payload) async {
    if (payload.eventType == PostgresChangeEvent.delete) {
      return;
    }
    final row = payload.newRecord;
    if (_text(row['action']) != 'like') {
      return;
    }
    final self = _selfId;
    final actor = _text(row['actor_user_id']);
    final targetType = _text(row['target_type']);
    final targetId = _text(row['target_id']);
    final created = _time(row['created_at']);
    if (self == null ||
        actor.isEmpty ||
        actor == self ||
        created == null ||
        !created.isAfter(_armedAt)) {
      return;
    }
    String owner = '';
    String? listingId;
    String? listingTitle;
    if (targetType == 'user') {
      owner = targetId;
    } else if (targetType == 'property') {
      final home = await _home(targetId);
      owner = home?.hostUserId ?? '';
      listingId = home?.id;
      listingTitle = home?.title;
    } else {
      return;
    }
    if (!interestForRecipient(viewerId: self, actorId: actor, ownerId: owner)) {
      return;
    }
    final person = await _person(actor);
    final city = ref.read(feedCityProvider);
    if (person == null || !sameMemberCity(person.city, city)) {
      return;
    }
    if (targetType == 'property' && listingId == null) {
      return;
    }
    // A like-back makes a match in the same server call. Show the match,
    // not "is interested", when the like closed the pair.
    if (await _matchedWith(self, actor)) {
      return;
    }
    ref
        .read(socialPromptProvider.notifier)
        .offer(
          SocialPrompt(
            dedupeKey: 'interest-${_text(row['id'])}',
            match: false,
            personId: person.id,
            personName: person.name,
            photoRef: person.photoRef,
            listingId: listingId,
            listingTitle: listingTitle,
          ),
        );
  }

  Future<void> _onMatch(PostgresChangePayload payload) async {
    if (payload.eventType == PostgresChangeEvent.delete) {
      return;
    }
    final row = payload.newRecord;
    if (_text(row['status']) != 'active') {
      return;
    }
    final previous = _text(payload.oldRecord['status']);
    if (payload.eventType == PostgresChangeEvent.update &&
        previous == 'active') {
      return;
    }
    final when = _time(row['updated_at']) ?? _time(row['created_at']);
    if (when == null || !when.isAfter(_armedAt)) {
      return;
    }
    final self = _selfId;
    final a = _text(row['participant_a']);
    final b = _text(row['participant_b']);
    if (self == null ||
        !matchForParticipant(
          viewerId: self,
          participantA: a,
          participantB: b,
        )) {
      return;
    }
    final other = self == a ? b : a;
    final person = await _person(other);
    final city = ref.read(feedCityProvider);
    if (person == null || !sameMemberCity(person.city, city)) {
      return;
    }
    final snapshot = state.asData?.value;
    final home = snapshot?.homeBetween(other);
    ref
        .read(socialPromptProvider.notifier)
        .offer(
          SocialPrompt(
            dedupeKey: 'match-${_text(row['id'])}-${when.toIso8601String()}',
            match: true,
            personId: person.id,
            personName: person.name,
            photoRef: person.photoRef,
            listingId: home?.id,
            listingTitle: home?.title,
          ),
        );
  }

  Future<bool> _matchedWith(String self, String other) async {
    await Future<void>.delayed(const Duration(milliseconds: 600));
    try {
      final rows = await Supabase.instance.client
          .from('matches')
          .select('id')
          .eq('status', 'active')
          .or(
            'and(participant_a.eq.$self,participant_b.eq.$other),'
            'and(participant_a.eq.$other,participant_b.eq.$self)',
          )
          .limit(1);
      return rows.isNotEmpty;
    } on Object {
      return false;
    }
  }

  String? get _selfId {
    final id = ref.read(sessionProvider).userId ?? '';
    return isUuid(id) ? id : null;
  }

  Future<SocialSnapshot> _fetch({SocialSnapshot? keep}) async {
    final self = _selfId;
    if (!_connected || self == null) {
      return SocialSnapshot.empty;
    }
    try {
      final client = Supabase.instance.client;
      final interestRows = await client
          .from('interests')
          .select(
            'id, actor_user_id, target_type, target_id, action, created_at',
          )
          .eq('action', 'like');
      final matchRows = await client
          .from('matches')
          .select(
            'id, participant_a, participant_b, status, created_at, updated_at',
          );
      final likes = <SocialLike>[];
      final peopleIds = <String>{self};
      final homeIds = <String>{};
      for (final raw in _rows(interestRows)) {
        final id = _text(raw['id']);
        final actor = _text(raw['actor_user_id']);
        final targetType = _text(raw['target_type']);
        final targetId = _text(raw['target_id']);
        final created = _time(raw['created_at']);
        if (id.isEmpty ||
            actor.isEmpty ||
            targetId.isEmpty ||
            created == null) {
          continue;
        }
        likes.add(
          SocialLike(
            id: id,
            actorId: actor,
            targetType: targetType,
            targetId: targetId,
            createdAt: created,
          ),
        );
        peopleIds.add(actor);
        if (targetType == 'user') {
          peopleIds.add(targetId);
        } else if (targetType == 'property' ||
            targetType == 'listing_requirement') {
          homeIds.add(targetId);
        }
      }
      final active = <String, String>{};
      final updated = <String, DateTime>{};
      final matched = <String, DateTime>{};
      for (final raw in _rows(matchRows)) {
        if (_text(raw['status']) != 'active') {
          continue;
        }
        final id = _text(raw['id']);
        final a = _text(raw['participant_a']);
        final b = _text(raw['participant_b']);
        final other = a == self
            ? b
            : b == self
            ? a
            : '';
        if (id.isEmpty || other.isEmpty) {
          continue;
        }
        active[other] = id;
        peopleIds.add(other);
        final at = _time(raw['created_at']);
        final touched = _time(raw['updated_at']);
        if (at != null) {
          matched[other] = at;
        }
        if (touched != null) {
          updated[other] = touched;
        }
      }
      final people = await _people(peopleIds);
      final homes = await _homes(homeIds);
      for (final home in homes.values) {
        if (isUuid(home.hostUserId)) {
          peopleIds.add(home.hostUserId);
        }
      }
      if (peopleIds.length > people.length) {
        people.addAll(await _people(peopleIds.difference(people.keys.toSet())));
      }
      return SocialSnapshot(
        selfId: self,
        live: true,
        likes: likes,
        people: people,
        homes: homes,
        activeMatchIds: active,
        matchUpdatedAt: updated,
        matchedAt: matched,
      );
    } on Object {
      return keep ?? SocialSnapshot.empty;
    }
  }

  Future<Map<String, SocialPerson>> _people(Set<String> ids) async {
    final wanted = uuidIds(ids);
    if (wanted.isEmpty || !supabaseReady()) {
      return {};
    }
    final client = Supabase.instance.client;
    // Each read stands alone: one table that cannot be read must not drop
    // the whole live likes graph back to the phone's own list.
    Future<Object?> read(String table, String columns) async {
      try {
        return await client
            .from(table)
            .select(columns)
            .inFilter('user_id', wanted);
      } on Object {
        return const <Object?>[];
      }
    }

    final profiles = await read(
      'member_profile',
      'user_id, public_name, avatar_path, current_city',
    );
    final accounts = await read(
      'profiles',
      'user_id, display_name, avatar_path',
    );
    final accountById = <String, Map<String, dynamic>>{
      for (final raw in _rows(accounts))
        if (wanted.contains(_text(raw['user_id']))) _text(raw['user_id']): raw,
    };
    final cards = await read(
      'roommate_card',
      'user_id, public_name, avatar_path, city',
    );
    final cardById = <String, Map<String, dynamic>>{
      for (final raw in _rows(cards))
        if (wanted.contains(_text(raw['user_id']))) _text(raw['user_id']): raw,
    };
    final people = <String, SocialPerson>{};
    for (final raw in _rows(profiles)) {
      final id = _text(raw['user_id']);
      if (id.isEmpty || !wanted.contains(id)) {
        continue;
      }
      final card = cardById[id];
      final account = accountById[id];
      final name = _firstText([
        raw['public_name'],
        account?['display_name'],
        card?['public_name'],
      ]);
      final city = _firstText([raw['current_city'], card?['city']]);
      final photo = _firstText([
        raw['avatar_path'],
        account?['avatar_path'],
        card?['avatar_path'],
      ]);
      people[id] = SocialPerson(
        id: id,
        name: name,
        city: city,
        photoRef: photo.isEmpty ? null : displayAvatarRef(photo),
      );
    }
    for (final entry in cardById.entries) {
      if (!wanted.contains(entry.key) || people.containsKey(entry.key)) {
        continue;
      }
      final name = _text(entry.value['public_name']);
      final city = _text(entry.value['city']);
      final photo = _text(entry.value['avatar_path']);
      people[entry.key] = SocialPerson(
        id: entry.key,
        name: name,
        city: city,
        photoRef: photo.isEmpty ? null : displayAvatarRef(photo),
      );
    }
    for (final entry in accountById.entries) {
      if (!wanted.contains(entry.key) || people.containsKey(entry.key)) {
        continue;
      }
      final name = _text(entry.value['display_name']);
      final photo = _text(entry.value['avatar_path']);
      people[entry.key] = SocialPerson(
        id: entry.key,
        name: name,
        city: '',
        photoRef: photo.isEmpty ? null : displayAvatarRef(photo),
      );
    }
    return people;
  }

  Future<SocialPerson?> _person(String id) async {
    final rows = await _people({id});
    return rows[id];
  }

  Future<Map<String, SocialHome>> _homes(Set<String> ids) async {
    final wanted = uuidIds(ids);
    if (wanted.isEmpty || !supabaseReady()) {
      return {};
    }
    final client = Supabase.instance.client;
    Object? rows;
    try {
      rows = await client
          .from('properties')
          .select('id, title, locality, city, rent_inr, host_user_id')
          .inFilter('id', wanted);
    } on Object {
      // Likes still show from their interest rows without the home details.
      rows = const <Object?>[];
    }
    final homes = <String, SocialHome>{};
    for (final raw in _rows(rows)) {
      final home = _homeFrom(raw);
      if (home != null) {
        homes[home.id] = home;
      }
    }
    final missing = [
      for (final id in wanted)
        if (!homes.containsKey(id)) id,
    ];
    if (missing.isEmpty) {
      return homes;
    }
    try {
      final briefs = await client
          .from('listing_requirements')
          .select('id, user_id, city, localities, budget_max_inr')
          .inFilter('id', missing);
      for (final raw in _rows(briefs)) {
        final id = _text(raw['id']);
        if (id.isEmpty) {
          continue;
        }
        final places = raw['localities'];
        final locality = places is List && places.isNotEmpty
            ? places.first.toString()
            : '';
        final rent = raw['budget_max_inr'];
        homes[id] = SocialHome(
          id: id,
          title: 'Looking for a place',
          locality: locality,
          city: _text(raw['city']),
          hostUserId: _text(raw['user_id']),
          rentInr: rent is int
              ? rent
              : rent is num
              ? rent.toInt()
              : null,
        );
      }
    } catch (_) {
      // A like still appears from the interest row when the brief is hidden.
    }
    return homes;
  }

  Future<SocialHome?> _home(String id) async {
    final rows = await _homes({id});
    return rows[id];
  }

  SocialHome? _homeFrom(Map<String, dynamic> raw) {
    final id = _text(raw['id']);
    final host = _text(raw['host_user_id']);
    if (id.isEmpty || host.isEmpty) {
      return null;
    }
    final rent = raw['rent_inr'];
    return SocialHome(
      id: id,
      title: _text(raw['title']).isEmpty ? 'Home' : _text(raw['title']),
      locality: _text(raw['locality']),
      city: _text(raw['city']),
      hostUserId: host,
      rentInr: rent is int
          ? rent
          : rent is num
          ? rent.toInt()
          : null,
    );
  }
}

List<Map<String, dynamic>> _rows(Object? raw) {
  if (raw is! List) {
    return const [];
  }
  return [
    for (final item in raw)
      if (item is Map<String, dynamic>)
        item
      else if (item is Map)
        item.map((key, value) => MapEntry(key.toString(), value)),
  ];
}

String _text(Object? raw) {
  if (raw == null) {
    return '';
  }
  return raw.toString().trim();
}

String _firstText(List<Object?> values) {
  for (final value in values) {
    final text = _text(value);
    if (text.isNotEmpty) {
      return text;
    }
  }
  return '';
}

DateTime? _time(Object? raw) {
  if (raw is DateTime) {
    return raw.toUtc();
  }
  if (raw is String && raw.isNotEmpty) {
    return DateTime.tryParse(raw)?.toUtc();
  }
  return null;
}
