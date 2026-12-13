import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:homizi/core/network/daily_limit.dart';
import 'package:homizi/core/network/offline_failure.dart';
import 'package:homizi/core/theme/homizi_theme.dart';
import 'package:homizi/features/discovery/domain/discovery_parse.dart';
import 'package:homizi/features/quality/quality_card.dart';

class _Report implements QualityClient {
  const _Report(this.report);

  final QualityReport report;

  @override
  Future<QualityReport> mine() async => report;
}

const _home = '41000000-0000-4000-8000-100000000001';

Widget _app(Widget child, QualityReport report) {
  final router = GoRouter(
    routes: [
      GoRoute(
        path: '/',
        builder: (context, state) =>
            Scaffold(body: SingleChildScrollView(child: child)),
      ),
      GoRoute(
        path: '/listings/edit',
        builder: (context, state) =>
            Text('editor ${state.uri.queryParameters['id']}'),
      ),
    ],
  );
  return ProviderScope(
    overrides: [qualityClientProvider.overrideWithValue(_Report(report))],
    child: MaterialApp.router(theme: HomiziTheme.light(), routerConfig: router),
  );
}

void main() {
  test('daily_limit errors read as a friendly line', () {
    expect(dailyLimitMessage('daily_limit'), dailyLikesMessage);
    expect(
      dailyLimitMessage(
        'PostgrestException(message: daily_limit, code: P0001, details: first_messages)',
      ),
      dailyChatsMessage,
    );
    expect(dailyLimitMessage('rate_limited'), isNull);
    expect(
      userFacingError(
        'PostgrestException(message: daily_limit, code: P0001, details: likes)',
      ),
      "You've used today's likes — back tomorrow",
    );
    expect(interestErrorMessage('daily_limit'), dailyLikesMessage);
  });

  test('my_quality rows are read, bad rows dropped', () {
    final report = qualityFromRpc({
      'profile': ['photo', 'prompt'],
      'listings': [
        {
          'id': _home,
          'title': '1 BHK in Baner',
          'photos': 2,
          'missing': ['photos'],
        },
        {
          'id': 'nope',
          'missing': ['city'],
        },
        {'id': _home, 'missing': <String>[]},
      ],
    });
    expect(report.profile, ['photo', 'prompt']);
    expect(report.listings, hasLength(1));
    expect(listingGapText('photos', 2).text, 'Add 1 more photo (3 needed)');
    expect(listingGapText('photos', 0).text, 'Add 3 more photos (3 needed)');
    expect(qualityFromRpc(null).profile, isEmpty);
  });

  testWidgets('Profile lists what is missing', (tester) async {
    await tester.pumpWidget(
      _app(
        const ProfileQualityCard(),
        const QualityReport(profile: ['photo', 'prompt']),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Add a profile photo'), findsOneWidget);
    expect(find.text('Answer one profile prompt'), findsOneWidget);
  });

  testWidgets('a complete profile shows no card', (tester) async {
    await tester.pumpWidget(
      _app(const ProfileQualityCard(), const QualityReport()),
    );
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('profile-quality')), findsNothing);
  });

  testWidgets('My Listings opens the editor for an incomplete home', (
    tester,
  ) async {
    await tester.pumpWidget(
      _app(
        const ListingQualityCard(),
        const QualityReport(
          listings: [
            ListingGap(
              id: _home,
              title: '1 BHK in Baner',
              photos: 2,
              missing: ['photos', 'locality'],
            ),
          ],
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('1 BHK in Baner'), findsOneWidget);
    expect(find.text('Pick a locality from the list'), findsOneWidget);
    await tester.tap(find.text('Edit listing'));
    await tester.pumpAndSettle();
    expect(find.text('editor $_home'), findsOneWidget);
  });
}
