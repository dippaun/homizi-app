import 'package:flutter_test/flutter_test.dart';
import 'package:homizi/core/routing/old_addresses.dart';
import 'package:homizi/core/routing/route_paths.dart';

void main() {
  test('old addresses open the canvas screens that replaced them', () {
    String? open(String location) => oldAddressRedirect(Uri.parse(location));

    expect(open(RoutePaths.loginPhone), RoutePaths.login);
    expect(
      open('${RoutePaths.loginPhone}?redirect=%2Fchats'),
      '${RoutePaths.login}?redirect=%2Fchats',
    );
    expect(
      open('${RoutePaths.verifyContact}?channel=email'),
      RoutePaths.profileMe,
    );
    expect(open(RoutePaths.tenantProfile), RoutePaths.profileMe);
    expect(open(RoutePaths.searchStart), RoutePaths.filters);
    expect(open(RoutePaths.searchMatches), RoutePaths.explore);
    expect(open(RoutePaths.tenantSearch), RoutePaths.explore);
    expect(open(RoutePaths.flowTenant), RoutePaths.home);
    expect(open(RoutePaths.matchSwipe), RoutePaths.flats);
    expect(open(RoutePaths.agreements), RoutePaths.rentAgreement);
    expect(open(RoutePaths.hostSeekers), RoutePaths.hostTopMatches);
  });

  test('current addresses are left alone', () {
    for (final path in [
      RoutePaths.home,
      RoutePaths.login,
      RoutePaths.filters,
      RoutePaths.explore,
      RoutePaths.profileMe,
      RoutePaths.demoDone,
    ]) {
      expect(oldAddressRedirect(Uri.parse(path)), isNull, reason: path);
    }
  });
}
