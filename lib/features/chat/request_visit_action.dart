import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:homizi/core/l10n/translate.dart';
import 'package:homizi/core/routing/route_paths.dart';
import 'package:homizi/features/chat/domain/chat_rules.dart';
import 'package:homizi/features/chat/thread_gateway.dart';
import 'package:homizi/features/chat/thread_providers.dart';
import 'package:homizi/features/chat/visit_from_direct_chat.dart';

/// A tenant asks the home's owner for a visit through the match they share.
///
/// It calls the same `request_visit` the match chat uses, so the owner gets
/// the request and that tenant's lead on the home moves to Visit booked on the
/// server. An open request of yours on this match is not sent twice. Then the
/// match chat opens, where the owner's answer shows. Back returns to the
/// screen the tenant started from.
Future<void> requestVisitFromMatch(
  BuildContext context,
  WidgetRef ref, {
  required String matchId,
  String? name,
  String? title,
  String? otherUserId,
  String? avatar,
}) async {
  final gateway = ref.read(threadGatewayProvider);
  try {
    final thread = await gateway.load(matchId);
    final open = thread.visits.any((visit) => visit.mine && visit.isOpen);
    if (!open) {
      await gateway.requestVisit(matchId, defaultVisitSlots(DateTime.now()));
    }
  } on Object catch (error) {
    if (!context.mounted) {
      return;
    }
    final text = error is ThreadFailure
        ? error.message
        : visitOfferError(error);
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(homiziText(context, text))));
    return;
  }
  if (!context.mounted) {
    return;
  }
  await context.push(
    RoutePaths.chat(
      matchId,
      name: name,
      title: title,
      otherUserId: otherUserId,
      avatar: avatar,
    ),
  );
}
