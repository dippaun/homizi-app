import 'dart:async';
import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:homizi/core/backend/registration_repository.dart';
import 'package:homizi/core/storage/device_string_store.dart';
import 'package:homizi/features/listings/domain/listing_draft.dart';
import 'package:homizi/features/listings/domain/listing_draft_json.dart';

/// Device key for the unfinished listing. Cleared on publish and sign-out.
const listingDraftDeviceKey = 'homizi.listing_draft.v1';

final listingDraftProvider =
    NotifierProvider<ListingDraftController, ListingDraft>(
      ListingDraftController.new,
    );

class ListingDraftController extends Notifier<ListingDraft> {
  var _seeded = false;

  Timer? _saveTimer;
  var _restored = false;

  @override
  ListingDraft build() {
    ref.onDispose(() => _saveTimer?.cancel());
    unawaited(_restore());
    return const ListingDraft();
  }

  /// Brings back an unfinished listing after a reload. Only an empty draft
  /// is replaced, so nothing the owner already typed is overwritten.
  Future<void> _restore() async {
    if (_restored) {
      return;
    }
    _restored = true;
    try {
      final raw = await readDeviceString(listingDraftDeviceKey);
      if (raw == null || raw.isEmpty || state.listingIntent.isNotEmpty) {
        return;
      }
      final decoded = jsonDecode(raw);
      if (decoded is Map<String, Object?> && state.listingIntent.isEmpty) {
        state = listingDraftFromJson(decoded);
      }
    } on Object {
      // A damaged copy is ignored; the owner starts a fresh draft.
    }
  }

  void _saveSoon() {
    _saveTimer?.cancel();
    _saveTimer = Timer(const Duration(milliseconds: 600), () {
      final draft = state;
      if (draft.listingIntent.isEmpty) {
        return;
      }
      unawaited(
        writeDeviceString(
          listingDraftDeviceKey,
          jsonEncode(listingDraftToJson(draft)),
        ),
      );
    });
  }

  /// Drops the device copy once the listing is published.
  void forgetSaved() {
    _saveTimer?.cancel();
    unawaited(removeDeviceString(listingDraftDeviceKey));
  }

  void update(ListingDraft draft) {
    state = draft;
    _saveSoon();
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
      // Smoking, drinking and guests stay unanswered until the person picks.
    );
  }

  void setPhotos(List<PhotoSlot> photos) {
    state = state.copyWith(photos: photos);
    _saveSoon();
  }
}
