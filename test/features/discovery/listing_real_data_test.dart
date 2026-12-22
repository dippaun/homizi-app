import 'package:flutter_test/flutter_test.dart';
import 'package:homizi/features/discovery/domain/discovery_parse.dart';
import 'package:homizi/features/discovery/domain/listing.dart';
import 'package:homizi/features/discovery/listing_detail_sections.dart';
import 'package:homizi/features/listings/domain/listing_draft.dart';
import 'package:homizi/features/listings/domain/listing_payload.dart';
import 'package:homizi/features/nearby/nearby_models.dart';
import 'package:homizi/features/owner/listing_stats_screen.dart';
import 'package:homizi/features/owner/owner_models.dart';
import 'package:homizi/features/post_property/pg_listing.dart';

void main() {
  test('PG rooms, beds per room and visitors round-trip', () {
    const details = PgListingDetails(
      doublePrice: '9000',
      visitors: 'common_area',
      rooms: 6,
      bedsPerRoom: 3,
    );
    final again = PgListingDetails.decode(details.encode());
    expect(again.rooms, 6);
    expect(again.bedsPerRoom, 3);
    expect(again.visitors, 'common_area');
    final pg = parseListingPg(details.encode())!;
    expect(pg.rooms, 6);
    expect(pg.beds, 18);
    expect(pg.visitorsLabel, 'Visitors in the common area');
  });

  test('bathrooms are saved on wizard:baths and read back', () {
    const draft = ListingDraft(bathroomsText: '2');
    final rows = wizardFeatureRows(propertyId: 'p1', draft: draft);
    expect(
      rows.where((row) => row['feature_key'] == 'wizard:baths').single['value'],
      '2',
    );
    final listing = listingFromPropertyRow(
      const {'id': 'p1', 'host_user_id': 'h1'},
      hostName: 'Rahul',
      features: const [
        {'feature_key': 'wizard:baths', 'value': '2'},
      ],
    );
    expect(listing.bathrooms, 2);
    expect(listingBathroomCount('nope'), isNull);
  });

  test('posted label comes from the publish time only', () {
    final now = DateTime(2026, 12, 22, 12);
    expect(listingPostedLabel(null, now), '');
    expect(
      listingPostedLabel(now.subtract(const Duration(days: 2)), now),
      'Posted 2 days ago',
    );
    expect(listingPostedLabel(now, now), 'Posted today');
  });

  test('owner-saved nearby places fill kinds Maps did not find', () {
    final rows = withOwnerNearby(
      const [NearbyCommuteRow(kind: 'metro', name: 'Kharadi Metro', km: 1)],
      const [
        ListingNearby(kind: 'metro', name: 'Old metro', km: 2),
        ListingNearby(kind: 'hospital', name: 'Columbia Asia', km: 1.5),
      ],
    );
    expect(rows.map((row) => row.name), ['Kharadi Metro', 'Columbia Asia']);
  });

  test('stats change needs a real earlier window', () {
    expect(viewsChangePercent(118, 100), 18);
    expect(viewsChangePercent(5, 0), isNull);
    expect(viewsChangePercent(5, null), isNull);
    final stats = listingStatsFromJson(const {
      'property_id': 'p1',
      'days': [
        {'day': '2026-12-22', 'views': 3, 'interests': 2, 'saves': 1},
      ],
      'prev_views_7': 4,
    });
    expect(stats.previousViews(7), 4);
    expect(stats.previousViews(30), isNull);
    expect(stats.interestsFor(7), [2]);
  });
}
