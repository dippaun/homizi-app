import 'package:flutter_test/flutter_test.dart';
import 'package:homizi/features/discovery/domain/listing.dart';
import 'package:homizi/features/home/home_kit.dart';

Listing _home(String id, String? published) => Listing(
  id: id,
  hostUserId: 'h',
  title: id,
  city: 'Pune',
  locality: '',
  rentInr: 1000,
  depositInr: 0,
  furnishing: '',
  propertyType: 'apartment',
  hostDisplayName: 'Host',
  amenities: const [],
  summary: '',
  publishedAtIso: published,
);

void main() {
  test('Newest sorts by published date, undated homes last in order', () {
    final sorted = newestFirst([
      _home('old', '2026-12-01T10:00:00Z'),
      _home('undated-1', null),
      _home('new', '2026-12-13T10:00:00Z'),
      _home('undated-2', null),
      _home('mid', '2026-12-09T10:00:00Z'),
    ]);
    expect(
      [for (final home in sorted) home.id],
      ['new', 'mid', 'old', 'undated-1', 'undated-2'],
    );
  });
}
