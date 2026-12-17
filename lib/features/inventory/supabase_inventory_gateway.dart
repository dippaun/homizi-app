import 'dart:typed_data';

import 'package:homizi/core/backend/registration_repository.dart';
import 'package:homizi/core/ids/local_id.dart';
import 'package:homizi/core/ids/uuid_id.dart';
import 'package:homizi/core/network/offline_failure.dart';
import 'package:homizi/features/inventory/inventory_gateway.dart';
import 'package:homizi/features/listings/domain/listing_draft.dart';
import 'package:homizi/features/listings/domain/listing_payload.dart';
import 'package:homizi/features/listings/domain/photo_upload.dart';
import 'package:homizi/features/requirements/domain/requirement_draft.dart';
import 'package:homizi/features/requirements/domain/requirement_payload.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// Writes only granted columns. Status changes go through publish functions.
class SupabaseInventoryGateway implements InventoryGateway {
  SupabaseInventoryGateway(this._client);

  final SupabaseClient _client;

  @override
  Future<ListingDraft?> loadLatestListing() {
    return _loadOwned(draftOnly: false);
  }

  @override
  Future<ListingDraft?> loadListingDraft({String? id}) {
    final wanted = id?.trim() ?? '';
    if (wanted.isNotEmpty && !isUuid(wanted)) {
      return Future<ListingDraft?>.value();
    }
    return _loadOwned(
      id: wanted.isEmpty ? null : wanted,
      draftOnly: wanted.isEmpty,
    );
  }

  Future<ListingDraft?> _loadOwned({
    String? id,
    required bool draftOnly,
  }) async {
    final user = _requireUser();
    final rows = await _guard(() async {
      var filter = _client
          .from('properties')
          .select(
            'id, title, locality, city, furnishing, property_type, rent_inr, deposit_inr, brokerage_inr, maintenance_inr, occupancy_max, area_sqft, preferred_tenants, parking, pets_allowed, non_veg_allowed, gated_society, floor_no, total_floors, listed_by, brokerage_terms, bedroom_privacy',
          )
          .eq('host_user_id', user.id);
      if (id != null) {
        filter = filter.eq('id', id);
      } else if (draftOnly) {
        filter = filter.eq('status', 'draft');
      }
      return filter.order('updated_at', ascending: false).limit(1);
    });
    if (rows.isEmpty) {
      return null;
    }
    final row = _map(rows.first);
    final propertyId = row['id'];
    if (propertyId is! String) {
      return null;
    }
    final photoRows = await _guard(
      () => _client
          .from('property_photos')
          .select(
            'sort_order, photo_type, storage_path, moderation_status, caption',
          )
          .eq('property_id', propertyId)
          .order('sort_order'),
    );
    final featureRows = await _guard(
      () => _client
          .from('property_features')
          .select('feature_key, value')
          .eq('property_id', propertyId),
    );
    final privateRows = await _guard(
      () => _client
          .from('property_private_details')
          .select('address_line, landmark')
          .eq('property_id', propertyId)
          .limit(1),
    );
    return listingDraftFromRow(
      row,
      [for (final raw in photoRows) _map(raw)],
      features: [for (final raw in featureRows) _map(raw)],
      privateDetails: privateRows.isEmpty ? null : _map(privateRows.first),
    );
  }

