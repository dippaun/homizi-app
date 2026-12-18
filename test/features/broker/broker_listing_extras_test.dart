import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:homizi/core/theme/homizi_colors.dart';
import 'package:homizi/features/broker_flow/broker_listing_extras.dart';

void main() {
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
