import 'package:flutter_test/flutter_test.dart';
import 'package:homizi/features/discovery/domain/listing.dart';
import 'package:homizi/features/roommates/finder/shared_home_seekers.dart';

const _karan = '22222222-2222-4222-8222-222222222222';
const _omkar = '66666666-6666-4666-8666-666666666666';
const _pune = '77777777-7777-4777-8777-777777777777';

Listing _home(
  String hostId,
  String hostName, {
  String city = 'Ahmedabad',
  String kind = 'Flatmate',
  String type = 'shared_room',
}) {
  return Listing(
    id: 'lst-$hostId',
    hostUserId: hostId,
    title: 'Room in a shared flat',
    city: city,
    locality: 'SG Highway',
    rentInr: 15000,
    depositInr: 0,
    furnishing: 'furnished',
    propertyType: type,
    hostDisplayName: hostName,
    amenities: const [],
    summary: '',
    hostKind: kind,
  );
}

/// QA 23 Dec 2026, bug 9.
void main() {
  test('the home rent is never shown as the person budget', () {
    final karan = seekersFromSharedHomes([
      _home(_karan, 'Karan Trivedi'),
    ]).single;
    expect(karan.seeker.traits.budgetMinInr, isNull);
    expect(karan.seeker.traits.budgetMaxInr, isNull);
    expect(karan.seeker.budgetLabel, isNot(contains('15,000–₹15,000')));
  });

  test('only homes in the viewer city are kept', () {
    final people = seekersFromSharedHomes([
      _home(_karan, 'Karan Trivedi'),
      _home(_pune, 'Pune Person', city: 'Pune'),
    ], city: ' ahmedabad ');
    expect(people.map((p) => p.id), [_karan]);
  });

  test('an owner room is a rental, not a flatmate', () {
    final people = seekersFromSharedHomes([
      _home(_omkar, 'Omkar Owner', kind: 'Owner', type: 'private_room'),
      _home(_karan, 'Karan Trivedi'),
    ]);
    expect(people.map((p) => p.id), [_karan]);
  });
}
