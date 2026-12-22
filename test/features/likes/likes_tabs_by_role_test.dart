import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:homizi/core/theme/homizi_theme.dart';
import 'package:homizi/features/likes/liked_you.dart';
import 'package:homizi/features/likes/tenant_likes_screen.dart';
import 'package:homizi/features/post_property/pg_owner_mode.dart';
import 'package:homizi/features/session/session_controller.dart';
import 'package:homizi/features/session/session_state.dart';

class _Session extends SessionController {
  _Session(this.wire);

  final String wire;

  @override
  SessionState build() {
    return SessionState(
      phase: SessionPhase.ready,
      userId: '11111111-1111-4111-8111-111111111111',
      contact: 'qa@homizi.in',
      role: wire == 'host' || wire == 'broker'
          ? AccountRole.host
          : AccountRole.tenant,
      homiziWire: wire,
    );
  }
}

class _Pg extends PgOwnerMode {
  @override
  Future<bool> build() async => true;
}

void main() {
  // Every role sees the same two top tabs. "Liked you" is the first block of
  // Liked, and only a flatmate-only search hides the Flats blocks.
  final roles = <String, ({String wire, bool pg, bool flats})>{
    'flatmate': (wire: 'roommate', pg: false, flats: false),
    'tenant': (wire: 'tenant', pg: false, flats: true),
    'owner': (wire: 'host', pg: false, flats: true),
    'broker': (wire: 'broker', pg: false, flats: true),
    'pg owner': (wire: 'host', pg: true, flats: true),
  };
  roles.forEach((label, role) {
    testWidgets('Likes shows two tabs for a $label', (tester) async {
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            sessionProvider.overrideWith(() => _Session(role.wire)),
            if (role.pg) pgOwnerModeProvider.overrideWith(_Pg.new),
            likedYouProvider.overrideWith((ref) async => const []),
          ],
          child: MaterialApp(
            theme: HomiziTheme.light(),
            home: const TenantLikesScreen(),
          ),
        ),
      );
      await tester.pump(const Duration(seconds: 1));
      await tester.pump(const Duration(seconds: 1));

      expect(find.byKey(const Key('likes-tab-liked')), findsOneWidget);
      expect(find.byKey(const Key('likes-tab-matches')), findsOneWidget);
      expect(find.byKey(const Key('likes-tab-liked-you')), findsOneWidget);
      expect(find.byKey(const Key('likes-tab-chats')), findsNothing);
      expect(
        find.byWidgetPredicate((widget) {
          final key = widget.key;
          return key is ValueKey<String> && key.value.startsWith('likes-tab-');
        }),
        findsNWidgets(3),
      );
      expect(
        find.byKey(const Key('likes-section-flats')),
        role.flats ? findsOneWidget : findsNothing,
      );
      // Liked you has its own tab.
      await tester.tap(find.byKey(const Key('likes-tab-liked-you')));
      await tester.pump(const Duration(seconds: 1));
      expect(find.byKey(const Key('likes-section-incoming')), findsOneWidget);

      await tester.tap(find.byKey(const Key('likes-tab-matches')));
      await tester.pump(const Duration(seconds: 1));
      expect(
        find.byKey(const Key('match-section-flats')),
        role.flats ? findsOneWidget : findsNothing,
      );
    });
  });
}
