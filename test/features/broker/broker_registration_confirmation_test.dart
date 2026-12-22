import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:homizi/core/routing/route_paths.dart';
import 'package:homizi/core/theme/homizi_theme.dart';
import 'package:homizi/core/widgets/homizi_back.dart';
import 'package:homizi/features/broker/broker_providers.dart';
import 'package:homizi/features/broker/broker_registration_screen.dart';
import 'package:homizi/ui/design/hz_final_broker.dart';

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
      // Only the RERA box carries the canvas "Optional" hint.
      expect(
        field.decoration?.hintText,
        key == 'broker-rera' ? 'Optional' : isNull,
        reason: key,
      );
    }
    // The canvas experience chips, none chosen for a new broker.
    final years = tester.widget<HzBrokerYears>(
      find.byKey(const Key('broker-years')),
    );
    expect(years.selected, isNull);
    for (final label in hzBrokerYearChips) {
      expect(find.text(label), findsOneWidget);
    }
    expect(find.byKey(const Key('broker-avatar')), findsOneWidget);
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
    await tester.ensureVisible(find.byKey(const Key('broker-years-2')));
    await tester.tap(find.byKey(const Key('broker-years-2')));
    await tester.pump();
    expect(
      tester
          .widget<HzBrokerYears>(find.byKey(const Key('broker-years')))
          .selected,
      2,
    );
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
    // The 6–10 chip saves a representative 8 years.
    expect(saved?.yearsExperience, 8);

    await tester.ensureVisible(find.byKey(const Key('broker-see-seekers')));
    await tester.tap(find.byKey(const Key('broker-see-seekers')));
    await tester.pumpAndSettle();
    expect(find.text('seekers-reached'), findsOneWidget);
  });

  test('a saved number of years selects the chip that covers it', () {
    expect(hzBrokerYearChipFor(0), 0);
    expect(hzBrokerYearChipFor(2), 0);
    expect(hzBrokerYearChipFor(3), 1);
    expect(hzBrokerYearChipFor(5), 1);
    expect(hzBrokerYearChipFor(8), 2);
    expect(hzBrokerYearChipFor(10), 2);
    expect(hzBrokerYearChipFor(11), 3);
    expect(hzBrokerYearChipFor(40), 3);
    for (var i = 0; i < hzBrokerYearValues.length; i++) {
      expect(hzBrokerYearChipFor(hzBrokerYearValues[i]), i);
    }
  });
}
