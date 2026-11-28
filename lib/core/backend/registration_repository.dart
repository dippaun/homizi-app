import 'package:homizi/core/backend/registration_codec.dart';
import 'package:homizi/core/ids/uuid_id.dart';
import 'package:homizi/features/profile_create/profile_create_draft.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// One face from `member_profile`, with a legacy `profiles` fallback.
class MemberFace {
  const MemberFace({this.name, this.avatar, this.verified = false});

  final String? name;
  final String? avatar;
  final bool verified;
}

/// Reads and writes the central-registration tables.
///
/// Every method no-ops when there is no real session. Legacy writes stay in
/// the callers and run first. A failed new write never undoes that.
abstract final class RegistrationRepository {
  static final _plans = <String, Map<String, dynamic>>{};
  static List<String> lastMissing = const [];

  static SupabaseClient? get _client {
    try {
      return Supabase.instance.client;
    } on Object {
      return null;
    }
  }

  static String? get userId {
    final id = _client?.auth.currentUser?.id ?? '';
    if (!isUuid(id)) {
      return null;
    }
    return id;
  }

  static Future<void> startRole(String role) async {
    final client = _client;
    final id = userId;
    if (client == null || id == null) {
      return;
    }
    final wire = RegistrationCodec.registrationRole(role);
    if (wire == null) {
      return;
    }
    try {
      await client.rpc<void>(
        'start_role_registration',
        params: {'p_role': wire},
      );
    } on Object {
      // The legacy role row is already saved.
    }
  }

  static Future<Map<String, dynamic>?> plan(
    String role, {
    bool refresh = false,
  }) async {
    final wire = RegistrationCodec.registrationRole(role) ?? 'tenant';
    if (!refresh && _plans[wire] != null) {
      return _plans[wire];
    }
    final client = _client;
    if (client == null || userId == null) {
      return _plans[wire];
    }
    try {
      final raw = await client.rpc<dynamic>(
        'get_registration_plan',
        params: {'p_role': wire},
      );
      if (raw is Map) {
        final decoded = Map<String, dynamic>.from(raw);
        _plans[wire] = decoded;
        return decoded;
      }
    } on Object {
      return _plans[wire];
    }
    return _plans[wire];
  }

  static void clearPlan() => _plans.clear();

  static Future<List<String>> submitRole(String role) async {
    final client = _client;
    final wire = RegistrationCodec.registrationRole(role);
    if (client == null || userId == null || wire == null) {
      return const [];
    }
    try {
      final raw = await client.rpc<dynamic>(
        'submit_role_registration',
        params: {'p_role': wire},
      );
      if (raw is Map && raw['ok'] == false) {
        final missing = raw['missing'];
        lastMissing = missing is List
            ? [for (final item in missing) item.toString()]
            : const [];
        return lastMissing;
      }
      lastMissing = const [];
      _plans.remove(wire);
    } on Object {
      return lastMissing;
    }
    return const [];
  }

  static Future<Map<String, dynamic>?> prefillSharedRoom() async {
    final client = _client;
    if (client == null || userId == null) {
      return null;
    }
    try {
      final raw = await client.rpc<dynamic>('prefill_shared_room_listing');
      if (raw is Map) {
        return Map<String, dynamic>.from(raw);
      }
    } on Object {
      return null;
    }
    return null;
  }

  static Future<List<String>> sharedRoomMissing() async {
    final client = _client;
    if (client == null || userId == null) {
      return const [];
    }
    try {
      final raw = await client.rpc<dynamic>('shared_room_publish_check');
      if (raw is Map && raw['ok'] == false) {
        final missing = raw['missing'];
        if (missing is List) {
          return [for (final item in missing) item.toString()];
        }
      }
    } on Object {
      return const [];
    }
    return const [];
  }

