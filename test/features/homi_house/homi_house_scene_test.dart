import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:homizi/features/homi_house/homi_house_models.dart';
import 'package:homizi/features/homi_house/homi_house_repository.dart';
import 'package:homizi/features/homi_house/homi_house_scene.dart';
import 'package:homizi/features/homi_house/homi_house_webgl.dart';

void main() {
  test('3D host stays off outside the web build', () {
    expect(homiHouseWebglHost, isFalse);
  });

  test('scene spec uses the house beds, not stand-in people', () {
    final house = sampleOpenHouses().first;
    final spec = homiHouseSceneSpec(
      house,
      editing: false,
      highlightUserId: 's-rohan',
    );
    final rooms = spec['rooms']! as List<Object?>;
    expect(rooms.length, house.rooms.length);
    final beds = <Map<String, Object?>>[
      for (final room in rooms)
        for (final bed
            in (room! as Map<String, Object?>)['beds']! as List<Object?>)
          bed! as Map<String, Object?>,
    ];
    expect(beds.length, house.bedsTotal);
    final mine = beds.where((bed) => bed['mine'] == true).toList();
    expect(mine.single['label'], 'You');
    expect(mine.single['name'], 'Rohan Kulkarni');
    expect(mine.single['initials'], 'RK');
    final open = beds.where((bed) => bed['open'] == true).toList();
    expect(open.single['label'], 'Open');
    expect(open.single['avatarUrl'], isNull);
    expect(spec['editing'], isFalse);
  });

  test('editing can add a bed only in bedrooms and the hall', () {
    final house = sampleOpenHouses().first;
    final spec = homiHouseSceneSpec(house, editing: true);
    final rooms = spec['rooms']! as List<Object?>;
    final bedroom = rooms.first! as Map<String, Object?>;
    expect(bedroom['canAdd'], isTrue);
    final kitchen = rooms.cast<Map<String, Object?>>().firstWhere(
      (room) => room['kind'] == 'kitchen',
    );
    expect(kitchen['canAdd'], isFalse);
    final bathroom = rooms.cast<Map<String, Object?>>().firstWhere(
      (room) => room['kind'] == 'bathroom',
    );
    expect(bathroom['canAdd'], isFalse);
  });

  test('an invite shows on its bed and only http portraits are sent', () {
    final house = HomiHouse.fromJson({
      'id': 'h',
      'name': 'Kothrud flat',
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
          'w': 50,
          'h': 45,
          'beds': [
            {
              'id': 'b1',
              'position': 1,
              'occupant': {
                'user_id': 'u1',
                'name': 'Rohan Kulkarni',
                'avatar_path': 'https://cdn.example.com/rohan.png',
              },
            },
            {'id': 'b2', 'position': 2},
          ],
        },
      ],
      'invites': [
        {
          'id': 'i1',
          'bed_id': 'b2',
          'user_id': 'u9',
          'name': 'Aditi Rao',
          'avatar_path': 'avatars/aditi.jpg',
        },
      ],
    });
    final spec = homiHouseSceneSpec(
      house,
      editing: false,
      highlightUserId: 'u1',
    );
    final beds =
        ((spec['rooms']! as List<Object?>).single!
                as Map<String, Object?>)['beds']!
            as List<Object?>;
    final taken = beds[0]! as Map<String, Object?>;
    final invited = beds[1]! as Map<String, Object?>;
    expect(taken['label'], 'You');
    expect(taken['avatarUrl'], 'https://cdn.example.com/rohan.png');
    expect(invited['open'], isTrue);
    expect(invited['invited'], isTrue);
    expect(invited['label'], 'Invited');
    expect(invited['initials'], 'AR');
    expect(invited['avatarUrl'], isNull);
    expect(homiSceneAvatarUrl('assets/avatars/avatar_01.webp'), isNull);
    expect(
      homiSceneAvatarUrl('https://cdn.example.com/a.png'),
      'https://cdn.example.com/a.png',
    );
  });

  test('the web shell ships the 3D house viewer', () {
    final index = File('web/index.html').readAsStringSync();
    expect(index, contains('homi_house/boot.js'));
    final boot = File('web/homi_house/boot.js').readAsStringSync();
    expect(boot, contains('homiziMountHomiHouse'));
    expect(boot, contains('homiziUpdateHomiHouse'));
    expect(boot, contains('homiziDisposeHomiHouse'));
    expect(boot, contains('homi_house/three.min.js'));
    expect(boot, contains('homi_house/viewer.js'));
    final viewer = File('web/homi_house/viewer.js').readAsStringSync();
    expect(viewer, contains('dollhouse'));
    expect(viewer, contains('Walk through'));
    expect(viewer, contains('overhead'));
    expect(viewer, contains('fallback'));
    final three = File('web/homi_house/three.min.js').readAsStringSync();
    expect(three, contains('SPDX-License-Identifier: MIT'));
    expect(three, contains('.THREE='));
    expect(three, contains('SRGBColorSpace'));
    expect(three.length, greaterThan(400000));
  });
}
