import 'dart:convert';
import 'dart:typed_data';

import 'package:homizi/core/backend/registration_repository.dart';
import 'package:homizi/core/config/app_config.dart';
import 'package:homizi/core/network/offline_failure.dart';
import 'package:homizi/core/verification/identity_verification_gateway.dart';
import 'package:homizi/features/account/account_gateway.dart';
import 'package:homizi/features/account/auth_contact.dart';
import 'package:homizi/features/account/auth_failure.dart';
import 'package:homizi/features/account/profile_records.dart';
import 'package:homizi/features/auth/otp/contact_verification.dart';
import 'package:homizi/features/auth/otp/otp_messages.dart';
import 'package:homizi/features/auth/otp/phone_otp_channel.dart';
import 'package:homizi/features/session/session_lifecycle.dart';
import 'package:homizi/features/session/session_state.dart';
import 'package:http/http.dart' as http;
import 'package:supabase_flutter/supabase_flutter.dart';

/// Local fixture password from `supabase/seed.sql`.
/// Used only when [allowDevPassword] is true. Production never calls it.
const devFixturePassword = 'local-dev-only';

class SupabaseAccountGateway implements AccountGateway {
  SupabaseAccountGateway(
    this._client, {
    required this.allowDevPassword,
    this.captchaToken = '',
    this.logAuthCodes = false,
    this.isStagingTestPhone = _notAStagingTestPhone,
  });

  /// True only for a number listed in staging `PHONE_TEST_NUMBERS`.
  final bool Function(String phoneE164) isStagingTestPhone;

  static bool _notAStagingTestPhone(String phoneE164) => false;

  final SupabaseClient _client;
  final bool allowDevPassword;

  /// Dev and staging print the Auth error code. Production does not.
  final bool logAuthCodes;

  String _authFailure(AuthException error) {
    return authFailureMessage(error, logCodes: logAuthCodes);
  }

  /// Public hCaptcha token for the next Auth call. Empty means captcha is off.
  final String captchaToken;

  String? get _captcha {
    final token = captchaToken.trim();
    return token.isEmpty ? null : token;
  }

  @override
  Future<AccountSnapshot?> restore({required String policyVersion}) async {
    final kept = await _refreshIfNeeded();
    if (!kept) {
      return null;
    }
    final user = _client.auth.currentUser;
    if (user == null) {
      return null;
    }
    try {
      await _ensureOwnAccount(_client);
      return await _snapshotFor(
        user.id,
        policyVersion: policyVersion,
        fallbackEmail: user.email,
      );
    } on Object {
      // A stored session for an account that no longer exists (deleted or
      // reset on the server) still has a valid-looking token. Drop it so
      // sign-in opens, instead of failing the first screen.
      await _dropSession();
      return null;
    }
  }

  @override
  Future<AccountSnapshot> signInDev({
    required AuthContact contact,
    required String policyVersion,
  }) async {
    if (!allowDevPassword) {
      throw const AccountFailure(
        'The development code is refused in production. Sign-in is not connected to an OTP provider in this build.',
      );
    }
    await _openDevSession(contact.authEmail);
    final user = _requireUser();
    if (contact.usesSyntheticEmail) {
      await _storePhonePrivately(userId: user.id, phone: contact.phoneE164!);
    }
    final read = await _ensureConsent(
      userId: user.id,
      policyVersion: policyVersion,
    );
    final snapshot = await _snapshotFor(
      user.id,
      policyVersion: policyVersion,
      account: read,
      fallbackEmail: user.email,
    );
    return AccountSnapshot(
      userId: snapshot.userId,
      contact: contact.displayContact,
      role: snapshot.role,
      homiziWire: snapshot.homiziWire,
      policyVersion: snapshot.policyVersion ?? policyVersion,
      emailVerified: snapshot.emailVerified,
      phoneVerified: snapshot.phoneVerified,
      phoneE164: snapshot.phoneE164,
    );
  }

  @override
  Future<void> requestPhoneSignIn({
    required String phoneE164,
    PhoneOtpChannel channel = PhoneOtpChannel.sms,
  }) async {
    final delivery = phoneDeliveryChannel(channel);
    try {
      await _client.auth.signInWithOtp(
        phone: phoneE164,
        shouldCreateUser: false,
        captchaToken: _captcha,
        channel: delivery == PhoneOtpChannel.whatsapp
            ? OtpChannel.whatsapp
            : OtpChannel.sms,
      );
    } on AuthException catch (error) {
      throw AccountFailure(_authFailure(error));
    } on Object catch (error) {
      throw AccountFailure(friendlyAuthFailure(error));
    }
  }

  @override
  Future<AccountSnapshot> verifyPhoneSignIn({
    required String phoneE164,
    required String code,
    required String policyVersion,
  }) async {
    return _verifyPhone(
      phoneE164: phoneE164,
      code: code,
      policyVersion: policyVersion,
      type: OtpType.sms,
    );
  }

  @override
  Future<void> requestPhoneChange({
    required String phoneE164,
    PhoneOtpChannel channel = PhoneOtpChannel.sms,
  }) async {
    _requireUser();
    final delivery = phoneDeliveryChannel(channel);
    try {
      // `updateUser` has no channel argument and the server sends SMS.
      // WhatsApp, and any send that also carries a captcha token, uses
      // PUT /auth/v1/user, which accepts `channel`.
      if (delivery == PhoneOtpChannel.sms && _captcha == null) {
        await _client.auth.updateUser(UserAttributes(phone: phoneE164));
        return;
      }
      await _putPhone(phoneE164, channel: delivery);
      await _client.auth.getUser();
    } on AccountFailure {
      rethrow;
    } on AuthException catch (error) {
      throw AccountFailure(_authFailure(error));
    } on Object catch (error) {
      throw AccountFailure(friendlyAuthFailure(error));
    }
  }

