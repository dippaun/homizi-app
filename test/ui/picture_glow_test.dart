import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:homizi/ui/design/hz.dart';
import 'package:homizi/ui/design/hz_batch4.dart';
import 'package:homizi/ui/design/hz_signup.dart';
import 'package:homizi/ui/kit/picture_glow.dart';

const _asset = 'assets/images/choice/step_areas.webp';

Future<void> _pump(WidgetTester tester, Widget child) => tester.pumpWidget(
  MaterialApp(
    home: Scaffold(body: Center(child: child)),
  ),
);

/// Box shadows inside [root]. Around a see-through picture each one shows as
/// a coloured square.
int _boxShadows(WidgetTester tester, Finder root) {
  final boxes = tester.widgetList<DecoratedBox>(
    find.descendant(of: root, matching: find.byType(DecoratedBox)),
  );
  return boxes.where((box) {
    final decoration = box.decoration;
    return decoration is BoxDecoration &&
        (decoration.boxShadow?.isNotEmpty ?? false);
  }).length;
}

void main() {
  testWidgets('a HOMIZI picture has no box shadow behind it', (tester) async {
    await _pump(tester, const HzArt('step_areas', size: 56));

    expect(_boxShadows(tester, find.byType(HzArt)), 0);
    expect(tester.getSize(find.byType(HzArt)), const Size(56, 56));
  });

  testWidgets('the glow shows only when picked and keeps the size', (
    tester,
  ) async {
    const picture = SizedBox(width: 60, height: 40);
    await _pump(tester, const PictureGlow(show: false, child: picture));
    expect(find.byType(ImageFiltered), findsNothing);
    expect(tester.getSize(find.byType(PictureGlow)), const Size(60, 40));

    await _pump(tester, const PictureGlow(show: true, child: picture));
    expect(find.byType(ImageFiltered), findsOneWidget);
    expect(tester.getSize(find.byType(PictureGlow)), const Size(60, 40));
  });

  testWidgets('picked sign-up pictures glow by shape, not as a square', (
    tester,
  ) async {
    await _pump(
      tester,
      const Column(
        children: [
          HzGlowArtBox(asset: _asset, selected: true),
          HzGlowArt(asset: _asset, selected: true, width: 60, height: 50),
        ],
      ),
    );

    expect(_boxShadows(tester, find.byType(HzGlowArtBox)), 0);
    expect(_boxShadows(tester, find.byType(HzGlowArt)), 0);
    expect(find.byType(ImageFiltered), findsNWidgets(2));
  });
}
