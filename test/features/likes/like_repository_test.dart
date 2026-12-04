import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:homizi/features/discovery/domain/discovery_state.dart';
import 'package:homizi/features/likes/like_repository.dart';

const listingId = '55555555-5555-4555-8555-555555555502';
const hostId = '66666666-6666-4666-8666-666666666666';
const roommateId = '77777777-7777-4777-8777-777777777777';

void main() {
  test('a like is saved once and a second tap stays idempotent', () async {
    final calls = <String>[];
    final repo = LikeRepository(
      call: (name, params) async {
        calls.add(name);
        final again = calls.where((item) => item == 'create_interest').length;
        return {
          'ok': true,
          'idempotent': again > 1,
          'interest_id': 'interest-1',
          'match': {'ok': false, 'error': 'no_reciprocal'},
        };
      },
    );

    final first = await repo.likeProperty(
      listingId: listingId,
      hostUserId: hostId,
    );
    final second = await repo.likeProperty(
      listingId: listingId,
      hostUserId: hostId,
    );

    expect(first.ok, isTrue);
    expect(first.matched, isFalse);
    expect(first.idempotent, isFalse);
    expect(first.message, DiscoveryCopy.serverLike);
    expect(first.message, isNot(contains('kept on this device')));
    expect(second.ok, isTrue);
    expect(second.idempotent, isTrue);
    expect(second.message, DiscoveryCopy.serverLike);
    expect(calls.where((name) => name == 'create_interest'), hasLength(2));
  });

  test('a mutual like returns the one match id', () async {
    final seen = <Map<String, dynamic>>[];
    final repo = LikeRepository(
      call: (name, params) async {
        seen.add({'name': name, ...params});
        if (name == 'create_interest') {
          return {
            'ok': true,
            'idempotent': false,
            'interest_id': 'interest-2',
            'match': {'ok': true, 'match_id': 'match-1', 'idempotent': false},
          };
        }
        return {'ok': true, 'match_id': 'match-1', 'idempotent': true};
      },
    );

    final result = await repo.likeUser(roommateId);

    expect(result.ok, isTrue);
    expect(result.matched, isTrue);
    expect(result.matchId, 'match-1');
    expect(result.message, DiscoveryCopy.serverMatched);
    expect(seen.single['name'], 'create_interest');
    expect(seen.single['p_target_type'], 'user');
    expect(seen.single['p_target_id'], roommateId);
    expect(seen.single['p_action'], 'like');
  });

  test(
    'a dropped connection asks for a retry and is not kept locally',
    () async {
      final repo = LikeRepository(
        call: (name, params) async {
          throw const SocketException('failed host lookup');
        },
      );

      final result = await repo.likeProperty(
        listingId: listingId,
        hostUserId: hostId,
      );

      expect(result.ok, isFalse);
      expect(result.retry, isTrue);
      expect(result.message, DiscoveryCopy.likeRetry);
      expect(result.message, isNot(contains('kept on this device')));
    },
  );

  test(
    'a property like names the listing, not the host, as the target',
    () async {
      Map<String, dynamic>? params;
      final repo = LikeRepository(
        call: (name, sent) async {
          if (name == 'create_interest') {
            params = sent;
          }
          return {
            'ok': true,
            'idempotent': false,
            'match': {'ok': false, 'error': 'no_reciprocal'},
          };
        },
      );

      final result = await repo.likeProperty(
        listingId: listingId,
        hostUserId: hostId,
      );

      expect(result.ok, isTrue);
      expect(params?['p_target_type'], 'property');
      expect(params?['p_target_id'], listingId);
      expect(params?['p_target_id'], isNot(hostId));
    },
  );
}
