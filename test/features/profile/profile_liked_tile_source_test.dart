import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// QA 23 Dec 2026 (cross-screen mismatch 3): Profile said "0 Liked homes"
/// while Likes said "Liked · 2". The tile counted interests 'save' rows
/// (profile_activity.saved_count); the Likes list reads the live likes graph.
/// The tile must count the graph's liked homes, as the Likes list does.
void main() {
  test('the Liked homes tile counts the likes graph homes', () {
    final source = File(
      'lib/features/profile/designed_profile_page.dart',
    ).readAsStringSync();
    expect(source, contains('graph.outgoingHomes('));
    expect(source, contains('likedHomes ?? a.savedCount'));
    expect(
      source,
      isNot(contains("a.savedCount,\n              'Liked homes'")),
    );
  });
}
