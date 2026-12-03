import 'package:flutter_test/flutter_test.dart';
import 'package:homizi/features/likes/match_pair.dart';

void main() {
  const a = 'aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa';
  const b = 'bbbbbbbb-bbbb-bbbb-bbbb-bbbbbbbbbbbb';

  LikeFact like(String actor, String owner) {
    return LikeFact(actorId: actor, ownerId: owner);
  }

  test('one like does not create a match', () {
    final step = syncMatchPair(
      left: a,
      right: b,
      likes: [like(a, b)],
      newId: () => 'm1',
    );
    expect(step.active, isFalse);
    expect(step.created, isFalse);
    expect(step.id, isNull);
  });

  test('mutual likes create one match and a second pass does not', () {
    final likes = [like(a, b), like(b, a)];
    final first = syncMatchPair(
      left: a,
      right: b,
      likes: likes,
      newId: () => 'm1',
    );
    final again = syncMatchPair(
      left: b,
      right: a,
      likes: likes,
      existing: PairState(id: first.id!, status: MatchLife.active),
    );
    expect(first.created, isTrue);
    expect(first.id, 'm1');
    expect(orderedPair(a, b), orderedPair(b, a));
    expect(again.created, isFalse);
    expect(again.reactivated, isFalse);
    expect(again.id, 'm1');
  });

  test('a like on a home counts as a like of its host', () {
    final likes = [like(a, b), const LikeFact(actorId: b, ownerId: a)];
    expect(hasLikeToward(likes: likes, actor: b, owner: a), isTrue);
    final step = syncMatchPair(
      left: a,
      right: b,
      likes: likes,
      newId: () => 'm-home',
    );
    expect(step.active, isTrue);
  });

  test('unliking removes the match and liking again reuses it', () {
    const existing = PairState(id: 'm1', status: MatchLife.active);
    final removed = syncMatchPair(
      left: a,
      right: b,
      likes: [like(b, a)],
      existing: existing,
    );
    expect(removed.removed, isTrue);
    expect(removed.status, MatchLife.unmatched);
    expect(removed.id, 'm1');

    final back = syncMatchPair(
      left: a,
      right: b,
      likes: [like(a, b), like(b, a)],
      existing: const PairState(id: 'm1', status: MatchLife.unmatched),
    );
    expect(back.reactivated, isTrue);
    expect(back.created, isFalse);
    expect(back.id, 'm1');
    expect(back.active, isTrue);
  });

  test('a blocked pair stays blocked', () {
    final step = syncMatchPair(
      left: a,
      right: b,
      likes: [like(a, b), like(b, a)],
      existing: const PairState(id: 'm1', status: MatchLife.blocked),
    );
    expect(step.status, MatchLife.blocked);
    expect(step.reactivated, isFalse);
  });

  test('interest popup is for the recipient and a match popup is for both', () {
    expect(interestForRecipient(viewerId: b, actorId: a, ownerId: b), isTrue);
    expect(interestForRecipient(viewerId: a, actorId: a, ownerId: b), isFalse);
    expect(
      interestForRecipient(viewerId: 'cccc', actorId: a, ownerId: b),
      isFalse,
    );
    expect(
      matchForParticipant(viewerId: a, participantA: a, participantB: b),
      isTrue,
    );
    expect(
      matchForParticipant(viewerId: b, participantA: a, participantB: b),
      isTrue,
    );
    expect(
      matchForParticipant(viewerId: 'cccc', participantA: a, participantB: b),
      isFalse,
    );
  });

  test('another city is not the same member city', () {
    expect(sameMemberCity('Bengaluru', 'bengaluru'), isTrue);
    expect(sameMemberCity('New Delhi', 'newdelhi'), isTrue);
    expect(sameMemberCity('Mumbai', 'Pune'), isFalse);
    expect(sameMemberCity('', 'Pune'), isFalse);
    expect(sameMemberCity('Pune', ''), isFalse);
  });
}
