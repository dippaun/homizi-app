import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:homizi/core/theme/homizi_theme.dart';
import 'package:homizi/core/widgets/glass_surface.dart';
import 'package:homizi/features/discovery/listing_detail_screen.dart';

Future<void> _pump(WidgetTester tester) async {
  tester.view.physicalSize = const Size(390, 844);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  await tester.pumpWidget(
    ProviderScope(
      child: MaterialApp(
        theme: HomiziTheme.light(),
        home: const ListingDetailScreen(listingId: 'lst_koramangala'),
      ),
    ),
  );
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 50));
}

void main() {
  testWidgets('listing follows the UI kit: thumbnails, plain header, cards', (
    tester,
  ) async {
    await _pump(tester);
    expect(tester.takeException(), isNull);
    // Canvas: a plain white page, no warm mesh.
    expect(find.byType(WarmMeshBackground), findsNothing);
    // Canvas: no thumbnail strip under the photo; the story bar counts.
    expect(find.byKey(const Key('listing-thumb-strip')), findsNothing);
    expect(find.byKey(const Key('listing-glass-sheet')), findsOneWidget);
    // The title sits on the page, not in a card.
    expect(
      find.descendant(
        of: find.byKey(const Key('listing-glass-sheet')),
        matching: find.byType(GlassSurface),
      ),
      findsNothing,
    );
    // Canvas header: back, compare, share and the heart on the photo,
    // with the price pill and a story bar.
    expect(find.byKey(const Key('listing-back')), findsOneWidget);
    expect(find.byKey(const Key('listing-more')), findsOneWidget);
    expect(find.byKey(const Key('listing-share')), findsOneWidget);
    expect(find.byKey(const Key('listing-save')), findsOneWidget);
    expect(find.byKey(const Key('listing-photo-price')), findsOneWidget);
    expect(find.byKey(const Key('listing-story-bar')), findsOneWidget);
    // Canvas bar: Message and Book a visit. Skip moved into the menu.
    expect(find.byKey(const Key('listing-action-bar')), findsOneWidget);
    expect(
      find.descendant(
        of: find.byKey(const Key('listing-action-bar')),
        matching: find.text('Message'),
      ),
      findsOneWidget,
    );
    expect(
      find.descendant(
        of: find.byKey(const Key('interested-button')),
        matching: find.text('Book a visit'),
      ),
      findsOneWidget,
    );
    expect(find.byKey(const Key('listing-skip')), findsNothing);
  });

  testWidgets('the glass sheet keeps the title and price readable', (
    tester,
  ) async {
    await _pump(tester);
    final sheet = find.byKey(const Key('listing-glass-sheet'));
    expect(
      find.descendant(of: sheet, matching: find.textContaining('₹')),
      findsWidgets,
    );
  });
}
