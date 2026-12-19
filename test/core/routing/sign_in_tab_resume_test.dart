import 'package:flutter_test/flutter_test.dart';
import 'package:homizi/core/routing/route_paths.dart';
import 'package:homizi/core/routing/sign_in_gate.dart';

void main() {
  test('signing in from a bare tab opens Home; deep pages still resume', () {
    for (final tab in [
      RoutePaths.profile,
      RoutePaths.matches,
      RoutePaths.saved,
      RoutePaths.seekers,
    ]) {
      expect(signInResumeTarget(tab), isNull, reason: tab);
    }
    expect(signInResumeTarget(RoutePaths.chats), RoutePaths.chats);
    expect(
      signInResumeTarget('/matches/demo-match/chat?name=Priya'),
      '/matches/demo-match/chat?name=Priya',
    );
    expect(signInResumeTarget('/listing/abc'), '/listing/abc');
    expect(signInResumeTarget(RoutePaths.profileInquiries), isNotNull);
  });
}