  /// Fills empty draft fields from the registration plan and rebuilds
  /// `asked:*` from saved answers. Typed values stay.
  static Future<ProfileCreateDraft> overlayDraft(
    ProfileCreateDraft draft,
  ) async {
    final saved = await plan('tenant');
    if (saved == null) {
      return draft;
    }
    final values = _fieldValues(saved);
    String keep(String current, String? incoming) {
      if (current.trim().isNotEmpty) {
        return current;
      }
      return incoming?.trim() ?? '';
    }

    String? keepChoice(String? current, String? incoming) {
      if (current != null && current.trim().isNotEmpty) {
        return current;
      }
      return incoming;
    }

    final birth = _date(values['date_of_birth']);
    final languages = _strings(values['languages']);
    final looking = _strings(values['looking_for']);
    var next = draft.copyWith(
      firstName: keep(draft.firstName, _text(values['first_name'])),
      surname: keep(draft.surname, _text(values['surname'])),
      nickname: keep(
        draft.nickname,
        _text(values['public_name'])?.split(' ').first,
      ),
      city: keep(
        draft.city,
        _text(values['current_city']) ?? _text(values['search_city']),
      ),
      companyName: keep(draft.companyName, _text(values['organisation_name'])),
      gender: keepChoice(
        draft.gender,
        RegistrationCodec.genderLabel(_text(values['gender'])),
      ),
      occupation: keepChoice(
        draft.occupation,
        _text(values['occupation_type']),
      ),
      smoking: keepChoice(
        draft.smoking,
        RegistrationCodec.smokeLabel(_text(values['smoking'])),
      ),
      drinking: keepChoice(
        draft.drinking,
        RegistrationCodec.smokeLabel(_text(values['drinking'])),
      ),
      food: keepChoice(
        draft.food,
        RegistrationCodec.foodLabel(_text(values['food'])),
      ),
      cooking: keepChoice(
        draft.cooking,
        RegistrationCodec.cookingLabel(_text(values['cooking'])),
      ),
      about: keep(draft.about, _text(values['about_me'])),
      languages: draft.languages.isNotEmpty
          ? draft.languages
          : [
              for (final item in languages)
                if (RegistrationCodec.languageLabel(item) != null)
                  RegistrationCodec.languageLabel(item)!,
            ],
      lookingFor: draft.lookingFor.isNotEmpty ? draft.lookingFor : looking,
      budgetMin: draft.budgetMin ?? _int(values['budget_min']),
      budgetMax: draft.budgetMax ?? _int(values['budget_max']),
      birthDay: draft.birthDay ?? birth?.day,
      birthMonth: draft.birthMonth ?? birth?.month,
      birthYear: draft.birthYear ?? birth?.year,
      email: keep(draft.email, _text(values['email'])),
      mobile: keep(draft.mobile, _digits(_text(values['mobile']))),
      termsAccepted: draft.termsAccepted || values['consent_terms'] == true,
      privacyAccepted:
          draft.privacyAccepted || values['consent_privacy'] == true,
      consentAccepted:
          draft.consentAccepted || values['consent_contact'] == true,
      tags: _withAsked(draft.tags, saved, values),
    );
    final sleep = RegistrationCodec.sleep(_text(values['sleep_schedule']));
    final guests = RegistrationCodec.guests(_text(values['guests']));
    final work = _text(values['work_from_home']);
    if (sleep != null && profileTagged(next.tags, 'sleep') == null) {
      next = next.copyWith(tags: profileWithTag(next.tags, 'sleep', sleep));
    }
    if (guests != null && profileTagged(next.tags, 'guests') == null) {
      next = next.copyWith(tags: profileWithTag(next.tags, 'guests', guests));
    }
    if (work != null && profileTagged(next.tags, 'work') == null) {
      next = next.copyWith(tags: profileWithTag(next.tags, 'work', work));
    }
    return next;
  }

  /// Legacy rows are already written. This lands the same answers on the
  /// new tables, then refreshes the plan so a later step is not asked again.
  static Future<void> persistDraft(ProfileCreateDraft draft) async {
    final id = userId;
    final client = _client;
    if (id == null || client == null) {
      return;
    }
    try {
      final roles = {
        for (final role in draft.roles)
          if (RegistrationCodec.registrationRole(role) != null)
            RegistrationCodec.registrationRole(role)!,
      };
      if (roles.isEmpty) {
        roles.add('tenant');
      }
      for (final role in roles) {
        await startRole(role);
      }
      await _identity(client, id, draft);
      await _contacts(client, id, draft);
      await _consents(client, id, draft);
      if (roles.contains('tenant')) {
        await _tenant(client, id, draft);
        await _lifestyle(client, id, draft);
      }
      if (draft.termsComplete) {
        await submitRole(roles.contains('tenant') ? 'tenant' : roles.first);
      }
      clearPlan();
      await plan(roles.contains('tenant') ? 'tenant' : roles.first);
    } on Object {
      // The legacy profile row remains the fallback.
    }
  }

  static Future<void> mirrorIdentity({
    String? publicName,
    String? gender,
    String? city,
    String? avatarPath,
  }) async {
    final id = userId;
    final client = _client;
    if (id == null || client == null) {
      return;
    }
    final row = <String, Object?>{'user_id': id};
    final name = publicName?.trim() ?? '';
    if (name.length >= 2 && name.length <= 40) {
      row['public_name'] = name;
    }
    final storedGender = RegistrationCodec.gender(gender);
    if (storedGender != null) {
      row['gender'] = storedGender;
    }
    final storedCity = city?.trim() ?? '';
    if (storedCity.length >= 2) {
      row['current_city'] = storedCity;
    }
    final avatar = avatarPath?.trim() ?? '';
    if (avatar.isNotEmpty) {
      row['avatar_path'] = avatar;
    }
    if (row.length == 1) {
      return;
    }
    try {
      await startRole('tenant');
      await client.from('account_identity').upsert(row);
    } on Object {
      return;
    }
  }

