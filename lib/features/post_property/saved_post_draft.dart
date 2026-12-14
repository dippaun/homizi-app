import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:homizi/features/inventory/inventory_providers.dart';
import 'package:homizi/features/listings/domain/listing_draft.dart';
import 'package:homizi/features/listings/domain/listing_wizard.dart';
import 'package:homizi/features/listings/domain/poster_kind.dart';
import 'package:homizi/features/listings/domain/room_share_plan.dart';
import 'package:homizi/features/post_property/post_property_choice.dart';

/// The person's unfinished listing, read once from their own account. Null
/// when signed out, offline or when there is no draft.
final savedPostDraftProvider = FutureProvider.autoDispose<ListingDraft?>((
  ref,
) async {
  try {
    return await ref.read(inventoryGatewayProvider).loadListingDraft();
  } on Object {
    return null;
  }
});

/// What a saved draft was started as, in the words of the chooser that asks
/// "What do you want to list?". Null when the draft says nothing yet.
PostPropertyChoice? postChoiceOfDraft(ListingDraft draft) {
  if (draft.listedBy == 'broker' || draft.posterKind == posterBroker) {
    return PostPropertyChoice.partner;
  }
  if (isPgDraft(draft)) {
    return PostPropertyChoice.pg;
  }
  if (draft.listingIntent == 'shared_space' ||
      draft.posterKind == posterRoomSharer) {
    return PostPropertyChoice.shared;
  }
  if (draft.listingIntent == 'room' || draft.listingIntent == 'whole_flat') {
    return PostPropertyChoice.owner;
  }
  return null;
}

/// The "What are you sharing?" answer a saved room-sharer draft was started
/// with: shared, private or full. Null for any other draft.
String? roomShareKindOfDraft(ListingDraft draft) {
  if (draft.posterKind != posterRoomSharer &&
      draft.listingIntent != 'shared_space') {
    return null;
  }
  if (draft.listingIntent == 'whole_flat') {
    return 'full';
  }
  if (draft.listingIntent != 'shared_space') {
    return null;
  }
  return RoomSharePlan.decode(draft.shareJson).privateRoom
      ? 'private'
      : 'shared';
}
