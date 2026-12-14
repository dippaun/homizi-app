import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:homizi/core/theme/homizi_theme.dart';
import 'package:homizi/features/browse/browse_place.dart';
import 'package:homizi/features/discovery/domain/listing.dart';
import 'package:homizi/features/home/best_pick.dart';

class _Pick implements BestPickClient {
  const _Pick(this.pick);

  final BestPick? pick;

  @override
  Future<BestPick?> today() async => pick;
}

const homeA = '40000000-0000-4000-8000-00000000000a';
const person = '693b782c-2e8c-4a9c-a1a7-38c98e929108';

const kothrud = Listing(
  id: homeA,
  hostUserId: '9ba910cd-f839-41ad-bff4-6b40d11182e3',
  title: '2 BHK near Karve Road',
  city: 'Pune',
  locality: 'Kothrud',
  rentInr: 22000,
  depositInr: 66000,
  furnishing: 'semi_furnished',
  propertyType: 'apartment',
  hostDisplayName: 'Suresh',
  amenities: ['Lift', 'Power backup'],
  summary: 'Sunny 2 BHK, pets welcome.',
);

Widget bestPickApp(BestPick? pick, {List<Listing> homes = const [kothrud]}) {
  final router = GoRouter(
    routes: [
      GoRoute(
        path: '/',
        builder: (context, state) => const Scaffold(
          body: SingleChildScrollView(
            padding: EdgeInsets.all(16),
            child: TodaysBestPick(),
          ),
        ),
      ),
      GoRoute(
        path: '/listing/:id',
        builder: (context, state) =>
            Text('listing ${state.pathParameters['id']}'),
      ),
      GoRoute(
        path: '/roommate/person/:id',
        builder: (context, state) =>
            Text('person ${state.pathParameters['id']}'),
      ),
    ],
  );
  return ProviderScope(
    overrides: [
      bestPickClientProvider.overrideWithValue(_Pick(pick)),
      locatedListingsProvider.overrideWithValue(homes),
    ],
    child: MaterialApp.router(theme: HomiziTheme.light(), routerConfig: router),
  );
}

void main() {
  test('reads one pick row and ignores bad rows', () {
    final pick = bestPickFromRpc([
      {'kind': 'listing', 'target': homeA, 'title': '2 BHK', 'city': 'Pune'},
    ]);
    expect(pick?.isListing, isTrue);
    expect(pick?.city, 'Pune');
    expect(bestPickFromRpc(const []), isNull);
    expect(
      bestPickFromRpc([
        {'kind': 'score', 'target': homeA},
      ]),
      isNull,
    );
    expect(
      bestPickFromRpc([
        {'kind': 'listing', 'target': 'not-a-uuid'},
      ]),
      isNull,
    );
  });

  testWidgets('a home pick is the first card and opens the home', (
    tester,
  ) async {
    await tester.pumpWidget(
      bestPickApp(
        const BestPick(kind: 'listing', target: homeA, title: '2 BHK'),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 600));
    expect(find.text("Today's best pick"), findsOneWidget);
    await tester.tap(find.byKey(const Key('home-kit-card-$homeA')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 600));
    expect(find.text('listing $homeA'), findsOneWidget);
  });

  testWidgets('a home outside the loaded city feed is never shown', (
    tester,
  ) async {
    await tester.pumpWidget(
      bestPickApp(
        const BestPick(kind: 'listing', target: homeA, title: '2 BHK'),
        homes: const [],
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 600));
    expect(find.byKey(const Key('home-best-pick')), findsNothing);
  });

  testWidgets('no pick shows nothing', (tester) async {
    await tester.pumpWidget(bestPickApp(null));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('home-best-pick')), findsNothing);
  });

  testWidgets('a flatmate pick opens their profile', (tester) async {
    await tester.pumpWidget(
      bestPickApp(
        const BestPick(
          kind: 'flatmate',
          target: person,
          title: 'Ananya',
          city: 'Pune',
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Ananya'), findsOneWidget);
    await tester.tap(find.byKey(const Key('home-best-pick-person-$person')));
    await tester.pumpAndSettle();
    expect(find.text('person $person'), findsOneWidget);
  });
}