  @override
  Future<AccountSnapshot> confirmStagingTestPhone({
    required String phoneE164,
    required String policyVersion,
  }) async {
    final user = _requireUser();
    await _rememberTestPhone(user.id, phoneE164);
    try {
      final snapshot = await _snapshotFor(
        user.id,
        policyVersion: policyVersion,
        fallbackEmail: user.email,
      );
      return AccountSnapshot(
        userId: snapshot.userId,
        contact: snapshot.contact,
        role: snapshot.role,
        homiziWire: snapshot.homiziWire,
        policyVersion: snapshot.policyVersion ?? policyVersion,
        emailVerified: snapshot.emailVerified,
        phoneVerified: true,
        phoneE164: phoneE164,
      );
    } on AccountFailure {
      return AccountSnapshot(
        userId: user.id,
        contact: user.email ?? phoneE164,
        policyVersion: policyVersion,
        emailVerified: user.emailConfirmedAt != null,
        phoneVerified: true,
        phoneE164: phoneE164,
      );
    }
  }

  /// Writes the phone on the owner's contact row. A missing row or a refused
  /// update leaves the local verified flag in place. A number already stored
  /// for someone else is refused.
  Future<void> _rememberTestPhone(String userId, String phoneE164) async {
    // confirm_staging_test_mobile is only in supabase/pending and was never
    // applied, so calling it 404'd on every test-mobile sign-in. Save the
    // number directly, which is what always ran after that miss.
    try {
      await _client.from('account_contacts').upsert({
        'user_id': userId,
        'mobile': phoneE164,
      });
    } on PostgrestException catch (error) {
      if (_phoneAlreadyStored(error)) {
        throw const AccountFailure(duplicatePhoneMessage);
      }
    } on Object {
      // Row-level security or a missing contact row. The step still verifies.
    }
  }

  bool _phoneAlreadyStored(PostgrestException error) {
    final code = (error.code ?? '').toLowerCase();
    final lower = error.message.toLowerCase();
    return code == '23505' ||
        lower.contains('duplicate') ||
        lower.contains('unique');
  }

  @override
  Future<AccountSnapshot> verifyPhoneChange({
    required String phoneE164,
    required String code,
    required String policyVersion,
  }) async {
    return _verifyPhone(
      phoneE164: phoneE164,
      code: code,
      policyVersion: policyVersion,
      type: OtpType.phoneChange,
    );
  }

  Future<AccountSnapshot> _verifyPhone({
    required String phoneE164,
    required String code,
    required String policyVersion,
    required OtpType type,
  }) async {
    try {
      final verified = await _client.auth.verifyOTP(
        phone: phoneE164,
        token: code,
        type: type,
        captchaToken: _captcha,
      );
      if (verified.session == null && type == OtpType.sms) {
        throw const AccountFailure(
          'That code was not accepted. No session was started.',
        );
      }
    } on AccountFailure {
      rethrow;
    } on AuthException catch (error) {
      throw AccountFailure(_authFailure(error));
    } on Object catch (error) {
      throw AccountFailure(friendlyAuthFailure(error));
    }
    final user = _requireUser();
    await _ensureOwnAccount(_client);
    final read = await _ensureConsent(
      userId: user.id,
      policyVersion: policyVersion,
    );
    final snapshot = await _snapshotFor(
      user.id,
      policyVersion: policyVersion,
      account: read,
      fallbackEmail: user.email,
    );
    return AccountSnapshot(
      userId: snapshot.userId,
      contact: phoneE164,
      role: snapshot.role,
      homiziWire: snapshot.homiziWire,
      policyVersion: snapshot.policyVersion ?? policyVersion,
      emailVerified: snapshot.emailVerified,
      phoneVerified: snapshot.phoneVerified,
      phoneE164: snapshot.phoneE164,
    );
  }

  /// Auth accepts `channel` on PUT /auth/v1/user. `updateUser` does not.
  /// Verification of the code is still [OtpType.phoneChange].
  Future<void> _putPhone(
    String phoneE164, {
    required PhoneOtpChannel channel,
  }) async {
    final session = _client.auth.currentSession;
    final access = session?.accessToken ?? '';
    if (access.isEmpty) {
      throw const AccountFailure('Sign in before verifying a mobile number.');
    }
    final authUser = Uri.parse(
      _client.rest.url,
    ).replace(path: '/auth/v1/user', query: '');
    final apiKey = _client.headers['apikey'] ?? '';
    final body = <String, Object?>{
      'phone': phoneE164,
      'channel': channel == PhoneOtpChannel.whatsapp ? 'whatsapp' : 'sms',
    };
    final captcha = _captcha;
    if (captcha != null) {
      body['gotrue_meta_security'] = {'captcha_token': captcha};
    }
    final response = await http.put(
      authUser,
      headers: {
        'apikey': apiKey,
        'Authorization': 'Bearer $access',
        'Content-Type': 'application/json',
      },
      body: jsonEncode(body),
    );
    if (response.statusCode >= 200 && response.statusCode < 300) {
      return;
    }
    throw AccountFailure(
      _authHttpFailure(
        response.statusCode,
        response.body,
        logCodes: logAuthCodes,
      ),
    );
  }

  @override
  Future<void> recordConsent({required String policyVersion}) async {
    final user = _requireUser();
    await _ensureConsent(userId: user.id, policyVersion: policyVersion);
  }

  @override
  Future<void> setRole(AccountRole role) async {
    _requireUser();
    await _guard(() async {
      final wire = switch (role) {
        AccountRole.tenant => 'tenant',
        AccountRole.host => 'host',
        AccountRole.both => 'tenant',
      };
      await RegistrationRepository.activateRole(wire);
    });
  }

