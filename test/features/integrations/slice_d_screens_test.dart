import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:homizi/core/theme/homizi_theme.dart';
import 'package:homizi/features/discovery/explore_screen.dart';
import 'package:homizi/features/payments/payments_screen.dart';
import 'package:homizi/features/services/domain/service_catalog.dart';
import 'package:homizi/features/services/service_request_screen.dart';
import 'package:homizi/features/verification/kyc_screen.dart';

void main() {
  Future<void> pump(WidgetTester tester, Widget child) async {
    tester.view.physicalSize = const Size(1200, 2000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    await tester.pumpWidget(
      ProviderScope(
        child: MaterialApp(theme: HomiziTheme.light(), home: child),
      ),
    );
    await tester.pump();
  }

  testWidgets('explore can switch from the list to the map', (tester) async {
    await pump(tester, const ExploreScreen());
    await tester.pump(const Duration(milliseconds: 50));
    expect(find.byKey(const Key('explore-view-toggle')), findsOneWidget);
    await tester.tap(find.text('Map'));
    await tester.pump();
    expect(find.byKey(const Key('osm-attribution')), findsOneWidget);
  });

  testWidgets('pay rent shows the demo pill and a demo result', (tester) async {
    await pump(tester, const PaymentsScreen());
    await tester.pump();
    expect(find.text('Demo only'), findsOneWidget);
    // The form starts empty now, so the person types the amount.
    await tester.enterText(find.byKey(const Key('payment-amount')), '22000');
    await tester.pump();
    await tester.tap(find.byKey(const Key('payment-start')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 20));
    final list = find
        .descendant(
          of: find.byType(ListView),
          matching: find.byType(Scrollable),
        )
        .first;
    await tester.scrollUntilVisible(
      find.byKey(const Key('payment-success')),
      200,
      scrollable: list,
    );
    expect(find.byKey(const Key('payment-success')), findsOneWidget);
    await tester.tap(find.byKey(const Key('payment-success')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 20));
    expect(find.text('Paid'), findsOneWidget);
  });

  testWidgets(
    'identity check without Digio says coming soon and invents no pass',
    (tester) async {
      await pump(tester, const KycScreen());
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 20));
      // No consent is asked while verification is unavailable.
      expect(find.byKey(const Key('kyc-consent-copy')), findsNothing);
      expect(find.textContaining('Aadhaar'), findsWidgets);
      expect(find.byKey(const Key('kyc-coming-soon')), findsOneWidget);
      expect(find.text('Aadhaar verified'), findsNothing);
      expect(find.textContaining('123456789012'), findsNothing);
    },
  );

  testWidgets('a cleaning request says a partner will call', (tester) async {
    await pump(tester, const ServiceRequestScreen(kind: ServiceKind.cleaning));
    await tester.pump();
    expect(find.textContaining('HOMIZI partner'), findsWidgets);
    await tester.enterText(
      find.byKey(const Key('service-from')),
      'Koramangala',
    );
    await tester.tap(find.byKey(const Key('service-consent')));
    await tester.pump();
    await tester.tap(find.byKey(const Key('service-submit')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 20));
    expect(find.byKey(const Key('service-note')), findsOneWidget);
    expect(find.textContaining('not a confirmed booking'), findsWidgets);
  });
}
