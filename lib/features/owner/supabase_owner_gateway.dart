import 'package:homizi/core/backend/registration_repository.dart';
import 'package:homizi/core/ids/uuid_id.dart';
import 'package:homizi/core/media/photo_source.dart';
import 'package:homizi/core/network/offline_failure.dart';
import 'package:homizi/features/listings/domain/listing_draft.dart';
import 'package:homizi/features/listings/domain/listing_payload.dart';
import 'package:homizi/features/owner/owner_gateway.dart';
import 'package:homizi/features/owner/owner_models.dart';
import 'package:homizi/features/owner/owner_rules.dart';
import 'package:homizi/features/owner/tenant_name.dart';
import 'package:homizi/features/trust/user_badges.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// Owner RPCs only. Listing status is not written through the Data API.
class SupabaseOwnerGateway implements OwnerGateway {
  SupabaseOwnerGateway(this._client);

  final SupabaseClient _client;

  @override
  Future<List<OwnerListing>> myListings() async {
    final user = _requireUser();
    final raw = await _guard(() => _client.rpc<dynamic>('list_my_listings'));
    final body = _map(raw);
    if (body['ok'] != true) {
      throw OwnerFailure(ownerActionError(body['error']));
    }
    final rows = ownerListingsFromPayload(body);
    if (rows.isEmpty) {
      return rows;
    }
    // list_my_listings does not send property_type, so the PG tab could not
    // tell a PG from a flat. The host's own rows are readable (RLS); when
    // that read fails the RPC rows are returned unchanged.
    // Furnishing, move-in date, live date and photo count feed the canvas
    // listing cards. When that wider read fails the type-only read runs.
    try {
      final facts = await _client
          .from('properties')
          .select(
            'id, property_type, furnishing, available_from, published_at, '
            'property_photos(count)',
          )
          .eq('host_user_id', user.id);
      return ownerListingsWithTypes(rows, facts);
    } on Object {
      try {
        final types = await _client
            .from('properties')
            .select('id, property_type')
            .eq('host_user_id', user.id);
        return ownerListingsWithTypes(rows, types);
      } on Object {
        return rows;
      }
    }
  }

  @override
  Future<ListingStats> stats(String propertyId) async {
    _requireUser();
    if (!isUuid(propertyId)) {
      return const ListingStats(
        propertyId: '',
        days: [],
        saves: 0,
        interests: 0,
        visitRequests: 0,
      );
    }
    final raw = await _guard(
      () => _client.rpc<dynamic>(
        'get_my_listing_stats',
        params: {'p_property_id': propertyId},
      ),
    );
    final body = _map(raw);
    if (body['ok'] != true) {
      throw OwnerFailure(ownerActionError(body['error']));
    }
    return listingStatsFromJson(body);
  }

  @override
  Future<String> act(String propertyId, String action) async {
    final user = _requireUser();
    if (!isUuid(propertyId)) {
      throw const OwnerFailure('That home stays on this device.');
    }
    if (action == 'remove') {
      // Soft delete. The owner may update their own row, so this needs no
      // new server function. The row stays for leads and audit.
      final rows = await _guard(
        () => _client
            .from('properties')
            .update({'status': 'removed'})
            .eq('id', propertyId)
            .eq('host_user_id', user.id)
            .select('id'),
      );
      if (rows.isEmpty) {
        throw OwnerFailure(ownerActionError('not_owner'));
      }
      return ownerActionMessage(action);
    }
    final raw = await _guard(
      () => _client.rpc<dynamic>(
        'set_my_listing_status',
        params: {'p_property_id': propertyId, 'p_action': action},
      ),
    );
    final body = _map(raw);
    if (body['ok'] != true) {
      throw OwnerFailure(ownerActionError(body['error']));
    }
    return ownerActionMessage(action);
  }

