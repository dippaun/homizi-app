import 'package:flutter_test/flutter_test.dart';
import 'package:homizi/features/roles/role_provider.dart';
import 'package:homizi/features/shell/role_nav.dart';

List<String> _labels(List<ShellDestination> bar) => [
  for (final destination in bar) destination.label,
];

void main() {
  group('destinationsFor', () {
    test('1. tenant looking for a home: Priorities until it is saved', () {
      final bar = destinationsFor(HomiziRole.tenant, signedIn: true);
      expect(_labels(bar), [
        'Home',
        'Search',
        'Chats',
        'Priorities',
        'Profile',
      ]);
      final saved = destinationsFor(
        HomiziRole.tenant,
        signedIn: true,
        showPriorities: false,
      );
      expect(_labels(saved), ['Home', 'Search', 'Chats', 'Profile']);
    });

    test('2. flatmate: Home, Roommate, Chats, Profile', () {
      final bar = destinationsFor(
        HomiziRole.tenant,
        signedIn: true,
        flatmate: true,
      );
      expect(_labels(bar), ['Home', 'Roommate', 'Chats', 'Profile']);
    });

    test('3. tenant and flatmate: Roommates beside Search', () {
      final bar = destinationsFor(
        HomiziRole.tenant,
        signedIn: true,
        tenantFlatmate: true,
      );
      expect(_labels(bar), [
        'Home',
        'Search',
        'Chats',
        'Roommates',
        'Priorities',
        'Profile',
      ]);
      final saved = destinationsFor(
        HomiziRole.tenant,
        signedIn: true,
        tenantFlatmate: true,
        showPriorities: false,
      );
      expect(_labels(saved), [
        'Home',
        'Search',
        'Chats',
        'Roommates',
        'Profile',
      ]);
    });

    test('3b. a flatmate who also searches flats gets the same bar', () {
      final bar = destinationsFor(
        HomiziRole.roommate,
        signedIn: true,
        flatsAlso: true,
      );
      expect(_labels(bar), [
        'Home',
        'Search',
        'Chats',
        'Roommates',
        'Priorities',
        'Profile',
      ]);
    });

    test('4. owner', () {
      final bar = destinationsFor(HomiziRole.host, signedIn: true);
      expect(_labels(bar), [
        'Home',
        'My Listings',
        'Matches',
        'Chats',
        'Profile',
      ]);
      expect(bar[1].path, '/owner');
      expect(bar[2].path, '/host/top-matches');
    });

    test('5. broker', () {
      final bar = destinationsFor(HomiziRole.broker, signedIn: true);
      expect(_labels(bar), ['Home', 'Listings', 'Leads', 'Chats', 'Profile']);
      expect(bar[1].path, '/broker/listings');
      expect(bar[2].path, '/broker/leads');
    });

    test('6. PG owner', () {
      expect(_labels(pgOwnerDestinations), [
        'Home',
        'My PG',
        'Enquiries',
        'Chats',
        'Profile',
      ]);
      expect(pgOwnerDestinations[1].path, '/post-property/pg/seekers');
      expect(pgOwnerDestinations[2].path, '/post-property/pg/enquiries');
    });

    test('the bar does not change on chat pages or Likes', () {
      // QA bug 11: the chats section used to swap in Home, Chats, Likes.
      final tenant = destinationsFor(
        HomiziRole.tenant,
        signedIn: true,
        showPriorities: false,
      );
      expect(_labels(tenant), ['Home', 'Search', 'Chats', 'Profile']);
      for (final path in [
        '/home',
        '/explore',
        '/chats',
        '/chats/x',
        '/likes',
      ]) {
        expect(tenant[selectedNavIndex(tenant, path)].label, isNot('Likes'));
      }
    });
  });

  group('selection', () {
    test('a chat page and Likes select Chats', () {
      final tenant = destinationsFor(HomiziRole.tenant, signedIn: true);
      expect(tenant[selectedNavIndex(tenant, '/chats/with/x')].label, 'Chats');
      expect(tenant[selectedNavIndex(tenant, '/likes')].label, 'Chats');
      expect(tenant[selectedNavIndex(tenant, '/chats')].label, 'Chats');
      expect(tenant[selectedNavIndex(tenant, '/home')].label, 'Home');
      expect(tenant[selectedNavIndex(tenant, '/explore')].label, 'Search');
    });

    test('top matches selects Matches for an owner', () {
      final owner = destinationsFor(HomiziRole.host, signedIn: true);
      expect(
        owner[selectedNavIndex(owner, '/host/top-matches')].label,
        'Matches',
      );
      expect(owner[selectedNavIndex(owner, '/owner')].label, 'My Listings');
    });

    test('the chats section covers the inbox, chat pages and Likes', () {
      expect(isChatSectionPath('/chats'), isTrue);
      expect(isChatSectionPath('/chats/with?user=1'), isTrue);
      expect(isChatSectionPath('/likes'), isTrue);
      expect(isChatSectionPath('/home'), isFalse);
    });
  });
}
