import 'package:flutter/foundation.dart';
import 'package:homizi/core/format/inr.dart';
import 'package:homizi/core/storage/device_string_store.dart';
import 'package:homizi/features/account/profile_records.dart';
import 'package:homizi/features/owner/owner_models.dart';
import 'package:homizi/features/priorities/priority_preferences.dart';
import 'package:homizi/features/profile/profile_dashboard_model.dart';
import 'package:homizi/features/profile_create/profile_create_draft.dart';
import 'package:homizi/features/profile_create/role_questions.dart';
import 'package:homizi/features/registration/engine_asked_fields.dart';

/// Profile tab view. Owner, broker, and property-partner data share Host.
const profileViewTenant = 'tenant';
const profileViewHost = 'host';

const _profileViewPrefix = 'profile_view_role';

final Map<String, String> _profileViewRoles = {};

/// Drops saved choices. Widget tests call this so one case cannot leak.
@visibleForTesting
void debugResetProfileViewRoles() => _profileViewRoles.clear();

String profileViewUserKey(String? userId) {
  final id = (userId ?? '').trim();
  return id.isEmpty ? 'signed-out' : id;
}

bool profileViewIsHost(String? role) {
  return switch (role) {
    'host' || 'owner' || 'broker' || 'partner' || 'pg' || 'pg_owner' => true,
    _ => false,
  };
}

String? peekProfileViewRole(String? userId) {
  final value = _profileViewRoles[profileViewUserKey(userId)];
  if (value == profileViewTenant || value == profileViewHost) {
    return value;
  }
  return null;
}

Future<String?> readProfileViewRole(String? userId) async {
  final key = profileViewUserKey(userId);
  final memory = _profileViewRoles[key];
  if (memory == profileViewTenant || memory == profileViewHost) {
    return memory;
  }
  final stored = await readDeviceString('$_profileViewPrefix.$key');
  if (stored == profileViewTenant || stored == profileViewHost) {
    _profileViewRoles[key] = stored!;
    return stored;
  }
  return null;
}

Future<void> writeProfileViewRole(String? userId, String role) async {
  final key = profileViewUserKey(userId);
  final value = profileViewIsHost(role) ? profileViewHost : profileViewTenant;
  _profileViewRoles[key] = value;
  await writeDeviceString('$_profileViewPrefix.$key', value);
}

/// Starting side when this user has not chosen one on the profile tab.
String profileViewRoleDefault({String? wire, bool pgOwner = false}) {
  if (pgOwner || profileHostSide(wire) || wire == 'partner') {
    return profileViewHost;
  }
  return profileViewTenant;
}

bool profileHasListing(Iterable<OwnerListing> homes) {
  for (final home in homes) {
    if (home.title.trim().isNotEmpty ||
        home.locality.trim().isNotEmpty ||
        home.city.trim().isNotEmpty ||
        home.rentInr > 0) {
      return true;
    }
  }
  return false;
}

/// Owner and broker answers, shown on Host. Blank answers are omitted.
List<String> profilePropertyDetailLines({
  required List<OwnerListing> homes,
  required List<String> tags,
  String companyName = '',
}) {
  final lines = <String>[];
  void add(String? line) {
    final text = (line ?? '').trim();
    if (text.isEmpty || lines.contains(text)) {
      return;
    }
    lines.add(text);
  }

  // Owner / PG / broker sign-up business answers are no longer asked and
  // are not read by flat_fit / flatmate_fit: show only the listing itself.
  final business = engineShowsDetail(EngineDetail.hostBusinessDetails);

  for (final home in homes) {
    if (home.rentInr > 0) {
      add('Rent · ${formatInr(home.rentInr)} / month');
    }
    final locality = home.locality.trim();
    final city = home.city.trim();
    if (locality.isNotEmpty || city.isNotEmpty) {
      add(
        [
          if (locality.isNotEmpty) locality,
          if (city.isNotEmpty) city,
        ].join(', '),
      );
    }
  }
  if (business) {
    add(
      _prefixed(
        'You own as',
        _option(ownerTypeOptions, profileTagged(tags, 'owner_type')),
      ),
    );
    add(
      _prefixed(
        'Relation',
        _option(ownerRelationOptions, profileTagged(tags, 'owner_rel')),
      ),
    );
    add(
      _prefixed(
        'Homes rented out',
        _option(ownerCountOptions, profileTagged(tags, 'owner_count')),
      ),
    );
    add(
      _prefixed(
        'Reply time',
        _option(ownerReplyOptions, profileTagged(tags, 'owner_reply')),
      ),
    );
    if ((profileTagged(tags, 'owner_doc') ?? '').isNotEmpty) {
      add('Ownership proof saved');
    }
    add(
      _prefixed(
        'You work as',
        _option(brokerTypeOptions, profileTagged(tags, 'broker_type')),
      ),
    );
    add(_prefixed('Agency', profileTagged(tags, 'broker_agency')));
    add(_prefixed('Office', profileTagged(tags, 'broker_address')));
    add(
      _prefixed(
        'How you charge',
        _option(brokerFeeOptions, profileTagged(tags, 'broker_fee')),
      ),
    );
    add(
      _prefixed(
        'Fee paid by',
        _option(brokerPayerOptions, profileTagged(tags, 'broker_payer')),
      ),
    );
    add(_prefixed('Fee amount', profileTagged(tags, 'broker_amount')));
    final deals = [
      for (final code in _codes(tags, 'broker_deal'))
        ?_option(brokerDealOptions, code),
    ];
    if (deals.isNotEmpty) {
      add('Deals in · ${deals.join(', ')}');
    }
    final cities = _codes(tags, 'broker_city');
    if (cities.isNotEmpty) {
      add('Cities · ${cities.join(', ')}');
    }
    final areas = _codes(tags, 'broker_area');
    if (areas.isNotEmpty) {
      add('Areas · ${areas.join(', ')}');
    }
    add(_prefixed('Years in real estate', profileTagged(tags, 'broker_years')));
    final rera = profileTagged(tags, 'broker_rera');
    if (rera == 'yes' || rera == 'no') {
      add('RERA registered · ${rera == 'yes' ? 'Yes' : 'No'}');
    }
    add(_prefixed('RERA number', profileTagged(tags, 'broker_rera_no')));
    final company = companyName.trim();
    if (company.isNotEmpty) {
      add('Company · $company');
    }
  }
  return lines;
}

