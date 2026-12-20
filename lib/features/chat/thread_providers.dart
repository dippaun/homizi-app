import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:homizi/core/config/app_config_provider.dart';
import 'package:homizi/core/ids/uuid_id.dart';
import 'package:homizi/features/account/account_providers.dart';
import 'package:homizi/features/chat/demo_thread_gateway.dart';
import 'package:homizi/features/chat/domain/thread_state.dart';
import 'package:homizi/features/chat/supabase_thread_gateway.dart';
import 'package:homizi/features/chat/thread_gateway.dart';
import 'package:homizi/features/session/session_controller.dart';
import 'package:homizi/features/session/session_state.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

final threadGatewayProvider = Provider<ThreadGateway>((ref) {
  final config = ref.watch(appConfigProvider);
  final forceDemo = ref.watch(forceDemoModeProvider);
  final session = ref.watch(sessionProvider);
  final signedIn =
      session.phase == SessionPhase.ready &&
      session.userId != null &&
      session.userId!.isNotEmpty;
  if (!config.connectsToSupabase || forceDemo) {
    return DemoThreadGateway(seedDemoInbox: true);
  }
  // Staging and live: no made-up chats before sign-in, only an empty inbox.
  if (!signedIn) {
    return DemoThreadGateway();
  }
  return RoutingThreadGateway(
    SupabaseThreadGateway(Supabase.instance.client),
    DemoThreadGateway(),
  );
});

/// Real match uuids use Supabase. A signed-in person never gets an on-device
/// thread: a non-uuid match id is a real error, not a practice chat.
class RoutingThreadGateway implements ThreadGateway {
  RoutingThreadGateway(this._remote, this._local);

  final ThreadGateway _remote;
  final DemoThreadGateway _local;

  bool _demo(String matchId) => !isUuid(matchId);

  static const _notOnServer = ThreadFailure(
    'This chat is not on the server. Go back and open it again.',
  );

  @override
  Future<ThreadSnapshot> load(String matchId) {
    if (_demo(matchId)) {
      return Future.error(_notOnServer);
    }
    return _remote.load(matchId);
  }

  @override
  Future<ThreadSnapshot> send(String matchId, String body) {
    if (_demo(matchId)) {
      return Future.error(_notOnServer);
    }
    return _remote.send(matchId, body);
  }

  @override
  Future<ThreadSnapshot> requestVisit(String matchId, List<DateTime> slots) {
    if (_demo(matchId)) {
      return Future.error(_notOnServer);
    }
    return _remote.requestVisit(matchId, slots);
  }

  @override
  Future<ThreadSnapshot> proposeVisitTime(
    String visitId,
    List<DateTime> slots,
  ) {
    if (_local.knowsVisit(visitId)) {
      return _local.proposeVisitTime(visitId, slots);
    }
    return _remote.proposeVisitTime(visitId, slots);
  }

  @override
  Future<ThreadSnapshot> respondVisit(String visitId, String status) {
    if (_local.knowsVisit(visitId)) {
      return _local.respondVisit(visitId, status);
    }
    return _remote.respondVisit(visitId, status);
  }

  @override
  Stream<ChatMessage> watchMessages(String matchId) {
    if (_demo(matchId)) {
      return Stream<ChatMessage>.error(_notOnServer);
    }
    return _remote.watchMessages(matchId);
  }

  @override
  Future<List<ConversationPreview>> listConversations() {
    return _remote.listConversations();
  }

  @override
  Future<void> markRead(String matchId) {
    if (_demo(matchId)) {
      return _local.markRead(matchId);
    }
    return _remote.markRead(matchId);
  }

  @override
  Stream<void> watchInbox() => _remote.watchInbox();
}