  @override
  Future<void> setPrimaryRole(String wire) async {
    final legacy = legacyUsersRoleForPrimaryWire(wire);
    if (legacy == null) {
      throw const AccountFailure('Choose a role.');
    }
    _requireUser();
    await _guard(() => RegistrationRepository.activateRole(wire));
  }

  @override
  Future<void> signOut() async {
    await _client.auth.signOut();
  }

  @override
  Future<String> deleteAccount() async {
    final user = _requireUser();
    await _removeOwnPhotos(user.id);
    final raw = await _guard(() => _client.rpc<dynamic>('delete_own_account'));
    if (raw is! Map || raw['ok'] != true) {
      throw const AccountFailure(
        'The account was not deleted. Contact details stay on the server.',
      );
    }
    if (raw.keys.any(
      (key) => key == 'phone' || key == 'email' || key == 'address_line',
    )) {
      throw const AccountFailure(
        'The account was not deleted. Contact details stay on the server.',
      );
    }
    final storageRemoved = raw['storage_removed'] != false;
    try {
      await signOut();
    } on AuthException {
      // The auth row is already gone. The app session is cleared next.
    }
    if (!storageRemoved) {
      return 'Deleted on this server. Profile, listings, and messages are gone. Listing photos could not be removed from storage. A production backup is not part of this delete.';
    }
    return 'Deleted on this server. Profile, listings, messages, and the private contact row are gone. A production backup is not part of this delete.';
  }

  /// Refreshes an access token that is expired or inside the lead window.
  /// A failed refresh signs out so the next screen can send a new code.
  /// The token value is not read into a log or an error string.
  Future<bool> _refreshIfNeeded() async {
    final session = _client.auth.currentSession;
    final refreshToken = session?.refreshToken;
    final action = sessionRecovery(
      hasSession: session != null,
      expiresAtUnix: session?.expiresAt,
      hasRefreshToken: refreshToken != null && refreshToken.isNotEmpty,
      nowUnix: DateTime.now().millisecondsSinceEpoch ~/ 1000,
    );
    if (action == SessionRecovery.keep) {
      return _client.auth.currentUser != null;
    }
    if (action == SessionRecovery.refresh) {
      try {
        final refreshed = await _client.auth.refreshSession();
        if (refreshed.session == null) {
          await _dropSession();
          return false;
        }
        return true;
      } on Object {
        // Refused refresh token (deleted user) or any other failure.
        await _dropSession();
        return false;
      }
    }
    await _dropSession();
    return false;
  }

  Future<void> _dropSession() async {
    try {
      await _client.auth.signOut();
    } on Object {
      // The stored session is already unusable.
    }
  }

  Future<void> _removeOwnPhotos(String userId) async {
    try {
      final top = await _client.storage
          .from('listing-photos')
          .list(path: userId);
      for (final folder in top) {
        if (folder.name.isEmpty) {
          continue;
        }
        final prefix = '$userId/${folder.name}';
        final nested = await _client.storage
            .from('listing-photos')
            .list(path: prefix);
        final paths = [
          for (final file in nested)
            if (file.name.isNotEmpty) '$prefix/${file.name}',
        ];
        if (paths.isNotEmpty) {
          await _client.storage.from('listing-photos').remove(paths);
        }
      }
    } catch (_) {
      // The database function also tries to remove owner-scoped objects.
    }
  }

  @override
  Future<TenantProfile> loadTenantProfile() async {
    final user = _requireUser();
    final card = await _guard(
      () => _client
          .from('member_profile')
          .select(
            'public_name, about, occupation_type, avatar_path, id_verified, tenant',
          )
          .eq('user_id', user.id)
          .maybeSingle(),
    );
    // Owners, PG owners and brokers often have no public member card yet.
    // Show their identity details instead of a developer error.
    final row = card == null ? <String, dynamic>{} : _map(card);
    final identity = await RegistrationRepository.ownIdentity();
    final tenant = await RegistrationRepository.ownTenant();
    final preferenceRows = <Map<String, dynamic>>[
      if (tenant != null)
        {
          'budget_min_inr': tenant['budget_min_inr'],
          'budget_max_inr': tenant['budget_max_inr'],
          'city': tenant['search_city'],
          'localities': tenant['preferred_localities'],
          'occupancy': tenant['occupants_count'],
          'property_types': tenant['looking_for'],
          'lifestyle': const <String>[],
        },
    ];
    final preferenceRow = preferenceRows.isEmpty
        ? null
        : _map(preferenceRows.first);
    final preferences = preferencesFromRow(preferenceRow);
    return TenantProfile(
      displayName: _text(identity?['public_name']).isNotEmpty
          ? _text(identity?['public_name'])
          : _text(row['public_name']),
      occupation: _text(tenant?['occupation_type']).isNotEmpty
          ? _text(tenant?['occupation_type'])
          : _text(row['occupation_type']),
      bio: _text(tenant?['about_me']).isNotEmpty
          ? _text(tenant?['about_me'])
          : _text(row['about']),
      verification: row['id_verified'] == true
          ? VerificationStatus.mockVerified
          : VerificationStatus.notStarted,
      preferences: preferences.copyWith(
        city: _text(identity?['current_city']).isNotEmpty
            ? _text(identity?['current_city'])
            : _text(tenant?['search_city']).isNotEmpty
            ? _text(tenant?['search_city'])
            : preferences.city,
        budgetMinInr: tenant?['budget_min_inr'] is int
            ? tenant!['budget_min_inr'] as int
            : preferences.budgetMinInr,
        budgetMaxInr: tenant?['budget_max_inr'] is int
            ? tenant!['budget_max_inr'] as int
            : preferences.budgetMaxInr,
      ),
      avatarUrl: _text(identity?['avatar_path']).isNotEmpty
          ? _text(identity?['avatar_path'])
          : _text(row['avatar_path']),
      ageRange: _text(row['age_range']),
    );
  }

