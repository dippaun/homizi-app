import 'package:flutter_test/flutter_test.dart';
import 'package:homizi/features/discovery/domain/discovery_parse.dart';
import 'package:homizi/features/discovery/host_profile_facts.dart';
import 'package:homizi/features/discovery/host_public_profile.dart';
import 'package:homizi/features/seekers/domain/host_property.dart';
import 'package:homizi/features/seekers/domain/seeker_profile.dart';
import 'package:homizi/features/seekers/live_host_seekers.dart';
import 'package:homizi/features/seekers/seeker_board.dart';

SeekerPublicProfile _seeker(String id, String name) => SeekerPublicProfile(
  id: id,
  userId: id,
  name: name,
  city: 'Pune',
  localities: const [],
  budgetMinInr: 0,
  budgetMaxInr: 0,
  roomType: '',
  furnishing: '',
  amenities: const [],
  seekerKind: 'tenant',
  about: '',
  profession: '',
);

HostProperty _home(String id, {bool live = true}) => HostProperty(
  id: id,
  label: 'Home $id',
  city: 'Pune',
  locality: '',
  rentInr: 0,
  propertyType: '',
  furnishing: '',
  amenities: const [],
  live: live,
);

void main() {
  test('owner seekers use the engine score for the picked home only', () {
    final rows = liveScoredSeekers(
      seekers: [
        _seeker('a', 'Asha'),
        _seeker('b', 'Bhavik'),
        _seeker('c', 'Chitra'),
      ],
      fits: const {
        'a': LiveSeekerFit(
          userId: 'a',
          listingId: 'h1',
          score: 40,
          missesMust: false,
        ),
        'b': LiveSeekerFit(
          userId: 'b',
          listingId: 'h1',
          score: 90,
          missesMust: false,
        ),
        'c': LiveSeekerFit(
          userId: 'c',
          listingId: 'h2',
          score: 99,
          missesMust: false,
        ),
      },
      property: _home('h1'),
      filter: const SeekerListFilter(),
      dismissed: const {},
    );
    expect([for (final row in rows) row.profile.name], ['Bhavik', 'Asha']);
    expect([for (final row in rows) row.fit.percent], [90, 40]);
    expect(rows.first.isTopMatch, isTrue);
    expect(rows.last.isTopMatch, isFalse);
  });

  test('a draft home lists nobody and a missed must-have is not top', () {
    final fits = {
      'a': const LiveSeekerFit(
        userId: 'a',
        listingId: 'h1',
        score: 95,
        missesMust: true,
      ),
    };
    expect(
      liveScoredSeekers(
        seekers: [_seeker('a', 'Asha')],
        fits: fits,
        property: _home('h1', live: false),
        filter: const SeekerListFilter(),
        dismissed: const {},
      ),
      isEmpty,
    );
    final rows = liveScoredSeekers(
      seekers: [_seeker('a', 'Asha')],
      fits: fits,
      property: _home('h1'),
      filter: const SeekerListFilter(),
      dismissed: const {},
    );
    expect(rows.single.isTopMatch, isFalse);
  });

  test('an unknown budget has no budget text', () {
    final seeker = _seeker('a', 'Asha');
    expect(seeker.hasBudget, isFalse);
    expect(seeker.budgetText, isEmpty);
  });

  test('host facts keep only what the person answered', () {
    final facts = hostFactsFromRow({
      'about': '  ',
      'languages': ['Hindi', ''],
      'lifestyle': {'smoking': 'no', 'food': 'veg', 'sleep': 'flexible'},
    }, replyMinutes: 90);
    expect(facts.bio, isEmpty);
    expect(facts.languages, ['Hindi']);
    expect(facts.smoking, 'No');
    expect(facts.food, 'Veg');
    expect(facts.lifestyle, isEmpty);
    expect(hostReplyMinutesLabel(facts.replyMinutes), '2 hrs');
    expect(hostReplyMinutesLabel(null), isNull);
  });

  test('a home that gives no type, furnishing or bedrooms shows none', () {
    final listing = listingFromPropertyRow({
      'id': 'p1',
      'host_user_id': 'h1',
      'title': 'Flat',
      'city': 'Pune',
    }, hostName: 'Host');
    expect(listing.furnishing, isEmpty);
    expect(listing.propertyType, isEmpty);
    expect(listing.bedroomsGiven, isFalse);
    expect(listing.bhkLabel, isEmpty);
    expect(listing.specLine, isEmpty);
  });
}
