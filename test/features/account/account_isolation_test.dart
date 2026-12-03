import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:homizi/core/backend/registration_repository.dart';
import 'package:homizi/core/storage/storage_key.dart';
import 'package:homizi/features/account/demo_account_gateway.dart';
import 'package:homizi/features/account/profile_records.dart';

void main() {
  tearDown(() {
    bindStorageUser(null);
    RegistrationRepository.bindSession(null);
  });

  test('a new demo user does not keep the previous name or photo', () async {
    final gateway = DemoAccountGateway();
    gateway.bindUser('demo-mira');
    await gateway.saveTenantProfile(
      const TenantProfile(
        displayName: 'Mira Shah',
        occupation: 'Architect',
        bio: 'Looking for a flatmate in Bengaluru.',
      ),
    );
    final stored = await gateway.saveProfilePhoto(
      Uint8List.fromList(const [1, 2, 3, 4]),
    );
    expect(stored.startsWith('data:image/png;base64,'), isTrue);
    expect((await gateway.loadTenantProfile()).displayName, 'Mira Shah');
    expect((await gateway.loadTenantProfile()).avatarUrl, isNotNull);

    gateway.bindUser('demo-priyu');
    final next = await gateway.loadTenantProfile();
    expect(next.displayName, isEmpty);
    expect(next.occupation, isEmpty);
    expect(next.bio, isEmpty);
    expect(next.avatarUrl, isNull);
  });

  test('demo photos are stored per user, not in one shared key', () {
    bindStorageUser('user-a');
    final first = storageKey(demoAvatarPrefsKey);
    bindStorageUser('user-b');
    final second = storageKey(demoAvatarPrefsKey);
    expect(first, contains('user-a'));
    expect(second, contains('user-b'));
    expect(first, isNot(second));
    expect(first.contains(legacyDemoAvatarPrefsKey), isFalse);
  });

  test('profile reads do not follow a different auth user', () async {
    RegistrationRepository.bindSession('demo-1');
    expect(RegistrationRepository.sessionOwnsAuth, isFalse);
    expect(RegistrationRepository.userId, isNull);
    expect(await RegistrationRepository.plan('tenant'), isNull);
    expect(await RegistrationRepository.ownIdentity(), isNull);

    RegistrationRepository.bindSession('a1019000-0000-4000-8000-000000000011');
    expect(RegistrationRepository.sessionOwnsAuth, isFalse);
    expect(await RegistrationRepository.plan('tenant'), isNull);
  });

  test(
    'a session id that is not the auth user does not load an account',
    () async {
      expect(await RegistrationRepository.accountForSession('demo-1'), isNull);
      expect(
        await RegistrationRepository.accountForSession(
          'a1019000-0000-4000-8000-000000000028',
        ),
        isNull,
      );
      expect(await RegistrationRepository.myAccount(), isNull);
    },
  );
}