  static Future<void> mirrorContacts({
    String? mobile,
    String? email,
    bool mobileVerified = false,
    bool emailVerified = false,
  }) async {
    final id = userId;
    final client = _client;
    if (id == null || client == null) {
      return;
    }
    final row = <String, Object?>{'user_id': id};
    final phone = _e164(mobile);
    if (phone != null) {
      row['mobile'] = phone;
      if (mobileVerified) {
        row['mobile_verified_at'] = DateTime.now().toUtc().toIso8601String();
      }
    }
    final mail = email?.trim() ?? '';
    if (mail.contains('@')) {
      row['email'] = mail;
      if (emailVerified) {
        row['email_verified_at'] = DateTime.now().toUtc().toIso8601String();
      }
    }
    if (row.length == 1) {
      return;
    }
    try {
      await client.from('account_contacts').upsert(row);
    } on Object {
      return;
    }
  }

  static Future<void> mirrorConsents({
    required String policyVersion,
    required Iterable<String> kinds,
  }) async {
    final id = userId;
    final client = _client;
    if (id == null || client == null) {
      return;
    }
    const allowed = {
      'terms',
      'privacy',
      'contact_sharing',
      'kyc_processing',
      'whatsapp_updates',
    };
    final rows = [
      for (final kind in kinds)
        if (allowed.contains(kind))
          {'user_id': id, 'consent': kind, 'policy_version': policyVersion},
    ];
    if (rows.isEmpty) {
      return;
    }
    try {
      await client.from('account_consents').upsert(rows);
    } on Object {
      return;
    }
  }

  static Future<void> mirrorTenant({
    String? city,
    int? budgetMin,
    int? budgetMax,
    List<String> localities = const [],
    List<String> lookingFor = const [],
    String? occupation,
    String? about,
  }) async {
    final id = userId;
    final client = _client;
    if (id == null || client == null) {
      return;
    }
    final row = <String, Object?>{'user_id': id};
    final storedCity = city?.trim() ?? '';
    if (storedCity.length >= 2) {
      row['search_city'] = storedCity;
    }
    if (budgetMin != null) {
      row['budget_min_inr'] = budgetMin;
    }
    if (budgetMax != null) {
      row['budget_max_inr'] = budgetMax;
    }
    final places = [
      for (final place in localities)
        if (place.trim().isNotEmpty) place.trim(),
    ];
    if (places.isNotEmpty) {
      row['preferred_localities'] = places.take(10).toList();
    }
    final wants = RegistrationCodec.lookingForAll(lookingFor);
    if (wants.isNotEmpty) {
      row['looking_for'] = wants;
    }
    final job = RegistrationCodec.occupation(occupation);
    if (job != null) {
      row['occupation_type'] = job;
    }
    final bio = about?.trim() ?? '';
    if (bio.isNotEmpty && bio.length <= 500) {
      row['about_me'] = bio;
    }
    if (row.length == 1) {
      return;
    }
    try {
      await startRole('tenant');
      await client.from('role_tenant').upsert(row);
    } on Object {
      return;
    }
  }

  static Future<void> mirrorLifestyle({
    String? smoking,
    String? drinking,
    String? food,
    String? cooking,
    String? sleep,
    String? guests,
    String? work,
    int? cleanliness,
  }) async {
    final id = userId;
    final client = _client;
    if (id == null || client == null) {
      return;
    }
    final row = <String, Object?>{'user_id': id};
    void put(String column, String? value) {
      if (value != null) {
        row[column] = value;
      }
    }

    put('smoking', RegistrationCodec.smoke(smoking));
    put('drinking', RegistrationCodec.smoke(drinking));
    put('food', RegistrationCodec.food(food));
    put('cooking', RegistrationCodec.cooking(cooking));
    put('sleep_schedule', RegistrationCodec.sleep(sleep));
    put('guests', RegistrationCodec.guests(guests));
    put('work_from_home', RegistrationCodec.workFromHome(work));
    if (cleanliness != null && cleanliness >= 1 && cleanliness <= 5) {
      row['cleanliness'] = cleanliness;
    }
    if (row.length == 1) {
      return;
    }
    try {
      await startRole('tenant');
      await client.from('role_tenant_lifestyle').upsert(row);
    } on Object {
      return;
    }
  }