  @override
  Future<String> saveProfilePhoto(Uint8List pngBytes) async {
    final user = _requireUser();
    final path = '${user.id}/avatar.png';
    final url = _versionedAvatarUrl(path);
    await _guard(() async {
      await _client.storage
          .from('avatars')
          .uploadBinary(
            path,
            pngBytes,
            fileOptions: const FileOptions(
              upsert: true,
              contentType: 'image/png',
              cacheControl: '0',
            ),
          );
      // Write the photo address straight to the identity row and check it
      // landed. A silent miss used to show the photo once and lose it on
      // the next load.
      final rows = await _client
          .from('account_identity')
          .update({'avatar_path': url})
          .eq('user_id', user.id)
          .select('user_id');
      if (rows.isEmpty) {
        await RegistrationRepository.mirrorIdentity(avatarPath: url);
        final saved = await _client
            .from('account_identity')
            .select('avatar_path')
            .eq('user_id', user.id)
            .maybeSingle();
        if (saved == null || saved['avatar_path'] != url) {
          throw const AccountFailure('That photo could not be saved.');
        }
      }
    });
    return url;
  }

  /// Public URL for this account's avatar. [v] changes on every save so a
  /// browser or image cache cannot keep the previous bytes.
  String _versionedAvatarUrl(String path) {
    final base = _client.storage.from('avatars').getPublicUrl(path);
    final version = DateTime.now().millisecondsSinceEpoch;
    final join = base.contains('?') ? '&' : '?';
    return '$base${join}v=$version';
  }

  @override
  Future<void> removeProfilePhoto() async {
    final user = _requireUser();
    await _guard(() async {
      try {
        await _client.storage.from('avatars').remove(['${user.id}/avatar.png']);
      } catch (_) {
        // A missing object still clears the profile column.
      }
      await _client
          .from('account_identity')
          .update({'avatar_path': null})
          .eq('user_id', user.id);
    });
  }

  @override
  Future<void> saveTenantProfile(TenantProfile profile) async {
    _requireUser();
    await _guard(() async {
      await RegistrationRepository.mirrorIdentity(
        publicName: profile.displayName,
        city: profile.preferences.city,
      );
      await RegistrationRepository.mirrorTenant(
        city: profile.preferences.city,
        budgetMin: profile.preferences.budgetMinInr,
        budgetMax: profile.preferences.budgetMaxInr,
        localities: profile.preferences.localities,
        lookingFor: profile.preferences.propertyTypes,
        occupation: profile.occupation,
        about: profile.bio,
      );
    });
  }

  @override
  Future<VerificationStatus> requestMockVerification() async {
    _requireUser();
    final result = await _guard(
      () => _client.rpc<dynamic>('request_mock_verification'),
    );
    return verificationStatusFromWire(result as String?);
  }

  @override
  Future<HostProfile> loadHostProfile() async {
    final user = _requireUser();
    final row = await _guard(
      () => _client
          .from('role_owner')
          .select('owner_type, company_name')
          .eq('user_id', user.id)
          .maybeSingle(),
    );
    final pg = await _guard(
      () => _client
          .from('role_pg_owner')
          .select('operator_type, business_name')
          .eq('user_id', user.id)
          .maybeSingle(),
    );
    if (row == null && pg == null) {
      return const HostProfile();
    }
    if (row == null) {
      return HostProfile(
        category: _text(pg?['operator_type']).isEmpty
            ? 'pg_owner'
            : _text(pg?['operator_type']),
        companyName: _text(pg?['business_name']),
        created: true,
      );
    }
    return HostProfile(
      category: _text(row['owner_type']).isEmpty
          ? 'owner'
          : _text(row['owner_type']),
      companyName: _text(row['company_name']),
      created: true,
    );
  }

  @override
  Future<void> saveHostProfile(HostProfile profile) async {
    _requireUser();
    await _guard(() async {
      final pgRole =
          profile.category == 'pg_owner' || profile.category == 'partnership';
      if (pgRole) {
        await RegistrationRepository.mirrorPg({
          if (profile.companyName.trim().isNotEmpty)
            'business_name': profile.companyName.trim(),
          if (profile.category == 'partnership')
            'operator_type': profile.category,
        });
        return;
      }
      await RegistrationRepository.mirrorOwner(
        companyName: profile.companyName,
      );
    });
  }

  @override
  Future<void> requestEmailOtp({required String email}) async {
    try {
      // No emailRedirectTo. The email is a 6-digit code. A link in the
      // template is only a fallback and is adopted separately.
      // shouldCreateUser stays true so a new address can receive a code.
      // Phone sign-in is separate and does not create a user.
      await _client.auth.signInWithOtp(
        email: email,
        shouldCreateUser: true,
        captchaToken: _captcha,
      );
    } on AuthException catch (error) {
      throw AccountFailure(_authFailure(error));
    } on Object catch (error) {
      throw AccountFailure(friendlyAuthFailure(error));
    }
  }

  @override
  Future<AccountSnapshot> signUpWithPassword({
    required String email,
    required String password,
    required String policyVersion,
    required String? emailRedirectTo,
  }) async {
    _refuseFixturePassword(password);
    try {
      final created = await _client.auth.signUp(
        email: email,
        password: password,
        emailRedirectTo: emailRedirectTo,
        captchaToken: _captcha,
      );
      if (created.session == null) {
        throw const AccountFailure(
          'Account created. Email not confirmed yet. Open the confirmation message, then sign in with the password.',
        );
      }
    } on AccountFailure {
      rethrow;
    } on AuthException catch (error) {
      throw AccountFailure(_authFailure(error));
    } on Object catch (error) {
      throw AccountFailure(friendlyAuthFailure(error));
    }
    return _passwordSnapshot(email: email, policyVersion: policyVersion);
  }

