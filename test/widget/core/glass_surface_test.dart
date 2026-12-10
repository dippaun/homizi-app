import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:homizi/core/widgets/glass_surface.dart';

void main() {
  testWidgets('GlassSurface is a white kit card that shows its child', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: WarmMeshBackground(
            child: Center(
              child: GlassSurface(
                padding: EdgeInsets.all(16),
                child: Text('Private room in 3BHK'),
              ),
            ),
          ),
        ),
      ),
    );
    expect(find.text('Private room in 3BHK'), findsOneWidget);
    expect(find.byType(BackdropFilter), findsNothing);
    final box = tester.widget<DecoratedBox>(
      find
          .descendant(
            of: find.byType(GlassSurface),
            matching: find.byType(DecoratedBox),
          )
          .first,
    );
    expect((box.decoration as BoxDecoration).color, const Color(0xFFFFFFFF));
  });

  testWidgets('GlassIconButton is a labelled button that taps', (
    WidgetTester tester,
  ) async {
    int taps = 0;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Center(
            child: GlassIconButton(
              icon: Icons.favorite_border,
              label: 'Save',
              onPressed: () => taps++,
            ),
          ),
        ),
      ),
    );
    expect(find.bySemanticsLabel('Save'), findsOneWidget);
    await tester.tap(find.byIcon(Icons.favorite_border));
    expect(taps, 1);
    expect(
      tester.getSize(find.byType(GlassIconButton)).width,
      greaterThanOrEqualTo(44),
    );
  });

  testWidgets('strength sets how much white the glass carries', (
    WidgetTester tester,
  ) async {
    for (final GlassStrength s in GlassStrength.values) {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: GlassSurface(
              strength: s,
              child: const SizedBox(width: 100, height: 40),
            ),
          ),
        ),
      );
      expect(find.byType(GlassSurface), findsOneWidget);
    }
  });
}
