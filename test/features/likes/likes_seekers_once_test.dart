import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:homizi/core/supabase/live_social.dart';
import 'package:homizi/core/theme/homizi_theme.dart';
import 'package:homizi/features/likes/tenant_likes_screen.dart';
import 'package:homizi/features/roommates/demo_roommate_gateway.dart';
import 'package:homizi/features/roommates/domain/roommate_seeker.dart';
import 'package:homizi/features/roommates/finder/finder_controller.dart';
import 'package:homizi/features/session/session_controller.dart';
import 'package:homizi/features/session/session_state.dart';

void main() {
  testWidgets('one Likes visit lists roommate seekers once', (tester) async {
    final gateway = _CountingGateway();
    // One row stream per live table. Supabase sends the current rows first.
    final tables = [
      for (final _ in liveSocialTables) StreamController<Object?>.broadcast(),
    ];
    addTearDown(() async {
      for (final table in tables) {
        await table.close();
      }
    });
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          sessionProvider.overrideWith(_SignedIn.new),
          finderSourceProvider.overrideWithValue(LiveFinderSource(gateway)),
          finderLiveChangesProvider.overrideWithValue(
            liveTableChanges([for (final table in tables) () => table.stream]),
          ),
        ],
        child: MaterialApp(
          theme: HomiziTheme.light(),
          home: const TenantLikesScreen(),
        ),
      ),
    );
    await tester.pump();
    // The snapshots land apart, so the 400 ms debounce cannot merge them.
    for (final table in tables) {
      table.add(const <Object?>[]);
      await tester.pump(const Duration(milliseconds: 600));
    }
    await tester.pump(const Duration(seconds: 1));

    expect(find.byKey(const Key('tenant-likes-screen')), findsOneWidget);
    expect(gateway.loads, 1);
    // Chats lives in the footer; the top bar keeps only Liked and Matches.
    expect(find.byKey(const Key('likes-tab-liked')), findsOneWidget);
    expect(find.byKey(const Key('likes-tab-matches')), findsOneWidget);
    expect(find.byKey(const Key('likes-tab-chats')), findsNothing);

    // A real change after the snapshot still refreshes the deck.
    tables.first.add(const <Object?>[]);
    await tester.pump(const Duration(seconds: 1));
    expect(gateway.loads, 2);
  });
}

/// Stands in for the live gateway. Each [load] is one list_roommate_seekers.
/// No seekers comes back, the case that used to reload on every rebuild.
class _CountingGateway extends DemoRoommateGateway {
  var loads = 0;

  @override
  Future<List<RoommateSeeker>> load(RoommateQuery query) async {
    loads++;
    return const [];
  }
}

class _SignedIn extends SessionController {
  @override
  SessionState build() {
    return const SessionState(
      phase: SessionPhase.ready,
      userId: '11111111-1111-4111-8111-111111111111',
      contact: 'qa@homizi.in',
      role: AccountRole.tenant,
      homiziWire: 'roommate',
    );
  }
}