  static Future<void> mirrorOffices(List<Map<String, Object?>> offices) async {
    final id = userId;
    final client = _client;
    if (id == null || client == null) {
      return;
    }
    try {
      final existing = await client
          .from('account_offices')
          .select('id')
          .eq('user_id', id);
      final keep = <String>{
        for (final office in offices)
          if (office['id'] is String && isUuid(office['id']! as String))
            office['id']! as String,
      };
      for (final row in existing) {
        final officeId = row['id']?.toString() ?? '';
        if (officeId.isEmpty || keep.contains(officeId)) {
          continue;
        }
        await client
            .from('account_offices')
            .update({'is_primary': false, 'show_on_profile': false})
            .eq('id', officeId);
      }
      var primaryUsed = false;
      for (final office in offices) {
        final officeId = office['id'];
        final area = office['area'];
        if (officeId is! String ||
            !isUuid(officeId) ||
            area is! String ||
            area.trim().length < 2) {
          continue;
        }
        final primary = office['is_primary'] == true && !primaryUsed;
        if (primary) {
          primaryUsed = true;
        }
        final place = area.trim();
        await client.from('account_offices').upsert({
          'id': officeId,
          'user_id': id,
          'label':
              RegExp(
                r'universit|college|school|institute',
                caseSensitive: false,
              ).hasMatch(place)
              ? 'College'
              : 'Office',
          'area': place.length > 120 ? place.substring(0, 120) : place,
          'place_id': office['place_id'],
          'latitude': office['latitude'],
          'longitude': office['longitude'],
          'transport_mode':
              RegistrationCodec.transport(office['transport']?.toString()) ??
              'two_wheeler',
          'max_commute_minutes': RegistrationCodec.commuteMinutesFor(
            office['minutes'] is int ? office['minutes'] as int : null,
          ),
          'is_primary': primary,
          'show_on_profile': true,
        });
      }
    } on Object {
      return;
    }
  }

  static Future<List<Map<String, dynamic>>> loadOffices() async {
    final id = userId;
    final client = _client;
    if (id == null || client == null) {
      return const [];
    }
    try {
      final rows = await client
          .from('account_offices')
          .select()
          .eq('user_id', id)
          .eq('show_on_profile', true);
      return [
        for (final row in rows)
          {
            ...Map<String, dynamic>.from(row),
            'label': row['area'] ?? row['label'],
            'primary': row['is_primary'] == true,
            'transport': row['transport_mode'],
          },
      ];
    } on Object {
      return const [];
    }
  }

  static Future<void> mirrorMatch({
    required String side,
    required Iterable<Object?> ranked,
    required Iterable<Object?> mustHave,
    Iterable<Object?> flexible = const [],
  }) async {
    final id = userId;
    final client = _client;
    final storedSide = side == 'host' ? 'host' : 'tenant';
    if (id == null || client == null) {
      return;
    }
    final rankedKeys = RegistrationCodec.factors(ranked);
    final must = RegistrationCodec.factors(mustHave, max: 15);
    final flex = [
      for (final key in RegistrationCodec.factors(flexible, max: 15))
        if (!must.contains(key)) key,
    ];
    if (rankedKeys.isEmpty && must.isEmpty) {
      return;
    }
    try {
      await client.from('match_preferences').upsert({
        'user_id': id,
        'side': storedSide,
        'ranked': rankedKeys,
        'must_have': must,
        'flexible': flex,
      });
    } on Object {
      return;
    }
  }

  static Future<Map<String, dynamic>?> loadMatch(String side) async {
    final id = userId;
    final client = _client;
    if (id == null || client == null) {
      return null;
    }
    try {
      final row = await client
          .from('match_preferences')
          .select('ranked, must_have, flexible')
          .eq('user_id', id)
          .eq('side', side == 'host' ? 'host' : 'tenant')
          .maybeSingle();
      if (row == null) {
        return null;
      }
      return Map<String, dynamic>.from(row);
    } on Object {
      return null;
    }
  }

  static Future<Map<String, dynamic>?> ownIdentity() async {
    final id = userId;
    final client = _client;
    if (id == null || client == null) {
      return null;
    }
    try {
      final row = await client
          .from('account_identity')
          .select()
          .eq('user_id', id)
          .maybeSingle();
      if (row == null) {
        return null;
      }
      return Map<String, dynamic>.from(row);
    } on Object {
      return null;
    }
  }

  static Future<Map<String, dynamic>?> ownTenant() async {
    final id = userId;
    final client = _client;
    if (id == null || client == null) {
      return null;
    }
    try {
      final row = await client
          .from('role_tenant')
          .select()
          .eq('user_id', id)
          .maybeSingle();
      if (row == null) {
        return null;
      }
      return Map<String, dynamic>.from(row);
    } on Object {
      return null;
    }
  }

  static Future<Map<String, dynamic>?> identityCheck() async {
    final id = userId;
    final client = _client;
    if (id == null || client == null) {
      return null;
    }
    try {
      final row = await client
          .from('identity_checks')
          .select()
          .eq('user_id', id)
          .maybeSingle();
      if (row == null) {
        return null;
      }
      return Map<String, dynamic>.from(row);
    } on Object {
      return null;
    }
  }

