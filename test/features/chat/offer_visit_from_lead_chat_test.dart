import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:homizi/core/theme/homizi_theme.dart';
import 'package:homizi/features/chat/demo_thread_gateway.dart';
import 'package:homizi/features/chat/direct_chat_screen.dart';
import 'package:homizi/features/chat/domain/thread_state.dart';
import 'package:homizi/features/chat/open_profile_chat.dart';
import 'package:homizi/features/chat/thread_providers.dart';
import 'package:homizi/features/chat/visit_from_direct_chat.dart';

const _tenant = '22222222-2222-4222-8222-222222222222';
const _home = '33333333-3333-4333-8333-333333333333';
const _match = '44444444-4444-4444-8444-444444444444';

void main() {
  test('a lead chat link carries visits=1; other chats do not', () {
    final lead = Uri.parse(
      directChatLocation(
        otherUserId: _tenant,
        listingId: _home,
        offerVisits: true,
      ),
    );
    expect(lead.queryParameters['visits'], '1');
    final plain = Uri.parse(directChatLocation(otherUserId: _tenant));
    expect(plain.queryParameters.containsKey('visits'), isFalse);
  });

  testWidgets('Offer visit times opens the match chat with times sent', (
    tester,
  ) async {
    final threads = _Threads();
    await _pump(
      tester,
      threads: threads,
      opener: (_) async => const VisitMatch(matchId: _match),
    );
    await tester.tap(find.byKey(const Key('offer-visit-times')));
    await tester.pumpAndSettle();

    expect(threads.requested, [_match]);
    expect(threads.slots.length, inInclusiveRange(1, 3));
    expect(find.byKey(const Key('match-chat-page')), findsOneWidget);
    expect(find.text('match=$_match'), findsOneWidget);
  });

  testWidgets('without the tenant\'s interest the owner is told why', (
    tester,
  ) async {
    final threads = _Threads();
    await _pump(
      tester,
      threads: threads,
      opener: (_) async => const VisitMatch(
        message:
            'Visit times open once this tenant has shown interest in your home.',
      ),
    );
    await tester.tap(find.byKey(const Key('offer-visit-times')));
    await tester.pumpAndSettle();

    expect(threads.requested, isEmpty);
    expect(find.byKey(const Key('match-chat-page')), findsNothing);
    expect(
      find.text(
        'Visit times open once this tenant has shown interest in your home.',
      ),
      findsOneWidget,
    );
  });

  testWidgets('no Offer visit times button outside a lead chat', (
    tester,
  ) async {
    await _pump(
      tester,
      threads: _Threads(),
      opener: (_) async => const VisitMatch(matchId: _match),
      offerVisits: false,
    );
    expect(find.byKey(const Key('offer-visit-times')), findsNothing);
  });
}

Future<void> _pump(
  WidgetTester tester, {
  required _Threads threads,
  required VisitMatchOpener opener,
  bool offerVisits = true,
}) async {
  final router = GoRouter(
    routes: [
      GoRoute(
        path: '/',
        builder: (context, state) => DirectChatScreen(
          otherUserId: _tenant,
          otherName: 'Ananya',
          listingId: _home,
          listingTitle: 'Sunny 2 BHK near Forum Mall, Koramangala',
          offerVisits: offerVisits,
        ),
      ),
      GoRoute(
        path: '/matches/:id/chat',
        builder: (context, state) => Scaffold(
          key: const Key('match-chat-page'),
          body: Text('match=${state.pathParameters['id']}'),
        ),
      ),
    ],
  );
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        threadGatewayProvider.overrideWithValue(threads),
        visitMatchOpenerProvider.overrideWithValue(opener),
      ],
      child: MaterialApp.router(
        theme: HomiziTheme.light(),
        routerConfig: router,
      ),
    ),
  );
  await tester.pumpAndSettle();
}

class _Threads extends DemoThreadGateway {
  final requested = <String>[];
  var slots = <DateTime>[];

  @override
  Future<ThreadSnapshot> requestVisit(
    String matchId,
    List<DateTime> slots,
  ) async {
    requested.add(matchId);
    this.slots = slots;
    return ThreadSnapshot.empty;
  }
}
