import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:homizi/core/routing/route_paths.dart';
import 'package:homizi/features/listings/domain/listing_draft.dart';
import 'package:homizi/features/post_property/post_confirm_screen.dart';

Future<GoRouter> _pump(
  WidgetTester tester, {
  required bool published,
  required String message,
}) async {
  final container = ProviderContainer();
  addTearDown(container.dispose);
  container
      .read(ownerPostOutcomeProvider.notifier)
      .set(
        OwnerPostOutcome(
          draft: const ListingDraft(
            id: 'home-1',
            title: 'Sunny 2BHK',
            rentText: '400',
          ),
          verifyLater: false,
          serverPublished: published,
          message: message,
        ),
      );
  final router = GoRouter(
    initialLocation: RoutePaths.postOwnerDone,
    routes: [
      GoRoute(
        path: RoutePaths.postOwnerDone,
        builder: (context, state) => const OwnerPostedScreen(),
      ),
      GoRoute(
        path: RoutePaths.listingEditor,
        builder: (context, state) => Scaffold(
          body: Text('editor ${state.uri.query}', key: const Key('editor')),
        ),
      ),
    ],
  );
  addTearDown(router.dispose);
  await tester.pumpWidget(
    UncontrolledProviderScope(
      container: container,
      child: MaterialApp.router(routerConfig: router),
    ),
  );
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 400));
  return router;
}

void main() {
  test('only a draft refused for low rent counts as rent too low', () {
    const draft = ListingDraft(id: 'a', rentText: '400');
    expect(
      draftBecauseRentTooLow(
        const OwnerPostOutcome(
          draft: draft,
          verifyLater: false,
          serverPublished: false,
          message: 'Saved as a draft. Rent must be at least ₹500',
        ),
      ),
      isTrue,
    );
    expect(
      draftBecauseRentTooLow(
        const OwnerPostOutcome(
          draft: draft,
          verifyLater: false,
          serverPublished: false,
          message: 'Saved as a draft. Add at least 3 photos.',
        ),
      ),
      isFalse,
    );
    expect(draftBecauseRentTooLow(null), isFalse);
    expect(
      editDraftLocation(const ListingDraft(id: 'a', listingIntent: 'pg')),
      '${RoutePaths.listingEditor}?id=a&pg=1',
    );
    expect(
      editDraftLocation(const ListingDraft(id: 'b', listedBy: 'broker')),
      '${RoutePaths.listingEditor}?id=b&broker=1',
    );
    expect(
      editDraftLocation(const ListingDraft(id: 'c')),
      '${RoutePaths.listingEditor}?id=c',
    );
  });

  testWidgets('draft kept for rent under 500 says why and offers Edit rent', (
    tester,
  ) async {
    final router = await _pump(
      tester,
      published: false,
      message: 'Saved as a draft. Rent must be at least ₹500',
    );
    expect(find.text('Saved as a draft'), findsOneWidget);
    expect(find.text('Rent must be at least ₹500 to publish.'), findsOneWidget);
    final edit = find.byKey(const Key('post-draft-edit-rent'));
    expect(edit, findsOneWidget);
    await tester.ensureVisible(edit);
    await tester.tap(edit);
    await tester.pumpAndSettle();
    expect(find.text('editor id=home-1'), findsOneWidget);
    // Back returns to the confirmation the edit started from.
    router.pop();
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('post-owner-done')), findsOneWidget);
    expect(find.text('Rent must be at least ₹500 to publish.'), findsOneWidget);
  });

  testWidgets('draft for another reason shows no rent line', (tester) async {
    await _pump(
      tester,
      published: false,
      message: 'Saved as a draft. Add at least 3 photos.',
    );
    expect(find.text('Saved as a draft'), findsOneWidget);
    expect(find.text('Rent must be at least ₹500 to publish.'), findsNothing);
    expect(find.byKey(const Key('post-draft-edit-rent')), findsNothing);
  });

  testWidgets('live listing shows no rent line', (tester) async {
    await _pump(tester, published: true, message: 'Rent must be at least ₹500');
    expect(find.text('Your listing is live'), findsOneWidget);
    expect(find.text('Rent must be at least ₹500 to publish.'), findsNothing);
    // No ID or ownership document is asked for, so no ownership-check row.
    expect(find.text('Ownership check'), findsNothing);
    expect(find.text('Uploaded with this listing'), findsNothing);
    expect(find.text('Done within a day'), findsNothing);
  });
}
