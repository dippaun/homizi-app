import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:homizi/core/config/app_config_provider.dart';
import 'package:homizi/core/ids/uuid_id.dart';
import 'package:homizi/core/supabase/missing_relation.dart';
import 'package:homizi/features/account/account_providers.dart';
import 'package:homizi/features/discovery/demo_discovery_gateway.dart';
import 'package:homizi/features/discovery/discovery_gateway.dart';
import 'package:homizi/features/discovery/domain/discovery_parse.dart';
import 'package:homizi/features/discovery/domain/discovery_state.dart';
import 'package:homizi/features/discovery/domain/listing.dart';
import 'package:homizi/features/discovery/domain/listing_filters.dart';
import 'package:homizi/features/discovery/supabase_discovery_gateway.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

final discoveryGatewayProvider = Provider<DiscoveryGateway>((ref) {
  final config = ref.watch(appConfigProvider);
  final forceDemo = ref.watch(forceDemoModeProvider);
  final local = DemoDiscoveryGateway(
    seedMatches: config.demoSkipLogin,
    seedSaved: config.demoSkipLogin,
  );
  if (!config.connectsToSupabase || forceDemo) {
    return local;
  }
  final remote = SupabaseDiscoveryGateway(Supabase.instance.client);
  if (!config.demoSkipLogin) {
    return GuestBrowseDiscovery(
      remote,
      local,
      signedIn: () => Supabase.instance.client.auth.currentUser != null,
    );
  }
  return _DemoFallbackDiscovery(remote, local);
});

class _DemoFallbackDiscovery implements DiscoveryGateway {
  _DemoFallbackDiscovery(this._remote, this._local);

  final DiscoveryGateway _remote;
  final DemoDiscoveryGateway _local;

  @override
  DiscoveryState? get cachedOrNull => _local.cachedOrNull;

  @override
  Future<DiscoveryState> load() async {
    try {
      final state = await _remote.load();
      final local = await _local.load();
      final saved = {
        ...state.savedIds,
        for (final id in local.savedIds)
          if (!isUuid(id)) id,
      };
      final listings = state.listings.isEmpty ? local.listings : state.listings;
      final known = listings.map((listing) => listing.id).toSet();
      return state.copyWith(
        listings: [
          ...listings,
          for (final listing in local.listings)
            if (saved.contains(listing.id) && !known.contains(listing.id))
              listing,
        ],
        savedIds: saved,
        likedIds: {
          ...state.likedIds,
          for (final id in local.likedIds)
            if (!isUuid(id)) id,
        },
        matches: state.matches.isEmpty ? local.matches : state.matches,
        clearError: true,
      );
    } catch (_) {
      return _local.load();
    }
  }

  @override
  Future<List<Listing>> searchListings(ListingFilters filters) async {
    try {
      final rows = await _remote.searchListings(filters);
      if (rows.isEmpty) {
        return _local.searchListings(filters);
      }
      return rows;
    } catch (_) {
      return _local.searchListings(filters);
    }
  }

  @override
  Future<Listing?> listingById(String id) async {
    try {
      final row = await _remote.listingById(id);
      if (row != null) {
        return row;
      }
    } catch (_) {
      // The local catalog still opens a card the feed already showed.
    }
    return _local.listingById(id);
  }

  @override
  Future<PreciseAddress> preciseAddress(String propertyId) async {
    if (!isUuid(propertyId)) {
      return _local.preciseAddress(propertyId);
    }
    try {
      return await _remote.preciseAddress(propertyId);
    } catch (_) {
      return _local.preciseAddress(propertyId);
    }
  }

  @override
  Future<String> likeListing(Listing listing) async {
    if (!isUuid(listing.id)) {
      return _local.likeListing(listing);
    }
    try {
      return await _remote.likeListing(listing);
    } catch (_) {
      return _local.likeListing(listing);
    }
  }

  @override
  Future<String> passListing(Listing listing) async {
    if (!isUuid(listing.id)) {
      return _local.passListing(listing);
    }
    try {
      return await _remote.passListing(listing);
    } catch (_) {
      return _local.passListing(listing);
    }
  }

  @override
  Future<String> undoListing(Listing listing) async {
    if (!isUuid(listing.id)) {
      return _local.undoListing(listing);
    }
    try {
      return await _remote.undoListing(listing);
    } catch (_) {
      return _local.undoListing(listing);
    }
  }

  @override
  Future<String> saveListing(Listing listing) async {
    if (!isUuid(listing.id)) {
      return _local.saveListing(listing);
    }
    try {
      return await _remote.saveListing(listing);
    } catch (_) {
      return _local.saveListing(listing);
    }
  }

  @override
  Future<String> unsaveListing(String listingId) async {
    if (!isUuid(listingId)) {
      return _local.unsaveListing(listingId);
    }
    try {
      return await _remote.unsaveListing(listingId);
    } catch (_) {
      return _local.unsaveListing(listingId);
    }
  }

