import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:homizi/core/config/app_config_provider.dart';
import 'package:homizi/core/ids/uuid_id.dart';
import 'package:homizi/core/supabase/missing_relation.dart';
import 'package:homizi/features/account/account_providers.dart';
import 'package:homizi/features/requirements/domain/requirement_draft.dart';
import 'package:homizi/features/roommates/demo_roommate_gateway.dart';
import 'package:homizi/features/roommates/domain/roommate_seeker.dart';
import 'package:homizi/features/roommates/domain/roommate_traits.dart';
import 'package:homizi/features/roommates/roommate_gateway.dart';
import 'package:homizi/features/roommates/roommate_profile_gateway.dart';
import 'package:homizi/features/roommates/supabase_roommate_gateway.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

final roommateGatewayProvider = Provider<RoommateGateway>((ref) {
  final config = ref.watch(appConfigProvider);
  final forceDemo = ref.watch(forceDemoModeProvider);
  final local = DemoRoommateGateway();
  if (!config.connectsToSupabase || forceDemo) {
    return local;
  }
  final remote = SupabaseRoommateGateway(Supabase.instance.client);
  if (!config.demoSkipLogin) {
    return _MissingTableRoommates(remote);
  }
  return _RoommateFallback(remote, local);
});

final roommateProfileGatewayProvider = Provider<RoommateProfileGateway>((ref) {
  final config = ref.watch(appConfigProvider);
  final forceDemo = ref.watch(forceDemoModeProvider);
  final local = DemoRoommateProfileGateway();
  if (!config.connectsToSupabase || forceDemo) {
    return local;
  }
  final remote = SupabaseRoommateProfileGateway(Supabase.instance.client);
  if (!config.demoSkipLogin) {
    return _MissingTableRoommateProfile(remote, local);
  }
  return _RoommateProfileFallback(remote, local);
});

class _RoommateFallback implements RoommateGateway {
  _RoommateFallback(this._remote, this._local);

  final RoommateGateway _remote;
  final RoommateGateway _local;

  @override
  Future<List<RoommateSeeker>> load(RoommateQuery query) async {
    try {
      return await _remote.load(query);
    } catch (_) {
      return const [];
    }
  }

  @override
  Future<RoommateScore> breakdown(RoommateSeeker seeker) async {
    try {
      return await _remote.breakdown(seeker);
    } catch (_) {
      return _local.breakdown(seeker);
    }
  }

  @override
  Future<String> like(RoommateSeeker seeker) {
    if (!isUuid(seeker.id)) {
      return _local.like(seeker);
    }
    return _remote.like(seeker);
  }

  @override
  Future<String> pass(RoommateSeeker seeker) {
    if (!isUuid(seeker.id)) {
      return _local.pass(seeker);
    }
    return _remote.pass(seeker);
  }

  @override
  Future<List<RoommateSeeker>> mutual() async {
    try {
      return await _remote.mutual();
    } catch (_) {
      return const [];
    }
  }

  @override
  Future<RoommateSeeker?> byId(String id) async {
    if (!isUuid(id)) {
      return _local.byId(id);
    }
    try {
      return await _remote.byId(id);
    } catch (_) {
      return null;
    }
  }
}

class _MissingTableRoommates implements RoommateGateway {
  _MissingTableRoommates(this._remote);

  final RoommateGateway _remote;
  bool _sample = false;

  Future<T> _orLocal<T>(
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
  Future<List<RoommateSeeker>> load(RoommateQuery query) {
    return _orLocal(() => _remote.load(query), () async => const []);
  }

  // A signed-in person never gets the sample scorer or sample people: a
  // missing table shows nothing instead.
  @override
  Future<RoommateScore> breakdown(RoommateSeeker seeker) => _orLocal(
    () => _remote.breakdown(seeker),
    () async => const RoommateScore(score: 0, rows: [], highlights: []),
  );

  @override
  Future<String> like(RoommateSeeker seeker) => _remote.like(seeker);

  @override
  Future<String> pass(RoommateSeeker seeker) => _remote.pass(seeker);

  @override
  Future<List<RoommateSeeker>> mutual() {
    return _orLocal(_remote.mutual, () async => const []);
  }

  @override
  Future<RoommateSeeker?> byId(String id) =>
      _orLocal(() => _remote.byId(id), () async => null);
}

class _MissingTableRoommateProfile implements RoommateProfileGateway {
  _MissingTableRoommateProfile(this._remote, this._local);

  final RoommateProfileGateway _remote;
  final RoommateProfileGateway _local;

  @override
  Future<void> save(
    RequirementDraft draft, {
    Map<String, dynamic> lifestyle = const {},
  }) async {
    try {
      await _remote.save(draft, lifestyle: lifestyle);
    } catch (error) {
      if (isMissingRelation(error)) {
        await _local.save(draft, lifestyle: lifestyle);
        return;
      }
      rethrow;
    }
  }
}

class _RoommateProfileFallback implements RoommateProfileGateway {
  _RoommateProfileFallback(this._remote, this._local);

  final RoommateProfileGateway _remote;
  final RoommateProfileGateway _local;

  @override
  Future<void> save(
    RequirementDraft draft, {
    Map<String, dynamic> lifestyle = const {},
  }) async {
    try {
      await _remote.save(draft, lifestyle: lifestyle);
    } catch (_) {
      await _local.save(draft, lifestyle: lifestyle);
    }
  }
}
