import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:homizi/features/homi_house/homi_house_models.dart';
import 'package:homizi/features/homi_house/homi_house_plan.dart';
import 'package:homizi/features/homi_house/homi_house_repository.dart';

void main() {
  test('house json: rooms, beds, pins and counts come from the server', () {
    final house = HomiHouse.fromJson({
      'id': 'h1',
      'name': 'Kothrud flat',
      'layout': '2bhk',
      'city': 'Pune',
      'owner_user_id': 'u1',
      'join_code': 'K7P2QX',
      'rooms': [
        {
          'id': 'r2',
          'kind': 'bedroom',
          'label': 'Bedroom 2',
          'position': 2,
          'x': 50,
          'y': 0,
          'w': 50,
          'h': 45,
          'beds': [
            {'id': 'b3', 'position': 1},
          ],
        },
        {
          'id': 'r1',
          'kind': 'bedroom',
          'label': 'Bedroom 1',
          'position': 1,
          'x': 0,
          'y': 0,
          'w': 50,
          'h': 45,
          'beds': [
            {
              'id': 'b1',
              'position': 1,
              'occupant': {'user_id': 'u1', 'name': 'Rohan Kulkarni'},
            },
            {'id': 'b2', 'position': 2},
          ],
        },
      ],
      'members': [
        {'user_id': 'u1', 'role': 'owner'},
      ],
    });
    expect(
      house.rooms.first.label,
      'Bedroom 1',
      reason: 'rooms keep plan order',
    );
    expect(house.bedsTotal, 3);
    expect(house.bedsOpen, 2);
    expect(house.occupants.single.firstName, 'Rohan');
    expect(house.isOwner('u1'), isTrue);
    expect(house.bedOf('u1')?.id, 'b1');
    expect(house.layoutLabel, '2 BHK');
  });

  testWidgets('the plan puts a face pin on taken beds and Open on free ones', (
    tester,
  ) async {
    final house = sampleOpenHouses().first;
    HomiBed? tapped;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SizedBox(
            width: 360,
            child: HomiHousePlan(house: house, onBed: (b) => tapped = b),
          ),
        ),
      ),
    );
    await tester.pump();
    // 2 bedrooms x 2 beds: 3 people and 1 open bed.
    expect(find.text('Open'), findsOneWidget);
    expect(find.text('Rohan'), findsOneWidget);
    expect(find.text('Hall'), findsOneWidget);
    expect(find.text('Kitchen'), findsOneWidget);
    final open = house.beds.firstWhere((b) => b.open);
    await tester.tap(find.byKey(Key('homi-pin-${open.id}')));
    expect(tapped?.id, open.id);
  });

  testWidgets('editing shows an add-bed button on bedrooms and the hall only', (
    tester,
  ) async {
    final house = sampleOpenHouses().first;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SizedBox(
            width: 360,
            child: HomiHousePlan(house: house, editing: true, onAddBed: (_) {}),
          ),
        ),
      ),
    );
    await tester.pump();
    expect(find.byKey(const Key('homi-add-bed-1')), findsOneWidget);
    expect(find.byKey(const Key('homi-add-bed-2')), findsOneWidget);
    expect(find.byKey(const Key('homi-add-bed-3')), findsOneWidget); // hall
    expect(find.byKey(const Key('homi-add-bed-4')), findsNothing); // kitchen
  });

  testWidgets('an invited person shows on their bed as Invited', (
    tester,
  ) async {
    final base = sampleOpenHouses().first;
    final open = base.beds.firstWhere((b) => b.open);
    final house = HomiHouse.fromJson({
      'id': 'h',
      'name': 'x',
      'layout': '2bhk',
      'city': 'Pune',
      'owner_user_id': 'o',
      'rooms': [
        {
          'id': 'r1',
          'kind': 'bedroom',
          'label': 'Bedroom 1',
          'position': 1,
          'x': 0,
          'y': 0,
          'w': 100,
          'h': 50,
          'beds': [
            {'id': open.id, 'position': 1},
          ],
        },
      ],
      'invites': [
        {'id': 'i1', 'bed_id': open.id, 'user_id': 'u9', 'name': 'Aditi Rao'},
      ],
    });
    expect(house.inviteFor(open.id)?.firstName, 'Aditi');
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SizedBox(width: 360, child: HomiHousePlan(house: house)),
        ),
      ),
    );
    await tester.pump();
    expect(find.text('Invited'), findsOneWidget);
    expect(find.text('Open'), findsNothing);
  });
}
