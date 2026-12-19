import 'package:flutter_test/flutter_test.dart';
import 'package:homizi/features/listings/domain/listing_draft.dart';
import 'package:homizi/features/listings/domain/listing_payload.dart';
import 'package:homizi/features/listings/domain/listing_wizard.dart';

void main() {
  test('nearby rows are never invented before Maps answers', () {
    expect(nearbyPlacesFor(city: 'Mumbai', locality: 'Bandra West'), isEmpty);
    expect(nearbyPlacesFor(city: 'Mumbai', locality: ' '), isEmpty);
  });

  test('declared nearby places keep names and hide distance', () {
    final places = declaredNearbyPlaces();
    expect(places, hasLength(9));
    expect(places.map((place) => place.kind), nearbyKinds);
    expect(places.every((place) => place.name.isNotEmpty), isTrue);
    expect(places.every((place) => !place.hasDistance), isTrue);
  });

  test('renting cost totals move-in and monthly charges', () {
    const draft = ListingDraft(
      title: 'Private Room in 2BHK',
      city: 'Mumbai',
      locality: 'Bandra West',
      rentText: '25000',
      depositText: '75000',
      brokerageText: '25000',
      oneTimeChargesText: '5000',
      maintenanceText: '2000',
      electricityText: '1500',
      wifiChargeText: '500',
    );
    final cost = RentingCost.fromDraft(draft);
    expect(cost.moveInTotal, 105000);
    expect(cost.monthlyTotal, 29000);
  });

  test('floors and flatmates depend on what is being listed', () {
    expect(floorApplies('apartment'), isTrue);
    expect(floorApplies('floor'), isFalse);
    expect(floorApplies('pg'), isFalse);
    expect(floorApplies('house'), isFalse);
    expect(floorApplies('villa'), isFalse);
    expect(floorApplies(''), isFalse);

    expect(showsFlatmates(const ListingDraft(listingIntent: 'room')), isTrue);
    expect(showsFlatmates(const ListingDraft(listingIntent: 'pg')), isFalse);
    expect(
      showsFlatmates(const ListingDraft(listingIntent: 'shared_space')),
      isTrue,
    );
    expect(
      showsFlatmates(const ListingDraft(listingIntent: 'whole_flat')),
      isFalse,
    );
  });

  test('photo sequence keeps the room first and the exterior last', () {
    expect(photoSequenceGaps(wizardSamplePhotos), isEmpty);
    expect(
      draftPhotosVerified(const ListingDraft(photos: wizardSamplePhotos)),
      isTrue,
    );
    expect(photoTypeForLabel('Room'), 'bedroom');
    expect(photoTypeForLabel('WC'), 'bathroom');
    expect(photoTypeForLabel('Hall'), 'living');
    expect(photoTypeForLabel('Balcony'), 'other');
    expect(photoTypeForLabel('Building exterior'), 'exterior');

    final ordered = orderedPhotoSlots(wizardSamplePhotos);
    expect(ordered.first.label, 'Room');
    expect(ordered.first.isPrimary, isTrue);
    expect(ordered.last.label, 'Building exterior');
    expect(ordered.last.isRoom, isFalse);

    // Since #251 (1976b8d) an empty `.slot` placeholder is not a photo, so
    // the order check needs slots that hold an image.
    // A Kitchen cover leads and the rest keep the room order.
    final kitchenCover = photoSequenceGaps(const [
      PhotoSlot(
        label: 'Kitchen',
        isPrimary: true,
        storagePath: 'owner-1/kitchen.jpg',
      ),
      PhotoSlot(
        label: 'Room',
        isPrimary: false,
        storagePath: 'owner-1/room.jpg',
      ),
      PhotoSlot(label: 'WC', isPrimary: false, storagePath: 'owner-1/wc.jpg'),
    ]);
    expect(kitchenCover, isEmpty);

    final swapped = photoSequenceGaps(const [
      PhotoSlot(
        label: 'Room',
        isPrimary: true,
        storagePath: 'owner-1/room.jpg',
      ),
      PhotoSlot(label: 'WC', isPrimary: false, storagePath: 'owner-1/wc.jpg'),
      PhotoSlot(
        label: 'Kitchen',
        isPrimary: false,
        storagePath: 'owner-1/kitchen.jpg',
      ),
    ]);
    expect(
      swapped,
      contains(
        'Keep photos in sequence: Room, Kitchen, WC, Hall, Balcony, then the building exterior.',
      ),
    );
    expect(swapped, isNot(contains('Add at least 3 photos.')));

    // A balcony or the building exterior can never be the cover.
    final balconyCover = photoSequenceGaps(const [
      PhotoSlot(
        label: 'Balcony',
        isPrimary: true,
        storagePath: 'owner-1/balcony.jpg',
      ),
      PhotoSlot(
        label: 'Room',
        isPrimary: false,
        storagePath: 'owner-1/room.jpg',
      ),
      PhotoSlot(
        label: 'Kitchen',
        isPrimary: false,
        storagePath: 'owner-1/kitchen.jpg',
      ),
      PhotoSlot(label: 'WC', isPrimary: false, storagePath: 'owner-1/wc.jpg'),
    ]);
    expect(
      balconyCover,
      contains('Choose a Room, Kitchen, WC or Hall photo as the cover.'),
    );

    final placeholders = photoSequenceGaps(const [
      PhotoSlot(label: 'Room', isPrimary: true, storagePath: 'x/room.slot'),
      PhotoSlot(label: 'Kitchen', isPrimary: false),
      PhotoSlot(label: 'WC', isPrimary: false),
    ]);
    expect(placeholders, contains('Add at least 3 photos.'));
  });

  test('an older draft keeps the original publish checks', () {
    const ready = ListingDraft(
      title: 'Baner room',
      city: 'Pune',
      locality: 'Baner',
      rentText: '18000',
      // Since #251 (1976b8d) only slots holding an image count as photos.
      photos: [
        PhotoSlot(
          label: 'Living room',
          isPrimary: true,
          storagePath: 'owner-1/living.jpg',
        ),
        PhotoSlot(
          label: 'Bedroom',
          isPrimary: false,
          storagePath: 'owner-1/bedroom.jpg',
        ),
        PhotoSlot(
          label: 'Kitchen',
          isPrimary: false,
          storagePath: 'owner-1/kitchen.jpg',
        ),
      ],
    );
    expect(releaseGaps(ready), isEmpty);
    expect(ready.publishBlockers(), isEmpty);
    final empty = ready.copyWith(
      photos: const [
        PhotoSlot(label: 'Living room', isPrimary: true),
        PhotoSlot(label: 'Bedroom', isPrimary: false),
        PhotoSlot(label: 'Kitchen', isPrimary: false),
      ],
    );
    expect(empty.publishBlockers(), contains('Add at least 3 photos.'));

    const started = ListingDraft(title: 'Sea View', listingIntent: 'room');
    final gaps = wizardGaps(started);
    expect(gaps, contains('Choose a city.'));
    expect(gaps, contains('Add at least 3 photos.'));
    expect(
      gaps,
      contains('Choose a Room, Kitchen, WC or Hall photo as the cover.'),
    );
  });

  test(
    'a PG listing uses the lowest sharing price and skips area and date',
    () {
      const draft = ListingDraft(
        title: 'Koramangala PG',
        city: 'Bengaluru',
        locality: 'Koramangala',
        listingIntent: 'pg',
        posterKind: 'pg',
        pgJson: '{"single":"12000","double":"8000","triple":""}',
      );
      final gaps = wizardGaps(draft);
      expect(gaps, isNot(contains('Enter the total area in sq ft.')));
      expect(gaps, isNot(contains('Add a possession date.')));
      expect(gaps, isNot(contains('Enter a monthly rent in rupees.')));
      expect(gaps, isNot(contains('Enter a sharing price.')));
      expect(showsFlatmates(draft), isFalse);
      expect(lowestPgSharingRent(draft.pgJson), 8000);
    },
  );

  test('gender is stored as a host preference and not a tenant filter', () {
    const draft = ListingDraft(
      title: 'Private Room in 2BHK',
      city: 'Mumbai',
      locality: 'Bandra West',
      rentText: '25000',
      listingIntent: 'room',
      genderPreference: 'female',
      preferredTenants: ['bachelors'],
    );
    final update = propertyUpdatePayload(draft);
    expect(update['preferred_tenants'], ['bachelors']);
    expect(update.containsKey('gender_preference'), isFalse);

    final rows = wizardFeatureRows(propertyId: 'prop-1', draft: draft);
    expect(
      rows.any(
        (row) =>
            row['feature_key'] == 'wizard:gender' && row['value'] == 'female',
      ),
      isTrue,
    );
    for (final row in rows) {
      final key = row['feature_key'] as String;
      expect(key.length, inInclusiveRange(1, 40));
    }
  });

  test('a PG needs Room and WC photos and the Kitchen is optional', () {
    const noKitchen = [
      PhotoSlot(label: 'Room', isPrimary: true, storagePath: 'pg/room.jpg'),
      PhotoSlot(label: 'WC', isPrimary: false, storagePath: 'pg/wc.jpg'),
      PhotoSlot(label: 'Hall', isPrimary: false, storagePath: 'pg/hall.jpg'),
    ];
    expect(photoSequenceGaps(noKitchen, pg: true), isEmpty);
    expect(photoSequenceGaps(noKitchen), contains('Add a Kitchen photo.'));
    expect(
      photoSequenceGaps(const [
        PhotoSlot(label: 'Room', isPrimary: true, storagePath: 'pg/room.jpg'),
        PhotoSlot(label: 'Hall', isPrimary: false, storagePath: 'pg/hall.jpg'),
        PhotoSlot(
          label: 'Building exterior',
          isPrimary: false,
          storagePath: 'pg/outside.jpg',
        ),
      ], pg: true),
      contains('Add a WC photo.'),
    );
    expect(requiredPhotoRooms(pg: true), ['Room', 'WC']);
    expect(requiredPhotoRooms(pg: false), ['Room', 'Kitchen', 'WC']);

    const pgDraft = ListingDraft(
      title: 'Koramangala PG',
      listingIntent: 'pg',
      posterKind: 'pg',
      photos: noKitchen,
    );
    expect(wizardGaps(pgDraft), isNot(contains('Add a Kitchen photo.')));
  });
}
