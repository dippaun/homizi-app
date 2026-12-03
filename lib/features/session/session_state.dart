enum SessionPhase { booting, signedOut, needsConsent, needsRole, ready }

/// One account may hold both roles. Primary role is still recorded.
/// Owner should confirm this at gate G-01.
enum AccountRole { tenant, host, both }

class SessionState {
  const SessionState({
    required this.phase,
    this.contact = '',
    this.role,
    this.homiziWire,
    this.policyVersion,
    this.userId,
    this.emailVerified = false,
    this.phoneVerified = false,
    this.phoneE164 = '',
  });

  const SessionState.booting() : this(phase: SessionPhase.booting);

  final SessionPhase phase;
  final String contact;
  final AccountRole? role;

  /// `profiles.primary_role` wire: roommate, tenant, host, or broker.
  final String? homiziWire;
  final String? policyVersion;

  /// Supabase auth user id. Null in demo mode.
  final String? userId;

  /// From `auth.users.email_confirmed_at`. The client never sets this itself.
  final bool emailVerified;

  /// From `auth.users.phone_confirmed_at`. The client never sets this itself.
  final bool phoneVerified;

  /// `auth.users.phone`, E.164. Empty when the auth user has no phone.
  final String phoneE164;

  bool get hasConsent => policyVersion != null && policyVersion!.isNotEmpty;

  /// A code was accepted. The role may still be unset.
  bool get hasAccount =>
      phase == SessionPhase.needsRole || phase == SessionPhase.ready;

  SessionState copyWith({
    SessionPhase? phase,
    String? contact,
    AccountRole? role,
    String? homiziWire,
    String? policyVersion,
    String? userId,
    bool? emailVerified,
    bool? phoneVerified,
    String? phoneE164,
    bool clearRole = false,
    bool clearHomiziWire = false,
    bool clearUserId = false,
  }) {
    return SessionState(
      phase: phase ?? this.phase,
      contact: contact ?? this.contact,
      role: clearRole ? null : (role ?? this.role),
      homiziWire: clearHomiziWire ? null : (homiziWire ?? this.homiziWire),
      policyVersion: policyVersion ?? this.policyVersion,
      userId: clearUserId ? null : (userId ?? this.userId),
      emailVerified: emailVerified ?? this.emailVerified,
      phoneVerified: phoneVerified ?? this.phoneVerified,
      phoneE164: phoneE164 ?? this.phoneE164,
    );
  }
}

String accountRoleWire(AccountRole role) {
  return switch (role) {
    AccountRole.tenant => 'tenant',
    AccountRole.host => 'host',
    AccountRole.both => 'both',
  };
}

AccountRole? accountRoleFromWire(String? value) {
  return switch (value) {
    'tenant' => AccountRole.tenant,
    'host' => AccountRole.host,
    'both' => AccountRole.both,
    _ => null,
  };
}

const homiziRoleWires = <String>['roommate', 'tenant', 'host', 'broker'];

bool isHomiziRoleWire(String? value) =>
    value != null && homiziRoleWires.contains(value);

/// App role for a central-registration role (`account_roles.role`).
///
/// The server stores `tenant`, `owner`, `pg_owner`, or `broker`. The app
/// speaks `tenant`, `host`, `broker`, and `roommate`. Without this an owner
/// or PG owner read back as "no role", and the registration gate sent a
/// finished account back to the role page on every sign-in.
String? homiziWireForRegistrationRole(String? role) {
  return switch (role?.trim()) {
    'tenant' => 'tenant',
    'roommate' => 'roommate',
    'owner' || 'pg_owner' || 'host' => 'host',
    'broker' => 'broker',
    _ => null,
  };
}

/// Legacy account role for a row in `account_roles`.
///
/// `roommate` is a seeker, the same side as `tenant`. A missing match used
/// to leave the session on "needs a role" after a finished sign-in.
AccountRole? accountRoleForRegistrationRole(String? role) {
  return switch (role?.trim()) {
    'tenant' || 'roommate' => AccountRole.tenant,
    'owner' || 'pg_owner' || 'broker' || 'host' => AccountRole.host,
    _ => null,
  };
}

/// Active `account_roles.role` from `get_my_account`, else the first role.
String? storedRegistrationRole(Object? account) {
  if (account is! Map) {
    return null;
  }
  final roles = account['roles'];
  if (roles is! List) {
    return null;
  }
  String? first;
  for (final item in roles) {
    if (item is! Map) {
      continue;
    }
    final role = item['role']?.toString().trim() ?? '';
    if (role.isEmpty) {
      continue;
    }
    first ??= role;
    if (item['active'] == true) {
      return role;
    }
  }
  return first;
}

/// Public name already stored for this account. Blank first and last names
/// do not erase it. Seeded profiles keep the name on `public_name` only.
String registrationPublicName(Object? account) {
  if (account is! Map) {
    return '';
  }
  final identity = account['identity'];
  if (identity is! Map) {
    return '';
  }
  return (identity['public_name'] ?? '').toString().trim();
}

/// Seeker roles stay on the tenant side of the legacy account enum.
/// Host and broker stay on the lister side.
AccountRole? accountRoleForPrimaryWire(String wire) {
  return switch (wire) {
    'roommate' || 'tenant' => AccountRole.tenant,
    'host' || 'broker' => AccountRole.host,
    _ => null,
  };
}

String? legacyUsersRoleForPrimaryWire(String wire) {
  return switch (wire) {
    'roommate' || 'tenant' => 'tenant',
    'host' || 'broker' => 'host',
    _ => null,
  };
}
