import 'package:flutter_test/flutter_test.dart';
import 'package:homizi/features/discovery/domain/listing.dart';
import 'package:homizi/features/pg_manage/pg_manage_gateway.dart';
import 'package:homizi/features/pg_manage/pg_manage_models.dart';
import 'package:homizi/features/pg_manage/pg_plan.dart';

/// QA 23 Dec 2026, bug 10: the listing said 6 rooms and 18 beds while Rooms
/// & beds said "No beds added yet" / "0 of 0". The plan now sets up the real
/// pg_rooms / pg_beds rows, all open: nothing is shown as filled.
void main() {
  test('a full wizard:pg answer is a plan with the price for that sharing', () {
    final plan = PgPlan.of(
      parseListingPg('{"rooms": 6, "beds_per_room": 3, "triple": 9000}'),
    );
    expect(plan, isNotNull);
    expect(plan!.beds, 18);
    expect(plan.rentPerBedInr, 9000);
    expect(plan.roomLabels.first, 'Room 1');
  });

  test('no plan without rooms, beds or a price', () {
    expect(PgPlan.of(parseListingPg('{"rooms": 6, "triple": 9000}')), isNull);
    expect(
      PgPlan.of(parseListingPg('{"rooms": 6, "beds_per_room": 3}')),
      isNull,
    );
    expect(PgPlan.of(null), isNull);
  });

  test('setting up the plan creates every room and bed, none filled', () async {
    final gateway = LocalPgManageGateway();
    const plan = PgPlan(rooms: 6, bedsPerRoom: 3, rentPerBedInr: 9000);
    await setUpPgRooms(gateway, 'pg-1', plan);
    final rooms = await gateway.rooms('pg-1');
    final occupancy = PgOccupancy.of(rooms);
    expect(rooms, hasLength(6));
    expect(occupancy.beds, 18);
    expect(occupancy.occupied, 0);
  });
}
