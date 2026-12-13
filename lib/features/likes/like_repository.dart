import 'dart:developer' as developer;

import 'package:flutter/foundation.dart';
import 'package:homizi/core/ids/uuid_id.dart';
import 'package:homizi/core/network/offline_failure.dart';
import 'package:homizi/features/activity/activity_ping.dart';
import 'package:homizi/features/discovery/domain/discovery_parse.dart';
import 'package:homizi/features/discovery/domain/discovery_state.dart';
import 'package:homizi/features/push/push_prompt.dart';

/// One `create_interest` / `create_mutual_match` / `undo_last_interest` call.
typedef LikeRpc =
    Future<Object?> Function(String name, Map<String, dynamic> params);

/// Result of a like, pass, or undo. A failure is never stored only on device.
class LikeResult {
  const LikeResult({
    required this.ok,
    required this.message,
    this.matched = false,
    this.matchId,
    this.idempotent = false,
    this.retry = false,
  });

  final bool ok;
  final String message;
  final bool matched;
  final String? matchId;
  final bool idempotent;

  /// True only for a dropped connection. The caller shows [message] and can
  /// send the same like again. Nothing was kept locally.
  final bool retry;
}

/// Writes likes through the existing `interests` and `matches` functions.
///
/// A listing like uses target type `property`. That row is the like of the
/// home and, for matching, of its host. A roommate like uses target type
/// `user`. The server function is idempotent and creates the match when both
/// directions exist.
class LikeRepository {
  LikeRepository({required this.call, this.onError, this.viewerId});

  /// The signed-in person. A like or pass aimed at this id is refused.
  final String? viewerId;

  final LikeRpc call;

  /// Debug-only. Release builds pass [debugLikeFailure], which no-ops.
  final void Function(Object error)? onError;

  bool _isSelf(String userId) {
    final me = viewerId?.trim() ?? '';
    return me.isNotEmpty && me == userId.trim();
  }

  Future<LikeResult> likeProperty({
    required String listingId,
    required String hostUserId,
  }) {
    return _like(
      targetId: listingId,
      targetType: 'property',
      otherUserId: hostUserId,
      unavailable: 'That listing is not available.',
    );
  }

  Future<LikeResult> likeUser(String userId) async {
    if (_isSelf(userId)) {
      return const LikeResult(
        ok: false,
        message: "You can't like your own profile.",
      );
    }
    final result = await _like(
      targetId: userId,
      targetType: 'user',
      otherUserId: userId,
      unavailable: 'That profile is not available.',
    );
    return _asProfile(result);
  }

  Future<LikeResult> passProperty(String listingId) {
    return _pass(
      targetId: listingId,
      targetType: 'property',
      unavailable: 'That listing is not available.',
    );
  }

  Future<LikeResult> passUser(String userId) async {
    if (_isSelf(userId)) {
      return const LikeResult(ok: false, message: 'That is your own profile.');
    }
    final result = await _pass(
      targetId: userId,
      targetType: 'user',
      unavailable: 'That profile is not available.',
    );
    return _asProfile(result);
  }

  Future<LikeResult> undo({
    required String targetId,
    required String targetType,
  }) async {
    if (!isUuid(targetId)) {
      return const LikeResult(
        ok: false,
        message: 'That listing is not available.',
      );
    }
    try {
      final raw = await call('undo_last_interest', {
        'p_target_type': targetType,
        'p_target_id': targetId,
      });
      final interest = parseInterestResponse(raw);
      if (!interest.ok) {
        _report('undo_last_interest ${interest.error}');
        return LikeResult(
          ok: false,
          message: interestErrorMessage(interest.error),
        );
      }
      return const LikeResult(ok: true, message: 'Last swipe undone.');
    } catch (error) {
      return _failed(error);
    }
  }

  Future<LikeResult> _like({
    required String targetId,
    required String targetType,
    required String otherUserId,
    required String unavailable,
  }) async {
    if (!isUuid(targetId)) {
      return LikeResult(ok: false, message: unavailable);
    }
    try {
      final raw = await call(
        'create_interest',
        interestParams(
          targetId: targetId,
          action: 'like',
          targetType: targetType,
        ),
      );
      final interest = parseInterestResponse(raw);
      if (!interest.ok) {
        _report('create_interest ${interest.error}');
        return LikeResult(
          ok: false,
          message: interestErrorMessage(interest.error),
        );
      }
      PushPrompt.afterFirstLikeOrMatch();
      ActivityPing.ping();
      final idempotent = _idempotent(raw);
      var matchId = interest.matchId;
      if (matchId == null && isUuid(otherUserId)) {
        matchId = await _mutual(otherUserId);
      }
      if (matchId != null) {
        return LikeResult(
          ok: true,
          matched: true,
          matchId: matchId,
          idempotent: idempotent,
          message: DiscoveryCopy.serverMatched,
        );
      }
      return LikeResult(
        ok: true,
        idempotent: idempotent,
        message: DiscoveryCopy.serverLike,
      );
    } catch (error) {
      return _failed(error);
    }
  }

  Future<LikeResult> _pass({
    required String targetId,
    required String targetType,
    required String unavailable,
  }) async {
    if (!isUuid(targetId)) {
      return LikeResult(ok: false, message: unavailable);
    }
    try {
      final raw = await call(
        'create_interest',
        interestParams(
          targetId: targetId,
          action: 'pass',
          targetType: targetType,
        ),
      );
      final interest = parseInterestResponse(raw);
      if (!interest.ok) {
        _report('create_interest ${interest.error}');
        return LikeResult(
          ok: false,
          message: interestErrorMessage(interest.error),
        );
      }
      ActivityPing.ping();
      return LikeResult(
        ok: true,
        idempotent: _idempotent(raw),
        message: DiscoveryCopy.serverPass,
      );
    } catch (error) {
      return _failed(error);
    }
  }

  /// A thrown follow-up does not undo the like that already landed.
  Future<String?> _mutual(String otherUserId) async {
    try {
      final raw = await call(
        'create_mutual_match',
        mutualMatchParams(otherUserId),
      );
      final match = parseMutualMatchResponse(raw);
      if (!match.ok) {
        return null;
      }
      return match.matchId;
    } catch (error) {
      _report(error);
      return null;
    }
  }

  LikeResult _failed(Object error) {
    _report(error);
    if (offlineFailureMessage(error) != null) {
      return const LikeResult(
        ok: false,
        retry: true,
        message: DiscoveryCopy.likeRetry,
      );
    }
    return LikeResult(ok: false, message: describedFailure(error));
  }

  void _report(Object error) {
    onError?.call(error);
  }
}

LikeResult _asProfile(LikeResult result) {
  final message = switch (result.message) {
    'That listing is not available.' ||
    'That listing is not published.' => 'That profile is not available.',
    'You cannot like your own listing.' => 'You cannot like your own profile.',
    _ => result.message,
  };
  if (message == result.message) {
    return result;
  }
  return LikeResult(
    ok: result.ok,
    message: message,
    matched: result.matched,
    matchId: result.matchId,
    idempotent: result.idempotent,
    retry: result.retry,
  );
}

bool _idempotent(Object? raw) {
  if (raw is Map && raw['idempotent'] == true) {
    return true;
  }
  return false;
}

/// Logs the server text in debug builds only. Emails and phone numbers are
/// stripped. Release builds do not print it.
void debugLikeFailure(Object error) {
  if (!kDebugMode) {
    return;
  }
  developer.log(publicErrorText(error.toString()), name: 'homizi.like');
}
