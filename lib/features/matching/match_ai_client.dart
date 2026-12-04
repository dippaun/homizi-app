import 'package:homizi/features/matching/match_ai.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// Remembers one profile and one explanation per answers hash.
class MatchAiMemory {
  final _profiles = <String, MatchAiProfile>{};
  final _insights = <String, MatchAiInsight>{};
  var disabled = false;

  MatchAiProfile? profile(String userId, String hash) {
    return _profiles['$userId|$hash'];
  }

  void rememberProfile(MatchAiProfile profile) {
    _profiles['${profile.userId}|${profile.answersHash}'] = profile;
  }

  MatchAiInsight? insight(String userId, String cacheKey) {
    return _insights['$userId|$cacheKey'];
  }

  void rememberInsight(String userId, String cacheKey, MatchAiInsight insight) {
    _insights['$userId|$cacheKey'] = insight;
  }

  void clearUser(String userId) {
    _profiles.removeWhere((key, _) => key.startsWith('$userId|'));
    _insights.removeWhere((key, _) => key.startsWith('$userId|'));
  }
}

class MatchAiClient {
  MatchAiClient({MatchAiMemory? memory, this.invoke})
    : memory = memory ?? MatchAiMemory();

  final MatchAiMemory memory;

  /// Tests pass this. The app uses the Supabase function.
  final Future<Object?> Function(Map<String, Object?> body)? invoke;

  Future<MatchAiProfile?> profile({
    required String userId,
    required Map<String, String> answered,
    required String bio,
    String office = '',
  }) async {
    if (memory.disabled || userId.isEmpty) {
      return null;
    }
    final hash = matchAiAnswersHash(
      answered: answered,
      bio: bio,
      office: office,
    );
    final cached = memory.profile(userId, hash);
    if (cached != null) {
      return cached;
    }
    final raw = await _post({
      'mode': 'profile',
      'answered': answered,
      'viewer_bio': bio,
      if (office.trim().length >= 2) 'office_label': office.trim(),
    });
    if (raw == null) {
      return null;
    }
    final profile = sanitizeMatchAiProfile(
      userId: userId,
      answersHash: hash,
      answered: answered,
      bio: bio,
      raw: raw,
    );
    if (profile != null) {
      memory.rememberProfile(profile);
    }
    return profile;
  }

  Future<MatchAiInsight?> explain({
    required String userId,
    required MatchAiRequest request,
  }) async {
    if (memory.disabled || userId.isEmpty) {
      return null;
    }
    final cached = memory.insight(userId, request.cacheKey);
    if (cached != null) {
      return cached;
    }
    final raw = await _post(request.toJson());
    if (raw == null) {
      return null;
    }
    final place = request.place;
    final insight = sanitizeMatchAiInsight(
      raw: raw,
      bio: request.viewerBio,
      answered: request.viewer,
      hasOffice: place?.hasOffice ?? false,
      hasCommute: place?.hasCommute ?? false,
      nearby: place?.nearby ?? const [],
      commuteText: place?.commuteLabel ?? '',
    );
    if (insight != null) {
      memory.rememberInsight(userId, request.cacheKey, insight);
    }
    return insight;
  }

  Future<Object?> _post(Map<String, Object?> body) async {
    try {
      final send = invoke;
      final data = send != null
          ? await send(body)
          : (await Supabase.instance.client.functions.invoke(
              'match-ai',
              body: body,
            )).data;
      if (data is! Map) {
        return null;
      }
      if (data['ok'] != true) {
        if (data['reason'] == 'unconfigured') {
          memory.disabled = true;
        }
        return null;
      }
      return data;
    } on Object {
      return null;
    }
  }
}
