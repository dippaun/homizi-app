import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:homizi/core/config/app_config_provider.dart';
import 'package:homizi/features/account/account_providers.dart';
import 'package:homizi/features/matching/match_ai.dart';
import 'package:homizi/features/matching/match_ai_client.dart';
import 'package:homizi/features/matching/match_ai_facts.dart';
import 'package:homizi/features/office/office_repository.dart';
import 'package:homizi/features/priorities/priority_preferences.dart';
import 'package:homizi/features/roles/role_provider.dart';
import 'package:homizi/features/roommates/roomie/roomie_store.dart';
import 'package:homizi/features/session/session_controller.dart';
import 'package:homizi/features/session/sign_in_source.dart';

/// Profile saves and priority saves ping this. The binder refreshes.
class MatchAiSignals extends ChangeNotifier {
  MatchAiSignals._();

  static final instance = MatchAiSignals._();

  void ping() => notifyListeners();
}

final matchAiClientProvider = Provider<MatchAiClient>((ref) {
  return MatchAiClient();
});

class MatchAiProfileController extends Notifier<MatchAiProfile?> {
  Future<void>? _flight;
  String? _hash;
  var _again = false;

  @override
  MatchAiProfile? build() {
    ref.keepAlive();
    ref.listen(sessionProvider.select((session) => session.userId), (
      previous,
      next,
    ) {
      if (previous != next) {
        _hash = null;
        state = null;
        ref.read(matchAiClientProvider).memory.clearUser(previous ?? '');
      }
    });
    return null;
  }

  void request() {
    if (_flight != null) {
      _again = true;
      return;
    }
    _flight = _sync().whenComplete(() {
      _flight = null;
      if (_again) {
        _again = false;
        request();
      }
    });
  }

  Future<void> _sync() async {
    if (!ref.read(signedInProvider)) {
      state = null;
      return;
    }
    final config = ref.read(appConfigProvider);
    if (!config.connectsToSupabase || ref.read(forceDemoModeProvider)) {
      return;
    }
    final userId = ref.read(sessionProvider).userId ?? '';
    if (userId.isEmpty) {
      return;
    }
    var bio = '';
    try {
      bio = (await ref.read(accountGatewayProvider).loadTenantProfile()).bio;
    } on Object {
      bio = '';
    }
    final priorities = ref.read(searchPrioritiesProvider);
    final host = ref.read(hostTenantPrioritiesProvider);
    final office = ref.read(officeRepositoryProvider).primary;
    final answered = matchAiAnswered(
      priorities: priorities,
      host: host,
      hostRole: matchAiHostRole(ref.read(currentRoleProvider)),
      office: office,
    );
    final text = matchAiBio(bio, priorities.lifestyleNote);
    final officeLabel = office?.label.trim() ?? '';
    final hash = matchAiAnswersHash(
      answered: answered,
      bio: text,
      office: officeLabel,
    );
    if (_hash == hash && state != null && state!.userId == userId) {
      return;
    }
    _hash = hash;
    final profile = await ref
        .read(matchAiClientProvider)
        .profile(
          userId: userId,
          answered: answered,
          bio: text,
          office: officeLabel,
        );
    if (profile == null || profile.userId != userId) {
      return;
    }
    state = profile;
  }
}

final matchAiProfileProvider =
    NotifierProvider<MatchAiProfileController, MatchAiProfile?>(
      MatchAiProfileController.new,
    );

final matchAiInsightProvider = FutureProvider.autoDispose
    .family<MatchAiInsight?, MatchAiRequest>((ref, request) async {
      if (!ref.watch(signedInProvider)) {
        return null;
      }
      final config = ref.watch(appConfigProvider);
      if (!config.connectsToSupabase || ref.watch(forceDemoModeProvider)) {
        return null;
      }
      final userId = ref.watch(sessionProvider).userId ?? '';
      if (userId.isEmpty) {
        return null;
      }
      return ref
          .read(matchAiClientProvider)
          .explain(userId: userId, request: request);
    });