  @override
  Future<ListingDraft?> loadOwnedDraft(String id) async {
    if (!isUuid(id)) {
      return null;
    }
    final user = _requireUser();
    final rows = await _guard(
      () => _client
          .from('properties')
          .select(
            'id, title, locality, city, furnishing, property_type, rent_inr, deposit_inr, brokerage_inr, maintenance_inr, occupancy_max, bedroom_privacy',
          )
          .eq('id', id)
          .eq('host_user_id', user.id)
          .limit(1),
    );
    if (rows.isEmpty) {
      return null;
    }
    return _hydrate(_map(rows.first));
  }

  @override
  Future<void> recordView(String propertyId) async {
    if (!isUuid(propertyId) || _client.auth.currentUser == null) {
      return;
    }
    try {
      await _client.rpc<dynamic>(
        'record_listing_view',
        params: {'p_property_id': propertyId},
      );
    } catch (_) {
      // A missed view must not block the listing.
    }
  }

  @override
  Future<int?> replyMinutes(String hostUserId) async {
    if (!isUuid(hostUserId) || _client.auth.currentUser == null) {
      return null;
    }
    try {
      final raw = await _client.rpc<dynamic>(
        'reply_about_minutes',
        params: {'p_user': hostUserId},
      );
      if (raw is int) {
        return raw;
      }
      if (raw is num) {
        return raw.round();
      }
      return null;
    } catch (_) {
      return null;
    }
  }

  @override
  Future<int?> replyHours(String hostUserId) async {
    if (!isUuid(hostUserId) || _client.auth.currentUser == null) {
      return null;
    }
    try {
      final raw = await _client.rpc<dynamic>(
        'owner_reply_hours',
        params: {'p_host_user_id': hostUserId},
      );
      if (raw is int) {
        return raw;
      }
      if (raw is num) {
        return raw.round();
      }
      return null;
    } catch (_) {
      return null;
    }
  }

  @override
  Future<UserBadges> badgesFor(String userId) async {
    if (!isUuid(userId)) {
      return const UserBadges();
    }
    try {
      final rows = await _client
          .from('user_badges')
          .select(
            'user_id, phone_verified, email_verified, profile_complete, id_verified_demo, aadhaar_verified, face_verified',
          )
          .eq('user_id', userId)
          .limit(1);
      if (rows.isEmpty) {
        return const UserBadges();
      }
      return UserBadges.fromRow(_map(rows.first));
    } catch (_) {
      return const UserBadges();
    }
  }

  @override
  Future<UserBadges> myBadges() async {
    final user = _client.auth.currentUser;
    if (user == null) {
      return const UserBadges();
    }
    return badgesFor(user.id);
  }

  @override
  Future<UserBadges> setDemoIdVerified({required bool enabled}) async {
    if (enabled) {
      throw const OwnerFailure('Verification cannot be changed here.');
    }
    throw const OwnerFailure('Verification cannot be changed here.');
  }

  @override
  Future<List<ListingViewer>> listingViewers(String propertyId) async {
    _requireUser();
    if (!isUuid(propertyId)) {
      return const [];
    }
    final raw = await _guard(
      () => _client.rpc<dynamic>(
        'listing_viewers',
        params: {'p_property_id': propertyId},
      ),
    );
    final body = _map(raw);
    if (body['ok'] != true) {
      throw OwnerFailure(ownerActionError(body['error']));
    }
    return listingViewersFromPayload(body);
  }

  @override
  Future<List<InterestedTenant>> interestedTenants(String propertyId) async {
    _requireUser();
    if (!isUuid(propertyId)) {
      return const [];
    }
    final raw = await _guard(
      () => _client.rpc<dynamic>(
        'list_property_interests',
        params: {'p_property_id': propertyId},
      ),
    );
    final body = _map(raw);
    if (body['ok'] != true) {
      throw OwnerFailure(ownerActionError(body['error']));
    }
    final rows = body['tenants'];
    if (rows is List) {
      for (final item in rows) {
        if (item is Map && item['avatar_path'] is String) {
          item['avatar_path'] = _publicAvatar(item['avatar_path'] as String);
        }
      }
    }
    return interestedTenantsFromPayload(body);
  }

