import 'package:homizi/core/ids/uuid_id.dart';
import 'package:homizi/core/media/photo_source.dart';
import 'package:homizi/core/network/offline_failure.dart';
import 'package:homizi/features/discovery/domain/discovery_parse.dart';
import 'package:homizi/features/interest/people_swipe_gateway.dart';
import 'package:homizi/features/interest/tenant_card.dart';
import 'package:homizi/features/likes/like_repository.dart';
import 'package:homizi/features/trust/user_badges.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class SupabasePeopleSwipeGateway implements PeopleSwipeGateway {
  SupabasePeopleSwipeGateway(this._client);

  final SupabaseClient _client;

  @override
  Future<List<TenantCard>> load() async {
    final user = _requireUser();
    final requirements = await _guard(
      () => _client
          .from('tenant_brief')
          .select('user_id, city, budget_min_inr, budget_max_inr, move_in_date')
          .neq('user_id', user.id),
    );
    final ids = <String>[
      for (final raw in requirements)
        if (_map(raw)['user_id'] is String) _map(raw)['user_id'] as String,
    ];
    if (ids.isEmpty) {
      return const [];
    }
    final profiles = await _guard(
      () => _client
          .from('member_profile')
          .select('user_id, public_name, occupation_type, about, avatar_path')
          .inFilter('user_id', ids),
    );
    final byId = <String, Map<String, dynamic>>{
      for (final raw in profiles)
        if (_map(raw)['user_id'] is String)
          _map(raw)['user_id'] as String: _map(raw),
    };
    final cards = <TenantCard>[];
    final seen = <String>{};
    for (final raw in requirements) {
      final row = _map(raw);
      final id = row['user_id'];
      if (id is! String || !seen.add(id)) {
        continue;
      }
      final profile = byId[id];
      if (profile == null) {
        continue;
      }
      final avatar = profile['avatar_path'];
      final shown = Map<String, dynamic>.from(profile);
      if (avatar is String && avatar.trim().isNotEmpty) {
        shown['avatar_path'] = _publicAvatar(avatar);
      }
      cards.add(tenantCardFromRows(profile: shown, requirement: row));
    }
    final badges = await _badges(seen);
    if (badges.isEmpty) {
      return cards;
    }
    return [
      for (final card in cards)
        TenantCard(
          userId: card.userId,
          name: card.name,
          occupation: card.occupation,
          about: card.about,
          city: card.city,
          ageRange: card.ageRange,
          lifestyle: card.lifestyle,
          budgetMinInr: card.budgetMinInr,
          budgetMaxInr: card.budgetMaxInr,
          moveInIso: card.moveInIso,
          photoRef: card.photoRef,
          trust: badges[card.userId] ?? const UserBadges(),
        ),
    ];
  }

  Future<Map<String, UserBadges>> _badges(Set<String> userIds) async {
    if (userIds.isEmpty) {
      return const {};
    }
    try {
      final rows = await _client
          .from('user_badges')
          .select('user_id, aadhaar_verified, face_verified')
          .inFilter('user_id', userIds.toList());
      final badges = <String, UserBadges>{};
      for (final raw in rows) {
        final row = _map(raw);
        final id = row['user_id'];
        if (id is String) {
          badges[id] = UserBadges.fromRow(row);
        }
      }
      return badges;
    } catch (_) {
      return const {};
    }
  }

  @override
  Future<String> like(TenantCard card) async {
    return _interest(card, 'like');
  }

  @override
  Future<String> pass(TenantCard card) async {
    return _interest(card, 'pass');
  }

  Future<String> _interest(TenantCard card, String action) async {
    _requireUser();
    final likes = LikeRepository(
      call: (name, params) => _client.rpc<dynamic>(name, params: params),
      onError: debugLikeFailure,
      viewerId: _client.auth.currentUser?.id,
    );
    final result = action == 'pass'
        ? await likes.passUser(card.userId)
        : await likes.likeUser(card.userId);
    if (!result.ok) {
      throw PeopleSwipeFailure(result.message);
    }
    return result.message;
  }

  @override
  Future<String> undo(TenantCard card) async {
    _requireUser();
    if (!isUuid(card.userId)) {
      throw const PeopleSwipeFailure('That profile stays on this device.');
    }
    final raw = await _guard(
      () => _client.rpc<dynamic>(
        'undo_last_interest',
        params: {'p_target_type': 'user', 'p_target_id': card.userId},
      ),
    );
    final body = parseInterestResponse(raw);
    if (!body.ok) {
      throw PeopleSwipeFailure(interestErrorMessage(body.error));
    }
    return 'Last swipe undone.';
  }

  String _publicAvatar(String path) {
    final bundled = photoRefForDisplay(path);
    if (bundled != null) {
      return bundled;
    }
    final trimmed = path.trim();
    if (trimmed.isEmpty) {
      return '';
    }
    // No stock face when the stored path cannot be shown: the card draws
    // the person's initial instead.
    return photoRefForDisplay(
          _client.storage.from('avatars').getPublicUrl(trimmed),
        ) ??
        '';
  }

  User _requireUser() {
    final user = _client.auth.currentUser;
    if (user == null) {
      throw const PeopleSwipeFailure('Sign in to review people.');
    }
    return user;
  }

  Future<T> _guard<T>(Future<T> Function() action) async {
    try {
      return await action();
    } on PeopleSwipeFailure {
      rethrow;
    } catch (error) {
      throw PeopleSwipeFailure(describedFailure(error));
    }
  }
}

Map<String, dynamic> _map(Object? value) {
  if (value is Map<String, dynamic>) {
    return value;
  }
  if (value is Map) {
    return value.map((key, item) => MapEntry(key.toString(), item));
  }
  return const {};
}