  @override
  Future<AccountSnapshot> signInWithPasswordAccount({
    required String email,
    required String password,
    required String policyVersion,
  }) async {
    // The staging test mailbox uses this same path. _passwordSnapshot calls
    // ensure_own_account after the password session starts.
    _refuseFixturePassword(password);
    try {
      final signedIn = await _client.auth.signInWithPassword(
        email: email,
        password: password,
      );
      if (signedIn.session == null) {
        throw const AccountFailure(
          'That password was not accepted. No session was started.',
        );
      }
    } on AccountFailure {
      rethrow;
    } on AuthException catch (error) {
      throw AccountFailure(_authFailure(error));
    } on Object catch (error) {
      throw AccountFailure(friendlyAuthFailure(error));
    }
    return _passwordSnapshot(email: email, policyVersion: policyVersion);
  }

  @override
  Future<AccountSnapshot?> signInWithGoogle({
    required String policyVersion,
    required String redirectTo,
  }) async {
    try {
      final opened = await _client.auth.signInWithOAuth(
        OAuthProvider.google,
        redirectTo: redirectTo,
        authScreenLaunchMode: LaunchMode.externalApplication,
      );
      if (!opened) {
        throw const AccountFailure(googleSignInUnavailable);
      }
    } on AccountFailure {
      rethrow;
    } on AuthException catch (error) {
      throw AccountFailure(
        googleProviderFailure(error, logCodes: logAuthCodes),
      );
    } on Object catch (error) {
      throw AccountFailure(friendlyAuthFailure(error));
    }
    final user = _client.auth.currentUser;
    if (user == null) {
      return null;
    }
    await _ensureOwnAccount(_client);
    final read = await _ensureConsent(
      userId: user.id,
      policyVersion: policyVersion,
    );
    return _snapshotFor(
      user.id,
      policyVersion: policyVersion,
      account: read,
      fallbackEmail: user.email,
    );
  }

  @override
  @override
  Future<String?> stagingTestMobileMailbox(String phoneE164) async {
    try {
      final raw = await _client.rpc<dynamic>(
        'staging_test_mobile_mailbox',
        params: {'p_mobile': phoneE164},
      );
      final mailbox = raw is String ? raw.trim().toLowerCase() : '';
      return mailbox.isEmpty ? null : mailbox;
    } on Object {
      // Older databases lack the lookup. Use the qa+phone mailbox as before.
      return null;
    }
  }

  @override
  Future<AccountSnapshot> signInWithQaCode({
    required String email,
    required String policyVersion,
  }) async {
    final normalized = email.trim().toLowerCase();
    if (!isStagingQaEmail(normalized)) {
      throw const AccountFailure(
        'That email is not a qa test mailbox. No session was started.',
      );
    }
    try {
      final response = await _client.functions.invoke(
        'qa-test-signin',
        body: {'email': normalized, 'code': AppConfig.stagingTestCode},
      );
      final data = response.data;
      final tokenHash = data is Map ? data['token_hash'] : null;
      if (tokenHash is! String || tokenHash.isEmpty) {
        throw const AccountFailure(
          'The qa test sign-in did not return a token. No session was started.',
        );
      }
      final verified = await _client.auth.verifyOTP(
        tokenHash: tokenHash,
        type: OtpType.magiclink,
      );
      if (verified.session == null) {
        throw const AccountFailure(
          'The qa test sign-in was not accepted. No session was started.',
        );
      }
    } on AccountFailure {
      rethrow;
    } on FunctionException catch (error) {
      throw AccountFailure(
        error.status == 403
            ? 'That email or code is not allowed for the test sign-in. No session was started.'
            : 'The qa test sign-in is not available right now. No session was started.',
      );
    } on AuthException catch (error) {
      throw AccountFailure(_authFailure(error));
    } on Object catch (error) {
      throw AccountFailure(friendlyAuthFailure(error));
    }
    final user = _requireUser();
    await _ensureOwnAccount(_client);
    final read = await _ensureConsent(
      userId: user.id,
      policyVersion: policyVersion,
    );
    final snapshot = await _snapshotFor(
      user.id,
      policyVersion: policyVersion,
      account: read,
      fallbackEmail: user.email ?? normalized,
    );
    return AccountSnapshot(
      userId: snapshot.userId,
      contact: normalized,
      role: snapshot.role,
      homiziWire: snapshot.homiziWire,
      policyVersion: snapshot.policyVersion ?? policyVersion,
      emailVerified: snapshot.emailVerified,
      phoneVerified: snapshot.phoneVerified,
      phoneE164: snapshot.phoneE164,
    );
  }

  @override
  Future<AccountSnapshot> signInWithReviewerCode({
    required String email,
    required String code,
    required String policyVersion,
  }) async {
    final normalized = email.trim().toLowerCase();
    final trimmed = code.trim();
    if (!isStoreReviewerEmail(normalized) ||
        trimmed == AppConfig.devOtp ||
        !RegExp(r'^\d{6}$').hasMatch(trimmed)) {
      throw const AccountFailure(
        'That email or code is not the reviewer sign-in. No session was started.',
      );
    }
    try {
      final response = await _client.functions.invoke(
        'reviewer-signin',
        body: {'email': normalized, 'code': trimmed},
      );
      final data = response.data;
      final tokenHash = data is Map ? data['token_hash'] : null;
      if (tokenHash is! String || tokenHash.isEmpty) {
        throw const AccountFailure(
          'The reviewer sign-in did not return a token. No session was started.',
        );
      }
      final verified = await _client.auth.verifyOTP(
        tokenHash: tokenHash,
        type: OtpType.magiclink,
      );
      if (verified.session == null) {
        throw const AccountFailure(
          'The reviewer sign-in was not accepted. No session was started.',
        );
      }
    } on AccountFailure {
      rethrow;
    } on FunctionException catch (error) {
      throw AccountFailure(
        error.status == 403
            ? 'That email or code is not allowed for the reviewer sign-in. No session was started.'
            : 'The reviewer sign-in is not available right now. No session was started.',
      );
    } on AuthException catch (error) {
      throw AccountFailure(_authFailure(error));
    } on Object catch (error) {
      throw AccountFailure(friendlyAuthFailure(error));
    }
    final user = _requireUser();
    await _ensureOwnAccount(_client);
    await _ensureConsent(userId: user.id, policyVersion: policyVersion);
    final snapshot = await _snapshotFor(
      user.id,
      policyVersion: policyVersion,
      fallbackEmail: user.email ?? normalized,
    );
    return AccountSnapshot(
      userId: snapshot.userId,
      contact: normalized,
      role: snapshot.role,
      homiziWire: snapshot.homiziWire,
      policyVersion: snapshot.policyVersion ?? policyVersion,
      emailVerified: snapshot.emailVerified,
      phoneVerified: snapshot.phoneVerified,
      phoneE164: snapshot.phoneE164,
    );
  }

