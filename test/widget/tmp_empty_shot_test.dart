import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:homizi/ui/design/hz_social.dart';

void main() {
  final dir = Platform.environment['HOMIZI_TMP_SHOTS'];
  testWidgets('empty page shot', (tester) async {
    if (dir == null) return;
    await tester.runAsync(() async {
      for (final f in {
        'Inter': 'assets/fonts/Inter',
      }.entries) {
        final d = Directory(f.value);
        if (d.existsSync()) {
          final l = FontLoader(f.key);
          for (final x in d.listSync().whereType<File>()) {
            l.addFont(Future.value(ByteData.sublistView(x.readAsBytesSync())));
          }
          await l.load();
        }
      }
    });
    tester.view.devicePixelRatio = 2;
    tester.view.physicalSize = const Size(780, 1688);
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      RepaintBoundary(
        key: const Key('shot'),
        child: MaterialApp(
          debugShowCheckedModeBanner: false,
          home: Scaffold(
            backgroundColor: Colors.white,
            body: ListView(
              padding: const EdgeInsets.all(20),
              children: [
                HzEmptyPage(
                  art: 'glass_2bhk',
                  badge: 'New homes added daily',
                  title: 'No homes near you',
                  italic: 'yet',
                  body: 'Homes in your area show up here.',
                  steps: const [
                    ('step_areas', 'Add areas', 'Nearby localities'),
                    ('paid_tenant', 'Stretch budget', 'Even by ₹2,000'),
                    ('step_rules', 'Post a brief', 'Owners find you'),
                  ],
                  cta: 'Widen my search',
                  onCta: () {},
                ),
              ],
            ),
          ),
        ),
      ),
    );
    await tester.runAsync(() async {
      for (final e in find.byType(Image).evaluate()) {
        await precacheImage((e.widget as Image).image, e);
      }
    });
    await tester.pump(const Duration(seconds: 1));
    final b = tester.renderObject<RenderRepaintBoundary>(
      find.byKey(const Key('shot')),
    );
    await tester.runAsync(() async {
      final image = await b.toImage(pixelRatio: 2);
      final data = await image.toByteData(format: ui.ImageByteFormat.png);
      File('$dir/00-empty-home.png').writeAsBytesSync(
        data!.buffer.asUint8List(),
      );
    });
  });
}
