import 'package:flutter_test/flutter_test.dart';
import 'package:homizi/features/listings/domain/listing_draft.dart';
import 'package:homizi/features/listings/domain/listing_wizard.dart';
import 'package:homizi/features/listings/domain/poster_kind.dart';

void main() {
  const owner = ListingDraft(
    id: '84d4ec89-e1a3-4db3-8d29-33ae0bed8532',
    title: 'Sunny 2 BHK near Forum Mall, Koramangala',
    listingIntent: 'whole_flat',
  );

  test('an owner draft resumes in the owner wizard only', () {
    expect(
      resumesInWizard(owner, pgMode: false, broker: false, roomSharer: false),
      isTrue,
    );
    expect(
      resumesInWizard(owner, pgMode: true, broker: false, roomSharer: false),
      isFalse,
    );
    expect(
      resumesInWizard(owner, pgMode: false, broker: true, roomSharer: false),
      isFalse,
    );
    expect(
      resumesInWizard(owner, pgMode: false, broker: false, roomSharer: true),
      isFalse,
    );
  });

  test('broker, PG and room-sharer drafts resume in their own wizard', () {
    final broker = owner.copyWith(listedBy: 'broker');
    expect(
      resumesInWizard(broker, pgMode: false, broker: true, roomSharer: false),
      isTrue,
    );
    final pg = owner.copyWith(listingIntent: 'pg', posterKind: posterPg);
    expect(
      resumesInWizard(pg, pgMode: true, broker: false, roomSharer: false),
      isTrue,
    );
    final room = owner.copyWith(
      listingIntent: 'room',
      posterKind: posterRoomSharer,
    );
    expect(
      resumesInWizard(room, pgMode: false, broker: false, roomSharer: true),
      isTrue,
    );
  });

  test('an entry point that fixes the kind of home skips other drafts', () {
    expect(
      resumesInWizard(
        owner,
        pgMode: false,
        broker: false,
        roomSharer: false,
        initialIntent: 'room',
      ),
      isFalse,
    );
  });
}
