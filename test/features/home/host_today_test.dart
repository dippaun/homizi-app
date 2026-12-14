import 'package:flutter_test/flutter_test.dart';
import 'package:homizi/features/home/host_today.dart';
import 'package:homizi/features/owner/owner_models.dart';

OwnerListing _home(String id, {DateTime? until, String status = 'published'}) =>
    OwnerListing(
      id: id,
      title: '2BHK',
      locality: 'Kothrud',
      city: 'Pune',
      rentInr: 18000,
      status: status,
      chip: 'Live',
      views: 0,
      saves: 0,
      interests: 0,
      visitRequests: 0,
      publishedUntil: until,
    );

OwnerLead _lead(String id, String status, int day) => OwnerLead(
  id: id,
  propertyId: 'p1',
  kind: 'interest',
  status: status,
  personUserId: 'u$id',
  displayName: 'Priya',
  createdAt: DateTime(2026, 12, day),
);

void main() {
  test('Today counts waiting tenants, booked visits and expiring homes', () {
    final now = DateTime(2026, 12, 14);
    final today = hostTodayFrom(
      [_home('p1', until: DateTime(2026, 12, 17)), _home('p2')],
      {
        'p1': [
          _lead('a', 'new', 10),
          _lead('b', 'visit_booked', 9),
          _lead('c', 'rented', 1),
          _lead('d', 'new', 8),
        ],
      },
      now,
    );
    expect(today.waiting, 2);
    expect(today.visits, 1);
    expect(today.expiring, 1);
    expect(today.live, 2);
    // Follow-ups: waiting first (oldest first), then later stages; rented
    // and closed leads drop out.
    expect([for (final f in today.followUps) f.$1.id], ['d', 'a', 'b']);
  });
}