  @override
  Future<ListingWriteResult> saveListing(
    ListingDraft draft, {
    ListingPhotoProgress? onPhotos,
  }) async {
    final issues = draft.persistBlockers();
    if (issues.isNotEmpty) {
      throw InventoryFailure(issues.first);
    }
    final user = _requireUser();
    final rawId = draft.id?.trim() ?? '';
    final id = isUuid(rawId) ? rawId : newLocalId();
    final ListingPhotoPlan plan;
    try {
      plan = planListingPhotoWrites(
        userId: user.id,
        propertyId: id,
        photos: draft.photos,
        newFileId: newLocalId,
      );
    } on PhotoUploadRejection catch (error) {
      throw InventoryFailure(error.message);
    }
    var shown = <PhotoSlot>[
      for (final photo in plan.photos)
        plan.uploads.any((upload) => upload.path == photo.storagePath)
            ? PhotoTransfer.begin(photo)
            : photo,
    ];
    onPhotos?.call(shown);
    final saved = draft.copyWith(id: id, photos: shown);
    await _guard(() async {
      for (final upload in plan.uploads) {
        if (!isStoredImagePath(upload.path, user.id)) {
          throw const InventoryFailure('Photo paths stay under your account.');
        }
        try {
          await _client.storage
              .from(listingPhotosBucket)
              .uploadBinary(
                upload.path,
                upload.bytes,
                fileOptions: FileOptions(
                  upsert: true,
                  contentType: upload.contentType,
                ),
              );
        } catch (error) {
          shown = [
            for (final photo in shown)
              if (photo.storagePath == upload.path)
                PhotoTransfer.fail(photo, _photoError(error))
              else
                photo,
          ];
          onPhotos?.call(shown);
          rethrow;
        }
        shown = [
          for (final photo in shown)
            if (photo.storagePath == upload.path)
              PhotoTransfer.finish(photo)
            else
              photo,
        ];
        onPhotos?.call(shown);
      }
      final existing = await _client
          .from('properties')
          .select('id')
          .eq('id', id);
      final rows = listingSaveRows(
        id: id,
        hostUserId: user.id,
        draft: saved,
        exists: existing.isNotEmpty,
        photoRows: plan.rows,
      );
      if (existing.isEmpty) {
        await _client.from('properties').insert(rows.properties);
      } else {
        await _client.from('properties').update(rows.properties).eq('id', id);
      }
      await _client.from('property_photos').delete().eq('property_id', id);
      if (rows.photos.isNotEmpty) {
        await _client.from('property_photos').insert(rows.photos);
      }
      await _replaceHostedFeatures(id, rows.features);
      await _replacePrivateAddress(id, rows.privateDetails);
      await _removeUnreferencedPhotos(
        userId: user.id,
        propertyId: id,
        keep: {
          for (final row in plan.rows)
            if (row['storage_path'] is String) row['storage_path'] as String,
        },
      );
    });
    return ListingWriteResult(
      draft: saved.copyWith(photos: shown),
      message: plan.storedFile
          ? InventoryCopy.serverListingPhotosSaved
          : InventoryCopy.serverListingSaved,
      publishedByServer: false,
    );
  }

  @override
  Future<Uint8List?> downloadOwnedPhoto(String storagePath) async {
    final user = _requireUser();
    if (!isStoredImagePath(storagePath, user.id)) {
      return null;
    }
    try {
      return await _client.storage
          .from(listingPhotosBucket)
          .download(storagePath);
    } catch (_) {
      return null;
    }
  }

  @override
  Future<ListingWriteResult> publishListing(ListingDraft draft) async {
    final saved = await saveListing(draft);
    final blockers = saved.draft.publishBlockers();
    // The shared-room check is for a tenant sharing the place they live in.
    // An owner listing a private room is not sharing a rented flat, so that
    // check (tenant registration, KYC, sublet papers) must not keep it a draft.
    final room =
        saved.draft.listingIntent == 'shared_space' ||
        saved.draft.propertyType == 'shared_room' ||
        saved.draft.posterKind == 'room_sharer';
    if (room) {
      final missing = await RegistrationRepository.sharedRoomMissing();
      if (missing.isNotEmpty && blockers.isEmpty) {
        return ListingWriteResult(
          draft: saved.draft,
          message: 'Saved as a draft. This home stays on this device.',
          publishedByServer: false,
        );
      }
    }
    if (blockers.isNotEmpty) {
      return ListingWriteResult(
        draft: saved.draft,
        message: 'Saved as a draft. ${blockers.first}',
        publishedByServer: false,
      );
    }
    final propertyId = saved.draft.id ?? '';
    if (!isUuid(propertyId)) {
      return ListingWriteResult(
        draft: saved.draft,
        message: 'Saved as a draft. This home stays on this device.',
        publishedByServer: false,
      );
    }
    final raw = await _guard(
      () => _client.rpc<dynamic>(
        'publish_listing',
        params: {'p_property_id': propertyId},
      ),
    );
    if (_ok(raw)) {
      return ListingWriteResult(
        draft: saved.draft,
        message: InventoryCopy.serverListingPublished,
        publishedByServer: true,
      );
    }
    return ListingWriteResult(
      draft: saved.draft,
      message:
          'Saved as a draft. ${publishRefusal(_error(raw), listing: true)}',
      publishedByServer: false,
    );
  }

