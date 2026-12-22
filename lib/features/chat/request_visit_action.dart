import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:homizi/core/l10n/translate.dart';
import 'package:homizi/core/routing/route_paths.dart';
import 'package:homizi/features/chat/thread_gateway.dart';
import 'package:homizi/features/chat/thread_providers.dart';
import 'package:homizi/features/chat/visit_booking_screen.dart';
import 'package:homizi/features/chat/visit_from_direct_chat.dart';

/// A tenant asks the home's owner for a visit through the match they share.
///
/// It calls the same `request_visit` the match chat uses, so the owner gets
/// the request and that tenant's lead on the home moves to Visit booked on the
/// server. An open request of yours on this match is not sent twice. Then the
/// match chat opens, where the owner's answer shows. Back returns to the
/// screen the tenant started from.
///
/// A new request first opens the canvas Book a visit page, where the tenant
/// picks a day and one to three times, then the Visit requested page.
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
  var sent = <DateTime>[];
  try {
    final thread = await gateway.load(matchId);
    final open = thread.visits.any((visit) => visit.mine && visit.isOpen);
    if (!open) {
      if (!context.mounted) {
        return;
      }
      final slots = await VisitBookingScreen.pick(
        context,
        name: name,
        title: title,
        avatar: avatar,
      );
      if (slots == null || slots.isEmpty) {
        return;
      }
      await gateway.requestVisit(matchId, slots);
      sent = slots;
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
  if (sent.isNotEmpty) {
    final toChat = await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (done) => VisitDoneScreen(
          slots: sent,
          name: name,
          title: title,
          onChat: () => Navigator.of(done).pop(true),
        ),
      ),
    );
    if (toChat != true || !context.mounted) {
      return;
    }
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
