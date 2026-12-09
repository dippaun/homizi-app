import 'package:flutter_test/flutter_test.dart';
import 'package:homizi/core/matching/match_points.dart';
import 'package:homizi/features/discovery/data/demo_catalog.dart';
import 'package:homizi/features/discovery/domain/listing_match.dart';
import 'package:homizi/features/discovery/domain/listing_seeker_score.dart';
import 'package:homizi/features/matching/match_engine.dart';
import 'package:homizi/features/matching/match_inputs.dart';
import 'package:homizi/features/roommates/roomie/priority_match.dart';
import 'package:homizi/features/search_properties/search_rank.dart';

void main() {
  group('apportionPoints', () {
    test('parts always add up to the total', () {
      for (final total in [0, 1, 37, 64, 99, 100]) {
        final parts = apportionPoints([1, 2, 3, 0.5, 7.25], total);
        expect(parts.fold<int>(0, (a, b) => a + b), total);
      }
    });

    test('zero shares give zero points', () {
      expect(apportionPoints([0, 0, 0], 50), [0, 0, 0]);
      expect(apportionPoints(const [], 50), isEmpty);
    });
  });

  group('scoreListingForSeeker (listing → seeker)', () {
    // Since #171 (88f9536) factors the seeker left unanswered stay out of
    // the percent: the headline is earned / possible over answered factors,
    // and the unanswered rows carry no points.
    test('requirement breakdown is the headline % of the answered factors', () {
      final seeker = seekerFromRequirement(demoTenantRequirement);
      for (final listing in DemoCatalog.listings) {
        final match = scoreListingForSeeker(
          requirement: demoTenantRequirement,
          listing: listing,
        );
        final report = scoreMatch(
          seeker: seeker,
          subject: matchSubjectFromListing(listing),
          computedAt: DateTime.utc(2026, 11, 14),
        );
        final answered = [
          for (final factor in report.factors)
            if (factor.gap != MatchGap.seeker) factor,
        ];
        final earned = answered.fold<int>(0, (sum, f) => sum + f.points);
        final possible = answered.fold<int>(0, (sum, f) => sum + f.maxPoints);
        expect(match.showBadge, isTrue);
        expect(match.missesMustHave, isFalse, reason: listing.id);
        expect(listingMatchPointTotal(match), earned, reason: listing.id);
        expect(
          match.score,
          (earned * 100 / possible).round(),
          reason: listing.id,
        );
        expect(match.score, inInclusiveRange(0, 100));
      }
    });

    test('saved priorities breakdown adds up to the headline %', () {
      const priorities = SearchPriorities(saved: true);
      for (final listing in DemoCatalog.listings) {
        final match = scoreListingForSeeker(
          requirement: demoTenantRequirement,
          listing: listing,
          priorities: priorities,
        );
        expect(listingMatchPointTotal(match), match.score, reason: listing.id);
        expect(
          match.score,
          scoreListingWithPriorities(priorities, listing).score,
        );
      }
    });

    test('unsaved priorities fall back to the requirement scorer', () {
      final listing = DemoCatalog.listings.first;
      final match = scoreListingForSeeker(
        requirement: demoTenantRequirement,
        listing: listing,
        priorities: const SearchPriorities(),
      );
      expect(
        match.score,
        scoreListingMatch(
          requirement: demoTenantRequirement,
          listing: listing,
        ).score,
      );
    });

    test('nothing set hides the badge instead of showing a made-up %', () {
      final match = scoreListingForSeeker(
        requirement: const DetailedRequirement(),
        listing: DemoCatalog.listings.first,
      );
      expect(match.showBadge, isFalse);
    });

    // Since #151 (d54ff5c) / #171 (88f9536) a blank preference earns
    // nothing and asks for the detail instead of scoring free points.
    test('blank preferences score nothing and ask for the detail', () {
      final match = scoreListingForSeeker(
        requirement: const DetailedRequirement(city: 'Bengaluru'),
        listing: DemoCatalog.listings.firstWhere((l) => l.city == 'Bengaluru'),
      );
      // Only the city (commute) factor is answered, and it matches.
      expect(match.score, 100);
      final commute = match.factors.firstWhere((f) => f.label == 'Commute');
      expect(commute.matched, isTrue);
      expect(commute.points, commute.maxPoints);
      final blank = match.factors.where((f) => f.label != 'Commute');
      expect(blank, hasLength(9));
      expect(
        blank.every(
          (f) =>
              !f.matched &&
              f.points == 0 &&
              f.mark == MatchMark.gap &&
              f.detail.startsWith('Add your '),
        ),
        isTrue,
      );
      expect(match.prompts, hasLength(blank.length));
    });

    test('an int-only server payload never replaces the local breakdown', () {
      final listing = DemoCatalog.listings.first;
      final match = scoreListingForSeeker(
        requirement: demoTenantRequirement,
        listing: listing,
        server: listingMatchFromServer(42),
      );
      expect(
        match.score,
        scoreListingMatch(
          requirement: demoTenantRequirement,
          listing: listing,
        ).score,
      );
    });

    test('a server breakdown is rescaled to add up to its score', () {
      final server = listingMatchFromServer({
        'score': 73,
        'factors': [
          {'label': 'City', 'matched': true, 'detail': '', 'points': 25},
          {'label': 'Budget', 'matched': true, 'detail': '', 'points': 20},
          {'label': 'Type', 'matched': false, 'detail': '', 'points': 0},
        ],
      })!;
      final match = scoreListingForSeeker(
        requirement: demoTenantRequirement,
        listing: DemoCatalog.listings.first,
        server: server,
      );
      expect(match.score, 73);
      expect(listingMatchPointTotal(match), 73);
    });
  });

  test('search results re-use the shared match, best first', () {
    final listings = DemoCatalog.listings.take(6).toList();
    final stale = [
      for (final listing in listings) RankedHome(listing: listing),
    ];
    final matches = {
      for (var i = 0; i < listings.length; i++) listings[i].id: 10 + i,
    };
    final rows = rankedByMatch(stale, matches);
    for (final row in rows) {
      expect(row.percent, matches[row.listing.id]);
    }
    for (var i = 1; i < rows.length; i++) {
      expect(rows[i - 1].score, greaterThanOrEqualTo(rows[i].score!));
    }
  });
}
