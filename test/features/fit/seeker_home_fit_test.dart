import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:homizi/core/theme/homizi_theme.dart';
import 'package:homizi/features/fit/fit_result.dart';
import 'package:homizi/features/fit/seeker_host_fit.dart';

const _seeker = '11111111-1111-4111-8111-111111111111';
const _best = '44444444-4444-4444-8444-444444444444';
const _other = '55555555-5555-4555-8555-555555555555';

Map<String, dynamic> _row(String listing, int score) => {
  'user_id': _seeker,
  'listing_id': listing,
  'score': score,
  'band': score >= 85 ? 'great' : 'partial',
  'estimated': false,
  'misses_must': false,
  'factors': [
    {
      'key': 'gender',
      'state': 'full',
      'credit': 1,
      'weight_tier': 'low',
      'host_rule': true,
      'mine': null,
      'theirs': 'female',
      'gap_side': null,
    },
  ],
};

FitResult _fit(String listing, int score) =>
    fitResultFromRow(_row(listing, score), kind: 'seeker')!;

void main() {
  test('seekerHomeFitFromRows picks the row for the asked home', () {
    final rows = [_row(_best, 91), _row(_other, 63)];
    expect(
      seekerHomeFitFromRows(rows, userId: _seeker, listingId: _other)?.score,
      63,
    );
    expect(
      seekerHomeFitFromRows(rows, userId: _seeker, listingId: _best)?.score,
      91,
    );
    expect(
      seekerHomeFitFromRows(
        rows,
        userId: _seeker,
        listingId: '66666666-6666-4666-8666-666666666666',
      ),
      isNull,
    );
  });

  testWidgets('a chat about another home shows that home\'s score', (
    tester,
  ) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          seekerHostFitProvider(_seeker).overrideWith(
            (ref) async => SeekerHostFit(
              listingId: _best,
              listingTitle: 'Best home',
              result: _fit(_best, 91),
            ),
          ),
          seekerHomeFitProvider(
            seekerHomeFitKey(_seeker, _other),
          ).overrideWith((ref) async => _fit(_other, 63)),
        ],
        child: MaterialApp(
          theme: HomiziTheme.light(),
          home: const Scaffold(
            body: ChatFitBadge(
              otherUserId: _seeker,
              listingId: _other,
              badgeKey: Key('chat-fit'),
            ),
          ),
        ),
      ),
    );
    await tester.pump();
    await tester.pump();
    expect(find.byKey(const Key('chat-fit')), findsOneWidget);
    expect(find.textContaining('63%'), findsOneWidget);
    expect(find.textContaining('91%'), findsNothing);
  });
}
