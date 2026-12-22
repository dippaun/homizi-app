import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:homizi/features/chat/chat_fit.dart';
import 'package:homizi/features/fit/fit_providers.dart';
import 'package:homizi/features/fit/fit_result.dart';
import 'package:homizi/features/fit/why_it_fits_card.dart';
import 'package:homizi/features/home/home_kit.dart';
import 'package:homizi/features/profile/designed_profile_page.dart';
import 'package:homizi/features/roles/role_provider.dart';

const _listing = '11111111-2222-4333-8444-555555555555';

FitFactor _factor(String key, String label, String theirs, double credit) {
  return FitFactor(
    key: key,
    label: label,
    mine: '',
    theirs: theirs,
    state: 'full',
    must: false,
    inferred: false,
    learned: 1,
    weight: 1,
    credit: credit,
  );
}

final _fit = FitResult(
  id: _listing,
  kind: 'listing',
  score: 73,
  band: 'good',
  estimated: false,
  missesMust: false,
  factors: [
    _factor('budget', 'Budget', '₹23,500', 1),
    _factor('commute', 'Commute', '10 min', 0.8),
  ],
);

double _luminance(Color c) => c.computeLuminance();

double _contrast(Color a, Color b) {
  final l1 = _luminance(a);
  final l2 = _luminance(b);
  final hi = l1 > l2 ? l1 : l2;
  final lo = l1 > l2 ? l2 : l1;
  return (hi + 0.05) / (lo + 0.05);
}

void main() {
  testWidgets('card, listing and chat read one fit % for one home', (
    tester,
  ) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          listingFitProvider(_listing).overrideWith((ref) async => _fit),
          currentRoleProvider.overrideWithValue(HomiziRole.tenant),
        ],
        child: MaterialApp(
          home: Scaffold(
            body: SingleChildScrollView(
              child: Column(
                children: [
                  // Search and Home cards read watchListingFit.
                  Consumer(
                    builder: (context, ref, _) {
                      final card = watchListingFit(ref, _listing);
                      return Text(
                        'card ${card?.score}%',
                        key: const Key('card'),
                      );
                    },
                  ),
                  // The chat pill reads watchChatFit for a home thread.
                  Consumer(
                    builder: (context, ref, _) {
                      final chat = watchChatFit(
                        ref,
                        otherUserId: null,
                        listingId: _listing,
                      );
                      return Text(
                        'chat ${chat?.score}%',
                        key: const Key('chat'),
                      );
                    },
                  ),
                  const WhyItFitsCard(listingId: _listing, commuteMinutes: 9),
                ],
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(seconds: 2));
    expect(find.text('card 73%'), findsOneWidget);
    expect(find.text('chat 73%'), findsOneWidget);
    expect(
      tester.widget<Text>(find.byKey(const Key('why-it-fits-score'))).data,
      '73%',
    );
    // Rings are filled with a percent, not blank.
    expect(find.byKey(const Key('why-it-fits-ring-budget')), findsOneWidget);
    expect(find.text('100%'), findsOneWidget);
    expect(find.text('80%'), findsOneWidget);
    // One commute on the page: the measured 9 min, not the server's 10.
    expect(find.text('9 min'), findsOneWidget);
    expect(find.text('10 min'), findsNothing);
  });

  test('commute tile keeps the server value until a drive is measured', () {
    final commute = _fit.factors.last;
    expect(fitTileValue(commute), '10 min');
    expect(fitTileValue(commute, commuteMinutes: 9), '9 min');
    expect(fitTileValue(_fit.factors.first, commuteMinutes: 9), '₹23,500');
  });

  test('best match box text passes WCAG AA', () {
    expect(_contrast(Colors.white, matchBoxDry), greaterThanOrEqualTo(4.5));
    expect(
      _contrast(Colors.white, const Color(0xFFD63E12)),
      greaterThanOrEqualTo(4.5),
    );
  });

  test('profile subtitle and habit labels read cleanly', () {
    expect(profileBudgetPart('Up to ₹50,000'), 'up to ₹50,000');
    expect(profileBudgetPart('₹50,000'), 'up to ₹50,000');
    expect(habitPictureLine('Smoking', 'No'), 'Smoking: No');
    expect(habitPictureLine('Food', 'Veg'), 'Veg');
  });
}
