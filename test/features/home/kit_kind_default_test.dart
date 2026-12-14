import 'package:flutter_test/flutter_test.dart';
import 'package:homizi/features/discovery/domain/listing.dart';
import 'package:homizi/features/home/home_kit.dart';

Listing _home(String id, String type) => Listing(
  id: id,
  hostUserId: 'h',
  title: id,
  city: 'Pune',
  locality: '',
  rentInr: 1000,
  depositInr: 0,
  furnishing: '',
  propertyType: type,
  hostDisplayName: 'Host',
  amenities: const [],
  summary: '',
);

void main() {
  test('Home opens on Rooms when there are rooms', () {
    expect(
      kitKindWithHomes([_home('a', 'apartment'), _home('r', 'private_room')]),
      KitHomeKind.rooms,
    );
  });

  test('with only flats, Home opens on Flats, not an empty Rooms list', () {
    expect(
      kitKindWithHomes([_home('a', 'apartment'), _home('b', 'apartment')]),
      KitHomeKind.flats,
    );
  });

  test('with only PGs, Home opens on PGs', () {
    expect(kitKindWithHomes([_home('p', 'pg')]), KitHomeKind.pgs);
  });

  test('with no homes at all it stays on Rooms', () {
    expect(kitKindWithHomes(const []), KitHomeKind.rooms);
  });

  test('a villa or independent house opens on Villas, not Flats', () {
    expect(kitKindWithHomes([_home('v', 'villa')]), KitHomeKind.villas);
    expect(
      kitKindWithHomes([_home('h', 'independent_house')]),
      KitHomeKind.villas,
    );
    expect(
      kitKindWithHomes([_home('v', 'villa'), _home('a', 'apartment')]),
      KitHomeKind.flats,
    );
  });
}