  @override
  Future<void> ensureStagingTestUser({required String email}) async {
    final normalized = email.trim().toLowerCase();
    if (!isStagingFreshTesterEmail(normalized)) {
      throw const AccountFailure(
        'That email is not a staging test mailbox. No account was created.',
      );
    }
    try {
      await _client.rpc<dynamic>(
        'staging_create_test_user',
        params: {'p_email': normalized},
      );
    } on PostgrestException catch (error) {
      throw AccountFailure(
        postgrestCause(message: error.message, code: error.code),
      );
    }
  }

  Future<AccountSnapshot> _passwordSnapshot({
    required String email,
    required String policyVersion,
  }) async {
    final user = _requireUser();
    await _ensureOwnAccount(_client);
    final read = await _ensureConsent(
      userId: user.id,
      policyVersion: policyVersion,
    );
    final snapshot = await _snapshotFor(
      user.id,
      policyVersion: policyVersion,
      account: read,
      fallbackEmail: user.email ?? email,
    );
    return AccountSnapshot(
      userId: snapshot.userId,
      contact: email,
      role: snapshot.role,
      homiziWire: snapshot.homiziWire,
      policyVersion: snapshot.policyVersion ?? policyVersion,
      emailVerified: snapshot.emailVerified,
      phoneVerified: snapshot.phoneVerified,
      phoneE164: snapshot.phoneE164,
    );
  }

  @override
  Future<AccountSnapshot?> adoptMagicLinkSession({
    required String policyVersion,
    required bool recordConsent,
  }) async {
    final user = _client.auth.currentUser;
    if (user == null) {
      return null;
    }
    await _ensureOwnAccount(_client);
    if (recordConsent && policyVersion.isNotEmpty) {
      await _ensureConsent(userId: user.id, policyVersion: policyVersion);
    }
    final snapshot = await _snapshotFor(
      user.id,
      policyVersion: policyVersion,
      fallbackEmail: user.email,
    );
    return AccountSnapshot(
      userId: snapshot.userId,
      contact: snapshot.contact,
      role: snapshot.role,
      homiziWire: snapshot.homiziWire,
      policyVersion: snapshot.policyVersion,
      emailVerified: snapshot.emailVerified,
      phoneVerified: snapshot.phoneVerified,
      phoneE164: snapshot.phoneE164,
    );
  }

  @override
  Future<AccountSnapshot> verifyEmailOtp({
    required String email,
    required String code,
    required String policyVersion,
  }) async {
    try {
      final verified = await _client.auth.verifyOTP(
        email: email,
        token: code,
        type: OtpType.email,
        captchaToken: _captcha,
      );
      if (verified.session == null) {
        throw const AccountFailure(
          'That code was not accepted. No session was started.',
        );
      }
    } on AccountFailure {
      rethrow;
    } on AuthException catch (error) {
      throw AccountFailure(_authFailure(error));
    } on Object catch (error) {
      throw AccountFailure(friendlyAuthFailure(error));
    }
    final user = _requireUser();
    await _ensureOwnAccount(_client);
    final read = await _ensureConsent(
      userId: user.id,
      policyVersion: policyVersion,
    );
    final snapshot = await _snapshotFor(
      user.id,
      policyVersion: policyVersion,
      account: read,
      fallbackEmail: user.email ?? email,
    );
    return AccountSnapshot(
      userId: snapshot.userId,
      contact: email,
      role: snapshot.role,
      homiziWire: snapshot.homiziWire,
      policyVersion: snapshot.policyVersion ?? policyVersion,
      emailVerified: snapshot.emailVerified,
      phoneVerified: snapshot.phoneVerified,
      phoneE164: snapshot.phoneE164,
    );
  }

  /// Session user, if Auth has one. The profile email step reads this.
  User? get authUser => _client.auth.currentUser;

  /// Emails a 6-digit code with `signInWithOtp`. No redirect is set.
  Future<void> requestProfileSignInCode({
    required String email,
    required bool shouldCreateUser,
  }) async {
    try {
      await _client.auth.signInWithOtp(
        email: email,
        shouldCreateUser: shouldCreateUser,
        captchaToken: _captcha,
      );
    } on AuthException catch (error) {
      throw AccountFailure(_authFailure(error));
    } on Object catch (error) {
      throw AccountFailure(friendlyAuthFailure(error));
    }
  }

  /// Links [email] to the signed-in user. Auth emails the 6-digit change code.
  Future<void> requestProfileEmailChange({required String email}) async {
    _requireUser();
    try {
      if (_captcha == null) {
        await _client.auth.updateUser(UserAttributes(email: email));
        return;
      }
      await _updateEmailWithCaptcha(email);
      await _client.auth.getUser();
    } on AccountFailure {
      rethrow;
    } on AuthException catch (error) {
      throw AccountFailure(_authFailure(error));
    } on Object catch (error) {
      throw AccountFailure(friendlyAuthFailure(error));
    }
  }

