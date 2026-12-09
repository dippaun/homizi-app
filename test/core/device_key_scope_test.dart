import 'package:flutter_test/flutter_test.dart';
import 'package:homizi/core/storage/storage_key.dart';

void main() {
  tearDown(() => bindStorageUser(null));

  test('listing draft and roommate post choice are kept per account', () {
    bindStorageUser('user-a');
    final aDraft = storageKey('homizi.listing_draft.v1');
    final aChoice = storageKey('roommate_finder_post');
    bindStorageUser('user-b');
    expect(storageKey('homizi.listing_draft.v1'), isNot(aDraft));
    expect(storageKey('roommate_finder_post'), isNot(aChoice));
    bindStorageUser(null);
    expect(storageKey('homizi.listing_draft.v1'), isNot(aDraft));
  });
}