  static Future<void> mirrorOwner({
    String? companyName,
    String? registrationNo,
    String? bio,
    String? responseTime,
    List<String> preferredTenants = const [],
  }) async {
    final id = userId;
    final client = _client;
    if (id == null || client == null) {
      return;
    }
    final company = companyName?.trim() ?? '';
    final row = <String, Object?>{
      'user_id': id,
      'owner_type': company.isEmpty ? 'individual' : 'company',
    };
    if (company.isNotEmpty && company.length <= 120) {
      row['company_name'] = company;
    }
    final number = registrationNo?.trim() ?? '';
    if (RegExp(r'^[A-Za-z0-9/-]{5,25}$').hasMatch(number)) {
      row['company_registration_no'] = number;
    }
    final text = bio?.trim() ?? '';
    if (text.isNotEmpty && text.length <= 280) {
      row['bio'] = text;
    }
    if (responseTime == 'within_2_hours' ||
        responseTime == 'within_24_hours' ||
        responseTime == 'within_2_days') {
      row['response_time'] = responseTime;
    }
    const tenants = {
      'any',
      'families',
      'working_professionals',
      'students',
      'couples',
      'bachelor_men',
      'bachelor_women',
    };
    final picked = [
      for (final item in preferredTenants)
        if (tenants.contains(item)) item,
    ];
    if (picked.isNotEmpty) {
      row['preferred_tenant_types'] = picked;
    }
    try {
      await startRole('owner');
      await client.from('role_owner').upsert(row);
    } on Object {
      return;
    }
  }

  static Future<void> mirrorBroker({
    String? agencyName,
    String? reraNumber,
    List<String> cities = const [],
    List<String> localities = const [],
    int? years,
    String? phone,
    String? fullName,
  }) async {
    final id = userId;
    final client = _client;
    if (id == null || client == null) {
      return;
    }
    final agency = agencyName?.trim() ?? '';
    final row = <String, Object?>{
      'user_id': id,
      'broker_type': agency.isEmpty ? 'individual' : 'agency',
    };
    if (agency.isNotEmpty && agency.length <= 120) {
      row['agency_name'] = agency;
    }
    final rera = reraNumber?.trim() ?? '';
    if (RegExp(r'^[A-Za-z0-9/-]{5,40}$').hasMatch(rera)) {
      row['rera_number'] = rera;
      row['rera_registered'] = true;
    }
    if (cities.isNotEmpty) {
      row['operating_cities'] = cities.take(12).toList();
    }
    if (localities.isNotEmpty) {
      row['operating_localities'] = localities.take(24).toList();
    }
    if (years != null && years >= 0 && years <= 60) {
      row['years_experience'] = years;
    }
    try {
      await startRole('broker');
      await client.from('role_broker').upsert(row);
      await mirrorIdentity(publicName: fullName);
      await mirrorContacts(mobile: phone);
    } on Object {
      return;
    }
  }

  static Future<void> mirrorRoleDocument({
    required String role,
    required String docType,
    required String storagePath,
  }) async {
    final id = userId;
    final client = _client;
    final wire = RegistrationCodec.registrationRole(role);
    if (id == null || client == null || wire == null) {
      return;
    }
    final path = storagePath.trim();
    if (!path.startsWith('$id/')) {
      return;
    }
    try {
      await client.from('role_documents').insert({
        'user_id': id,
        'role': wire,
        'doc_type': docType,
        'storage_path': path,
        'status': 'uploaded',
      });
    } on Object {
      return;
    }
  }

  static Future<void> mirrorHousemates({
    required String listingId,
    required List<Map<String, Object?>> people,
  }) async {
    final client = _client;
    if (client == null || !isUuid(listingId) || people.isEmpty) {
      return;
    }
    try {
      await client.from('shared_home_housemates').upsert([
        for (var i = 0; i < people.length; i++)
          if ((people[i]['first_name']?.toString().trim() ?? '').isNotEmpty)
            {
              'listing_id': listingId,
              'position': i + 1,
              'is_host': i == 0,
              'first_name': people[i]['first_name'].toString().trim(),
              'occupation': people[i]['occupation'],
            },
      ]);
    } on Object {
      return;
    }
  }

  /// Yes posts a roommate card. No keeps the flag false so the banner stays off.
  static Future<void> setRoommateSeeker(bool posted) async {
    final id = userId;
    final client = _client;
    if (id == null || client == null) {
      return;
    }
    try {
      await startRole('tenant');
      final current = await client
          .from('role_tenant')
          .select('looking_for')
          .eq('user_id', id)
          .maybeSingle();
      final looking = <String>[
        for (final item in _strings(current?['looking_for']))
          if (RegistrationCodec.lookingFor(item) != null)
            RegistrationCodec.lookingFor(item)!,
      ];
      if (posted && !looking.contains('flatmate')) {
        looking.add('flatmate');
      }
      await client.from('role_tenant').upsert({
        'user_id': id,
        'discoverable_as_flatmate': posted,
        if (looking.isNotEmpty) 'looking_for': looking,
      });
    } on Object {
      return;
    }
  }