  @override
  Future<RequirementDraft?> loadLatestRequirement() async {
    final user = _requireUser();
    final own = await _guard(
      () => _client
          .from('listing_requirements')
          .select(requirementSelectColumns)
          .eq('user_id', user.id)
          .order('updated_at', ascending: false)
          .limit(1)
          .maybeSingle(),
    );
    if (own != null) {
      return requirementDraftFromRow(Map<String, dynamic>.from(own));
    }
    final tenant = await RegistrationRepository.ownTenant();
    if (tenant == null) {
      return null;
    }
    final places = tenant['preferred_localities'];
    final lifestyle = await RegistrationRepository.ownLifestyle();
    return RequirementDraft(
      // Answers already saved at sign-up, so nothing is asked twice. A
      // question with no saved answer stays empty.
      moveInDate: parseIsoDate(tenant['move_in_date']),
      roomTypes: _saved(tenant['bhk_preference'], requirementRoomTypes, {
        '4bhk_plus': '4bhk',
      }),
      furnishings: _saved(
        tenant['furnishing_preference'],
        requirementFurnishings,
      ),
      amenities: _saved(tenant['wanted_amenities'], requirementAmenities),
      pets: _saved(tenant['pets'], requirementPets, {'none': 'no_pets'}),
      foodHabits: _saved(lifestyle?['food'], requirementFoodHabits),
      smoking: _saved(lifestyle?['smoking'], requirementHabits),
      drinking: _saved(lifestyle?['drinking'], requirementHabits, {
        'occasional': 'occasionally',
      }),
      sleepSchedules: _saved(lifestyle?['sleep_schedule'], requirementSleep, {
        'early_riser': 'early',
        'night_owl': 'night',
      }),
      cleanliness: switch (lifestyle?['cleanliness']) {
        final int value when value >= 1 && value <= 5 => value,
        _ => 0,
      },
      city: tenant['search_city']?.toString() ?? '',
      budgetMinInr: tenant['budget_min_inr'] is int
          ? tenant['budget_min_inr'] as int
          : null,
      budgetMaxInr: tenant['budget_max_inr'] is int
          ? tenant['budget_max_inr'] as int
          : null,
      localities: places is List
          ? [for (final item in places) item.toString()]
          : const [],
    );
  }

  @override
  Future<RequirementWriteResult> saveRequirement(RequirementDraft draft) async {
    final issues = draft.errors(today: DateTime.now());
    if (issues.isNotEmpty) {
      throw InventoryFailure(issues.first);
    }
    final user = _requireUser();
    var saved = draft;
    if (draft.seekerKind == 'tenant') {
      // The server creates or updates this tenant's own post and refuses
      // a post for another city or one with an unanswered question.
      final raw = await _guard(
        () => _client.rpc<dynamic>(
          'save_my_requirement',
          params: {'p_id': draft.id, 'p_row': requirementUpdatePayload(draft)},
        ),
      );
      if (!_ok(raw)) {
        throw InventoryFailure(_requirementRefusal(_error(raw)));
      }
      final savedId = raw is Map ? raw['requirement_id']?.toString() : null;
      saved = draft.copyWith(id: savedId ?? draft.id);
    } else {
      saved = draft.copyWith(id: draft.id ?? newLocalId());
    }
    await _guard(() async {
      final mirror = requirementPreferenceMirror(saved);
      mirror['user_id'] = user.id;
      await RegistrationRepository.mirrorTenant(
        city: mirror['city']?.toString(),
        budgetMin: mirror['budget_min_inr'] is int
            ? mirror['budget_min_inr'] as int
            : null,
        budgetMax: mirror['budget_max_inr'] is int
            ? mirror['budget_max_inr'] as int
            : null,
        localities: mirror['localities'] is List
            ? [for (final item in mirror['localities'] as List) '$item']
            : const [],
        lookingFor: mirror['property_types'] is List
            ? [for (final item in mirror['property_types'] as List) '$item']
            : const [],
      );
    });
    return RequirementWriteResult(
      draft: saved,
      message: InventoryCopy.serverRequirementSaved,
      publishedByServer: false,
    );
  }

