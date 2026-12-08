import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:homizi/features/listings/domain/listing_draft.dart';
import 'package:homizi/features/listings/domain/listing_draft_json.dart';

void main() {
  test('a listing draft survives a JSON round trip without photos', () {
    const draft = ListingDraft(
      title: '2 BHK in Vastrapur',
      city: 'Ahmedabad',
      locality: 'Vastrapur',
      rentText: '22000',
      depositText: '50000',
      listingIntent: 'whole',
      buildingKind: 'apartment',
      configuration: '2bhk',
      areaText: '1100',
      floorText: '4',
      totalFloorsText: '10',
      waterSupply: 'municipal',
      petsChoice: false,
      latitude: 23.0365,
      amenities: ['lift', 'parking'],
      nearby: [
        NearbyPlace(kind: 'metro', name: 'Thaltej', km: 1.5, minutes: 6),
      ],
      photos: [PhotoSlot(label: 'Room', isPrimary: true)],
    );
    final back = listingDraftFromJson(
      jsonDecode(jsonEncode(listingDraftToJson(draft))) as Map<String, Object?>,
    );
    expect(back.title, draft.title);
    expect(back.locality, 'Vastrapur');
    expect(back.rentText, '22000');
    expect(back.listingIntent, 'whole');
    expect(back.configuration, '2bhk');
    expect(back.waterSupply, 'municipal');
    expect(back.petsChoice, isFalse);
    expect(back.smokingChoice, isNull);
    expect(back.latitude, 23.0365);
    expect(back.amenities, ['lift', 'parking']);
    expect(back.nearby.single.name, 'Thaltej');
    expect(back.nearby.single.km, 1.5);
    expect(back.photos, isEmpty);
  });
}