  static Future<List<Map<String, dynamic>>> listRoommateCards() async {
    final client = _client;
    if (client == null || userId == null) {
      return const [];
    }
    try {
      final rows = await client.from('roommate_card').select();
      return [for (final row in rows) Map<String, dynamic>.from(row)];
    } on Object {
      return const [];
    }
  }

  /// Cards supply the person. A score already computed for that id is kept.
  static List<Map<String, dynamic>> mergeSeekerRows(
    List<Map<String, dynamic>> legacy,
    List<Map<String, dynamic>> cards,
  ) {
    if (cards.isEmpty) {
      return legacy;
    }
    final scored = <String, Map<String, dynamic>>{
      for (final row in legacy)
        if ((row['user_id']?.toString() ?? '').isNotEmpty)
          row['user_id'].toString(): row,
    };
    final seen = <String>{};
    final merged = <Map<String, dynamic>>[];
    for (final card in cards) {
      final id = card['user_id']?.toString() ?? '';
      if (id.isEmpty) {
        continue;
      }
      seen.add(id);
      merged.add(_cardRow(card, scored[id]));
    }
    for (final row in legacy) {
      final id = row['user_id']?.toString() ?? '';
      if (id.isNotEmpty && !seen.contains(id)) {
        merged.add(row);
      }
    }
    return merged;
  }

  static Map<String, dynamic> _cardRow(
    Map<String, dynamic> card,
    Map<String, dynamic>? scored,
  ) {
    final lifestyle = card['lifestyle'] is Map
        ? Map<String, dynamic>.from(card['lifestyle'] as Map)
        : const <String, dynamic>{};
    final row = <String, dynamic>{...?scored};
    void keep(String key, Object? value) {
      if (value == null) {
        return;
      }
      if (value is String && value.trim().isEmpty) {
        return;
      }
      row[key] = value;
    }

    keep('user_id', card['user_id']);
    keep('display_name', card['public_name']);
    keep('photo_url', card['avatar_path']);
    keep('age', card['age']);
    keep('public_bio', card['about']);
    keep('about', card['about']);
    keep('city', card['city']);
    keep('localities', card['localities']);
    keep('budget_min_inr', card['budget_min_inr']);
    keep('budget_max_inr', card['budget_max_inr']);
    keep('move_in_date', card['move_in_date']);
    keep('gender', card['gender']);
    keep('profession', card['occupation_type']);
    // Lifestyle stays on the scored row when the compatibility function
    // already supplied it. New columns use the same yes/no/veg words the
    // scorer already accepts, and only fill a blank.
    void fill(String key, Object? value) {
      final current = row[key];
      if (current is String && current.trim().isNotEmpty) {
        return;
      }
      if (current != null && current is! String) {
        return;
      }
      keep(key, value);
    }

    fill('food', lifestyle['food']);
    fill('smoking', lifestyle['smoking']);
    fill('drinking', lifestyle['drinking']);
    fill('sleep', lifestyle['sleep']);
    fill('guests', lifestyle['guests']);
    fill('wfh', lifestyle['wfh']);
    fill('cooking', lifestyle['cooking']);
    fill('cleanliness', lifestyle['cleanliness']);
    fill('social', lifestyle['social']);
    fill(
      'gender_preference',
      lifestyle['flatmate_gender'] ?? lifestyle['flatmate_gender_pref'],
    );
    if (scored != null && scored['score'] != null) {
      row['score'] = scored['score'];
    }
    if (card['id_verified'] == true) {
      row['verified'] = true;
    }
    return row;
  }

  static Future<Map<String, dynamic>?> ownLifestyle() async {
    final id = userId;
    final client = _client;
    if (id == null || client == null) {
      return null;
    }
    try {
      final row = await client
          .from('role_tenant_lifestyle')
          .select()
          .eq('user_id', id)
          .maybeSingle();
      if (row == null) {
        return null;
      }
      return Map<String, dynamic>.from(row);
    } on Object {
      return null;
    }
  }

  static Future<Map<String, dynamic>?> roommateCard(String userId) async {
    final client = _client;
    if (client == null || !isUuid(userId)) {
      return null;
    }
    try {
      final row = await client
          .from('roommate_card')
          .select()
          .eq('user_id', userId)
          .maybeSingle();
      if (row == null) {
        return null;
      }
      return Map<String, dynamic>.from(row);
    } on Object {
      return null;
    }
  }