  /// Checks a 6-digit email code. True when Auth returned a session.
  ///
  /// Type `email_change` returns false for the first code when both the
  /// current and the new address must confirm.
  Future<bool> verifyProfileEmailCode({
    required String email,
    required String code,
    required bool emailChange,
  }) async {
    try {
      final verified = await _client.auth.verifyOTP(
        email: email,
        token: code,
        type: emailChange ? OtpType.emailChange : OtpType.email,
        captchaToken: _captcha,
      );
      return verified.session != null;
    } on AuthException catch (error) {
      throw AccountFailure(_authFailure(error));
    } on Object catch (error) {
      throw AccountFailure(friendlyAuthFailure(error));
    }
  }

  /// Reloads the Auth user after a code is accepted.
  Future<User?> reloadAuthUser() async {
    try {
      final response = await _client.auth.getUser();
      return response.user ?? _client.auth.currentUser;
    } on AuthException catch (error) {
      throw AccountFailure(_authFailure(error));
    } on Object catch (error) {
      throw AccountFailure(friendlyAuthFailure(error));
    }
  }

  /// Reads the account after the email code is accepted.
  /// [email] is the address the person just proved.
  Future<AccountSnapshot> refreshAfterEmailProof({
    required String email,
    required String policyVersion,
  }) async {
    final user = _requireUser();
    await _ensureOwnAccount(_client);
    if (policyVersion.trim().isNotEmpty) {
      await _ensureConsent(userId: user.id, policyVersion: policyVersion);
    }
    await reloadAuthUser();
    final snapshot = await _snapshotFor(
      user.id,
      policyVersion: policyVersion,
      fallbackEmail: email,
    );
    return AccountSnapshot(
      userId: snapshot.userId,
      contact: email,
      role: snapshot.role,
      homiziWire: snapshot.homiziWire,
      policyVersion:
          snapshot.policyVersion ??
          (policyVersion.trim().isEmpty ? null : policyVersion),
      emailVerified: snapshot.emailVerified,
      phoneVerified: snapshot.phoneVerified,
      phoneE164: snapshot.phoneE164,
    );
  }

  Future<void> _updateEmailWithCaptcha(String email) async {
    final session = _client.auth.currentSession;
    final access = session?.accessToken ?? '';
    if (access.isEmpty) {
      throw const AccountFailure('Sign in before changing the email.');
    }
    final authUser = Uri.parse(
      _client.rest.url,
    ).replace(path: '/auth/v1/user', query: '');
    final apiKey = _client.headers['apikey'] ?? '';
    final response = await http.put(
      authUser,
      headers: {
        'apikey': apiKey,
        'Authorization': 'Bearer $access',
        'Content-Type': 'application/json',
      },
      body: jsonEncode({
        'email': email,
        'gotrue_meta_security': {'captcha_token': _captcha},
      }),
    );
    if (response.statusCode >= 200 && response.statusCode < 300) {
      return;
    }
    throw AccountFailure(
      _authHttpFailure(
        response.statusCode,
        response.body,
        logCodes: logAuthCodes,
      ),
    );
  }

  Future<void> _openDevSession(String email) async {
    try {
      await _client.auth.signInWithPassword(
        email: email,
        password: devFixturePassword,
      );
      return;
    } on AuthException catch (error) {
      if (!_invalidCredentials(error)) {
        throw AccountFailure(_authFailure(error));
      }
    } on Object catch (error) {
      throw AccountFailure(friendlyAuthFailure(error));
    }
    try {
      final created = await _client.auth.signUp(
        email: email,
        password: devFixturePassword,
      );
      if (created.session == null) {
        throw const AccountFailure(
          'The session did not start. Email confirmation is on, so this build stopped. No message was sent.',
        );
      }
    } on AuthException catch (error) {
      if (_alreadyRegistered(error)) {
        throw const AccountFailure(
          'That email is already registered, and the development password did not match. No account was changed.',
        );
      }
      throw AccountFailure(_authFailure(error));
    } on Object catch (error) {
      throw AccountFailure(friendlyAuthFailure(error));
    }
  }

  Future<void> _storePhonePrivately({
    required String userId,
    required String phone,
  }) async {
    if (userId.isEmpty) {
      await _client.auth.signOut();
      throw const AccountFailure(
        'The phone could not be stored on your private contact record. Sign-in was cancelled.',
      );
    }
    try {
      await RegistrationRepository.mirrorContacts(mobile: phone);
    } on AccountFailure {
      rethrow;
    } catch (error) {
      await _client.auth.signOut();
      throw AccountFailure(_safeDataMessage(error));
    }
  }

  /// Records terms and privacy when the account still lacks them. Returns
  /// the account it read when nothing was written, so the snapshot that
  /// follows can reuse it instead of reading `get_my_account` again.
  Future<Map<String, dynamic>?> _ensureConsent({
    required String userId,
    required String policyVersion,
  }) async {
    final account = await RegistrationRepository.accountForSession(userId);
    final missingRaw = account?['missing_consents'];
    final missing = [
      for (final item in missingRaw is List ? missingRaw : const [])
        if (item == 'terms' || item == 'privacy') item.toString(),
    ];
    if (missing.isEmpty && account != null) {
      return account;
    }
    final kinds = missing.isEmpty ? const ['terms', 'privacy'] : missing;
    await _guard(
      () => RegistrationRepository.mirrorConsents(
        policyVersion: policyVersion,
        kinds: kinds,
      ),
    );
    return null;
  }

