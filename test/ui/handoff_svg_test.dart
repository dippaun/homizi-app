import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:homizi/ui/kit/handoff_icons.dart';
import 'package:homizi/ui/kit/handoff_svg.dart';

void main() {
  test('back chevron path keeps the HTML points', () {
    final path = parseSvgPath('M15 5 L8 12 L15 19');
    final bounds = path.getBounds();
    expect(bounds.left, 8);
    expect(bounds.top, 5);
    expect(bounds.right, 15);
    expect(bounds.bottom, 19);
  });

  test('arc command moves to the end point', () {
    final path = parseSvgPath('M195 100 L195 10 A90 90 0 0 1 273 55 Z');
    expect(path.getBounds().width, greaterThan(50));
  });

  testWidgets('handoff svg paints the back chevron', (tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: HandoffSvg(HandoffIcons.chevronBack, size: 22, label: 'Back'),
        ),
      ),
    );
    expect(find.bySemanticsLabel('Back'), findsOneWidget);
    await tester.pumpAndSettle();
  });

  testWidgets('map illustration paints without a tint', (tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: HandoffSvg(HandoffIcons.areaMap, width: 390, height: 200),
        ),
      ),
    );
    expect(find.byType(HandoffSvg), findsOneWidget);
    await tester.pumpAndSettle();
  });
}