  static Future<Map<String, MemberFace>> faces(Iterable<String> ids) async {
    final client = _client;
    final wanted = uuidIds(ids);
    if (client == null || wanted.isEmpty) {
      return const {};
    }
    final faces = <String, MemberFace>{};
    try {
      final rows = await client
          .from('member_profile')
          .select('user_id, public_name, avatar_path, id_verified')
          .inFilter('user_id', wanted);
      for (final raw in rows) {
        final row = Map<String, dynamic>.from(raw);
        final id = row['user_id']?.toString() ?? '';
        if (id.isEmpty) {
          continue;
        }
        faces[id] = MemberFace(
          name: _text(row['public_name']),
          avatar: _text(row['avatar_path']),
          verified: row['id_verified'] == true,
        );
      }
    } on Object {
      // Fall through to the legacy profile rows.
    }
    final missing = [
      for (final id in wanted)
        if (!faces.containsKey(id) || (faces[id]?.name ?? '').isEmpty) id,
    ];
    if (missing.isEmpty) {
      return faces;
    }
    try {
      final rows = await client
          .from('profiles')
          .select('user_id, display_name, avatar_path, verification_status')
          .inFilter('user_id', missing);
      for (final raw in rows) {
        final row = Map<String, dynamic>.from(raw);
        final id = row['user_id']?.toString() ?? '';
        if (id.isEmpty) {
          continue;
        }
        final current = faces[id];
        faces[id] = MemberFace(
          name: (current?.name ?? '').isNotEmpty
              ? current!.name
              : _text(row['display_name']),
          avatar: (current?.avatar ?? '').isNotEmpty
              ? current!.avatar
              : _text(row['avatar_path']),
          verified:
              current?.verified == true ||
              row['verification_status'] == 'mock_verified',
        );
      }
    } on Object {
      return faces;
    }
    return faces;
  }

  static Future<void> _identity(
    SupabaseClient client,
    String id,
    ProfileCreateDraft draft,
  ) async {
    final public = profilePublicName(draft).trim();
    final row = <String, Object?>{'user_id': id};
    if (draft.firstName.trim().isNotEmpty &&
        draft.firstName.trim().length <= 40) {
      row['first_name'] = draft.firstName.trim();
    }
    if (draft.surname.trim().isNotEmpty && draft.surname.trim().length <= 40) {
      row['surname'] = draft.surname.trim();
    }
    if (public.length >= 2 && public.length <= 40) {
      row['public_name'] = public;
    }
    final birth = _birth(draft);
    if (birth != null) {
      row['date_of_birth'] = birth;
    }
    final storedGender = RegistrationCodec.gender(draft.gender);
    if (storedGender != null) {
      row['gender'] = storedGender;
    }
    if (draft.city.trim().length >= 2) {
      row['current_city'] = draft.city.trim();
    }
    final languages = [
      for (final language in draft.languages)
        if (RegistrationCodec.languageCode(language) != null)
          RegistrationCodec.languageCode(language)!,
    ];
    if (languages.isNotEmpty) {
      row['languages'] = languages.take(8).toList();
    }
    final avatar = draft.sampleAvatar?.trim() ?? '';
    if (avatar.isNotEmpty) {
      row['avatar_path'] = avatar;
    }
    if (row.length == 1) {
      return;
    }
    await client.from('account_identity').upsert(row);
  }

  static Future<void> _contacts(
    SupabaseClient client,
    String id,
    ProfileCreateDraft draft,
  ) async {
    await mirrorContacts(
      mobile: draft.mobile,
      email: draft.email,
      mobileVerified: draft.mobileVerified,
      emailVerified: draft.emailVerified,
    );
  }

  static Future<void> _consents(
    SupabaseClient client,
    String id,
    ProfileCreateDraft draft,
  ) async {
    const version = 'registration';
    final kinds = <String>[
      if (draft.termsAccepted) 'terms',
      if (draft.privacyAccepted) 'privacy',
      if (draft.consentAccepted) 'contact_sharing',
      if (draft.consentAccepted) 'kyc_processing',
    ];
    await mirrorConsents(policyVersion: version, kinds: kinds);
  }

