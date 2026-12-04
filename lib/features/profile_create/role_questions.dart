import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:homizi/core/backend/registration_repository.dart';
import 'package:homizi/features/profile_create/profile_create_draft.dart';

const ownerRelationOptions = <(String, String)>[
  ('self_owned', 'I own it'),
  ('family_owned', 'A family member owns it'),
  ('power_of_attorney', 'I have power of attorney'),
  ('caretaker', 'I am the caretaker'),
];

const ownerCountOptions = <(String, String)>[
  ('1', '1'),
  ('2_to_5', '2 to 5'),
  ('6_to_20', '6 to 20'),
  ('over_20', 'More than 20'),
];

const ownerTenantOptions = <(String, String)>[
  ('any', 'Any'),
  ('families', 'Families'),
  ('working_professionals', 'Working professionals'),
  ('students', 'Students'),
  ('couples', 'Couples'),
  ('bachelor_men', 'Bachelor men'),
  ('bachelor_women', 'Bachelor women'),
];

const ownerReplyOptions = <(String, String)>[
  ('within_2_hours', 'Within 2 hours'),
  ('within_24_hours', 'Within 24 hours'),
  ('within_2_days', 'Within 2 days'),
];

const ownerTypeOptions = <(String, String)>[
  ('individual', 'Individual'),
  ('joint_owners', 'Joint owners'),
  ('company', 'Company'),
  ('builder', 'Builder'),
];

const brokerTypeOptions = <(String, String)>[
  ('individual', 'Individual'),
  ('agency', 'Agency'),
];

const brokerDealOptions = <(String, String)>[
  ('residential_rent', 'Residential rent'),
  ('pg', 'PG'),
  ('flatmates', 'Flatmates'),
  ('commercial_rent', 'Commercial rent'),
  ('resale', 'Resale'),
  ('new_projects', 'New projects'),
];

const brokerFeeOptions = <(String, String)>[
  ('no_fee', 'No fee'),
  ('fixed_amount', 'A fixed amount'),
  ('percent_of_rent', 'A percent of rent'),
  ('days_of_rent', 'Days of rent'),
  ('one_month_rent', 'One month of rent'),
];

const brokerPayerOptions = <(String, String)>[
  ('tenant', 'Tenant'),
  ('owner', 'Owner'),
  ('both', 'Both'),
];

/// Every owner question is answered on this device or already on the server.
///
/// A question the server already holds is hidden on the page, so it has to
/// count as answered here. Otherwise the page asks for nothing and still
/// refuses Continue.
bool ownerRegistrationReady(
  ProfileCreateDraft draft, {
  RegistrationGaps? saved,
}) {
  if (!draft.roles.contains('host')) {
    return true;
  }
  bool onServer(String key) => saved?.answered(key) ?? false;
  bool has(String prefix, String key) =>
      profileTagged(draft.tags, prefix) != null || onServer(key);
  final proof =
      (profileTagged(draft.tags, 'owner_doc') ?? '').isNotEmpty ||
      (saved?.uploaded.contains('ownership_proof') ?? false);
  return has('owner_type', 'owner_type') &&
      has('owner_rel', 'relation_to_property') &&
      has('owner_count', 'properties_count') &&
      has('owner_reply', 'owner_response_time') &&
      (_codes(draft.tags, 'owner_tenant').isNotEmpty ||
          onServer('preferred_tenant_types')) &&
      proof;
}

/// Same rule as [ownerRegistrationReady] for the broker questions.
bool brokerRegistrationReady(
  ProfileCreateDraft draft, {
  RegistrationGaps? saved,
}) {
  if (!draft.roles.contains('partner')) {
    return true;
  }
  bool onServer(String key) => saved?.answered(key) ?? false;
  String? tag(String prefix) => profileTagged(draft.tags, prefix);
  final type = tag('broker_type');
  final fee = tag('broker_fee');
  if (type == null && !onServer('broker_type')) {
    return false;
  }
  if (fee == null && !onServer('commission_model')) {
    return false;
  }
  final yearsRaw = tag('broker_years');
  if (yearsRaw == null) {
    if (!onServer('years_experience')) {
      return false;
    }
  } else {
    final years = int.tryParse(yearsRaw);
    if (years == null || years < 0 || years > 60) {
      return false;
    }
  }
  if (type == 'agency') {
    final agency = tag('broker_agency') ?? '';
    final address = tag('broker_address') ?? '';
    if (agency.trim().length < 2 && !onServer('agency_name')) {
      return false;
    }
    if (address.trim().length < 2 && !onServer('office_address')) {
      return false;
    }
  }
  if (_codes(draft.tags, 'broker_deal').isEmpty && !onServer('deals_in')) {
    return false;
  }
  if (_codes(draft.tags, 'broker_city').isEmpty && !onServer('broker_cities')) {
    return false;
  }
  if (_codes(draft.tags, 'broker_area').isEmpty &&
      !onServer('broker_localities')) {
    return false;
  }
  if (fee != null &&
      fee != 'no_fee' &&
      tag('broker_payer') == null &&
      !onServer('commission_charged_to')) {
    return false;
  }
  if (fee == 'fixed_amount' ||
      fee == 'percent_of_rent' ||
      fee == 'days_of_rent') {
    final amount = num.tryParse(tag('broker_amount') ?? '');
    if ((amount == null || amount < 0) && !onServer('commission_value')) {
      return false;
    }
  }
  final rera = tag('broker_rera');
  if (rera != 'yes' && rera != 'no' && !onServer('rera_registered')) {
    return false;
  }
  if (rera == 'yes') {
    final number = tag('broker_rera_no') ?? '';
    if (!RegExp(r'^[A-Za-z0-9/-]{5,40}$').hasMatch(number) &&
        !onServer('rera_number')) {
      return false;
    }
    if (tag('broker_rera_state') == null && !onServer('rera_state')) {
      return false;
    }
    if (DateTime.tryParse(tag('broker_rera_till') ?? '') == null &&
        !onServer('rera_valid_till')) {
      return false;
    }
  }
  return true;
}

List<String> _codes(List<String> tags, String prefix) {
  final needle = '$prefix:';
  return [
    for (final tag in tags)
      if (tag.startsWith(needle) && tag.length > needle.length)
        tag.substring(needle.length),
  ];
}

final registrationMissingProvider =
    FutureProvider.family<RegistrationGaps?, String>(
      (ref, role) => RegistrationRepository.unanswered(role),
    );
