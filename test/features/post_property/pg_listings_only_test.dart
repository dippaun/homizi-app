import 'package:flutter_test/flutter_test.dart';
import 'package:homizi/features/owner/owner_models.dart';
import 'package:homizi/features/post_property/pg_owner_home.dart';

OwnerListing _row(String id, {String type = ''}) {
  return OwnerListing(
    id: id,
    title: 'Home $id',
    locality: 'Kothrud',
    city: 'Pune',
    rentInr: 9000,
    status: 'published',
    chip: 'live',
    views: 0,
    saves: 0,
    interests: 0,
    visitRequests: 0,
    propertyType: type,
  );
}

void main() {
  group('pgListingsOnly', () {
    test('keeps only PG rows when types are known', () {
      final rows = [
        _row('pg-1', type: 'pg'),
        _row('flat-1', type: 'apartment'),
        _row('room-1', type: 'shared_room'),
        _row('unknown-1'),
        _row('pg-2', type: 'pg'),
      ];
      expect([for (final r in pgListingsOnly(rows)) r.id], ['pg-1', 'pg-2']);
    });

    test('keeps every row only when no row has a type at all', () {
      final rows = [_row('a'), _row('b')];
      expect([for (final r in pgListingsOnly(rows)) r.id], ['a', 'b']);
    });

    test('a flat-only account shows no PG', () {
      expect(pgListingsOnly([_row('flat-1', type: 'apartment')]), isEmpty);
    });
  });

  group('ownerListingsWithTypes', () {
    test('fills property_type from the owner\'s own rows', () {
      final rows = [_row('a'), _row('b'), _row('c')];
      final typed = ownerListingsWithTypes(rows, [
        {'id': 'a', 'property_type': 'pg'},
        {'id': 'b', 'property_type': 'apartment'},
      ]);
      expect([for (final r in typed) r.propertyType], ['pg', 'apartment', '']);
      expect(typed.first.title, 'Home a');
      expect(typed.first.chip, 'live');
      expect([for (final r in pgListingsOnly(typed)) r.id], ['a']);
    });

    test('keeps the rows unchanged when the read gave nothing usable', () {
      final rows = [_row('a', type: 'pg'), _row('b')];
      expect(identical(ownerListingsWithTypes(rows, null), rows), isTrue);
      expect(identical(ownerListingsWithTypes(rows, const []), rows), isTrue);
    });
  });
}
