import 'package:flutter_test/flutter_test.dart';
import 'package:homizi/features/listings/domain/listing_draft.dart';
import 'package:homizi/features/listings/domain/poster_kind.dart';
import 'package:homizi/features/listings/domain/room_share_plan.dart';
import 'package:homizi/features/post_property/post_property_choice.dart';
import 'package:homizi/features/post_property/saved_post_draft.dart';

void main() {
  test('a saved shared-space draft shows Shared room picked', () {
    final draft = ListingDraft(
      listingIntent: 'shared_space',
      posterKind: posterRoomSharer,
      shareJson: const RoomSharePlan(roomsForRent: 1, occupancy: [2]).encode(),
    );
    expect(roomShareKindOfDraft(draft), 'shared');
    expect(postChoiceOfDraft(draft), PostPropertyChoice.shared);
  });

  test('a saved private-room draft shows Private room picked', () {
    final draft = ListingDraft(
      listingIntent: 'shared_space',
      posterKind: posterRoomSharer,
      shareJson: const RoomSharePlan(
        roomsForRent: 1,
        occupancy: [1],
        privateRoom: true,
      ).encode(),
    );
    expect(roomShareKindOfDraft(draft), 'private');
  });

  test('a saved full-house draft shows Full house picked', () {
    const draft = ListingDraft(
      listingIntent: 'whole_flat',
      posterKind: posterRoomSharer,
    );
    expect(roomShareKindOfDraft(draft), 'full');
  });

  test('an owner whole-flat draft is not a room-share answer', () {
    const draft = ListingDraft(listingIntent: 'whole_flat');
    expect(roomShareKindOfDraft(draft), isNull);
    expect(postChoiceOfDraft(draft), PostPropertyChoice.owner);
  });

  test('broker and PG drafts map to their own choices', () {
    expect(
      postChoiceOfDraft(const ListingDraft(listedBy: 'broker')),
      PostPropertyChoice.partner,
    );
    expect(
      postChoiceOfDraft(const ListingDraft(listingIntent: 'pg')),
      PostPropertyChoice.pg,
    );
  });

  test('an empty draft picks nothing', () {
    expect(postChoiceOfDraft(const ListingDraft()), isNull);
    expect(roomShareKindOfDraft(const ListingDraft()), isNull);
  });
}
