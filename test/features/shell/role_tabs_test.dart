import 'package:flutter_test/flutter_test.dart';
import 'package:homizi/features/roles/flatmate_mode.dart';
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
      expect(pgOwnerDestinations[1].path, '/post-property/pg');
      expect(pgOwnerDestinations[2].path, '/post-property/pg/enquiries');
    });

    test('the chats bar is Home, Chats, Likes for bars 1 to 3', () {
      final chats = ['Home', 'Chats', 'Likes'];
      for (final bar in [
        destinationsFor(HomiziRole.tenant, signedIn: true, chatSection: true),
        destinationsFor(
          HomiziRole.tenant,
          signedIn: true,
          flatmate: true,
          chatSection: true,
        ),
        destinationsFor(
          HomiziRole.tenant,
          signedIn: true,
          tenantFlatmate: true,
          chatSection: true,
        ),
      ]) {
        expect(_labels(bar), chats);
      }
    });

    test('owners and brokers keep their bar on chat pages', () {
      expect(
        _labels(
          destinationsFor(HomiziRole.host, signedIn: true, chatSection: true),
        ),
        ['Home', 'My Listings', 'Matches', 'Chats', 'Profile'],
      );
      expect(
        _labels(
          destinationsFor(HomiziRole.broker, signedIn: true, chatSection: true),
        ),
        ['Home', 'Listings', 'Leads', 'Chats', 'Profile'],
      );
    });

    test('the signed-out bar is unchanged', () {
      expect(
        _labels(destinationsFor(null, signedIn: false, chatSection: true)),
        ['Home', 'Homes', 'Chat', 'Profile'],
      );
    });
  });

  group('selection', () {
    test('a chat page selects Chats and Likes selects Likes', () {
      final tenant = destinationsFor(HomiziRole.tenant, signedIn: true);
      expect(tenant[selectedNavIndex(tenant, '/chats/with/x')].label, 'Chats');
      final chats = destinationsFor(
        HomiziRole.tenant,
        signedIn: true,
        chatSection: true,
      );
      expect(chats[selectedNavIndex(chats, '/likes')].label, 'Likes');
      expect(chats[selectedNavIndex(chats, '/chats')].label, 'Chats');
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

  group('tenantSearchesHomesAndFlatmates', () {
    test('a flatmate plus a home type counts', () {
      expect(
        tenantSearchesHomesAndFlatmates(lookingFor: ['flatmate', 'pg']),
        isTrue,
      );
    });

    test('a flatmate only search does not', () {
      expect(
        tenantSearchesHomesAndFlatmates(lookingFor: ['flatmate']),
        isFalse,
      );
    });

    test('homes only does not', () {
      expect(
        tenantSearchesHomesAndFlatmates(lookingFor: ['entire_home']),
        isFalse,
      );
    });

    test('discoverable as a flatmate counts for a home searcher', () {
      expect(
        tenantSearchesHomesAndFlatmates(
          lookingFor: ['private_room'],
          discoverable: true,
        ),
        isTrue,
      );
    });

    test('nothing saved is not a yes', () {
      expect(tenantSearchesHomesAndFlatmates(), isFalse);
    });
  });
}
