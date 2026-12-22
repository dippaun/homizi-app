import 'package:flutter_test/flutter_test.dart';
import 'package:homizi/features/owner/owner_view_weeks.dart';
import 'package:homizi/features/post_property/pg_seekers.dart';
import 'package:homizi/features/seekers/host_seeker_cards.dart';

const _id = '11111111-1111-4111-8111-111111111111';
const _other = '22222222-2222-4222-8222-222222222222';

void main() {
  test('a seeker card keeps only real fields', () {
    final card = hostSeekerCardFromRow({
      'user_id': _id,
      'display_name': 'Tarini Q.',
      'avatar_path': 'https://example.test/a.png',
      'age': 26,
      'occupation': 'student',
      'id_verified': true,
      'food': 'veg',
      'smoking': 'no',
      'pets': 'none',
      'move_in_date': '2027-01-01',
      'budget_max_inr': 26000,
    })!;
    expect(card.name, 'Tarini Q.');
    expect(card.photoUrl, 'https://example.test/a.png');
    expect(card.age, 26);
    expect(card.verified, isTrue);
    expect(card.lifestyleKnown, isTrue);
    expect(card.wantsNonVeg, isFalse);
    expect(card.smokes, isFalse);
    expect(card.hasPets, isFalse);
    expect(card.moveIn, DateTime(2027));
    expect(card.budgetMaxInr, 26000);
  });

  test('no age, no lifestyle and no row without an id', () {
    final card = hostSeekerCardFromRow({'user_id': _id, 'age': null})!;
    expect(card.age, isNull);
    expect(card.lifestyleKnown, isFalse);
    expect(card.photoUrl, isEmpty);
    expect(hostSeekerCardFromRow({'user_id': 'nope'}), isNull);
  });

  test('a lead extra sorts the asked-for times', () {
    final extra = hostLeadExtraFromRow({
      'lead_id': _id,
      'message': ' Is there space for a scooter? ',
      'visit_status': 'requested',
      'visit_slots': ['2099-01-09T05:30:00Z', '2099-01-08T11:30:00Z'],
    })!;
    expect(extra.message, 'Is there space for a scooter?');
    expect(extra.visitSlots, hasLength(2));
    expect(extra.visitAt, DateTime.utc(2099, 1, 8, 11, 30).toLocal());
    expect(hostLeadExtraFromRow({'lead_id': _id})!.visitAt, isNull);
  });

  test('visit time label reads like the canvas', () {
    expect(
      leadVisitTimeLabel(DateTime(2026, 12, 26, 11)),
      'Sat 26 Dec, 11:00 AM',
    );
    expect(
      leadVisitTimeLabel(DateTime(2026, 12, 26, 17, 5)),
      'Sat 26 Dec, 5:05 PM',
    );
  });

  test('PG seekers get photo, age and the server fit, best first', () {
    const plain = [
      PgSeeker(
        userId: _id,
        name: 'A',
        city: 'Pune',
        looking: 'Looking for PG',
        budget: '₹9,000',
      ),
      PgSeeker(
        userId: _other,
        name: 'B',
        city: 'Pune',
        looking: 'Looking for PG',
        budget: '₹9,000',
      ),
    ];
    final out = withPgSeekerCards(
      plain,
      cards: {
        _id: const HostSeekerCard(userId: _id, age: 24, occupation: 'student'),
      },
      scores: {_other: 91},
    );
    expect(out.first.userId, _other);
    expect(out.first.score, 91);
    expect(out.last.age, 24);
    expect(out.last.score, isNull);
    expect(out.last.detail, isNotEmpty);
  });

  test('weekly views add up and read as a change', () {
    final week = totalViewWeeks(
      {
        'a': const ViewWeeks(thisWeek: 5, lastWeek: 2),
        'b': const ViewWeeks(thisWeek: 1, lastWeek: 6),
      },
      ['a', 'b', 'c'],
    );
    expect(week.thisWeek, 6);
    expect(week.lastWeek, 8);
    expect(viewWeeksNote(week), 'Down from 8 last week');
    expect(viewWeeksNote(const ViewWeeks(thisWeek: 0, lastWeek: 0)), isEmpty);
  });
}
