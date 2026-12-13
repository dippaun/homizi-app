import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:homizi/core/theme/homizi_colors.dart';
import 'package:homizi/core/theme/homizi_theme.dart';
import 'package:homizi/features/browse/browse_place.dart';
import 'package:homizi/features/discovery/domain/listing.dart';
import 'package:homizi/features/home/best_pick.dart';
import 'package:homizi/features/home/home_kit.dart';

import 'hom68_capture.dart';

class _Pick implements BestPickClient {
  const _Pick(this.pick);

  final BestPick pick;

  @override
  Future<BestPick?> today() async => pick;
}

const _homes = [
  Listing(
    id: '40000000-0000-4000-8000-00000000000a',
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
  ),
  Listing(
    id: '40000000-0000-4000-8000-00000000000b',
    hostUserId: '9ba910cd-f839-41ad-bff4-6b40d11182e3',
    title: '1 BHK in Baner',
    city: 'Pune',
    locality: 'Baner',
    rentInr: 18000,
    depositInr: 54000,
    furnishing: 'furnished',
    propertyType: 'apartment',
    hostDisplayName: 'Suresh',
    amenities: ['Lift'],
    summary: 'Furnished 1 BHK near Baner Road.',
  ),
];

Future<void> _shoot(
  WidgetTester tester,
  String dir,
  BestPick pick,
  String name,
) async {
  final router = GoRouter(
    routes: [
      GoRoute(
        path: '/',
        builder: (context, state) => const Scaffold(
          backgroundColor: HomiziColors.soft,
          body: SafeArea(child: KitHome()),
        ),
      ),
    ],
  );
  addTearDown(router.dispose);
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        bestPickClientProvider.overrideWithValue(_Pick(pick)),
        locatedListingsProvider.overrideWithValue(_homes),
      ],
      child: RepaintBoundary(
        key: const Key('hom68-shot'),
        child: MaterialApp.router(
          debugShowCheckedModeBanner: false,
          theme: HomiziTheme.light(),
          routerConfig: router,
        ),
      ),
    ),
  );
  await tester.pump();
  await tester.pump(const Duration(seconds: 1));
  await tester.runAsync(() => Future<void>.delayed(const Duration(seconds: 2)));
  await tester.pump(const Duration(seconds: 1));
  await shootHom68(tester, dir, name);
}

void main() {
  testWidgets("Today's best pick on Home at 390x844", (tester) async {
    final dir = hom68ShotDir();
    if (dir == null) {
      return;
    }
    await tester.runAsync(loadHom68Fonts);
    sizeHom68Phone(tester);
    await _shoot(
      tester,
      dir,
      const BestPick(
        kind: 'listing',
        target: '40000000-0000-4000-8000-00000000000a',
        title: '2 BHK near Karve Road',
        locality: 'Kothrud',
        city: 'Pune',
      ),
      'p4-01-best-pick-home',
    );
    await _shoot(
      tester,
      dir,
      const BestPick(
        kind: 'flatmate',
        target: '693b782c-2e8c-4a9c-a1a7-38c98e929108',
        title: 'Ananya',
        city: 'Pune',
      ),
      'p4-02-best-pick-flatmate',
    );
  });
}