/// Preferred-tenant choices already saved on the owner questions.
List<String> profilePreferredTenantLines({required List<String> tags}) {
  final lines = <String>[];
  if (!engineShowsDetail(EngineDetail.hostBusinessDetails)) {
    return lines;
  }
  for (final code in _codes(tags, 'owner_tenant')) {
    final label = _option(ownerTenantOptions, code);
    if (label != null && !lines.contains(label)) {
      lines.add(label);
    }
  }
  return lines;
}

/// Saved host-priority rows. An unsaved default list is not shown.
List<String> profileHostPriorityLines(HostTenantPriorities priorities) {
  if (!priorities.saved) {
    return const [];
  }
  final lines = <String>[];
  for (final criterion in priorities.activeOrdered) {
    final value = priorities.valueLine(criterion);
    if (value == 'Not set') {
      continue;
    }
    final line = '${hostCriterionTitle(criterion)} · $value';
    if (!lines.contains(line)) {
      lines.add(line);
    }
  }
  return lines;
}

bool profilePreferredTenantReady({
  required List<String> tags,
  required HostTenantPriorities priorities,
}) {
  return profilePreferredTenantLines(tags: tags).isNotEmpty ||
      profileHostPriorityLines(priorities).isNotEmpty;
}

List<String> profileLeadLines(Iterable<OwnerListing> homes) {
  var interested = 0;
  var visits = 0;
  for (final home in homes) {
    interested += home.interests;
    visits += home.visitRequests;
  }
  return [
    if (interested == 1) '1 interested',
    if (interested > 1) '$interested interested',
    if (visits == 1) '1 visit request',
    if (visits > 1) '$visits visit requests',
  ];
}

/// Completion for the profile tab's selected side.
///
/// Tenant keeps the seeker fields. Host drops those and counts a listing
/// plus a preferred-tenant answer instead.
ProfileCompleteness profileViewCompleteness({
  required String viewRole,
  required ProfileCreateDraft draft,
  required TenantProfile profile,
  required bool aadhaarVerified,
  bool phoneVerified = false,
  bool emailVerified = false,
  bool hasOffice = false,
  bool prioritiesSaved = false,
  bool roommateSaved = false,
  bool hasListing = false,
  bool preferredTenantReady = false,
}) {
  if (!profileViewIsHost(viewRole)) {
    return profileWizardCompleteness(
      draft: draft,
      profile: profile,
      aadhaarVerified: aadhaarVerified,
      phoneVerified: phoneVerified,
      emailVerified: emailVerified,
      roleWire: profileViewTenant,
      hasOffice: hasOffice,
      prioritiesSaved: prioritiesSaved,
      roommateSaved: roommateSaved,
    );
  }
  final shared = profileWizardCompleteness(
    draft: draft,
    profile: profile,
    aadhaarVerified: aadhaarVerified,
    phoneVerified: phoneVerified,
    emailVerified: emailVerified,
    roleWire: profileViewHost,
    hasOffice: true,
    prioritiesSaved: true,
    roommateSaved: true,
  );
  // Hosts are no longer asked gender, date of birth or preferred tenants in
  // sign-up (none is read by flat_fit / flatmate_fit for a host).
  final gaps = <ProfileGap>[
    for (final gap in shared.gaps)
      if (gap.field != 'office' &&
          gap.field != 'priorities' &&
          gap.field != 'roommate' &&
          gap.field != 'gender' &&
          gap.field != 'birth')
        gap,
    if (!hasListing) const ProfileGap(section: 'host', field: 'listings'),
    if (engineShowsDetail(EngineDetail.hostBusinessDetails) &&
        !preferredTenantReady)
      const ProfileGap(section: 'host', field: 'preferred'),
  ];
  // 11 before the trim; bio, email, occupation, gender, date of birth and
  // preferred tenants are no longer asked of hosts.
  final total = engineShowsDetail(EngineDetail.hostBusinessDetails) ? 11 : 5;
  return ProfileCompleteness(
    filled: (total - gaps.length).clamp(0, total),
    total: total,
    gaps: gaps,
  );
}

String? _option(List<(String, String)> options, String? code) {
  if (code == null || code.isEmpty) {
    return null;
  }
  for (final option in options) {
    if (option.$1 == code) {
      return option.$2;
    }
  }
  return null;
}

String? _prefixed(String label, String? value) {
  final text = (value ?? '').trim();
  if (text.isEmpty) {
    return null;
  }
  return '$label · $text';
}

List<String> _codes(List<String> tags, String prefix) {
  final needle = '$prefix:';
  return [
    for (final tag in tags)
      if (tag.startsWith(needle))
        if (tag.substring(needle.length).trim().isNotEmpty)
          tag.substring(needle.length).trim(),
  ];
}