  static Future<void> _tenant(
    SupabaseClient client,
    String id,
    ProfileCreateDraft draft,
  ) async {
    final share = draft.roles.contains('sharer');
    final answeredShare =
        draft.tags.contains('asked:listing') || draft.termsComplete;
    await mirrorTenant(
      city: draft.city,
      budgetMin: draft.budgetMin,
      budgetMax: draft.budgetMax,
      localities: draft.localities,
      lookingFor: draft.lookingFor,
      occupation: draft.occupation,
      about: draft.about,
    );
    final extra = <String, Object?>{'user_id': id};
    if (draft.companyName.trim().isNotEmpty &&
        draft.companyName.trim().length <= 120) {
      extra['organisation_name'] = draft.companyName.trim();
    }
    if (answeredShare) {
      extra['has_place_to_share'] = share;
    }
    if (draft.tags.contains('goal:roommate')) {
      extra['discoverable_as_flatmate'] = true;
      final looking = RegistrationCodec.lookingForAll(draft.lookingFor);
      if (!looking.contains('flatmate')) {
        looking.add('flatmate');
      }
      extra['looking_for'] = looking;
    }
    if (extra.length > 1) {
      await client.from('role_tenant').upsert(extra);
    }
  }

  static Future<void> _lifestyle(
    SupabaseClient client,
    String id,
    ProfileCreateDraft draft,
  ) async {
    await mirrorLifestyle(
      smoking: draft.smoking,
      drinking: draft.drinking,
      food: draft.food,
      cooking: draft.cooking,
      sleep: profileTagged(draft.tags, 'sleep'),
      guests: profileTagged(draft.tags, 'guests'),
      work: profileTagged(draft.tags, 'work'),
    );
  }

  static Map<String, Object?> _fieldValues(Map<String, dynamic> plan) {
    final values = <String, Object?>{};
    final steps = plan['steps'];
    if (steps is! List) {
      return values;
    }
    for (final step in steps) {
      if (step is! Map) {
        continue;
      }
      final fields = step['fields'];
      if (fields is! List) {
        continue;
      }
      for (final field in fields) {
        if (field is! Map) {
          continue;
        }
        final key = field['key'];
        if (key is String && field['value'] != null) {
          values[key] = _unwrap(field['value']);
        }
      }
    }
    return values;
  }

  static List<String> _withAsked(
    List<String> tags,
    Map<String, dynamic> plan,
    Map<String, Object?> values,
  ) {
    final kept = [
      for (final tag in tags)
        if (!tag.startsWith('asked:')) tag,
    ];
    bool complete(String step) {
      final steps = plan['steps'];
      if (steps is! List) {
        return false;
      }
      for (final item in steps) {
        if (item is Map && item['step'] == step && item['complete'] == true) {
          return true;
        }
      }
      return false;
    }

    final asked = <String>[
      if (values['office'] != null || complete('tenant_about')) 'asked:office',
      if (complete('tenant_budget') || values['budget_max'] != null)
        'asked:budget',
      if (complete('tenant_lifestyle') || !_needsRules(values)) 'asked:rules',
      if (values.containsKey('has_place_to_share')) 'asked:listing',
    ];
    return [...kept, ...asked];
  }

  static bool _needsRules(Map<String, Object?> values) {
    final looking = _strings(values['looking_for']);
    if (looking.isEmpty) {
      return true;
    }
    const sharing = {'flatmate', 'shared_room', 'private_room', 'pg'};
    return looking.any(sharing.contains);
  }

  static Object? _unwrap(Object? value) {
    if (value is String && value.startsWith('"') && value.endsWith('"')) {
      return value.substring(1, value.length - 1);
    }
    return value;
  }

  static String? _text(Object? value) {
    if (value is String && value.trim().isNotEmpty) {
      return value.trim();
    }
    return null;
  }

  static int? _int(Object? value) {
    if (value is int) {
      return value;
    }
    if (value is num) {
      return value.toInt();
    }
    if (value is String) {
      return int.tryParse(value);
    }
    return null;
  }

  static List<String> _strings(Object? value) {
    if (value is List) {
      return [for (final item in value) item.toString()];
    }
    if (value is String && value.trim().isNotEmpty) {
      return [value.trim()];
    }
    return const [];
  }

  static DateTime? _date(Object? value) {
    if (value is! String || value.length < 10) {
      return null;
    }
    return DateTime.tryParse(value);
  }

  static String? _birth(ProfileCreateDraft draft) {
    final year = draft.birthYear;
    final month = draft.birthMonth;
    final day = draft.birthDay;
    if (year == null || month == null || day == null) {
      return null;
    }
    final date = DateTime(year, month, day);
    final adult = DateTime.now().subtract(const Duration(days: 365 * 18));
    if (date.isAfter(adult)) {
      return null;
    }
    final m = month.toString().padLeft(2, '0');
    final d = day.toString().padLeft(2, '0');
    return '$year-$m-$d';
  }

  static String? _digits(String? raw) {
    return _e164(raw);
  }

  static String? _e164(String? raw) {
    final digits = raw?.replaceAll(RegExp(r'\D'), '') ?? '';
    if (digits.length == 10 && RegExp(r'^[6-9]').hasMatch(digits)) {
      return '+91$digits';
    }
    if (digits.length == 12 && digits.startsWith('91')) {
      return '+$digits';
    }
    return null;
  }
}
