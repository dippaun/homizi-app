import 'package:homizi/core/backend/registration_repository.dart';
import 'package:homizi/core/ids/uuid_id.dart';
import 'package:homizi/core/media/photo_source.dart';
import 'package:homizi/core/network/offline_failure.dart';
import 'package:homizi/features/discovery/domain/discovery_parse.dart';
import 'package:homizi/features/discovery/domain/discovery_state.dart';
import 'package:homizi/features/roommates/domain/roommate_seeker.dart';
import 'package:homizi/features/roommates/domain/roommate_traits.dart';
import 'package:homizi/features/roommates/finder/viewer_roommate_answers.dart';
import 'package:homizi/features/roommates/roommate_gateway.dart';
import 'package:homizi/features/trust/user_badges.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class SupabaseRoommateGateway implements RoommateGateway {
  SupabaseRoommateGateway(this._client);

  final SupabaseClient _client;
  final Set<String> _liked = {};

  @override
  Future<List<RoommateSeeker>> load(RoommateQuery query) async {
    final user = _requireUser();
    final raw = await _guard(
      () => _client.rpc<dynamic>(
        'list_roommate_seekers',
        params: {
          // Unanswered filters must not be sent. The live function treats
          // a gender of "any" as an exact match, which matches nobody.
          'p_locality': _stated(query.locality),
          'p_budget_min': null,
          'p_budget_max': null,
          'p_gender': _stated(query.gender),
          'p_move_in_window': _stated(query.moveInWindow),
        },
      ),
    );
    final cards = await RegistrationRepository.listRoommateCards();
    final listed = RegistrationRepository.mergeSeekerRows(_list(raw), cards);
    final answers = await loadViewerRoommateAnswers();
    final mine = answers.ready && answers.userId == user.id;
    if (mine && answers.city.isEmpty) {
      return const [];
    }
    final blocked = await _blockedIds(user.id);
    final rows = <Map<String, dynamic>>[];
    final seen = <String>{};
    final serverScored = <String>{};
    void add(Map<String, dynamic> row, {required bool fromServer}) {
      final id = row['user_id']?.toString() ?? '';
      if (id.isEmpty ||
          id == user.id ||
          blocked.contains(id) ||
          !seen.add(id)) {
        return;
      }
      final rowCity = row['city']?.toString() ?? '';
      if (mine && !sameRoommateCity(rowCity, answers.city)) {
        seen.remove(id);
        return;
      }
      if (fromServer) {
        serverScored.add(id);
      }
      rows.add(row);
    }

    for (final row in listed) {
      add(row, fromServer: true);
    }
    // The live function returns nobody when the saved city spelling does not
    // match the posts. Fill that gap from the same-city cards only.
    if (mine && rows.isEmpty) {
      for (final card in cards) {
        add(_rowFromCard(card), fromServer: false);
      }
    }
    final people = await Future.wait([
      for (final row in rows)
        _withScore(row, serverScored.contains(row['user_id']?.toString())),
    ]);
    return _withPublicBios(people);
  }

  Future<RoommateSeeker> _withScore(
    Map<String, dynamic> row,
    bool fromServer,
  ) async {
    final seeker = _seeker(row);
    if (fromServer) {
      return seeker;
    }
    try {
      final score = await breakdown(seeker);
      return seeker.copyWith(score: score.score);
    } on Object {
      return seeker.copyWith(score: 0);
    }
  }

  Future<Set<String>> _blockedIds(String userId) async {
    try {
      final rows = await _client
          .from('blocks')
          .select('blocker_id, blocked_user_id')
          .or('blocker_id.eq.$userId,blocked_user_id.eq.$userId');
      final ids = <String>{};
      for (final row in rows) {
        final blocker = row['blocker_id']?.toString() ?? '';
        final blocked = row['blocked_user_id']?.toString() ?? '';
        if (blocker == userId && blocked.isNotEmpty) {
          ids.add(blocked);
        }
        if (blocked == userId && blocker.isNotEmpty) {
          ids.add(blocker);
        }
      }
      return ids;
    } on Object {
      return const {};
    }
  }

  /// Visitors of a roommate profile should see `profiles.public_bio` when the
  /// seeker list does not already include it. A blocked read leaves the row.
  Future<List<RoommateSeeker>> _withPublicBios(
    List<RoommateSeeker> people,
  ) async {
    final missing = [
      for (final person in people)
        if (person.bio.trim().isEmpty && isUuid(person.id)) person.id,
    ];
    if (missing.isEmpty) {
      return people;
    }
    try {
      final cards = await Future.wait([
        for (final id in missing) RegistrationRepository.roommateCard(id),
      ]);
      final rows = [
        for (final card in cards)
          if (card != null)
            {'user_id': card['user_id'], 'public_bio': card['about']},
      ];
      final legacy = rows.isNotEmpty
          ? rows
          : await _client
                .from('member_profile')
                .select('user_id, about')
                .inFilter('user_id', missing);
      final bios = <String, String>{};
      for (final row in legacy) {
        final id = row['user_id']?.toString() ?? '';
        final bio =
            (row['about'] ?? row['public_bio'])?.toString().trim() ?? '';
        if (id.isNotEmpty && bio.isNotEmpty) {
          bios[id] = bio;
        }
      }
      if (bios.isEmpty) {
        return people;
      }
      return [
        for (final person in people)
          bios.containsKey(person.id)
              ? person.copyWith(bio: bios[person.id])
              : person,
      ];
    } on Object {
      return people;
    }
  }

  @override
  Future<RoommateScore> breakdown(RoommateSeeker seeker) async {
    final user = _requireUser();
    final raw = await _guard(
      () => _client.rpc<dynamic>(
        'roommate_compatibility_breakdown',
        params: {'a': user.id, 'b': seeker.id},
      ),
    );
    if (raw is! Map) {
      throw const RoommateFailure('Compatibility did not load.');
    }
    return _score(Map<String, dynamic>.from(raw));
  }

  @override
  Future<String> like(RoommateSeeker seeker) async {
    return _interest(seeker, 'like');
  }

  @override
  Future<String> pass(RoommateSeeker seeker) async {
    return _interest(seeker, 'pass');
  }

  @override
  Future<List<RoommateSeeker>> mutual() async {
    final user = _requireUser();
    final liked = {..._liked};
    try {
      final rows = await _client
          .from('interests')
          .select('target_id')
          .eq('actor_user_id', user.id)
          .eq('target_type', 'user')
          .eq('action', 'like');
      for (final row in rows) {
        final id = row['target_id']?.toString() ?? '';
        if (id.isNotEmpty) {
          liked.add(id);
        }
      }
    } catch (error) {
      if (error is RoommateFailure) {
        rethrow;
      }
    }
    final people = await load(const RoommateQuery());
    return [
      for (final seeker in people)
        if (seeker.likesYou || liked.contains(seeker.id)) seeker,
    ];
  }

  @override
  Future<RoommateSeeker?> byId(String id) async {
    final people = await load(const RoommateQuery());
    for (final seeker in people) {
      if (seeker.id == id) {
        return seeker;
      }
    }
    return null;
  }

  Future<String> _interest(RoommateSeeker seeker, String action) async {
    _requireUser();
    if (!isUuid(seeker.id)) {
      throw const RoommateFailure('That profile stays on this device.');
    }
    if (action == 'like') {
      _liked.add(seeker.id);
    } else {
      _liked.remove(seeker.id);
    }
    final raw = await _guard(
      () => _client.rpc<dynamic>(
        'create_interest',
        params: interestParams(
          targetId: seeker.id,
          action: action,
          targetType: 'user',
        ),
      ),
    );
    final interest = parseInterestResponse(raw);
    if (!interest.ok) {
      final code = interest.error;
      final message = code == 'not_found' || code == 'not_visible'
          ? 'That profile is not available.'
          : interestErrorMessage(code);
      throw RoommateFailure(message);
    }
    if (action == 'pass') {
      return DiscoveryCopy.serverPass;
    }
    if (interest.matchId != null) {
      return DiscoveryCopy.serverMatched;
    }
    final matchRaw = await _guard(
      () => _client.rpc<dynamic>(
        'create_mutual_match',
        params: mutualMatchParams(seeker.id),
      ),
    );
    final match = parseMutualMatchResponse(matchRaw);
    if (match.ok || match.matchId != null) {
      return DiscoveryCopy.serverMatched;
    }
    return DiscoveryCopy.serverLike;
  }

  User _requireUser() {
    final user = _client.auth.currentUser;
    if (user == null) {
      throw const RoommateFailure('Sign in before continuing.');
    }
    return user;
  }

  Future<T> _guard<T>(Future<T> Function() call) async {
    try {
      return await call();
    } catch (error) {
      if (error is RoommateFailure) {
        rethrow;
      }
      throw RoommateFailure(describedFailure(error));
    }
  }
}