  @override
  Future<List<OwnerLead>> leads(String propertyId) async {
    _requireUser();
    final raw = await _guard(
      () => _client.rpc<dynamic>(
        'list_owner_leads',
        params: {'p_property_id': propertyId},
      ),
    );
    final body = _map(raw);
    if (body['ok'] != true) {
      throw OwnerFailure(ownerActionError(body['error']));
    }
    final leads = ownerLeadsFromPayload(body);
    final unnamed = {
      for (final lead in leads)
        if (lead.displayName.trim().isEmpty) lead.personUserId,
    };
    if (unnamed.isEmpty) {
      return leads;
    }
    // The lead row only carries profiles.display_name. A tenant who signed
    // up with a full name has it as the public name on member_profile.
    final faces = await RegistrationRepository.faces(unnamed);
    return withPublicNames(leads, {
      for (final entry in faces.entries)
        if ((entry.value.name ?? '').trim().isNotEmpty)
          entry.key: entry.value.name!,
    });
  }

  @override
  Future<OwnerLead> setLeadStatus(String leadId, String status) async {
    _requireUser();
    final raw = await _guard(
      () => _client.rpc<dynamic>(
        'set_owner_lead_status',
        params: {'p_lead_id': leadId, 'p_status': status},
      ),
    );
    final body = _map(raw);
    if (body['ok'] != true) {
      throw OwnerFailure(ownerActionError(body['error']));
    }
    return ownerLeadFromJson(_map(body['lead']));
  }

  String _publicAvatar(String path) {
    final trimmed = path.trim();
    if (photoKind(trimmed) != PhotoKind.empty) {
      return storageImageUrl(trimmed);
    }
    return storageImageUrl(
      _client.storage.from('avatars').getPublicUrl(trimmed),
    );
  }

  Future<ListingDraft> _hydrate(Map<String, dynamic> row) async {
    final id = row['id'];
    if (id is! String) {
      throw const OwnerFailure('The server response was not readable.');
    }
    final photoRows = await _guard(
      () => _client
          .from('property_photos')
          .select('sort_order, photo_type, storage_path, moderation_status')
          .eq('property_id', id)
          .order('sort_order'),
    );
    final featureRows = await _guard(
      () => _client
          .from('property_features')
          .select('feature_key, value')
          .eq('property_id', id),
    );
    final privateRows = await _guard(
      () => _client
          .from('property_private_details')
          .select('address_line, landmark')
          .eq('property_id', id)
          .limit(1),
    );
    return listingDraftFromRow(
      row,
      [for (final raw in photoRows) _map(raw)],
      features: [for (final raw in featureRows) _map(raw)],
      privateDetails: privateRows.isEmpty ? null : _map(privateRows.first),
    );
  }

  User _requireUser() {
    final user = _client.auth.currentUser;
    if (user == null) {
      throw const OwnerFailure('Sign in before managing a listing.');
    }
    return user;
  }

  Future<T> _guard<T>(Future<T> Function() action) async {
    try {
      return await action();
    } on OwnerFailure {
      rethrow;
    } on PostgrestException catch (error) {
      throw OwnerFailure(_safe(error.message));
    } on AuthException catch (error) {
      throw OwnerFailure(_safe(error.message));
    } catch (error) {
      throw OwnerFailure(describedFailure(error));
    }
  }
}

String _safe(String message) {
  final trimmed = message.trim();
  if (trimmed.isEmpty || trimmed.length > 180) {
    return 'The listing request failed. Contact details stay on the server.';
  }
  return trimmed;
}

Map<String, dynamic> _map(Object? value) {
  if (value is Map<String, dynamic>) {
    return value;
  }
  if (value is Map) {
    return value.map((key, item) => MapEntry(key.toString(), item));
  }
  throw const OwnerFailure('The server response was not readable.');
}
