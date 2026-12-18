import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:homizi/core/config/app_config_provider.dart';
import 'package:homizi/features/account/account_providers.dart';
import 'package:homizi/features/listings/domain/listing_draft.dart';
import 'package:homizi/features/owner/demo_listing_memory.dart';
import 'package:homizi/features/owner/demo_owner_gateway.dart';
import 'package:homizi/features/owner/owner_gateway.dart';
import 'package:homizi/features/owner/owner_models.dart';
import 'package:homizi/features/owner/supabase_owner_gateway.dart';
import 'package:homizi/features/trust/user_badges.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

final ownerGatewayProvider = Provider<OwnerGateway>((ref) {
  final config = ref.watch(appConfigProvider);
  final forceDemo = ref.watch(forceDemoModeProvider);
  final local = DemoOwnerGateway(ref.watch(demoListingMemoryProvider));
  if (!config.connectsToSupabase || forceDemo) {
    return local;
  }
  final remote = SupabaseOwnerGateway(Supabase.instance.client);
  return _OwnerFallback(remote, local, ref.watch(demoListingMemoryProvider));
});

class _OwnerFallback implements OwnerGateway {
  _OwnerFallback(this._remote, this._local, this._memory);

  final OwnerGateway _remote;
  final OwnerGateway _local;
  final DemoListingMemory _memory;

  bool _seedListing(String id) =>
      id.startsWith('demo-own-') || id.startsWith('sample-');

  List<OwnerListing> _withoutSeed(List<OwnerListing> rows) {
    return [
      for (final row in rows)
        if (!_seedListing(row.id)) row,
    ];
  }

  @override
  Future<List<OwnerListing>> myListings() async {
    // Live mode: a failed read surfaces so the screen shows its Retry state
    // instead of an empty list that looks like "no listings".
    final remoteRows = _withoutSeed(await _remote.myListings());
    if (remoteRows.isEmpty && _memory.publishedInDemo.isEmpty) {
      return const [];
    }
    if (remoteRows.isEmpty) {
      final localRows = await _local.myListings();
      return [
        for (final row in localRows)
          if (_memory.publishedInDemo.contains(row.id) && !_seedListing(row.id))
            row,
      ];
    }
    if (_memory.publishedInDemo.isEmpty) {
      return remoteRows;
    }
    final localRows = await _local.myListings();
    final localById = {for (final row in localRows) row.id: row};
    final promoted = <OwnerListing>[];
    final rest = <OwnerListing>[];
    final seen = <String>{};
    for (final row in remoteRows) {
      seen.add(row.id);
      final local = localById[row.id];
      if (_memory.publishedInDemo.contains(row.id) && local != null) {
        promoted.add(local);
      } else {
        rest.add(row);
      }
    }
    for (final id in _memory.publishedInDemo) {
      if (seen.contains(id)) {
        continue;
      }
      final local = localById[id];
      if (local != null && !_seedListing(id)) {
        promoted.add(local);
      }
    }
    return _withoutSeed([...promoted, ...rest]);
  }

  @override
  Future<List<OwnerLead>> leads(String propertyId) {
    return _remote.leads(propertyId);
  }

  @override
  Future<List<InterestedTenant>> interestedTenants(String propertyId) {
    return _remote.interestedTenants(propertyId);
  }

  @override
  Future<ListingStats> stats(String propertyId) {
    return _remote.stats(propertyId);
  }

  @override
  Future<String> act(String propertyId, String action) {
    // No fake success in live mode: the caller shows the error.
    return _remote.act(propertyId, action);
  }

  @override
  Future<ListingDraft?> loadOwnedDraft(String id) async {
    try {
      return await _remote.loadOwnedDraft(id);
    } catch (_) {
      return _local.loadOwnedDraft(id);
    }
  }

  @override
  Future<List<ListingViewer>> listingViewers(String propertyId) {
    return _remote.listingViewers(propertyId);
  }

  @override
  Future<void> recordView(String propertyId) async {
    try {
      await _remote.recordView(propertyId);
    } catch (_) {
      await _local.recordView(propertyId);
    }
  }

  @override
  Future<int?> replyMinutes(String hostUserId) async {
    try {
      return await _remote.replyMinutes(hostUserId);
    } catch (_) {
      return null;
    }
  }

  @override
  Future<int?> replyHours(String hostUserId) async {
    try {
      return await _remote.replyHours(hostUserId);
    } catch (_) {
      return _local.replyHours(hostUserId);
    }
  }

  @override
  Future<UserBadges> badgesFor(String userId) async {
    try {
      return await _remote.badgesFor(userId);
    } catch (_) {
      return _local.badgesFor(userId);
    }
  }

  @override
  Future<UserBadges> myBadges() async {
    try {
      return await _remote.myBadges();
    } catch (_) {
      return _local.myBadges();
    }
  }

  @override
  Future<UserBadges> setDemoIdVerified({required bool enabled}) {
    return _local.setDemoIdVerified(enabled: enabled);
  }

  @override
  Future<OwnerLead> setLeadStatus(String leadId, String status) {
    return _remote.setLeadStatus(leadId, status);
  }
}
