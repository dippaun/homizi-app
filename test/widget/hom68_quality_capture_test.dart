import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:homizi/core/network/daily_limit.dart';
import 'package:homizi/core/theme/homizi_colors.dart';
import 'package:homizi/core/theme/homizi_theme.dart';
import 'package:homizi/features/owner/owner_dashboard_screen.dart';
import 'package:homizi/features/owner/owner_models.dart';
import 'package:homizi/features/quality/quality_card.dart';

import 'hom68_capture.dart';

class _Report implements QualityClient {
  const _Report(this.report);

  final QualityReport report;

  @override
  Future<QualityReport> mine() async => report;
}

const _gaps = QualityReport(
  profile: ['photo', 'prompt'],
  listings: [
    ListingGap(
      id: '41000000-0000-4000-8000-100000000001',
      title: '1 BHK in Baner',
      photos: 2,
      missing: ['photos'],
    ),
    ListingGap(
      id: '41000000-0000-4000-8000-100000000002',
      title: '1 RK near Pashan Lake',
      photos: 3,
      missing: ['locality'],
    ),
  ],
);

const _rows = [
  OwnerListing(
    id: '41000000-0000-4000-8000-100000000001',
    title: '1 BHK in Baner',
    locality: 'Baner',
    city: 'Pune',
    rentInr: 18000,
    status: 'published',
    chip: 'live',
    views: 42,
    saves: 6,
    interests: 3,
    visitRequests: 1,
  ),
];

Future<void> _pump(
  WidgetTester tester,
  Widget page,
  List<Override> extra,
) async {
  final router = GoRouter(
    routes: [GoRoute(path: '/', builder: (context, state) => page)],
  );
  addTearDown(router.dispose);
  await tester.pumpWidget(const SizedBox());
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        qualityClientProvider.overrideWithValue(const _Report(_gaps)),
        ...extra,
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
}

void main() {
  testWidgets('quality gate and limits at 390x844', (tester) async {
    final dir = hom68ShotDir();
    if (dir == null) {
      return;
    }
    await tester.runAsync(loadHom68Fonts);
    sizeHom68Phone(tester);

    await _pump(tester, const OwnerDashboardScreen(), [
      ownerListingsProvider.overrideWith((ref) async => _rows),
    ]);
    await shootHom68(tester, dir, 'p5-01-my-listings-missing');

    await _pump(
      tester,
      Scaffold(
        backgroundColor: HomiziColors.soft,
        appBar: AppBar(title: const Text('Profile')),
        body: const SingleChildScrollView(
          padding: EdgeInsets.all(16),
          child: ProfileQualityCard(),
        ),
      ),
      const [],
    );
    await shootHom68(tester, dir, 'p5-02-profile-missing');

    await _pump(
      tester,
      Scaffold(
        backgroundColor: HomiziColors.soft,
        appBar: AppBar(title: const Text('Find Roomie')),
        body: Builder(
          builder: (context) => Center(
            child: FilledButton.icon(
              onPressed: () => ScaffoldMessenger.of(
                context,
              ).showSnackBar(const SnackBar(content: Text(dailyLikesMessage))),
              icon: const Icon(Icons.favorite),
              label: const Text('Like'),
            ),
          ),
        ),
      ),
      const [],
    );
    await tester.tap(find.text('Like'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 800));
    await shootHom68(tester, dir, 'p5-03-daily-limit');
  });
}
