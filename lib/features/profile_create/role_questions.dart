import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:homizi/core/backend/registration_repository.dart';
import 'package:homizi/core/config/app_config_provider.dart';
import 'package:homizi/core/l10n/translate.dart';
import 'package:homizi/core/theme/homizi_colors.dart';
import 'package:homizi/features/demo/demo_success.dart';
import 'package:homizi/features/host/listing_selfie_store.dart';
import 'package:homizi/features/profile_create/profile_create_draft.dart';
import 'package:homizi/features/profile_create/profile_image_source.dart';
import 'package:homizi/ui/kit/kit.dart';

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

class RoleRegistrationQuestions extends ConsumerWidget {
  const RoleRegistrationQuestions({
    required this.tags,
    required this.host,
    required this.broker,
    required this.onTags,
    super.key,
  });

  final List<String> tags;
  final bool host;
  final bool broker;
  final ValueChanged<List<String>> onTags;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (host) ..._owner(context, ref),
        if (broker) ..._broker(context, ref),
      ],
    );
  }

  List<Widget> _owner(BuildContext context, WidgetRef ref) {
    final proof = profileTagged(tags, 'owner_doc');
    final missing = ref
        .watch(registrationMissingProvider('owner'))
        .asData
        ?.value;
    bool ask(String key) => missing == null || missing.ask(key);
    return [
      if (ask('owner_type'))
        _choice(
          'You own as',
          'owner_type',
          ownerTypeOptions,
          keyPrefix: 'owner-type',
        ),
      if (ask('relation_to_property'))
        _choice(
          'Your relation to the property',
          'owner_rel',
          ownerRelationOptions,
          keyPrefix: 'owner-rel',
        ),
      if (ask('properties_count'))
        _choice(
          'How many homes do you rent out?',
          'owner_count',
          ownerCountOptions,
          keyPrefix: 'owner-count',
        ),
      if (ask('preferred_tenant_types'))
        _multi(
          'Preferred tenants',
          'owner_tenant',
          ownerTenantOptions,
          keyPrefix: 'owner-tenant',
        ),
      if (ask('owner_response_time'))
        _choice(
          'You usually reply',
          'owner_reply',
          ownerReplyOptions,
          keyPrefix: 'owner-reply',
        ),
      const SizedBox(height: 8),
      Text(
        homiziText(context, 'Proof you own the home'),
        style: kitFieldLabelStyle,
      ),
      const SizedBox(height: 4),
      Text(
        homiziText(
          context,
          'Sale deed, property-tax receipt, or electricity bill in your name.',
        ),
        style: const TextStyle(color: HomiziColors.inkSoft, height: 1.35),
      ),
      const SizedBox(height: 8),
      OutlinedButton.icon(
        key: const Key('owner-proof'),
        onPressed: () => unawaited(_proof(context, ref)),
        icon: const Icon(Icons.upload_file_outlined),
        label: Text(
          homiziText(
            context,
            (proof == null || proof.isEmpty) &&
                    !(missing?.uploaded.contains('ownership_proof') ?? false)
                ? 'Upload ownership proof'
                : 'Ownership proof saved',
          ),
        ),
      ),
    ];
  }

  List<Widget> _broker(BuildContext context, WidgetRef ref) {
    final fee = profileTagged(tags, 'broker_fee');
    final rera = profileTagged(tags, 'broker_rera');
    final type = profileTagged(tags, 'broker_type');
    final missing = ref
        .watch(registrationMissingProvider('broker'))
        .asData
        ?.value;
    bool ask(String key) => missing == null || missing.ask(key);
    return [
      if (ask('broker_type'))
        _choice(
          'You work as',
          'broker_type',
          brokerTypeOptions,
          keyPrefix: 'broker-type',
        ),
      if (type == 'agency' && ask('agency_name'))
        _text(
          context,
          label: 'Agency name',
          prefix: 'broker_agency',
          fieldKey: 'broker-agency',
        ),
      if (type == 'agency' && ask('office_address'))
        _text(
          context,
          label: 'Office address',
          prefix: 'broker_address',
          fieldKey: 'broker-address',
        ),
      if (ask('commission_model'))
        _choice(
          'How you charge',
          'broker_fee',
          brokerFeeOptions,
          keyPrefix: 'broker-fee',
        ),
      if (fee != null && fee != 'no_fee' && ask('commission_charged_to'))
        _choice(
          'Fee is paid by',
          'broker_payer',
          brokerPayerOptions,
          keyPrefix: 'broker-payer',
        ),
      if (ask('deals_in'))
        _multi(
          'You deal in',
          'broker_deal',
          brokerDealOptions,
          keyPrefix: 'broker-deal',
        ),
      if (ask('rera_registered'))
        _choice('Are you RERA registered?', 'broker_rera', const [
          ('yes', 'Yes'),
          ('no', 'No'),
        ], keyPrefix: 'broker-rera'),
      if (rera == 'yes' && ask('rera_number'))
        _text(
          context,
          label: 'RERA number',
          prefix: 'broker_rera_no',
          fieldKey: 'broker-rera-no',
        ),
      if (rera == 'yes' && ask('rera_state'))
        _choice('RERA state', 'broker_rera_state', const [
          ('maharashtra', 'Maharashtra'),
          ('karnataka', 'Karnataka'),
          ('gujarat', 'Gujarat'),
          ('telangana', 'Telangana'),
          ('tamil_nadu', 'Tamil Nadu'),
          ('delhi', 'Delhi'),
          ('haryana', 'Haryana'),
          ('uttar_pradesh', 'Uttar Pradesh'),
          ('west_bengal', 'West Bengal'),
          ('other', 'Other'),
        ], keyPrefix: 'broker-rera-state'),
      if (rera == 'yes' && ask('rera_valid_till'))
        _text(
          context,
          label: 'Valid till',
          prefix: 'broker_rera_till',
          fieldKey: 'broker-rera-till',
        ),
      if (ask('years_experience'))
        _text(
          context,
          label: 'Years in real estate',
          prefix: 'broker_years',
          fieldKey: 'broker-years',
          number: true,
        ),
      if (ask('broker_cities'))
        _text(
          context,
          label: 'A city you cover',
          prefix: 'broker_city',
          fieldKey: 'broker-city',
        ),
      if (ask('broker_localities'))
        _text(
          context,
          label: 'An area you cover',
          prefix: 'broker_area',
          fieldKey: 'broker-area',
        ),
      if ((fee == 'fixed_amount' ||
              fee == 'percent_of_rent' ||
              fee == 'days_of_rent') &&
          ask('commission_value'))
        _text(
          context,
          label: 'Amount',
          prefix: 'broker_amount',
          fieldKey: 'broker-amount',
          number: true,
        ),
    ];
  }

  Widget _choice(
    String label,
    String prefix,
    List<(String, String)> options, {
    required String keyPrefix,
  }) {
    return KitChoiceField<String>(
      label: label,
      selected: profileTagged(tags, prefix),
      options: [
        for (final option in options)
          KitOption(
            value: option.$1,
            label: option.$2,
            key: Key('$keyPrefix-${option.$1}'),
          ),
      ],
      onChanged: (value) => onTags(profileWithTag(tags, prefix, value)),
    );
  }

  Widget _multi(
    String label,
    String prefix,
    List<(String, String)> options, {
    required String keyPrefix,
  }) {
    final selected = _codes(tags, prefix).toSet();
    return KitMultiChoice(
      label: label,
      selected: selected,
      options: [
        for (final option in options)
          KitOption(
            value: option.$1,
            label: option.$2,
            key: Key('$keyPrefix-${option.$1}'),
          ),
      ],
      onChanged: (next) {
        final kept = [
          for (final tag in tags)
            if (!tag.startsWith('$prefix:')) tag,
        ];
        onTags([...kept, for (final code in next) '$prefix:$code']);
      },
    );
  }

  Widget _text(
    BuildContext context, {
    required String label,
    required String prefix,
    required String fieldKey,
    bool number = false,
  }) {
    return _TagField(
      fieldKey: Key(fieldKey),
      label: label,
      number: number,
      value: profileTagged(tags, prefix) ?? '',
      onChanged: (value) => onTags(
        profileWithTag(
          tags,
          prefix,
          value.trim().isEmpty ? null : value.trim(),
        ),
      ),
    );
  }

  Future<void> _proof(BuildContext context, WidgetRef ref) async {
    final messenger = ScaffoldMessenger.maybeOf(context);
    final bytes = await ref.read(profileImageSourceProvider).pickProfilePhoto();
    if (bytes == null || bytes.isEmpty) {
      return;
    }
    String? path;
    try {
      final saved = await saveListingSelfie(
        bytes: bytes,
        remote: listingSelfieRemoteForCurrentSession(
          connect:
              ref.read(appConfigProvider).connectsToSupabase &&
              !demoModeOn(ref),
        ),
      );
      path = saved.storagePath;
    } on Object {
      path = null;
    }
    if (path == null || path.isEmpty) {
      messenger?.showSnackBar(
        const SnackBar(
          key: Key('owner-proof-error'),
          content: Text(
            'The proof could not be uploaded. Check the connection and try again.',
          ),
        ),
      );
      return;
    }
    await RegistrationRepository.mirrorRoleDocument(
      role: 'owner',
      docType: 'ownership_proof',
      storagePath: path,
    );
    onTags(profileWithTag(tags, 'owner_doc', path));
    ref.invalidate(registrationMissingProvider('owner'));
  }
}

