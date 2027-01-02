import 'package:flutter_test/flutter_test.dart';
import 'package:homizi/core/routing/route_paths.dart';
import 'package:homizi/features/roles/spec_role_flow.dart';

void main() {
  test('each role ends on the screen from the spec', () {
    expect(
      specEndLocation(wire: 'tenant'),
      '${RoutePaths.registerFinish}?ready=1',
    );
    expect(
      specEndLocation(wire: 'tenant', flatmate: true),
      RoutePaths.roommate,
    );
    expect(specEndLocation(wire: 'owner'), RoutePaths.postOwner);
    expect(
      specEndLocation(wire: 'owner', afterPost: true, accurateMatching: true),
      RoutePaths.ownerDashboard,
    );
    expect(specEndLocation(wire: 'owner', afterPost: true), RoutePaths.home);
    expect(specEndLocation(wire: 'broker'), RoutePaths.partnerHome);
    expect(
      specEndLocation(wire: 'broker', afterPost: true),
      RoutePaths.partnerHome,
    );
    expect(specEndLocation(wire: 'pg_owner'), RoutePaths.postPg);
    expect(specEndLocation(wire: 'host', pg: true), RoutePaths.postPg);
  });

  test('a flatmate-only search is not a home search', () {
    expect(specFlatmateSearch(['flatmate']), isTrue);
    expect(specFlatmateSearch(['entire_home']), isFalse);
    expect(specFlatmateSearch(['flatmate', 'entire_home']), isFalse);
    expect(specFlatmateSearch(null), isFalse);
  });

  test('a flatmate search plus a home type is also a flat search', () {
    expect(specAlsoSearchFlats(['flatmate', 'entire_home']), isTrue);
    expect(specAlsoSearchFlats(['flatmate', 'pg', 'shared_room']), isTrue);
    expect(specAlsoSearchFlats(['flatmate']), isFalse);
    expect(specAlsoSearchFlats(['entire_home']), isFalse);
    expect(specAlsoSearchFlats(null), isFalse);
  });
}
