import 'package:flutter_test/flutter_test.dart';
import 'package:homizi/features/discovery/domain/discovery_parse.dart';
import 'package:homizi/features/discovery/listing_detail_sections.dart';

Map<String, dynamic> _row(String type) => {
  'id': 'p1',
  'host_user_id': 'h1',
  'title': 'Sunny 2 BHK near Forum Mall, Koramangala',
  'locality': 'Koramangala',
  'city': 'Bengaluru',
  'rent_inr': 32000,
  'furnishing': 'semi_furnished',
  'property_type': type,
};

void main() {
  test('the saved washroom answer fills Baths', () {
    final separate = listingFromPropertyRow(
      _row('apartment'),
      hostName: 'Arjun Mehta',
      features: const [
        {'feature_key': 'wizard:wc', 'value': 'separate'},
      ],
    );
    expect(separate.bathroom, 'separate');
    expect(listingBathsValue(separate), 'Separate');

    final shared = listingFromPropertyRow(
      _row('private_room'),
      hostName: 'Arjun Mehta',
      features: const [
        {'feature_key': 'wizard:wc', 'value': 'shared'},
      ],
    );
    expect(listingBathsValue(shared), 'Shared');

    final unanswered = listingFromPropertyRow(
      _row('apartment'),
      hostName: 'Arjun Mehta',
    );
    expect(listingBathsValue(unanswered), '—');
  });

  test('whole homes say About this home; rooms and PGs say room', () {
    for (final type in ['apartment', 'independent_house', 'studio']) {
      final listing = listingFromPropertyRow(_row(type), hostName: 'Arjun');
      expect(listingAboutTitle(listing), 'About this home', reason: type);
    }
    for (final type in ['private_room', 'shared_room', 'pg']) {
      final listing = listingFromPropertyRow(_row(type), hostName: 'Arjun');
      expect(listingAboutTitle(listing), 'About this room', reason: type);
    }
  });
}