class PgRegistrationQuestions extends ConsumerWidget {
  const PgRegistrationQuestions({
    required this.answers,
    required this.onAnswer,
    super.key,
  });

  final Map<String, String> answers;
  final void Function(String key, String? value) onAnswer;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final missing = ref
        .watch(registrationMissingProvider('pg_owner'))
        .asData
        ?.value;
    bool ask(String key) => missing == null || missing.ask(key);
    String? value(String key) {
      final raw = answers[key];
      return raw == null || raw.isEmpty ? null : raw;
    }

    Widget choice(String key, String label, List<(String, String)> options) {
      if (!ask(key)) {
        return const SizedBox.shrink();
      }
      return KitChoiceField<String>(
        label: label,
        selected: value(key),
        options: [
          for (final option in options)
            KitOption(value: option.$1, label: option.$2),
        ],
        onChanged: (next) => onAnswer(key, next),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        choice('operator_type', 'You run the PG as', const [
          ('individual', 'Individual'),
          ('partnership', 'Partnership'),
          ('company', 'Company'),
        ]),
        choice('property_holding', 'The building is', const [
          ('owned', 'Owned'),
          ('leased', 'Leased'),
          ('both', 'Both'),
        ]),
        choice('pg_for', 'PG for', const [
          ('boys', 'Boys'),
          ('girls', 'Girls'),
          ('co_living', 'Co-living'),
        ]),
        choice('meals_provided', 'Meals', const [
          ('none', 'None'),
          ('breakfast', 'Breakfast'),
          ('two_meals', 'Two meals'),
          ('three_meals', 'Three meals'),
        ]),
        if (answers['meals_provided'] != null &&
            answers['meals_provided'] != 'none')
          choice('meal_type', 'Food served', const [
            ('veg', 'Veg'),
            ('non_veg', 'Non-veg'),
            ('both', 'Both'),
          ]),
        choice('visitors_policy', 'Visitors', const [
          ('not_allowed', 'Not allowed'),
          ('common_area_daytime', 'Common area, daytime'),
          ('allowed', 'Allowed'),
        ]),
        choice('preferred_residents', 'Best suited for', const [
          ('students', 'Students'),
          ('working_professionals', 'Working professionals'),
          ('both', 'Both'),
        ]),
        if (ask('sharing_types'))
          KitMultiChoice(
            label: 'Sharing offered',
            selected: {
              for (final item in (answers['sharing_types'] ?? '').split(','))
                if (item.isNotEmpty) item,
            },
            options: const [
              KitOption(value: 'single', label: 'Single'),
              KitOption(value: 'double', label: 'Double'),
              KitOption(value: 'triple', label: 'Triple'),
              KitOption(value: 'four_plus', label: 'Four or more'),
              KitOption(value: 'dormitory', label: 'Dormitory'),
            ],
            onChanged: (next) => onAnswer('sharing_types', next.join(',')),
          ),
        if (ask('services'))
          KitMultiChoice(
            label: 'Included services',
            selected: {
              for (final item in (answers['services'] ?? '').split(','))
                if (item.isNotEmpty) item,
            },
            options: const [
              KitOption(value: 'wifi', label: 'Wi-Fi'),
              KitOption(value: 'housekeeping', label: 'Housekeeping'),
              KitOption(value: 'laundry', label: 'Laundry'),
              KitOption(value: 'power_backup', label: 'Power backup'),
              KitOption(value: 'hot_water', label: 'Hot water'),
              KitOption(value: 'cctv', label: 'CCTV'),
              KitOption(value: 'warden', label: 'Warden'),
            ],
            onChanged: (next) => onAnswer('services', next.join(',')),
          ),
        choice('response_time', 'You usually reply', ownerReplyOptions),
        choice('smoking_allowed', 'Smoking allowed', const [
          ('no', 'No'),
          ('yes', 'Yes'),
        ]),
        choice('drinking_allowed', 'Drinking allowed', const [
          ('no', 'No'),
          ('yes', 'Yes'),
        ]),
        if (ask('business_name'))
          _TagField(
            fieldKey: const Key('pg-name'),
            label: 'PG / brand name',
            number: false,
            value: value('business_name') ?? '',
            onChanged: (next) => onAnswer('business_name', next),
          ),
        if (ask('pg_count'))
          _TagField(
            fieldKey: const Key('pg-count'),
            label: 'Number of PGs',
            number: true,
            value: value('pg_count') ?? '',
            onChanged: (next) => onAnswer('pg_count', next),
          ),
        if (ask('total_beds'))
          _TagField(
            fieldKey: const Key('pg-beds'),
            label: 'Total beds across PGs',
            number: true,
            value: value('total_beds') ?? '',
            onChanged: (next) => onAnswer('total_beds', next),
          ),
        if (ask('operating_cities'))
          _TagField(
            fieldKey: const Key('pg-city'),
            label: 'A city',
            number: false,
            value: value('city') ?? '',
            onChanged: (next) => onAnswer('city', next),
          ),
        if (ask('operating_localities'))
          _TagField(
            fieldKey: const Key('pg-area'),
            label: 'An area',
            number: false,
            value: value('area') ?? '',
            onChanged: (next) => onAnswer('area', next),
          ),
        if (ask('notice_period_days'))
          _TagField(
            fieldKey: const Key('pg-notice'),
            label: 'Notice period (days)',
            number: true,
            value: value('notice_period_days') ?? '',
            onChanged: (next) => onAnswer('notice_period_days', next),
          ),
        if (ask('security_deposit_months'))
          _TagField(
            fieldKey: const Key('pg-deposit'),
            label: 'Security deposit (months)',
            number: true,
            value: value('security_deposit_months') ?? '',
            onChanged: (next) => onAnswer('security_deposit_months', next),
          ),
      ],
    );
  }
}

class _TagField extends StatefulWidget {
  const _TagField({
    required this.label,
    required this.value,
    required this.onChanged,
    required this.fieldKey,
    required this.number,
  });

  final String label;
  final String value;
  final ValueChanged<String> onChanged;
  final Key fieldKey;
  final bool number;

  @override
  State<_TagField> createState() => _TagFieldState();
}

class _TagFieldState extends State<_TagField> {
  late final TextEditingController _controller = TextEditingController(
    text: widget.value,
  );

  @override
  void didUpdateWidget(covariant _TagField oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.value != _controller.text && widget.value != oldWidget.value) {
      _controller.text = widget.value;
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return KitTextField(
      fieldKey: widget.fieldKey,
      label: widget.label,
      controller: _controller,
      keyboardType: widget.number ? TextInputType.number : TextInputType.text,
      onChanged: widget.onChanged,
    );
  }
}