String? _stated(String value) {
  final text = value.trim();
  if (text.isEmpty || text.toLowerCase() == 'any') {
    return null;
  }
  return text;
}

Map<String, dynamic> _rowFromCard(Map<String, dynamic> card) {
  final lifestyle = card['lifestyle'] is Map
      ? Map<String, dynamic>.from(card['lifestyle'] as Map)
      : const <String, dynamic>{};
  return {
    'user_id': card['user_id'],
    'display_name': card['public_name'],
    'age': card['age'],
    'profession': card['occupation_type'],
    'photo_url': card['avatar_path'],
    'city': card['city'],
    'localities': card['localities'],
    'budget_min_inr': card['budget_min_inr'],
    'budget_max_inr': card['budget_max_inr'],
    'move_in_date': card['move_in_date'],
    'gender': card['gender'],
    'about': card['about'],
    'bio': card['about'],
    'food': lifestyle['food'],
    'smoking': lifestyle['smoking'],
    'sleep': lifestyle['sleep'] ?? lifestyle['sleep_schedule'],
    'guests': lifestyle['guests'],
    'wfh': lifestyle['wfh'] ?? lifestyle['work_from_home'],
    'cooking': lifestyle['cooking'],
    'cleanliness': lifestyle['cleanliness'],
  };
}