  Future<AccountSnapshot> _snapshotFor(
    String userId, {
    required String policyVersion,
    String? fallbackEmail,
    Map<String, dynamic>? account,
  }) async {
    account ??= await _guard(
      () => RegistrationRepository.accountForSession(userId),
    );
    final contacts = account?['contacts'];
    final contactRow = contacts is Map
        ? Map<String, dynamic>.from(contacts)
        : null;
    final storedWire = storedRegistrationRole(account);
    final homiziWire = homiziWireForRegistrationRole(storedWire);
    final role = accountRoleForRegistrationRole(storedWire);
    final missingRaw = account?['missing_consents'];
    final missing = {
      for (final item in missingRaw is List ? missingRaw : const [])
        item.toString(),
    };
    final accepted =
        account != null &&
            !missing.contains('terms') &&
            !missing.contains('privacy')
        ? policyVersion
        : null;
    final flags = ContactVerification.fromTimestamps(
      emailConfirmedAt: _client.auth.currentUser?.emailConfirmedAt,
      phoneConfirmedAt: _client.auth.currentUser?.phoneConfirmedAt,
    );
    final authPhone = (_client.auth.currentUser?.phone ?? '').trim();
    // A stored mobile counts only when this person verified it. A number
    // that came from a test, a seed or another sign-in is never shown.
    final storedPhone = contactRow?['mobile_verified'] == true
        ? ((contactRow?['mobile'] as String?) ?? '').trim()
        : '';
    final phoneOnFile = authPhone.isNotEmpty ? authPhone : storedPhone;
    final stagingTestPhone =
        phoneOnFile.isNotEmpty && isStagingTestPhone(phoneOnFile);
    return AccountSnapshot(
      userId: userId,
      contact: displayContactFor(
        email: contactRow?['email'] as String? ?? fallbackEmail,
        phone: storedPhone.isEmpty ? null : storedPhone,
      ),
      role: role,
      homiziWire: homiziWire,
      policyVersion: accepted,
      googleSignIn: _signedInWithGoogle(_client.auth.currentUser),
      emailVerified: flags.emailVerified,
      phoneVerified: flags.phoneVerified || stagingTestPhone,
      phoneE164: flags.phoneVerified || stagingTestPhone
          ? phoneOnFile
          : authPhone,
    );
  }

  User _requireUser() {
    final user = _client.auth.currentUser;
    if (user == null) {
      throw const AccountFailure('Sign in before updating your account.');
    }
    return user;
  }

  Future<T> _guard<T>(Future<T> Function() action) async {
    try {
      return await action();
    } on AccountFailure {
      rethrow;
    } on PostgrestException catch (error) {
      throw AccountFailure(
        postgrestCause(message: error.message, code: error.code),
      );
    } on AuthException catch (error) {
      throw AccountFailure(_authFailure(error));
    } on Object catch (error) {
      throw AccountFailure(friendlyAuthFailure(error));
    }
  }
}

bool _signedInWithGoogle(User? user) {
  if (user == null) {
    return false;
  }
  final identities = user.identities;
  if (identities != null) {
    for (final identity in identities) {
      if (identity.provider == 'google') {
        return true;
      }
    }
  }
  return user.appMetadata['provider'] == 'google';
}

/// Provider-off stays friendly. Other auth errors keep the existing wording.
String googleProviderFailure(AuthException error, {bool logCodes = false}) {
  final lower = '${error.code ?? ''} ${error.message}'.toLowerCase();
  if (lower.contains('not enabled') ||
      lower.contains('unsupported provider') ||
      lower.contains('provider is disabled')) {
    return googleSignInUnavailable;
  }
  return authFailureMessage(error, logCodes: logCodes);
}

bool _invalidCredentials(AuthException error) {
  return error.code == 'invalid_credentials' ||
      error.message.toLowerCase().contains('invalid login');
}

bool _alreadyRegistered(AuthException error) {
  final code = error.code ?? '';
  final message = error.message.toLowerCase();
  return code == 'user_already_exists' ||
      code == 'email_exists' ||
      message.contains('already registered') ||
      message.contains('already been registered');
}

Future<void> _ensureOwnAccount(SupabaseClient client) async {
  try {
    await client.rpc<dynamic>('ensure_own_account');
  } on PostgrestException catch (error) {
    final code = error.code ?? '';
    final message = error.message.toLowerCase();
    final missing =
        code == 'PGRST202' ||
        code == '42883' ||
        message.contains('could not find the function') ||
        message.contains('ensure_own_account');
    if (missing) {
      return;
    }
    throw AccountFailure(
      postgrestCause(message: error.message, code: error.code),
    );
  }
}

void _refuseFixturePassword(String password) {
  if (password == devFixturePassword) {
    throw const AccountFailure(
      'That password is reserved for local development. Choose another. No account was changed.',
    );
  }
}

String _authHttpFailure(int status, String body, {bool logCodes = false}) {
  try {
    final decoded = jsonDecode(body);
    if (decoded is Map) {
      final code = '${decoded['code'] ?? decoded['error_code'] ?? ''}'.trim();
      final message =
          '${decoded['msg'] ?? decoded['message'] ?? decoded['error'] ?? ''}'
              .trim();
      return authFailureMessage(
        AuthException(
          message.isEmpty ? 'The mobile number was not accepted.' : message,
          statusCode: '$status',
          code: code.isEmpty ? null : code,
        ),
        logCodes: logCodes,
      );
    }
  } on FormatException {
    // The body was not JSON. The status is enough.
  }
  return authFailureMessage(
    AuthException('The mobile number was not accepted.', statusCode: '$status'),
    logCodes: logCodes,
  );
}

String _safeDataMessage(Object error) {
  if (error is PostgrestException) {
    return postgrestCause(message: error.message, code: error.code);
  }
  return describedFailure(error);
}

Map<String, dynamic> _map(Object? value) {
  if (value is Map<String, dynamic>) {
    return value;
  }
  if (value is Map) {
    return value.map((key, item) => MapEntry(key.toString(), item));
  }
  throw const AccountFailure(
    'The account response was not readable. Contact details were not shown.',
  );
}

String _text(Object? value) => value is String ? value : '';
