import 'dart:typed_data';

import 'package:crop_your_image/crop_your_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:homizi/features/profile/photo_editor.dart';
import 'package:homizi/features/profile/profile_extras.dart';
import 'package:image/image.dart' as img;

Uint8List _jpeg(int width, int height) {
  final image = img.Image(width: width, height: height);
  img.fill(image, color: img.ColorRgb8(200, 80, 60));
  img.fillCircle(
    image,
    x: width ~/ 2,
    y: height ~/ 2,
    radius: height ~/ 4,
    color: img.ColorRgb8(250, 220, 0),
  );
  return Uint8List.fromList(img.encodeJpg(image));
}

Future<void> _open(
  WidgetTester tester,
  Uint8List bytes, {
  bool circle = false,
  required List<Uint8List?> result,
}) async {
  await tester.binding.setSurfaceSize(const Size(390, 844));
  addTearDown(() => tester.binding.setSurfaceSize(null));
  await tester.pumpWidget(
    MaterialApp(
      home: Builder(
        builder: (context) => Scaffold(
          body: Center(
            child: ElevatedButton(
              key: const Key('open-editor'),
              onPressed: () async {
                final out = await PhotoEditorPage.open(
                  context,
                  bytes,
                  circle: circle,
                );
                result.add(out);
              },
              child: const Text('open'),
            ),
          ),
        ),
      ),
    ),
  );
  await tester.tap(find.byKey(const Key('open-editor')));
  await tester.pump();
  // Decoding runs on real time, not the fake clock.
  await tester.runAsync(
    () => Future<void>.delayed(const Duration(milliseconds: 600)),
  );
  await tester.pump(const Duration(milliseconds: 500));
}

void main() {
  test('a big photo is shrunk to 1600 on its long side as a JPEG', () async {
    final out = await prepareForEditing(_jpeg(3200, 2000));
    expect(out, isNotNull);
    final decoded = img.decodeImage(out!)!;
    expect(decoded.width, 1600);
    expect(decoded.height, 1000);
    expect(out[0], 0xFF);
    expect(out[1], 0xD8);
  });

  test('a small photo keeps its size', () async {
    final out = await prepareForEditing(_jpeg(800, 600));
    final decoded = img.decodeImage(out!)!;
    expect(decoded.width, 800);
    expect(decoded.height, 600);
  });

  test('a file that is not an image is refused, not guessed at', () async {
    final out = await prepareForEditing(Uint8List.fromList([1, 2, 3, 4]));
    expect(out, isNull);
  });

  test('rotating a quarter turn swaps width and height', () async {
    final right = img.decodeImage((await rotateJpeg(_jpeg(400, 200), 1))!)!;
    expect((right.width, right.height), (200, 400));
    final left = img.decodeImage((await rotateJpeg(_jpeg(400, 200), -1))!)!;
    expect((left.width, left.height), (200, 400));
  });

  test('the profile photo is a square PNG of at most 1024 pixels', () async {
    final out = await squareAvatarPng(_jpeg(1600, 1200));
    final decoded = img.decodeImage(out!)!;
    expect(decoded.width, 1024);
    expect(decoded.height, 1024);
    expect(out[1], 0x50); // P of the PNG header
  });

  test('the ratio choices are 1:1, 4:5, 16:9 and free', () {
    expect(
      [for (final r in photoRatios) r.label],
      ['1:1', '4:5', '16:9', 'Free'],
    );
    expect(photoRatios.last.ratio, isNull);
    expect(photoRatios[1].ratio, closeTo(0.8, 1e-9));
  });

  test('saving with no signed-in person says to sign in', () async {
    final message = await ProfileMediaStore(
      null,
    ).saveBytes(Uint8List.fromList([1]), position: 1);
    expect(message, 'Sign in to add a photo.');
  });

  test('removing or moving photos when signed out says to sign in', () async {
    final store = ProfileMediaStore(null);
    expect(await store.remove(1), 'Sign in to change your photos.');
    expect(await store.move([2, 1]), 'Sign in to change your photos.');
  });

  testWidgets('the editor offers every ratio, rotate and reset', (
    tester,
  ) async {
    final result = <Uint8List?>[];
    await _open(tester, _jpeg(800, 600), result: result);
    expect(find.byKey(const Key('photo-editor')), findsOneWidget);
    for (final label in ['1:1', '4:5', '16:9', 'Free']) {
      expect(find.byKey(Key('photo-ratio-$label')), findsOneWidget);
    }
    expect(find.byKey(const Key('photo-rotate-left')), findsOneWidget);
    expect(find.byKey(const Key('photo-rotate-right')), findsOneWidget);
    expect(find.byKey(const Key('photo-reset')), findsOneWidget);
    await tester.tap(find.byKey(const Key('photo-ratio-16:9')));
    await tester.pump();
    await tester.tap(find.byKey(const Key('photo-ratio-Free')));
    await tester.pump();
    expect(find.byType(Crop), findsOneWidget);
  });

  testWidgets('the round profile photo editor has no ratio choice', (
    tester,
  ) async {
    final result = <Uint8List?>[];
    await _open(tester, _jpeg(800, 600), circle: true, result: result);
    expect(find.byKey(const Key('photo-ratio-4:5')), findsNothing);
    expect(find.byKey(const Key('photo-rotate-right')), findsOneWidget);
  });

  testWidgets('Close goes back to the screen that opened the editor', (
    tester,
  ) async {
    final result = <Uint8List?>[];
    await _open(tester, _jpeg(800, 600), result: result);
    await tester.tap(find.byKey(const Key('photo-editor-cancel')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('photo-editor')), findsNothing);
    expect(find.byKey(const Key('open-editor')), findsOneWidget);
    expect(result, [null]);
  });

  testWidgets('a file that is not a photo shows a message and no Done', (
    tester,
  ) async {
    final result = <Uint8List?>[];
    await _open(tester, Uint8List.fromList([1, 2, 3]), result: result);
    expect(
      find.textContaining('could not be opened as a photo'),
      findsOneWidget,
    );
    final done = tester.widget<TextButton>(
      find.byKey(const Key('photo-editor-done')),
    );
    expect(done.onPressed, isNull);
  });

  testWidgets('Done returns the cropped JPEG at the chosen ratio', (
    tester,
  ) async {
    final result = <Uint8List?>[];
    await _open(tester, _jpeg(1200, 800), result: result);
    bool doneEnabled() =>
        tester
            .widget<TextButton>(find.byKey(const Key('photo-editor-done')))
            .onPressed !=
        null;
    for (var i = 0; i < 20 && !doneEnabled(); i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 300)),
      );
      await tester.pump(const Duration(milliseconds: 100));
    }
    expect(doneEnabled(), isTrue);
    await tester.tap(find.byKey(const Key('photo-ratio-1:1')));
    await tester.pump();
    await tester.tap(find.byKey(const Key('photo-editor-done')));
    for (var i = 0; i < 20 && result.isEmpty; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 300)),
      );
      await tester.pump(const Duration(milliseconds: 100));
    }
    await tester.pumpAndSettle();
    expect(result.length, 1);
    final out = result.single;
    expect(out, isNotNull);
    final decoded = img.decodeImage(out!)!;
    expect((decoded.width / decoded.height - 1).abs() < 0.02, isTrue);
  });
}
