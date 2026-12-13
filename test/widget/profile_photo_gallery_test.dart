import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:homizi/features/profile/profile_photo_gallery.dart';

void main() {
  const urls = [
    'https://example.test/a.jpg',
    'https://example.test/b.jpg',
    'https://example.test/c.jpg',
  ];

  Widget host(Widget child) => MaterialApp(
    home: Scaffold(body: SizedBox(width: 390, child: child)),
  );

  testWidgets('the cover pages through every photo, not just one', (
    tester,
  ) async {
    await tester.pumpWidget(
      host(
        const ProfilePhotoGallery(
          urls: urls,
          fallback: SizedBox(key: Key('fallback')),
        ),
      ),
    );
    expect(find.text('1/3'), findsOneWidget);
    expect(find.byKey(const Key('fallback')), findsNothing);

    await tester.drag(
      find.byKey(const Key('profile-gallery')),
      const Offset(-360, 0),
    );
    await tester.pumpAndSettle();
    expect(find.text('2/3'), findsOneWidget);
  });

  testWidgets('no photos shows the fallback cover', (tester) async {
    await tester.pumpWidget(
      host(
        const ProfilePhotoGallery(
          urls: [],
          fallback: SizedBox(key: Key('fallback')),
        ),
      ),
    );
    expect(find.byKey(const Key('fallback')), findsOneWidget);
    expect(find.byKey(const Key('profile-gallery-count')), findsNothing);
  });

  testWidgets('a grid photo opens the full-screen viewer with Back', (
    tester,
  ) async {
    await tester.pumpWidget(host(const ProfilePhotoGrid(urls: urls)));
    expect(find.byKey(const Key('profile-grid-photo-2')), findsOneWidget);

    await tester.tap(find.byKey(const Key('profile-grid-photo-1')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('profile-photo-viewer')), findsOneWidget);
    expect(find.text('2/3'), findsOneWidget);

    await tester.tap(find.byKey(const Key('profile-photo-viewer-back')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('profile-photo-viewer')), findsNothing);
  });
}
