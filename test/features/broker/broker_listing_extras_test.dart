import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:homizi/core/theme/homizi_colors.dart';
import 'package:homizi/features/broker_flow/broker_listing_extras.dart';

void main() {
  testWidgets('owner authorisation starts off and is set by the toggle', (
    tester,
  ) async {
    final container = ProviderContainer();
    addTearDown(container.dispose);
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: const MaterialApp(
          home: Scaffold(
            body: SingleChildScrollView(child: BrokerOwnerAuthorisation()),
          ),
        ),
      ),
    );
    expect(
      container.read(brokerListingExtrasProvider).ownerAuthorised,
      isFalse,
    );
    expect(find.text('Upload authorisation'), findsOneWidget);
    await tester.tap(find.byKey(const Key('broker-owner-auth-toggle')));
    await tester.pump();
    expect(container.read(brokerListingExtrasProvider).ownerAuthorised, isTrue);
    await tester.tap(find.byKey(const Key('broker-owner-auth-upload')));
    await tester.pump();
    final extras = container.read(brokerListingExtrasProvider);
    expect(extras.authorisationName, 'owner-authorisation.pdf');
    expect(find.text('owner-authorisation.pdf'), findsOneWidget);
  });

  testWidgets('the Listed by Broker badge is ink on a pale wash', (
    tester,
  ) async {
    await tester.pumpWidget(
      const MaterialApp(home: Scaffold(body: ListedByBrokerBadge())),
    );
    expect(find.text('Listed by Broker'), findsOneWidget);
    final text = tester.widget<Text>(find.text('Listed by Broker'));
    expect(text.style?.color, HomiziColors.ink);
    final box = tester.widget<Container>(
      find.byKey(const Key('broker-listed-badge')),
    );
    final decoration = box.decoration as BoxDecoration;
    expect(decoration.color, HomiziColors.accentWash);
  });
}