List<Map<String, dynamic>> _list(Object? raw) {
  if (raw is List) {
    return [
      for (final item in raw)
        if (item is Map) Map<String, dynamic>.from(item),
    ];
  }
  return const [];
}

RoommateSeeker _seeker(Map<String, dynamic> row) {
  final aadhaar = _flag(row['aadhaar_verified']);
  final face = _flag(row['face_verified']);
  final verified = _flag(row['verified']);
  return RoommateSeeker(
    id: row['user_id']?.toString() ?? '',
    name: _text(row['display_name'], 'Roommate'),
    age: _int(row['age']) ?? 0,
    profession: _text(row['profession'], ''),
    photoRef: _photo(row['photo_url']?.toString()),
    likesYou: _flag(row['likes_you']),
    seekingRole: _text(row['seeking_role'], 'roommate'),
    score: _int(row['score']) ?? 0,
    bio: _text(row['public_bio'] ?? row['bio'] ?? row['about'], ''),
    trust: UserBadges(
      aadhaarVerified: aadhaar,
      faceVerified: face,
      profileComplete: verified && !aadhaar && !face,
    ),
    traits: RoommateTraits(
      city: _text(row['city'], ''),
      localities: [
        for (final item
            in (row['localities'] is List
                ? row['localities'] as List
                : const []))
          item.toString(),
      ],
      budgetMinInr: _int(row['budget_min_inr']),
      budgetMaxInr: _int(row['budget_max_inr']),
      moveIn: _date(row['move_in_date']),
      gender: _text(row['gender'], ''),
      food: _optional(row['food']),
      smoking: _optional(row['smoking']),
      sleep: _optional(row['sleep']),
      guests: _optional(row['guests']),
      wfh: _optional(row['wfh']),
      cooking: _optional(row['cooking']),
      cleanliness: _int(row['cleanliness']),
    ),
  );
}

RoommateScore _score(Map<String, dynamic> row) {
  final rawRows = row['rows'];
  final rawHighlights = row['highlights'];
  return RoommateScore(
    score: _int(row['score']) ?? 0,
    rows: [
      for (final item in (rawRows is List ? rawRows : const []))
        if (item is Map)
          RoommateScoreRow(
            key: _text(item['key'], ''),
            label: _text(item['label'], ''),
            ok: _flag(item['ok']),
            detail: _text(item['detail'], ''),
            points: _int(item['points']) ?? 0,
            maxPoints: _int(item['max']) ?? 0,
          ),
    ],
    highlights: [
      for (final item in (rawHighlights is List ? rawHighlights : const []))
        item.toString(),
    ],
  );
}

String? _photo(String? value) {
  return photoRefForDisplay(value);
}

String? _optional(Object? value) {
  if (value is String && value.trim().isNotEmpty) {
    return value.trim();
  }
  return null;
}

String _text(Object? value, String fallback) {
  if (value is String && value.trim().isNotEmpty) {
    return value.trim();
  }
  return fallback;
}

int? _int(Object? value) {
  if (value is int) {
    return value;
  }
  if (value is num) {
    return value.round();
  }
  if (value is String) {
    return int.tryParse(value);
  }
  return null;
}

bool _flag(Object? value) {
  if (value is bool) {
    return value;
  }
  if (value is String) {
    return value == 'true' || value == 't';
  }
  return false;
}

DateTime? _date(Object? value) {
  if (value is! String || value.length < 10) {
    return null;
  }
  return DateTime.tryParse(value.substring(0, 10));
}
