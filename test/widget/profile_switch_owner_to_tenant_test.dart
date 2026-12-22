import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:homizi/app.dart';
import 'package:homizi/core/config/app_config.dart';
import 'package:homizi/core/config/app_config_provider.dart';
import 'package:homizi/core/routing/app_router.dart';
import 'package:homizi/core/routing/route_paths.dart';
import 'package:homizi/features/post_property/pg_owner_mode.dart';
import 'package:homizi/features/profile_create/own_verification.dart';
import 'package:homizi/features/profile_create/public_profile.dart';
import 'package:homizi/features/session/session_controller.dart';
import 'package:homizi/features/session/session_state.dart';

Future<ProviderContainer> _boot(WidgetTester tester) async {
  tester.view.physicalSize = const Size(390, 844);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  final container = ProviderContainer(
    overrides: [
      appConfigProvider.overrideWithValue(
        AppConfig.parse(
          rawEnvironment: 'staging',
          supabaseUrl: '',
          supabaseAnonKey: '',
          policyVersion: '2026-10-11-draft',
          stagingPasswordAuth: true,
          stagingTestPassword: 'REDACTED_STAGING_PASSWORD',
          demoSkipLogin: true,
        ),
      ),
    ],
  );
  addTearDown(container.dispose);
  container
      .read(ownVerificationProvider.notifier)
      .replace(PublicProfile.verifiedDemo);
  await tester.pumpWidget(
    UncontrolledProviderScope(container: container, child: const HomiziApp()),
  );
  await tester.pump();
  await container.read(sessionProvider.notifier).finishBoot();
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 50));
  return container;
}

Future<void> _settle(WidgetTester tester) async {
  for (var i = 0; i < 12; i++) {
    await tester.pump(const Duration(milliseconds: 50));
  }
}

void main() {
  // Reported live: switching the profile role from Owner to Tenant crashed
  // the tab. This walks the same steps the profile's Switch role sheet
  // takes (save the role, turn the PG bar off, open the tenant questions,
  // come back to Profile) and fails on any exception.
  testWidgets('an owner switches to tenant from Profile without a crash', (
    tester,
  ) async {
    final container = await _boot(tester);
    final session = container.read(sessionProvider.notifier);
    final router = container.read(routerProvider);

    expect(await session.selectPrimaryRole('host'), isNull);
    expect(container.read(sessionProvider).role, AccountRole.host);
    router.go(RoutePaths.profile);
    await _settle(tester);
    expect(tester.takeException(), isNull);
    expect(find.byKey(const Key('profile-me')), findsOneWidget);

    // The Switch role sheet opens from the account card and closes cleanly.
    final row = find.text('Switch role');
    final list = find
        .descendant(
          of: find.byKey(const Key('profile-me')),
          matching: find.byType(Scrollable),
        )
        .first;
    await tester.scrollUntilVisible(row, 300, scrollable: list);
    // Lift the row clear of the bottom edge before tapping it.
    await tester.drag(list, const Offset(0, -200));
    await tester.pump();
    await tester.tap(row);
    await _settle(tester);
    expect(find.byKey(const Key('profile-switch-role-sheet')), findsOneWidget);
    await tester.tap(find.byKey(const Key('profile-switch-role-tenant')));
    await _settle(tester);
    expect(tester.takeException(), isNull);

    // What the sheet does after picking Tenant.
    expect(await session.selectPrimaryRole('tenant'), isNull);
    await container.read(pgOwnerModeProvider.notifier).disable();
    await tester.pump();
    final opened = router.push(
      '${RoutePaths.registerPlan}?role=tenant&after=profile',
    );
    await _settle(tester);
    expect(tester.takeException(), isNull);
    router.pop();
    await opened;
    await _settle(tester);
    expect(tester.takeException(), isNull);

    expect(container.read(sessionProvider).role, AccountRole.tenant);
    expect(container.read(sessionProvider).homiziWire, 'tenant');
    expect(find.byKey(const Key('profile-me')), findsOneWidget);

    router.go(RoutePaths.home);
    await _settle(tester);
    expect(tester.takeException(), isNull);
    // The tenant plan polls up to 6 real seconds for a hosted user (it
    // reads the wall clock). Let that poll end before the test does.
    for (var i = 0; i < 8; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(seconds: 1)),
      );
      await tester.pump(const Duration(milliseconds: 200));
    }
    expect(tester.takeException(), isNull);
  });
}
