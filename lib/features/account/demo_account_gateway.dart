import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/widgets.dart';
import 'package:homizi/core/storage/device_string_store.dart';
import 'package:homizi/core/storage/storage_key.dart';
import 'package:homizi/core/verification/identity_verification_gateway.dart';
import 'package:homizi/features/account/account_gateway.dart';
import 'package:homizi/features/account/auth_contact.dart';
import 'package:homizi/features/account/profile_records.dart';
import 'package:homizi/features/session/session_state.dart';

/// On-device copy of one demo profile's photo.
///
/// The `flutter.homizi.` prefix keeps it under that person's storage scope.
/// It is not shared across accounts.
const demoAvatarPrefsKey = 'flutter.homizi.demo_avatar';

/// Older builds stored every demo photo in this one device key.
const legacyDemoAvatarPrefsKey = 'homizi.demo_profile_avatar';

/// Widget tests never answer the preferences channel, so a wait would hang.
bool _demoDeviceAnswers() {
  final name = WidgetsBinding.instance.runtimeType.toString();
  return !name.contains('Test');
}

/// In-memory account used when no Supabase URL or anon key is configured.
class DemoAccountGateway
    with GoogleSignInStub, AccountOtpDefaults
    implements AccountGateway {
  TenantProfile _tenant = const TenantProfile();
  HostProfile _host = const HostProfile();
  AccountRole? _role;
  String? _homiziWire;
  String? _boundUserId;

  /// Drops this gateway's memory when the signed-in person changes.
  ///
  /// The same instance is kept for the process. A new id must not keep the
  /// previous name, photo, or role.
  void bindUser(String? userId) {
    final trimmed = userId?.trim() ?? '';
    final next = trimmed.isEmpty ? null : trimmed;
    if (next == _boundUserId) {
      return;
    }
    _boundUserId = next;
    resetForNewDemo();
  }

  @override
  Future<AccountSnapshot?> restore({required String policyVersion}) async =>
      null;

  @override
  Future<AccountSnapshot> signInDev({
    required AuthContact contact,
    required String policyVersion,
  }) async {
    return AccountSnapshot(
      contact: contact.displayContact,
      policyVersion: policyVersion,
      role: _role,
      homiziWire: _homiziWire,
    );
  }

  @override
  Future<void> requestEmailOtp({required String email}) async {
    throw const AccountFailure(
      'A sign-in email is used only for staging with Supabase configured.',
    );
  }

  @override
  Future<AccountSnapshot> verifyEmailOtp({
    required String email,
    required String code,
    required String policyVersion,
  }) async {
    throw const AccountFailure(
      'A sign-in email is used only for staging with Supabase configured.',
    );
  }

  @override
  Future<AccountSnapshot?> adoptMagicLinkSession({
    required String policyVersion,
    required bool recordConsent,
  }) async => null;

  @override
  Future<AccountSnapshot> signUpWithPassword({
    required String email,
    required String password,
    required String policyVersion,
    required String? emailRedirectTo,
  }) async {
    throw const AccountFailure(
      'Password sign-in is only for staging with the flag on.',
    );
  }

  @override
  Future<AccountSnapshot> signInWithPasswordAccount({
    required String email,
    required String password,
    required String policyVersion,
  }) async {
    throw const AccountFailure(
      'Password sign-in is only for staging with the flag on.',
    );
  }

  @override
  @override
  Future<String?> stagingTestMobileMailbox(String phoneE164) async => null;

  @override
  Future<AccountSnapshot> signInWithQaCode({
    required String email,
    required String policyVersion,
  }) async {
    throw const AccountFailure(
      'The qa test sign-in is only for the hosted staging project.',
    );
  }

  @override
  Future<AccountSnapshot> signInWithReviewerCode({
    required String email,
    required String code,
    required String policyVersion,
  }) async {
    throw const AccountFailure(
      'The reviewer sign-in is only for the production project.',
    );
  }

  @override
  Future<void> ensureStagingTestUser({required String email}) async {
    throw const AccountFailure(
      'Staging test accounts are only created on the hosted staging project.',
    );
  }

  @override
  Future<void> recordConsent({required String policyVersion}) async {}

  @override
  Future<void> setRole(AccountRole role) async {
    _role = role;
    _homiziWire = switch (role) {
      AccountRole.tenant => 'tenant',
      AccountRole.host => _homiziWire == 'broker' ? 'broker' : 'host',
      AccountRole.both => 'tenant',
    };
  }

  @override
  Future<void> setPrimaryRole(String wire) async {
    final role = accountRoleForPrimaryWire(wire);
    if (role == null) {
      throw const AccountFailure('Choose a role.');
    }
    _role = role;
    _homiziWire = wire;
  }

  /// Drops the in-memory profile so a new testing login starts empty.
  void resetForNewDemo() {
    _tenant = const TenantProfile();
    _host = const HostProfile();
    _role = null;
    _homiziWire = null;
    if (_demoDeviceAnswers()) {
      unawaited(removeDeviceStringRaw(legacyDemoAvatarPrefsKey));
    }
  }

  @override
  Future<void> signOut() async {
    _role = null;
    _homiziWire = null;
  }

  @override
  Future<String> deleteAccount() async {
    _tenant = const TenantProfile();
    _host = const HostProfile();
    _role = null;
    _homiziWire = null;
    if (_demoDeviceAnswers()) {
      await removeDeviceString(demoAvatarPrefsKey);
      await removeDeviceStringRaw(legacyDemoAvatarPrefsKey);
    }
    return 'Deleted on this device. The server was not updated.';
  }

  @override
  Future<TenantProfile> loadTenantProfile() async {
    final current = _tenant.avatarUrl?.trim() ?? '';
    final scoped = _boundUserId == null || activeStorageUserId == _boundUserId;
    if (current.isEmpty && scoped && _demoDeviceAnswers()) {
      final stored = await readDeviceString(demoAvatarPrefsKey);
      if (stored != null && stored.trim().isNotEmpty) {
        _tenant = _tenant.copyWith(avatarUrl: stored.trim());
      }
    }
    return _tenant;
  }

  @override
  Future<void> saveTenantProfile(TenantProfile profile) async {
    _tenant = TenantProfile(
      displayName: profile.displayName.trim(),
      occupation: profile.occupation.trim(),
      bio: profile.bio.trim(),
      verification: profile.verification == VerificationStatus.notStarted
          ? _tenant.verification
          : profile.verification,
      preferences: profile.preferences,
      avatarUrl: profile.avatarUrl ?? _tenant.avatarUrl,
      ageRange: profile.ageRange,
    );
  }

  @override
  Future<String> saveProfilePhoto(Uint8List pngBytes) async {
    final ref = 'data:image/png;base64,${base64Encode(pngBytes)}';
    _tenant = _tenant.copyWith(avatarUrl: ref);
    if (_demoDeviceAnswers()) {
      await writeDeviceString(demoAvatarPrefsKey, ref);
    }
    return ref;
  }

  @override
  Future<void> removeProfilePhoto() async {
    _tenant = _tenant.copyWith(clearAvatar: true);
    if (_demoDeviceAnswers()) {
      await removeDeviceString(demoAvatarPrefsKey);
      await removeDeviceStringRaw(legacyDemoAvatarPrefsKey);
    }
  }

  @override
  Future<VerificationStatus> requestMockVerification() async {
    _tenant = _tenant.copyWith(verification: VerificationStatus.mockPending);
    return VerificationStatus.mockPending;
  }

  @override
  Future<HostProfile> loadHostProfile() async => _host;

  @override
  Future<void> saveHostProfile(HostProfile profile) async {
    _host = profile.copyWith(created: true);
  }
}
