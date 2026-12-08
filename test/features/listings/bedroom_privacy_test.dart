import 'package:flutter_test/flutter_test.dart';
import 'package:homizi/features/listings/domain/listing_draft.dart';
import 'package:homizi/features/listings/domain/listing_payload.dart';
import 'package:homizi/features/listings/domain/listing_wizard.dart';

void main() {
  const question = 'Say whether the bedroom is private or shared.';

  test('every room poster must answer private or shared bedroom', () {
    for (final intent in ['room', 'shared_space']) {
      final draft = ListingDraft(listingIntent: intent);
      expect(wizardGaps(draft), contains(question), reason: intent);
      expect(
        wizardGaps(draft.copyWith(bedroomPrivacy: 'private')),
        isNot(contains(question)),
        reason: intent,
      );
    }
    const sharer = ListingDraft(posterKind: 'room_sharer');
    expect(wizardGaps(sharer), contains(question));
  });

  test('whole homes and PGs are not asked', () {
    expect(
      wizardGaps(const ListingDraft(listingIntent: 'whole_flat')),
      isNot(contains(question)),
    );
    expect(
      wizardGaps(const ListingDraft(listingIntent: 'pg')),
      isNot(contains(question)),
    );
  });

  test('the answer is saved in its own column, only for room posts', () {
    const room = ListingDraft(
      id: 'x',
      listingIntent: 'shared_space',
      bedroomPrivacy: 'shared',
    );
    final payload = propertyUpdatePayload(room);
    expect(payload['bedroom_privacy'], 'shared');

    const unanswered = ListingDraft(listingIntent: 'shared_space');
    expect(
      propertyUpdatePayload(unanswered).containsKey('bedroom_privacy'),
      isTrue,
    );
    expect(propertyUpdatePayload(unanswered)['bedroom_privacy'], isNull);

    const whole = ListingDraft(
      listingIntent: 'whole_flat',
      bedroomPrivacy: 'private',
    );
    expect(
      propertyUpdatePayload(whole).containsKey('bedroom_privacy'),
      isFalse,
    );
  });

  test('the answer is read back from the row, never from property_type', () {
    final fromRow = listingDraftFromRow({
      'id': 'a',
      'property_type': 'private_room',
      'bedroom_privacy': null,
    }, const []);
    expect(fromRow.bedroomPrivacy, '');
    final answered = listingDraftFromRow({
      'id': 'b',
      'property_type': 'room_in_2bhk',
      'bedroom_privacy': 'private',
    }, const []);
    expect(answered.bedroomPrivacy, 'private');
  });
}
