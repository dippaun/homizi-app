import 'package:flutter_test/flutter_test.dart';
import 'package:homizi/features/notifications/live_tenant_notices.dart';

void main() {
  final now = DateTime.utc(2026, 12, 19, 10);

  TenantLiveNotice notice(String id, DateTime at) => TenantLiveNotice(
    id: id,
    title: 'New message',
    detail: 'You have a new message.',
    createdAt: at,
  );

  group('resolveTenantNotices', () {
    test('demo mode shows the sample alerts', () async {
      final rows = await resolveTenantNotices(
        demo: true,
        signedIn: false,
        fetch: () async => const [],
      );
      expect(rows, hasLength(4));
      expect(rows.every((row) => row.demo), isTrue);
    });

    test('a signed-in tenant with no live rows sees no samples', () async {
      final rows = await resolveTenantNotices(
        demo: false,
        signedIn: true,
        fetch: () async => const [],
      );
      expect(rows, isEmpty);
    });

    test('a failed read shows no samples', () async {
      final rows = await resolveTenantNotices(
        demo: false,
        signedIn: true,
        fetch: () async => throw StateError('offline'),
      );
      expect(rows, isEmpty);
    });

    test('a signed-out session shows no samples and reads nothing', () async {
      var reads = 0;
      final rows = await resolveTenantNotices(
        demo: false,
        signedIn: false,
        fetch: () async {
          reads++;
          return [notice('message-1', now)];
        },
      );
      expect(rows, isEmpty);
      expect(reads, 0);
    });

    test('live rows come back newest first with no samples', () async {
      final rows = await resolveTenantNotices(
        demo: false,
        signedIn: true,
        fetch: () async => [
          notice('message-old', now.subtract(const Duration(days: 1))),
          notice('message-new', now),
        ],
      );
      expect(rows.map((row) => row.id), ['message-new', 'message-old']);
      expect(rows.any((row) => row.demo), isFalse);
    });
  });

  group('roommateNoticesFromRows', () {
    test('reads public_name and occupation_type from roommate_card', () {
      final rows = roommateNoticesFromRows(
        [
          {
            'user_id': 'u-2',
            'public_name': 'Priya S',
            'occupation_type': 'working_professional',
            'city': 'Pune',
          },
        ],
        userId: 'u-1',
        areas: const ['pune'],
        now: now,
      );
      expect(rows, hasLength(1));
      expect(rows.single.id, 'roommate-u-2');
      expect(rows.single.detail, 'Priya S · Working professional');
      expect(rows.single.createdAt, now);
      expect(rows.single.demo, isFalse);
    });

    test('skips the tenant and people searching another city', () {
      final rows = roommateNoticesFromRows(
        [
          {'user_id': 'u-1', 'public_name': 'Me', 'city': 'Pune'},
          {'user_id': 'u-3', 'public_name': 'Arjun', 'city': 'Mumbai'},
          {'user_id': 'u-4', 'public_name': 'Neha', 'city': 'Pune'},
        ],
        userId: 'u-1',
        areas: const ['pune', 'baner'],
        now: now,
      );
      expect(rows.map((row) => row.id), ['roommate-u-4']);
    });
  });
}
