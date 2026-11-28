import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:homizi/core/backend/registration_repository.dart';
import 'package:homizi/features/listings/domain/listing_draft.dart';

final listingDraftProvider =
    NotifierProvider<ListingDraftController, ListingDraft>(
      ListingDraftController.new,
    );

class ListingDraftController extends Notifier<ListingDraft> {
  var _seeded = false;

  @override
  ListingDraft build() => const ListingDraft();

  void update(ListingDraft draft) {
    state = draft;
    final room =
        draft.listingIntent == 'room' ||
        draft.listingIntent == 'shared_space' ||
        draft.propertyType == 'shared_room';
    if (room && draft.city.trim().isEmpty && !_seeded) {
      _seeded = true;
      unawaited(_seed(draft));
    }
  }

  Future<void> _seed(ListingDraft draft) async {
    final prefill = await RegistrationRepository.prefillSharedRoom();
    if (prefill == null) {
      return;
    }
    final details = prefill['listing_details'];
    final map = details is Map
        ? Map<String, dynamic>.from(details)
        : const <String, dynamic>{};
    final city = prefill['city']?.toString().trim() ?? '';
    if (state.city.trim().isNotEmpty && state != draft) {
      return;
    }
    state = state.copyWith(
      city: state.city.trim().isEmpty ? city : state.city,
      genderPreference: state.genderPreference.trim().isEmpty
          ? (map['gender_preference']?.toString() ?? '')
          : state.genderPreference,
      petsAllowed: map['pets_allowed'] == true || state.petsAllowed,
      nonVegAllowed: map['non_veg_allowed'] == true || state.nonVegAllowed,
      smokingChoice: state.smokingChoice ?? map['smoking_allowed'] as bool?,
      guestsAllowed: state.guestsAllowed ?? map['guests_allowed'] as bool?,
      drinkingAllowed:
          state.drinkingAllowed ?? map['drinking_allowed'] as bool?,
    );
  }

  void setPhotos(List<PhotoSlot> photos) {
    state = state.copyWith(photos: photos);
  }
}