  @override
  Future<RequirementWriteResult> publishRequirement(
    RequirementDraft draft,
  ) async {
    final saved = await saveRequirement(draft);
    final raw = await _guard(
      () => _client.rpc<dynamic>(
        'publish_requirement',
        params: {'p_requirement_id': saved.draft.id},
      ),
    );
    if (_ok(raw)) {
      return RequirementWriteResult(
        draft: saved.draft,
        message: InventoryCopy.serverRequirementPublished,
        publishedByServer: true,
      );
    }
    return RequirementWriteResult(
      draft: saved.draft,
      message:
          'Saved as a draft. ${publishRefusal(_error(raw), listing: false)}',
      publishedByServer: false,
    );
  }

  /// Keeps only saved answers the post form knows. Nothing is guessed.
  List<String> _saved(
    Object? raw,
    List<String> allowed, [
    Map<String, String> rename = const {},
  ]) {
    final items = raw is List ? raw : (raw == null ? const <Object?>[] : [raw]);
    final out = <String>[];
    for (final item in items) {
      final key = rename['$item'] ?? '$item';
      if (allowed.contains(key) && !out.contains(key)) {
        out.add(key);
      }
    }
    return out;
  }

  String _requirementRefusal(Object? code) {
    return switch (code) {
      'other_city' =>
        'This post is for a different city than the one you search in. '
            'Pick your city again.',
      'missing_answer' => 'Answer every question before saving.',
      'incomplete' => 'Add at least one area and a budget.',
      'not_tenant' => 'Only a tenant can post what they are looking for.',
      _ => 'Your post could not be saved. Try again.',
    };
  }

  User _requireUser() {
    final user = _client.auth.currentUser;
    if (user == null) {
      throw const InventoryFailure('Sign in before saving.');
    }
    return user;
  }

  Future<T> _guard<T>(Future<T> Function() action) async {
    try {
      return await action();
    } on InventoryFailure {
      rethrow;
    } on PostgrestException catch (error) {
      throw InventoryFailure(
        postgrestCause(message: error.message, code: error.code),
      );
    } on AuthException catch (error) {
      throw InventoryFailure(_safe(error.message));
    } on StorageException catch (error) {
      throw InventoryFailure(storageFailureMessage(error.message));
    } catch (error) {
      if (error.toString().contains('MissingPluginException')) {
        throw const InventoryFailure('The photo could not be saved.');
      }
      throw InventoryFailure(describedFailure(error));
    }
  }

  Future<void> _replaceHostedFeatures(
    String id,
    List<Map<String, dynamic>> rows,
  ) async {
    // Drop every feature for this property, then write the current set.
    // A partial delete left keys such as wizard:* and tag:* in place, and a
    // later insert hit property_features_pkey.
    await _client.from('property_features').delete().eq('property_id', id);
    if (rows.isEmpty) {
      return;
    }
    final unique = <String, Map<String, dynamic>>{};
    for (final row in rows) {
      final key = row['feature_key']?.toString() ?? '';
      if (key.isEmpty) {
        continue;
      }
      unique[key] = row;
    }
    if (unique.isEmpty) {
      return;
    }
    await _client
        .from('property_features')
        .upsert(unique.values.toList(), onConflict: 'property_id,feature_key');
  }

  Future<void> _replacePrivateAddress(
    String id,
    Map<String, dynamic>? payload,
  ) async {
    if (payload == null) {
      await _client
          .from('property_private_details')
          .delete()
          .eq('property_id', id);
      return;
    }
    try {
      await _client.from('property_private_details').upsert(payload);
    } on Object {
      if (!payload.containsKey('flat_no')) {
        rethrow;
      }
      final withoutFlat = Map<String, dynamic>.from(payload)..remove('flat_no');
      await _client.from('property_private_details').upsert(withoutFlat);
    }
  }

