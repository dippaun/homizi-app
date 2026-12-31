import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:homizi/core/config/app_config.dart';
import 'package:homizi/core/config/app_config_provider.dart';
import 'package:homizi/core/routing/route_paths.dart';
import 'package:homizi/core/theme/homizi_theme.dart';
import 'package:homizi/features/profile/profile_me_screen.dart';
import 'package:homizi/features/session/session_controller.dart';
import 'package:homizi/features/session/session_state.dart';

class _Ready extends SessionController {
  @override
  SessionState build() {
    return const SessionState(
      phase: SessionPhase.ready,
      role: AccountRole.tenant,
      homiziWire: 'tenant',
      policyVersion: '2026-10-11-draft',
    );
  }
}

void main() {
  testWidgets('My answers prompt cards open an editor; closing returns', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 2200);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final router = GoRouter(
      initialLocation: RoutePaths.profile,
      routes: [
        GoRoute(
          path: RoutePaths.profile,
          builder: (context, state) => const ProfileMeScreen(),
        ),
      ],
    );
    addTearDown(router.dispose);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          appConfigProvider.overrideWithValue(
            const AppConfig(
              environment: AppEnvironment.dev,
              supabaseUrl: '',
              supabaseAnonKey: '',
              policyVersion: '2026-10-11-draft',
              demoSkipLogin: true,
            ),
          ),
          sessionProvider.overrideWith(_Ready.new),
        ],
        child: MaterialApp.router(
          theme: HomiziTheme.light(),
          routerConfig: router,
        ),
      ),
    );
    await tester.pumpAndSettle();

    // The answers live on the Edit profile page, opened from "finish".
    await tester.tap(find.byKey(const Key('profile-me-percent')));
    await tester.pumpAndSettle();
    final card = find.byKey(const Key('profile-prompt-card-sunday_at_home'));
    expect(card, findsOneWidget);
    await tester.ensureVisible(card);
    await tester.tap(card);
    await tester.pumpAndSettle();
    expect(
      find.byKey(const Key('profile-prompt-sheet-sunday_at_home')),
      findsOneWidget,
    );
    expect(
      find.byKey(const Key('profile-prompt-input-sunday_at_home')),
      findsOneWidget,
    );
    // Close the sheet: back on the same profile.
    await tester.tapAt(const Offset(195, 40));
    await tester.pumpAndSettle();
    expect(
      find.byKey(const Key('profile-prompt-sheet-sunday_at_home')),
      findsNothing,
    );
    expect(card, findsOneWidget);
  });
}
