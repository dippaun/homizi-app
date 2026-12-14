import 'package:flutter_test/flutter_test.dart';
import 'package:homizi/core/storage/member_state_store.dart';
import 'package:homizi/core/storage/storage_key.dart';

void main() {
  tearDown(MemberStateStore.clearMemory);

  test('a signed-out guest keeps values only in memory', () async {
    expect(
      await MemberStateStore.read('flutter.homizi.priorities_tenant'),
      isNull,
    );
    await MemberStateStore.write('flutter.homizi.priorities_tenant', 'x');
    expect(
      await MemberStateStore.read('flutter.homizi.priorities_tenant'),
      'x',
    );
    await MemberStateStore.remove('flutter.homizi.priorities_tenant');
    expect(
      await MemberStateStore.read('flutter.homizi.priorities_tenant'),
      isNull,
    );
  });

  test('switching person forgets the last person\'s values', () async {
    await MemberStateStore.write('flutter.homizi.applied_filters', 'old');
    bindStorageUser('a1b2c3d4-0000-4000-8000-000000000001');
    expect(
      await MemberStateStore.read('flutter.homizi.applied_filters'),
      isNull,
    );
    bindStorageUser(null);
  });

  test('per-person keys go to the database, device settings do not', () {
    for (final key in [
      'flutter.homizi.priorities_tenant',
      'flutter.homizi.applied_filters',
      'homizi.listing_draft.v1',
      'roommate_finder_post',
      'profile_view_role.tenant',
      'search_setup_done_a1b2',
    ]) {
      expect(isUserScopedKey(key), isTrue, reason: key);
    }
    expect(isUserScopedKey(themePreferenceKey), isFalse);
    expect(isUserScopedKey(splashSeenPreferenceKey), isFalse);
  });
}