  Future<void> _removeUnreferencedPhotos({
    required String userId,
    required String propertyId,
    required Set<String> keep,
  }) async {
    final folder = '$userId/$propertyId';
    if (!folder.startsWith('$userId/')) {
      return;
    }
    try {
      final listed = await _client.storage
          .from(listingPhotosBucket)
          .list(path: folder);
      final remove = <String>[];
      for (final item in listed) {
        final name = item.name;
        if (name.isEmpty || name.contains('/')) {
          continue;
        }
        final path = '$folder/$name';
        if (keep.contains(path) || !isStoredImagePath(path, userId)) {
          continue;
        }
        remove.add(path);
      }
      if (remove.isNotEmpty) {
        await _client.storage.from(listingPhotosBucket).remove(remove);
      }
    } catch (_) {
      // The photo rows are already saved. Leftover objects stay in this folder.
    }
  }
}

/// Rows [SupabaseInventoryGateway.saveListing] writes after the column guards.
/// Street address stays on [privateDetails]. It is never a properties column.
class ListingSaveRows {
  const ListingSaveRows({
    required this.properties,
    required this.features,
    required this.photos,
    required this.privateDetails,
  });

  final Map<String, dynamic> properties;
  final List<Map<String, dynamic>> features;
  final List<Map<String, dynamic>> photos;
  final Map<String, dynamic>? privateDetails;
}

/// Public property, feature, and photo rows still reject forbidden columns.
/// [privateDetails] may carry `address_line` and `landmark` only.
ListingSaveRows listingSaveRows({
  required String id,
  required String hostUserId,
  required ListingDraft draft,
  required bool exists,
  required List<Map<String, dynamic>> photoRows,
}) {
  final properties = exists
      ? propertyUpdatePayload(draft)
      : propertyInsertPayload(id: id, hostUserId: hostUserId, draft: draft);
  rejectForbiddenClientWrite(properties);
  final features = featureRows(propertyId: id, draft: draft);
  for (final row in features) {
    rejectForbiddenClientWrite(row);
  }
  for (final photo in photoRows) {
    rejectForbiddenClientWrite(photo);
  }
  final privateDetails = privateDetailPayload(propertyId: id, draft: draft);
  if (privateDetails != null) {
    rejectUnexpectedPrivateColumns(privateDetails);
  }
  final allowed = exists ? propertyUpdateColumns : propertyInsertColumns;
  return ListingSaveRows(
    properties: {
      for (final column in allowed)
        if (properties.containsKey(column)) column: properties[column],
    },
    features: features,
    photos: photoRows,
    privateDetails: privateDetails == null
        ? null
        : {
            for (final column in privateDetailColumns)
              if (privateDetails.containsKey(column))
                column: privateDetails[column],
          },
  );
}

/// Public table writes. `address_line` and `landmark` stay forbidden here.
void rejectForbiddenClientWrite(Map<String, dynamic> payload) {
  _rejectForbidden(payload);
}

/// `property_private_details` accepts only its own columns.
void rejectUnexpectedPrivateColumns(Map<String, dynamic> payload) {
  for (final key in payload.keys) {
    if (!privateDetailColumns.contains(key)) {
      throw InventoryFailure('This form cannot change $key.');
    }
  }
}

void _rejectForbidden(Map<String, dynamic> payload) {
  for (final key in payload.keys) {
    if (forbiddenClientWriteColumns.contains(key)) {
      throw InventoryFailure('This form cannot change $key.');
    }
  }
}

bool _ok(Object? raw) {
  if (raw is! Map) {
    return false;
  }
  return raw['ok'] == true;
}

Object? _error(Object? raw) {
  if (raw is! Map) {
    return null;
  }
  return raw['error'];
}

String _photoError(Object error) {
  if (error is StorageException) {
    return storageFailureMessage(error.message);
  }
  if (error is InventoryFailure) {
    return error.message;
  }
  return 'The photo could not be saved.';
}

String _safe(String message) {
  final text = userFacingError(message);
  if (text.trim().isEmpty) {
    return 'The listing could not be saved. Please try again.';
  }
  return text;
}

Map<String, dynamic> _map(Object? value) {
  if (value is Map<String, dynamic>) {
    return value;
  }
  if (value is Map) {
    return value.map((key, item) => MapEntry(key.toString(), item));
  }
  throw const InventoryFailure('The server response was not readable.');
}
