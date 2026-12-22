import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:homizi/features/pg_manage/pg_manage_gateway.dart';
import 'package:homizi/features/pg_manage/pg_manage_models.dart';
import 'package:homizi/features/pg_manage/pg_manage_providers.dart';
import 'package:homizi/features/pg_manage/pg_manage_screen.dart';

void main() {
  test('beds are named A, B, C and occupancy is counted', () async {
    expect(pgBedLabels(3), ['A', 'B', 'C']);
    final gateway = LocalPgManageGateway();
    await gateway.addRoom(
      'pg1',
      label: 'Room 101',
      sharing: 2,
      rentPerBedInr: 9000,
    );
    final rooms = await gateway.rooms('pg1');
    await gateway.allocate(
      rooms.single.beds.first.id,
      name: 'Ananya',
      moveInOn: DateTime(2026, 12, 5),
      depositInr: 18000,
    );
    final after = await gateway.rooms('pg1');
    final occupancy = PgOccupancy.of(after);
    expect(occupancy.beds, 2);
    expect(occupancy.occupied, 1);
    expect(occupancy.percent, 50);
  });

  test('a bed holds one resident, and rent is marked paid per month', () async {
    final gateway = LocalPgManageGateway();
    await gateway.addRoom(
      'pg1',
      label: 'Room 1',
      sharing: 1,
      rentPerBedInr: 12000,
    );
    final bed = (await gateway.rooms('pg1')).single.beds.single;
    await gateway.allocate(
      bed.id,
      name: 'Aditi',
      moveInOn: DateTime(2026, 12, 2),
      depositInr: 24000,
    );
    await expectLater(
      gateway.allocate(
        bed.id,
        name: 'Second person',
        moveInOn: DateTime(2026, 12, 3),
        depositInr: 0,
      ),
      throwsA(isA<PgManageFailure>()),
    );
    final rooms = await gateway.rooms('pg1');
    final december = DateTime(2026, 12, 22);
    final rent = await gateway.rent(rooms, december);
    expect(rent.single.paid, isFalse);
    expect(rent.single.amountInr, 12000);
    await gateway.markPaid(rent.single, december, december);
    expect((await gateway.rent(rooms, december)).single.paid, isTrue);
    expect((await gateway.rent(rooms, DateTime(2027))).single.paid, isFalse);
    await gateway.vacate(
      rooms.single.beds.single,
      moveOutOn: december,
      refundInr: 24000,
    );
    expect(PgOccupancy.of(await gateway.rooms('pg1')).occupied, 0);
  });

  testWidgets('the owner adds a room and moves someone into a bed', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1170, 2532);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    final gateway = LocalPgManageGateway();
    await tester.pumpWidget(
      ProviderScope(
        overrides: [pgManageGatewayProvider.overrideWith((ref) => gateway)],
        child: MaterialApp(
          home: PgManageScreen(
            propertyId: 'pg1',
            title: "Sunrise Women's PG",
            today: DateTime(2026, 12, 22),
          ),
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.byKey(const Key('pg-manage-no-rooms')), findsOneWidget);

    await tester.tap(find.byKey(const Key('pg-manage-add-room')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    await tester.enterText(find.byKey(const Key('pg-room-label')), 'Room 101');
    await tester.enterText(find.byKey(const Key('pg-room-rent')), '9000');
    await tester.ensureVisible(find.byKey(const Key('pg-room-save')));
    await tester.pump();
    await tester.tap(find.byKey(const Key('pg-room-save')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.text('0 of 2 beds full'), findsOneWidget);

    final bed = (await gateway.rooms('pg1')).single.beds.first;
    await tester.tap(find.byKey(Key('pg-bed-${bed.id}')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    await tester.enterText(find.byKey(const Key('pg-allocate-name')), 'Ananya');
    await tester.ensureVisible(find.byKey(const Key('pg-allocate-save')));
    await tester.pump();
    await tester.tap(find.byKey(const Key('pg-allocate-save')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.text('1 of 2 beds full'), findsOneWidget);
    expect(find.text('Rent for December 2026'), findsOneWidget);
  });
}
