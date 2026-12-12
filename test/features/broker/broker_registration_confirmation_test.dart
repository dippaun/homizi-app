import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:homizi/core/routing/route_paths.dart';
import 'package:homizi/core/theme/homizi_theme.dart';
import 'package:homizi/core/widgets/homizi_back.dart';
import 'package:homizi/features/broker/broker_providers.dart';
import 'package:homizi/features/broker/broker_registration_screen.dart';

void main() {
  void phone(WidgetTester tester) {
    tester.view.physicalSize = const Size(900, 2400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
  }

  Future<ProviderContainer> open(WidgetTester tester) async {
    phone(tester);
    final container = ProviderContainer();
    addTearDown(container.dispose);
    final router = GoRouter(
      initialLocation: RoutePaths.brokerRegister,
      routes: [
        GoRoute(
          path: RoutePaths.brokerRegister,
          builder: (context, state) => const BrokerRegistrationScreen(),
        ),
        GoRoute(
          path: RoutePaths.home,
          builder: (context, state) =>
              const Scaffold(body: Text('home-reached')),
        ),
        GoRoute(
          path: RoutePaths.brokerSeekers,
          builder: (context, state) =>
              const Scaffold(body: Text('seekers-reached')),
        ),
      ],
    );
    addTearDown(router.dispose);
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: MaterialApp.router(
          theme: HomiziTheme.light(),
          routerConfig: router,
        ),
      ),
    );
    await tester.pump();
    await tester.pump();
    return container;
  }

  testWidgets('a new broker sees an empty form with no made-up values', (
    tester,
  ) async {
    await open(tester);
    for (final key in [
      'broker-name',
      'broker-agency',
      'broker-rera',
      'broker-phone',
    ]) {
      final field = tester.widget<TextField>(find.byKey(Key(key)));
      expect(field.controller?.text, isEmpty, reason: key);
      expect(field.decoration?.hintText, isNull, reason: key);
    }
    expect(find.text('Years of experience: 0'), findsOneWidget);
    expect(find.textContaining('9876543210'), findsNothing);
    expect(find.textContaining('PRM/KA'), findsNothing);
    expect(find.byType(HomiziBackButton), findsOneWidget);
    expect(find.byKey(const Key('broker-open-home')), findsNothing);
    expect(find.byKey(const Key('broker-open-leads')), findsNothing);
  });

  testWidgets('saving ends on one confirmation page with one Back button', (
    tester,
  ) async {
    final container = await open(tester);
    await tester.tap(find.byKey(const Key('broker-save')));
    await tester.pump();
    expect(find.text('Enter your name.'), findsOneWidget);
    expect(find.byKey(const Key('broker-saved')), findsNothing);

    await tester.enterText(find.byKey(const Key('broker-name')), 'Test Broker');
    await tester.enterText(
      find.byKey(const Key('broker-agency')),
      'Test Realty',
    );
    await tester.ensureVisible(find.byKey(const Key('broker-city-Ahmedabad')));
    await tester.tap(find.byKey(const Key('broker-city-Ahmedabad')));
    await tester.pump();
    await tester.enterText(
      find.byKey(const Key('broker-locality')),
      'Satellite',
    );
    await tester.enterText(find.byKey(const Key('broker-phone')), '9123456780');
    await tester.ensureVisible(find.byKey(const Key('broker-save')));
    await tester.tap(find.byKey(const Key('broker-save')));
    await tester.pump();
    await tester.pump();

    expect(find.byKey(const Key('broker-registration-done')), findsOneWidget);
    expect(find.text('Your broker profile is saved.'), findsOneWidget);
    expect(find.byKey(const Key('broker-save')), findsNothing);
    expect(find.byType(HomiziBackButton), findsOneWidget);
    expect(find.byKey(const Key('broker-post-listing')), findsOneWidget);
    expect(find.byKey(const Key('broker-see-seekers')), findsOneWidget);
    final saved = await container.read(brokerGatewayProvider).load();
    expect(saved?.fullName, 'Test Broker');
    expect(saved?.cities, contains('Ahmedabad'));

    await tester.ensureVisible(find.byKey(const Key('broker-see-seekers')));
    await tester.tap(find.byKey(const Key('broker-see-seekers')));
    await tester.pumpAndSettle();
    expect(find.text('seekers-reached'), findsOneWidget);
  });
}