  @override
  Future<String> shareOwnContact(String matchId, String scope) async {
    if (!isUuid(matchId)) {
      return _local.shareOwnContact(matchId, scope);
    }
    try {
      return await _remote.shareOwnContact(matchId, scope);
    } catch (_) {
      return _local.shareOwnContact(matchId, scope);
    }
  }

  @override
  Future<String> stopSharingOwnContact(String matchId) async {
    try {
      return await _remote.stopSharingOwnContact(matchId);
    } catch (_) {
      return _local.stopSharingOwnContact(matchId);
    }
  }
}

/// Guests read published listings when the project allows it. A missing
/// public read returns an empty feed. Sample catalogs are not mixed in.
/// Signed-in people always read their own Supabase rows.
class GuestBrowseDiscovery implements DiscoveryGateway {
  GuestBrowseDiscovery(this._remote, this._local, {required this.signedIn});

  final DiscoveryGateway _remote;
  final DemoDiscoveryGateway _local;
  final bool Function() signedIn;

  @override
  DiscoveryState? get cachedOrNull => signedIn() ? _remote.cachedOrNull : null;

  bool _sample = false;

  @override
  Future<DiscoveryState> load() async {
    if (!signedIn()) {
      final remote = _remote;
      if (remote is SupabaseDiscoveryGateway) {
        final published = await remote.tryPublishedPublic();
        if (published != null) {
          _sample = false;
          return published;
        }
        _sample = false;
        return const DiscoveryState();
      }
      return const DiscoveryState();
    }
    try {
      final state = await _remote.load();
      _sample = false;
      return state;
    } catch (error) {
      if (isMissingRelation(error)) {
        _sample = false;
        return const DiscoveryState();
      }
      rethrow;
    }
  }

  Future<T> _liveOrSample<T>(
    Future<T> Function() remote,
    Future<T> Function() local,
  ) async {
    if (_sample) {
      return local();
    }
    try {
      return await remote();
    } catch (error) {
      if (isMissingRelation(error)) {
        _sample = true;
        return local();
      }
      rethrow;
    }
  }

  @override
  Future<List<Listing>> searchListings(ListingFilters filters) async {
    if (!signedIn()) {
      try {
        return await _remote.searchListings(filters);
      } on Object {
        return const [];
      }
    }
    return _liveOrSample(
      () => _remote.searchListings(filters),
      () async => const [],
    );
  }

  @override
  Future<Listing?> listingById(String id) async {
    try {
      final row = await _remote.listingById(id);
      if (row != null) {
        return row;
      }
    } on Object {
      // A card already on screen can still open from the local copy.
    }
    if (!isUuid(id)) {
      return _local.listingById(id);
    }
    return null;
  }

  @override
  Future<PreciseAddress> preciseAddress(String propertyId) {
    if (!signedIn() || !isUuid(propertyId)) {
      return _local.preciseAddress(propertyId);
    }
    return _liveOrSample(
      () => _remote.preciseAddress(propertyId),
      () => _local.preciseAddress(propertyId),
    );
  }

  @override
  Future<String> likeListing(Listing listing) {
    if (!isUuid(listing.id)) {
      return _local.likeListing(listing);
    }
    return _liveOrSample(
      () => _remote.likeListing(listing),
      () => _local.likeListing(listing),
    );
  }

  @override
  Future<String> passListing(Listing listing) {
    if (!isUuid(listing.id)) {
      return _local.passListing(listing);
    }
    return _liveOrSample(
      () => _remote.passListing(listing),
      () => _local.passListing(listing),
    );
  }

  @override
  Future<String> undoListing(Listing listing) {
    if (!isUuid(listing.id)) {
      return _local.undoListing(listing);
    }
    return _liveOrSample(
      () => _remote.undoListing(listing),
      () => _local.undoListing(listing),
    );
  }

  @override
  Future<String> saveListing(Listing listing) {
    if (!isUuid(listing.id)) {
      return _local.saveListing(listing);
    }
    return _liveOrSample(
      () => _remote.saveListing(listing),
      () => _local.saveListing(listing),
    );
  }

  @override
  Future<String> unsaveListing(String listingId) {
    if (!isUuid(listingId)) {
      return _local.unsaveListing(listingId);
    }
    return _liveOrSample(
      () => _remote.unsaveListing(listingId),
      () => _local.unsaveListing(listingId),
    );
  }

  @override
  Future<String> shareOwnContact(String matchId, String scope) {
    if (!isUuid(matchId)) {
      return _local.shareOwnContact(matchId, scope);
    }
    return _remote.shareOwnContact(matchId, scope);
  }

  @override
  Future<String> stopSharingOwnContact(String matchId) =>
      _remote.stopSharingOwnContact(matchId);
}
