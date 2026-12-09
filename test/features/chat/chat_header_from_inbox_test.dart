import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:homizi/features/chat/chat_screen.dart';
import 'package:homizi/features/chat/demo_thread_gateway.dart';
import 'package:homizi/features/chat/domain/thread_state.dart';
import 'package:homizi/features/chat/thread_providers.dart';

class _InboxGateway extends DemoThreadGateway {
  @override
  Future<List<ConversationPreview>> listConversations() async => [
    ConversationPreview(
      matchId: 'match-9',
      name: 'Arjun Mehta',
      lastMessage: 'Hello',
      lastAt: DateTime(2026, 12, 9),
      unread: 0,
      listingTitle: 'Sunny 2 BHK near Forum Mall, Koramangala',
    ),
  ];
}

void main() {
  testWidgets('a chat opened with only a match id shows the other name', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(800, 1600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          threadGatewayProvider.overrideWith((ref) => _InboxGateway()),
        ],
        child: const MaterialApp(home: ChatScreen(matchId: 'match-9')),
      ),
    );
    await tester.pump();
    await tester.pump();
    await tester.pump();

    expect(find.text('Arjun Mehta'), findsOneWidget);
    expect(find.text('Match'), findsNothing);
    expect(
      find.text('Sunny 2 BHK near Forum Mall, Koramangala'),
      findsOneWidget,
    );
  });
}
