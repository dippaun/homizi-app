import 'package:flutter/material.dart';
import 'package:homizi/core/backend/registration_codec.dart';
import 'package:homizi/core/ids/uuid_id.dart';
import 'package:homizi/core/widgets/homizi_date_field.dart';
import 'package:homizi/features/profile_create/profile_create_draft.dart';
import 'package:homizi/features/registration/engine_asked_fields.dart';
import 'package:homizi/features/registration/registration_plan.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// One face from `member_profile`, with a legacy `profiles` fallback.
class RegistrationGaps {
  const RegistrationGaps({
    required this.known,
    required this.blank,
    this.uploaded = const {},
  });

  final Set<String> known;
  final Set<String> blank;

  /// Document types already on the server for this role.
  final Set<String> uploaded;

  /// Ask when the plan did not mention the key, or its saved value is blank.
  bool ask(String key) => !known.contains(key) || blank.contains(key);

  /// The server already holds an answer, so the question is hidden.
  bool answered(String key) => known.contains(key) && !blank.contains(key);
}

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
  static String? _planOwner;
  static String? _boundUserId;
  static List<String> lastMissing = const [];

  static SupabaseClient? get _client {
    try {
      return Supabase.instance.client;
    } on Object {
      return null;
    }
  }

  /// Auth id of the signed-in Supabase user, with no app-session check.
  static String? get _authUserId {
    final id = _client?.auth.currentUser?.id ?? '';
    if (!isUuid(id)) {
      return null;
    }
    return id;
  }

  /// Remembers which app user may read and write the profile.
  ///
  /// A different id drops the cached registration plan. Own reads and writes
  /// then wait until this id is the same as [userId].
  static void bindSession(String? sessionUserId) {
    final trimmed = sessionUserId?.trim() ?? '';
    final next = trimmed.isEmpty ? null : trimmed;
    if (next == _boundUserId) {
      return;
    }
    _boundUserId = next;
    _plans.clear();
    _planOwner = null;
  }

  /// True when the app session and the Auth user are the same person.
  static bool get sessionOwnsAuth {
    final authId = _authUserId;
    final bound = _boundUserId;
    if (authId == null || bound == null) {
      return false;
    }
    return authId == bound;
  }

  /// Auth user id for profile reads and writes.
  ///
  /// Null when nobody is signed in, or when the app session is a different
  /// person (a new demo profile, or a session that was not signed out of Auth).
  /// Callers must not fall back to a cached id.
  static String? get userId {
    final authId = _authUserId;
    if (authId == null || authId != _boundUserId) {
      return null;
    }
    return authId;
  }

  /// Last reason [plan] could not load the questions. Cleared on the next call.
  static String? lastPlanError;

  /// Auth user that may load the registration plan.
  ///
  /// The JWT user is enough when the app session is not bound yet, or when the
  /// bound id is an on-device demo id (`demo-…`) rather than another Auth user.
  /// A different Auth UUID stays isolated.
  static String? get planAuthUserId {
    final authId = _authUserId;
    if (authId == null) {
      return null;
    }
    final bound = _boundUserId;
    if (bound == null || bound == authId || !isUuid(bound)) {
      return authId;
    }
    return null;
  }

  /// Waits briefly for the signed-in Auth user before the plan request.
  static Future<String?> waitForPlanAuthUser({
    Duration timeout = const Duration(seconds: 6),
  }) async {
    final end = DateTime.now().add(timeout);
    while (true) {
      final id = planAuthUserId;
      if (id != null) {
        return id;
      }
      final bound = _boundUserId;
      if (_authUserId != null &&
          bound != null &&
          isUuid(bound) &&
          bound != _authUserId) {
        return null;
      }
      if (!DateTime.now().isBefore(end)) {
        return planAuthUserId;
      }
      await Future<void>.delayed(const Duration(milliseconds: 150));
    }
  }

  /// Cities read from the device location this session, per account id.
  /// Only the city name is kept. The point it came from never is.
  static final _locationCities = <String, String>{};

  /// The city this account saved from its location in this session, or null.
  static String? get locationCityThisSession {
    final id = userId;
    return id == null ? null : _locationCities[id];
  }

  /// Saves the city read from the device location for the signed-in account
  /// ([save_my_location_city]). It sets the city they live in and, for a
  /// tenant with no search city yet, the city they search in. No coordinates
  /// are sent. Throws [RegistrationSaveException] when it could not be saved.
  static Future<void> saveLocationCity(String city, String role) async {
    final client = _client;
    final id = userId;
    if (client == null || id == null) {
      throw const RegistrationSaveException('Sign in to save your city.');
    }
    final name = city.trim();
    if (name.isEmpty) {
      throw const RegistrationSaveException('A city name is needed.');
    }
    final wire = RegistrationCodec.registrationRole(role);
    try {
      await client.rpc<void>(
        'save_my_location_city',
        params: {'p_city': name, 'p_role': ?wire},
      );
    } on Object catch (error) {
      debugPrint('save_my_location_city: $error');
      throw const RegistrationSaveException(
        'Your city could not be saved. Try again.',
      );
    }
    _locationCities[id] = name;
    // The plan was read before the city existed.
    _plans.clear();
  }

  /// Saves the home types a flatmate-only person also searches for, next to
  /// 'flatmate'. Every other answer stays stored. The row is the person's own
  /// (`role_tenant` allows it), because the question "I am looking for" is
  /// hidden from the question list for a flatmate-only person.
  /// Throws [RegistrationSaveException] when it could not be saved.
  static Future<void> saveFlatSearch(List<String> homeTypes) async {
    final client = _client;
    final id = userId;
    if (client == null || id == null) {
      throw const RegistrationSaveException('Sign in to save this.');
    }
    const homes = ['entire_home', 'private_room', 'shared_room', 'pg'];
    final picked = [
      for (final type in homes)
        if (homeTypes.contains(type)) type,
    ];
    if (picked.isEmpty) {
      throw const RegistrationSaveException('Pick at least one kind of home.');
    }
    try {
      final rows = await client
          .from('role_tenant')
          .update({
            'looking_for': ['flatmate', ...picked],
          })
          .eq('user_id', id)
          .select('user_id');
      if (rows.isEmpty) {
        throw const RegistrationSaveException(
          'Finish your sign-up first, then try again.',
        );
      }
    } on RegistrationSaveException {
      rethrow;
    } on Object catch (error) {
      debugPrint('role_tenant looking_for: $error');
      throw const RegistrationSaveException(
        'This could not be saved. Try again.',
      );
    }
    // The question list changes with this answer.
    _plans.clear();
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
    } on Object catch (error) {
      // The legacy role row is already saved.
      debugPrint('start_role_registration: $error');
    }
  }

  /// Starts [role] if needed and makes it the role the app opens as.
  ///
  /// Only `is_active_role` changes. The status stays with
  /// `submit_role_registration`. One active row per account is enforced by
  /// a unique index, so the old one is cleared first.
  static Future<void> activateRole(String role) async {
    await startRole(role);
    final client = _client;
    final id = userId;
    final wire = RegistrationCodec.registrationRole(role);
    if (client == null || id == null || wire == null) {
      return;
    }
    try {
      await client
          .from('account_roles')
          .update({'is_active_role': false})
          .eq('user_id', id)
          .neq('role', wire)
          .eq('is_active_role', true);
      await client
          .from('account_roles')
          .update({'is_active_role': true})
          .eq('user_id', id)
          .eq('role', wire);
    } on Object catch (error) {
      // Callers show the error: the account would still open the old role.
      debugPrint('account_roles active: $error');
      rethrow;
    }
  }

  /// One call for the signed-in account: identity, contacts, roles, consents, KYC, office.
  ///
  /// Waits until [bindSession] matches Auth. Profile screens use this so a
  /// leftover Auth user cannot fill another account. Sign-in uses
  /// [accountForSession] instead, because the app session is not bound yet.
  static Future<Map<String, dynamic>?> myAccount() async {
    final client = _client;
    if (client == null || userId == null) {
      return null;
    }
    return _readMyAccount(client);
  }

  /// Saved rows for [sessionUserId] when that id is the current Auth user.
  ///
  /// `get_my_account` returns only `auth.uid()`. It does not use the
  /// registration-plan cache. Sign-in and restore call this before
  /// [bindSession]. Waiting for that bind made every finished profile look
  /// like it had no role, so the role page opened again.
  static Future<Map<String, dynamic>?> accountForSession(
    String? sessionUserId,
  ) async {
    final client = _client;
    final authId = _authUserId;
    final sessionId = sessionUserId?.trim() ?? '';
    if (client == null || authId == null || sessionId != authId) {
      return null;
    }
    return _readMyAccount(client);
  }

  static Future<Map<String, dynamic>?> _readMyAccount(
    SupabaseClient client,
  ) async {
    try {
      final raw = await client.rpc<dynamic>('get_my_account');
      if (raw is Map) {
        return Map<String, dynamic>.from(raw);
      }
    } on Object catch (error) {
      debugPrint('get_my_account: $error');
      return null;
    }
    return null;
  }

  static Future<Map<String, dynamic>?> plan(
    String role, {
    bool refresh = false,
    bool afterPost = false,
  }) async {
    lastPlanError = null;
    final wire = RegistrationCodec.registrationRole(role) ?? 'tenant';
    final id = await waitForPlanAuthUser();
    if (_planOwner != id) {
      _plans.clear();
      _planOwner = id;
    }
    if (id == null) {
      lastPlanError = _authUserId == null
          ? 'Sign in to load your questions.'
          : 'This device is signed in as a different profile. Sign in again to load your questions.';
      return null;
    }
    final cacheKey = afterPost ? '$wire:after' : wire;
    if (!refresh && _plans[cacheKey] != null) {
      return _plans[cacheKey];
    }
    final client = _client;
    if (client == null) {
      lastPlanError = 'Sign in to load your questions.';
      return null;
    }
    try {
      final raw = await client.rpc<dynamic>(
        'get_registration_plan',
        params: {'p_role': wire, if (afterPost) 'p_after_post': true},
      );
      if (raw is Map) {
        final decoded = Map<String, dynamic>.from(raw);
        _plans[cacheKey] = decoded;
        return decoded;
      }
      lastPlanError = 'The questions could not be loaded.';
    } on Object catch (error) {
      debugPrint('get_registration_plan: $error');
      lastPlanError = _planRpcMessage(error);
      return _plans[cacheKey];
    }
    return _plans[cacheKey];
  }

  static String _planRpcMessage(Object error) {
    final text = error.toString().trim();
    if (text.contains('permission denied') || text.contains('42501')) {
      return 'Sign in to load your questions.';
    }
    if (text.isEmpty) {
      return 'The questions could not be loaded.';
    }
    return text;
  }

  static final _linkedKeys = <String>{
    'consent_terms',
    'consent_privacy',
    'consent_contact',
    'consent_kyc',
    'mobile',
    'office',
    'avatar',
    'selfie',
    'kyc',
  };

  static bool _linkedField(String wire, String fieldKey) {
    if (_linkedKeys.contains(fieldKey)) {
      return true;
    }
    final steps = _plans[wire]?['steps'];
    if (steps is! List) {
      return false;
    }
    for (final step in steps) {
      final fields = step is Map ? step['fields'] : null;
      if (fields is! List) {
        continue;
      }
      for (final field in fields) {
        if (field is Map && field['key'] == fieldKey) {
          final input = field['input']?.toString() ?? '';
          return const {
            'consent',
            'photo',
            'kyc',
            'place',
            'phone',
          }.contains(input);
        }
      }
    }
    return false;
  }

  /// Writes through `save_linked_registration_answer`. A refusal is raised so
  /// the screen stays on the step and shows it.
  static Future<Map<String, dynamic>> _saveLinked(
    SupabaseClient client,
    String wire,
    String fieldKey,
    Object? value,
  ) async {
    try {
      final linked = await client.rpc<dynamic>(
        'save_linked_registration_answer',
        params: {'p_role': wire, 'p_field': fieldKey, 'p_value': value},
      );
      if (linked is Map) {
        final decoded = Map<String, dynamic>.from(linked);
        _plans[wire] = decoded;
        return decoded;
      }
    } on PostgrestException catch (error) {
      final message = error.message.trim();
      final code = (error.code ?? '').toLowerCase();
      if (code == '23505' || message.toLowerCase().contains('duplicate')) {
        throw const RegistrationSaveException(
          'This mobile number is already linked to another account.',
        );
      }
      throw RegistrationSaveException(
        message.isEmpty ? 'That answer could not be saved.' : message,
      );
    } on Object catch (error) {
      throw RegistrationSaveException(registrationErrorText(error));
    }
    throw const RegistrationSaveException('That answer could not be saved.');
  }

  /// The only write for a sign-up answer. Errors are raised for the field.
  static Future<Map<String, dynamic>> saveAnswer({
    required String role,
    required String fieldKey,
    required Object? value,
    bool acceptedDefault = false,
  }) async {
    final client = _client;
    final wire = RegistrationCodec.registrationRole(role);
    if (client == null || planAuthUserId == null || wire == null) {
      throw const RegistrationSaveException('Not signed in');
    }
    // Consent, mobile, office, photo and KYC answers are stored by the
    // linked save. Sending them there first avoids a refused request.
    if (_linkedField(wire, fieldKey)) {
      return _saveLinked(client, wire, fieldKey, value);
    }
    try {
      final raw = await client.rpc<dynamic>(
        'save_registration_answer',
        params: {
          'p_role': wire,
          'p_field': fieldKey,
          'p_value': value,
          'p_accepted_default': acceptedDefault,
        },
      );
      if (raw is Map) {
        final decoded = Map<String, dynamic>.from(raw);
        _plans[wire] = decoded;
        return decoded;
      }
    } on RegistrationSaveException {
      rethrow;
    } on PostgrestException catch (error) {
      final message = error.message.trim();
      if (message.contains('on its own screen')) {
        _linkedKeys.add(fieldKey);
        return _saveLinked(client, wire, fieldKey, value);
      }
      throw RegistrationSaveException(
        message.isEmpty ? 'That answer could not be saved.' : message,
      );
    } on Object catch (error) {
      throw RegistrationSaveException(registrationErrorText(error));
    }
    throw const RegistrationSaveException('That answer could not be saved.');
  }

  /// Saves registration fields from profile edit or priorities.
  ///
  /// A question the plan does not ask for this role is skipped. Any other
  /// server error is raised so the screen can show it.
  static Future<void> saveAskedAnswers({
    required String role,
    required Map<String, Object?> fields,
  }) async {
    if (userId == null || _client == null) {
      return;
    }
    final wire = RegistrationCodec.registrationRole(role) ?? role;
    if (_plans[wire] == null) {
      await plan(role);
    }
    for (final entry in fields.entries) {
      if (entry.key.isEmpty || entry.value == null) {
        continue;
      }
      if (entry.value is String && (entry.value! as String).trim().isEmpty) {
        continue;
      }
      if (entry.value is List && (entry.value! as List).isEmpty) {
        continue;
      }
      // Only send what get_registration_plan asks this role right now.
      // The plan is refreshed by every save, so a question that opens
      // after an earlier answer in this batch is still sent.
      final asked = askedFieldKeys(_plans[wire]);
      if (asked != null && !asked.contains(entry.key)) {
        continue;
      }
      try {
        await saveAnswer(role: role, fieldKey: entry.key, value: entry.value);
      } on RegistrationSaveException catch (error) {
        if (registrationQuestionSkipped(error.message)) {
          continue;
        }
        rethrow;
      }
    }
  }

  /// Profile edits of registration fields. Nothing is invented here.
  static Map<String, Object?> profileRegistrationFields(
    ProfileCreateDraft draft,
  ) {
    final fields = <String, Object?>{};
    void put(String key, Object? value) {
      if (value == null) {
        return;
      }
      if (value is String && value.trim().isEmpty) {
        return;
      }
      fields[key] = value;
    }

    put('first_name', draft.firstName.trim());
    put(
      'surname',
      draft.surname.trim().isEmpty
          ? draft.lastName.trim()
          : draft.surname.trim(),
    );
    final publicName = profilePublicName(draft);
    if (publicName.length >= 2 && publicName.length <= 40) {
      put('public_name', publicName);
    }
    put('gender', RegistrationCodec.gender(draft.gender));
    if (draft.birthYear != null &&
        draft.birthMonth != null &&
        draft.birthDay != null) {
      final month = draft.birthMonth!.toString().padLeft(2, '0');
      final day = draft.birthDay!.toString().padLeft(2, '0');
      put('date_of_birth', '${draft.birthYear}-$month-$day');
    }
    if (draft.city.trim().length >= 2) {
      put('current_city', draft.city.trim());
    }
    final languages = [
      for (final name in draft.languages)
        if (name.trim().isNotEmpty && name.toLowerCase() != 'other')
          name.trim().toLowerCase(),
    ];
    if (languages.isNotEmpty) {
      put('languages', languages);
    }
    put('smoking', RegistrationCodec.smoke(draft.smoking));
    put('drinking', RegistrationCodec.smoke(draft.drinking));
    put('food', RegistrationCodec.food(draft.food));
    put('cooking', RegistrationCodec.cooking(draft.cooking));
    put(
      'sleep_schedule',
      RegistrationCodec.sleep(profileTagged(draft.tags, 'sleep')),
    );
    put(
      'guests',
      RegistrationCodec.guests(profileTagged(draft.tags, 'guests')),
    );
    put(
      'work_from_home',
      RegistrationCodec.workFromHome(profileTagged(draft.tags, 'work')),
    );
    put('cleaning_style', _cleaningStyle(draft.cleaning));
    put('occupation_type', RegistrationCodec.occupation(draft.occupation));
    put('about_me', draft.about.trim());
    put('organisation_name', draft.companyName.trim());
    if (draft.budgetMin != null) {
      put('budget_min', draft.budgetMin);
    }
    if (draft.budgetMax != null) {
      put('budget_max', draft.budgetMax);
    }
    final looking = RegistrationCodec.lookingForAll(draft.lookingFor);
    if (looking.isNotEmpty) {
      put('looking_for', looking);
    }
    return fields;
  }

  static String? _cleaningStyle(String? raw) {
    return switch (raw?.trim().toLowerCase()) {
      'myself' || 'i clean my own space' => 'myself',
      'shared' || 'shared cleaning' || 'we share the cleaning' => 'shared',
      'house help' ||
      'house_help' ||
      'prefer to hire a house help' => 'house_help',
      _ => null,
    };
  }

  /// Priorities edits of the same tenant answers. Ranking stays on
  /// match_preferences. Only values the person already set are written.
  static Future<void> saveTenantPriorityAnswers({
    String? city,
    int? budgetMin,
    int? budgetMax,
    String? smoking,
    String? drinking,
    String? food,
    String? sleep,
    String? guests,
    String? work,
    int? cleanliness,
  }) {
    final fields = <String, Object?>{};
    if ((city ?? '').trim().length >= 2) {
      fields['search_city'] = city!.trim();
    }
    if (budgetMin != null && budgetMin > 0) {
      fields['budget_min'] = budgetMin;
    }
    if (budgetMax != null && budgetMax > 0) {
      fields['budget_max'] = budgetMax;
    }
    final smoke = RegistrationCodec.smoke(smoking);
    final drink = RegistrationCodec.smoke(drinking);
    final diet = RegistrationCodec.food(food);
    final schedule = RegistrationCodec.sleep(sleep);
    final guest = RegistrationCodec.guests(guests);
    final home = RegistrationCodec.workFromHome(work);
    if (smoke != null) {
      fields['smoking'] = smoke;
    }
    if (drink != null) {
      fields['drinking'] = drink;
    }
    if (diet != null) {
      fields['food'] = diet;
    }
    if (schedule != null) {
      fields['sleep_schedule'] = schedule;
    }
    if (guest != null) {
      fields['guests'] = guest;
    }
    if (home != null) {
      fields['work_from_home'] = home;
    }
    if (cleanliness != null && cleanliness >= 1 && cleanliness <= 5) {
      fields['cleanliness'] = cleanliness;
    }
    return saveAskedAnswers(role: 'tenant', fields: fields);
  }

  static Future<List<String>> submitRegistration(String role) async {
    final client = _client;
    final wire = RegistrationCodec.registrationRole(role);
    if (client == null || planAuthUserId == null || wire == null) {
      throw const RegistrationSaveException('Not signed in');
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
      return const [];
    } on RegistrationSaveException {
      rethrow;
    } on PostgrestException catch (error) {
      final message = error.message.trim();
      throw RegistrationSaveException(
        message.isEmpty ? 'Registration could not be submitted.' : message,
      );
    } on Object catch (error) {
      throw RegistrationSaveException(registrationErrorText(error));
    }
  }

  /// Keys the plan knows, and the ones still blank. Null when the plan could
  /// not be loaded, so the screen keeps asking rather than hiding a question.
  static Future<RegistrationGaps?> unanswered(String role) async {
    final saved = await plan(role, refresh: true);
    if (saved == null) {
      return null;
    }
    final steps = saved['steps'];
    if (steps is! List) {
      return null;
    }
    final known = <String>{};
    final blank = <String>{};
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
        final key = field['key']?.toString() ?? '';
        if (key.isEmpty) {
          continue;
        }
        known.add(key);
        if (field['value'] == null) {
          blank.add(key);
        }
      }
    }
    final uploaded = <String>{};
    final documents = saved['documents'];
    if (documents is List) {
      for (final doc in documents) {
        if (doc is Map && doc['uploaded'] == true) {
          final type = doc['type']?.toString() ?? '';
          if (type.isNotEmpty) {
            uploaded.add(type);
          }
        }
      }
    }
    return RegistrationGaps(known: known, blank: blank, uploaded: uploaded);
  }

  static void clearPlan() {
    _plans.clear();
    _planOwner = null;
  }

  /// Submits [role]. Returns the fields the server still needs (empty when
  /// done). With [strict], a failed call throws instead of reading as done.
  static Future<List<String>> submitRole(
    String role, {
    bool strict = false,
  }) async {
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
    } on Object catch (error) {
      debugPrint('submit_role_registration: $error');
      if (strict) {
        rethrow;
      }
      return const [];
    }
    return const [];
  }

  /// Set by the sign-up screen so a missing answer can open that step.
  static void Function(List<String> missing)? onMissing;

  static void _showMissing(List<String> all) {
    final missing = registrationAnswerableMissing(all);
    if (missing.isEmpty) {
      return;
    }
    final labels = [for (final key in missing) registrationMissingLabel(key)];
    debugPrint('submit_role_registration missing: ${labels.join(', ')}');
    final context = WidgetsBinding.instance.focusManager.primaryFocus?.context;
    if (context == null || !context.mounted) {
      return;
    }
    final messenger = ScaffoldMessenger.maybeOf(context);
    final answer = onMissing;
    messenger?.showSnackBar(
      SnackBar(
        content: Text('Still needed: ${labels.join(', ')}'),
        action: answer == null
            ? null
            : SnackBarAction(label: 'Answer', onPressed: () => answer(missing)),
      ),
    );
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
    } on Object catch (error) {
      debugPrint('prefill_shared_room_listing: $error');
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
    } on Object catch (error) {
      debugPrint('shared_room_publish_check: $error');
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

    final tenant = await ownTenant();
    final identity = await ownIdentity();
    final contacts = await ownContacts();
    final birth = _date(values['date_of_birth']);
    final languages = _strings(values['languages']);
    final looking = _strings(values['looking_for']);
    var next = draft.copyWith(
      firstName: keep(
        draft.firstName,
        _text(values['first_name']) ?? _text(identity?['first_name']),
      ),
      surname: keep(
        draft.surname,
        _text(values['surname']) ?? _text(identity?['surname']),
      ),
      nickname: keep(
        draft.nickname,
        _text(values['public_name']) ?? _text(identity?['public_name']),
      ),
      city: keep(
        draft.city,
        _text(values['current_city']) ??
            _text(identity?['current_city']) ??
            _text(values['search_city']) ??
            _text(tenant?['search_city']),
      ),
      companyName: keep(
        draft.companyName,
        _text(values['organisation_name']) ??
            _text(tenant?['organisation_name']),
      ),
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
      about: keep(
        draft.about,
        _text(values['about_me']) ??
            _text(tenant?['about_me']) ??
            _text(identity?['about']),
      ),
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
      email: keep(
        draft.email,
        _text(values['email']) ?? _text(contacts?['email']),
      ),
      mobile: keep(
        draft.mobile,
        _digits(_text(values['mobile']) ?? _text(contacts?['mobile'])),
      ),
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
        await _identity(client, id, draft);
        await _contacts(client, id, draft);
        return;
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
      if (roles.contains('owner')) {
        await _owner(draft);
      }
      if (roles.contains('broker')) {
        await _broker(draft);
      }
      if (draft.termsComplete) {
        final missing = await submitRole(
          roles.contains('tenant') ? 'tenant' : roles.first,
        );
        _showMissing(missing);
      }
      clearPlan();
      await plan(roles.contains('tenant') ? 'tenant' : roles.first);
    } on Object catch (error) {
      // The legacy profile row remains the fallback.
      debugPrint('registration: $error');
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
    } on Object catch (error) {
      debugPrint('account_identity: $error');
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
    }
    final mail = email?.trim() ?? '';
    if (mail.contains('@')) {
      row['email'] = mail;
    }
    // mobile_verified_at and email_verified_at are written only by the
    // server OTP path. [mobileVerified] and [emailVerified] are ignored.
    if (row.length == 1) {
      return;
    }
    try {
      await client.from('account_contacts').upsert(row);
    } on Object catch (error) {
      debugPrint('account_contacts: $error');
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
    } on Object catch (error) {
      debugPrint('account_consents: $error');
      return;
    }
  }

  /// The registration answers one tenant mirror writes. Empty when nothing
  /// real was given, so no request is sent.
  @visibleForTesting
  static Map<String, Object?> tenantMirrorAnswers({
    String? city,
    int? budgetMin,
    int? budgetMax,
    List<String> localities = const [],
    List<String> lookingFor = const [],
    String? occupation,
    String? about,
    String? moveInDate,
    List<String> furnishing = const [],
    String? pets,
  }) {
    final row = <String, Object?>{};
    final storedCity = city?.trim() ?? '';
    if (storedCity.length >= 2) {
      row['search_city'] = storedCity;
    }
    // A budget of 0 is not an answer. The server refuses it, and it must
    // never replace a rent the person really gave.
    if (budgetMin != null && budgetMin > 0) {
      row['budget_min_inr'] = budgetMin;
    }
    if (budgetMax != null && budgetMax > 0) {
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
    final day = moveInDate?.trim() ?? '';
    if (RegExp(r'^\d{4}-\d{2}-\d{2}$').hasMatch(day)) {
      row['move_in_date'] = day;
    }
    const furnishingValues = {'unfurnished', 'semi_furnished', 'furnished'};
    final finishes = [
      for (final item in furnishing)
        if (furnishingValues.contains(item)) item,
    ];
    if (finishes.isNotEmpty) {
      row['furnishing_preference'] = finishes;
    }
    const petValues = {'none', 'dog', 'cat', 'other'};
    if (pets != null && petValues.contains(pets)) {
      row['pets'] = pets;
    }
    final fields = <String, Object?>{};
    if (row['search_city'] != null) {
      fields['search_city'] = row['search_city'];
    }
    if (row['budget_min_inr'] != null) {
      fields['budget_min'] = row['budget_min_inr'];
    }
    if (row['budget_max_inr'] != null) {
      fields['budget_max'] = row['budget_max_inr'];
    }
    if (row['preferred_localities'] != null) {
      fields['preferred_localities'] = row['preferred_localities'];
    }
    if (row['looking_for'] != null) {
      fields['looking_for'] = row['looking_for'];
    }
    if (row['occupation_type'] != null) {
      fields['occupation_type'] = row['occupation_type'];
    }
    if (row['about_me'] != null) {
      fields['about_me'] = row['about_me'];
    }
    if (row['move_in_date'] != null) {
      fields['move_in_date'] = row['move_in_date'];
    }
    if (row['furnishing_preference'] != null) {
      fields['furnishing_preference'] = row['furnishing_preference'];
    }
    if (row['pets'] != null) {
      fields['pets'] = row['pets'];
    }
    return fields;
  }

  static Future<void> mirrorTenant({
    String? city,
    int? budgetMin,
    int? budgetMax,
    List<String> localities = const [],
    List<String> lookingFor = const [],
    String? occupation,
    String? about,
    String? moveInDate,
    List<String> furnishing = const [],
    String? pets,
  }) async {
    final id = userId;
    final client = _client;
    if (id == null || client == null) {
      return;
    }
    final fields = tenantMirrorAnswers(
      city: city,
      budgetMin: budgetMin,
      budgetMax: budgetMax,
      localities: localities,
      lookingFor: lookingFor,
      occupation: occupation,
      about: about,
      moveInDate: moveInDate,
      furnishing: furnishing,
      pets: pets,
    );
    if (fields.isEmpty) {
      return;
    }
    final job = RegistrationCodec.occupation(occupation);
    await saveAskedAnswers(role: 'tenant', fields: fields);
    await _saveOccupationLabel(client, id, occupation, job);
  }

  /// `role_tenant.occupation_type` is a fixed list. A typed job is kept on
  /// `profiles.occupation`, which is already free text.
  static Future<void> _saveOccupationLabel(
    SupabaseClient client,
    String id,
    String? occupation,
    String? job,
  ) async {
    final label = occupation?.trim() ?? '';
    final folded = label.toLowerCase().replaceAll(RegExp(r'[\s-]+'), '_');
    if (job != 'other' || label.isEmpty || folded == 'other') {
      return;
    }
    final clipped = label.length > 80 ? label.substring(0, 80) : label;
    try {
      await client
          .from('profiles')
          .update({'occupation': clipped})
          .eq('user_id', id);
    } on Object catch (error) {
      debugPrint('profiles.occupation: $error');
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
    String? flatmateGender,
    String? occupancy,
    bool? petsWelcome,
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
    const genders = {'any', 'women', 'men', 'same'};
    if (flatmateGender != null && genders.contains(flatmateGender)) {
      row['flatmate_gender_pref'] = flatmateGender;
    }
    const occupancies = {'single', 'shared', 'any'};
    if (occupancy != null && occupancies.contains(occupancy)) {
      row['flatmate_occupancy'] = occupancy;
    }
    if (petsWelcome != null) {
      row['pets_welcome'] = petsWelcome;
    }
    if (row.length == 1) {
      return;
    }
    final fields = <String, Object?>{};
    void copy(String column, String fieldKey) {
      if (row[column] != null) {
        fields[fieldKey] = row[column];
      }
    }

    copy('smoking', 'smoking');
    copy('drinking', 'drinking');
    copy('food', 'food');
    copy('cooking', 'cooking');
    copy('sleep_schedule', 'sleep_schedule');
    copy('guests', 'guests');
    copy('work_from_home', 'work_from_home');
    copy('cleanliness', 'cleanliness');
    copy('flatmate_gender_pref', 'mate_gender');
    await saveAskedAnswers(role: 'tenant', fields: fields);
    final extra = <String, Object?>{'user_id': id};
    if (row['pets_welcome'] != null) {
      extra['pets_welcome'] = row['pets_welcome'];
    }
    if (row['flatmate_occupancy'] != null) {
      extra['flatmate_occupancy'] = row['flatmate_occupancy'];
    }
    if (extra.length == 1) {
      return;
    }
    await startRole('tenant');
    await client.from('role_tenant_lifestyle').upsert(extra);
  }

  /// The person's own home noise (quiet, balanced or social), which
  /// flatmate_fit scores against a flatmate's noise want. Written on its own
  /// so a database without the column changes nothing else.
  static Future<void> mirrorNoise(String? noise) async {
    final id = userId;
    final client = _client;
    const levels = {'quiet', 'balanced', 'social'};
    if (id == null || client == null || !levels.contains(noise)) {
      return;
    }
    try {
      await client
          .from('role_tenant_lifestyle')
          .update({'noise_level': noise})
          .eq('user_id', id);
    } on Object catch (error) {
      debugPrint('role_tenant_lifestyle noise: $error');
    }
  }

  static Future<bool> mirrorOffices(List<Map<String, Object?>> offices) async {
    final id = userId;
    final client = _client;
    if (id == null || client == null || offices.isEmpty) {
      return false;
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
      Map<String, Object?>? primaryOffice;
      var wrote = false;
      for (final office in offices) {
        final officeId = office['id'];
        final area = office['area'];
        if (officeId is! String ||
            !isUuid(officeId) ||
            area is! String ||
            area.trim().length < 2) {
          continue;
        }
        if (office['is_primary'] == true && primaryOffice == null) {
          primaryOffice = office;
          continue;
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
          'is_primary': false,
          'show_on_profile': true,
        });
        wrote = true;
      }
      final primary = primaryOffice;
      if (primary != null) {
        final primaryId = primary['id']! as String;
        // An office that is already saved becomes the primary one; a new one
        // is created by save_my_office itself.
        final known = existing.any((row) => row['id']?.toString() == primaryId);
        if (known) {
          await client
              .from('account_offices')
              .update({'is_primary': true})
              .eq('id', primaryId)
              .eq('is_primary', false);
        }
        await saveMyOffice(
          area: (primary['area']! as String).trim(),
          placeId: primary['place_id']?.toString(),
          latitude: (primary['latitude'] as num?)?.toDouble(),
          longitude: (primary['longitude'] as num?)?.toDouble(),
          transportMode: RegistrationCodec.transport(
            primary['transport']?.toString(),
          ),
          maxCommuteMinutes: primary['minutes'] is int
              ? RegistrationCodec.commuteMinutesFor(primary['minutes'] as int)
              : null,
        );
        wrote = true;
      }
      return wrote;
    } on Object catch (error) {
      debugPrint('account_offices: $error');
      return false;
    }
  }

  /// The one writer for the person's office or college place
  /// (save_my_office). Null leaves a value as it is; an empty
  /// [organisationName] clears the name. A new place without coordinates
  /// drops the old ones on the server. Errors are raised.
  static Future<Map<String, dynamic>?> saveMyOffice({
    String? area,
    String? placeId,
    double? latitude,
    double? longitude,
    String? organisationName,
    String? transportMode,
    int? maxCommuteMinutes,
    bool? showOnProfile,
  }) async {
    final client = _client;
    if (client == null || userId == null) {
      return null;
    }
    final hasPoint = latitude != null && longitude != null;
    final raw = await client.rpc<dynamic>(
      'save_my_office',
      params: {
        'p_area': area,
        'p_place_id': hasPoint ? placeId : null,
        'p_latitude': hasPoint ? latitude : null,
        'p_longitude': hasPoint ? longitude : null,
        'p_organisation_name': organisationName,
        'p_transport_mode': transportMode,
        'p_max_commute_minutes': maxCommuteMinutes,
        'p_show_on_profile': showOnProfile,
      },
    );
    return raw is Map ? Map<String, dynamic>.from(raw) : null;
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
          .eq('user_id', id);
      final parsed = [
        for (final row in rows) _officeRow(Map<String, dynamic>.from(row)),
      ];
      if (parsed.isNotEmpty) {
        return parsed;
      }
    } on Object catch (error) {
      debugPrint('account_offices: $error');
    }
    final account = await myAccount();
    final primary = account?['primary_office'];
    if (primary is Map) {
      return [_officeRow(Map<String, dynamic>.from(primary))];
    }
    return const [];
  }

  static Map<String, dynamic> _officeRow(Map<String, dynamic> row) {
    final area = row['area']?.toString().trim() ?? '';
    final label = row['label']?.toString().trim() ?? '';
    final place = area.length >= 2 ? area : label;
    return {
      ...row,
      'label': place,
      'primary': row['is_primary'] == true || row['primary'] == true,
      'transport': row['transport'] ?? row['transport_mode'],
    };
  }

  /// Factors the database accepts per side (check constraints mp_flat_factors,
  /// mp_mate_factors on match_preferences). The tenant row ranks the home
  /// factors flat_fit reads; the flatmate row ranks the factors flatmate_fit
  /// reads. A key outside its side's list makes the whole save fail.
  static const _flatSideFactors = {
    'budget',
    'location',
    'commute',
    'move_in',
    'property_type',
    'bhk',
    'furnishing',
    'food',
    'pets',
    'household',
    'amenities',
    'verified',
  };
  static const _mateSideFactors = {
    'budget',
    'location',
    'move_in',
    'flatmate_gender',
    'age',
    'food',
    'smoking',
    'drinking',
    'pets',
    'sleep',
    'guests',
    'cleanliness',
    'work_style',
    'cooking',
    'language',
  };

  /// Splits the Priorities screen keys into the tenant (home) row and the
  /// flatmate row. Gender is a flatmate factor. "Lifestyle" is the row the
  /// screen describes as smoking, drinking, food, cooking and cleaning, so it
  /// ranks those flatmate factors. Occupancy and bathroom have no engine
  /// factor and are not saved here.
  static ({List<String> flat, List<String> mate}) splitTenantMatchFactors(
    Iterable<Object?> raw,
  ) {
    final flat = <String>[];
    final mate = <String>[];
    void add(List<String> into, Set<String> allowed, String key) {
      if (allowed.contains(key) && !into.contains(key)) {
        into.add(key);
      }
    }

    for (final item in raw) {
      final key = item?.toString().trim().toLowerCase().replaceAll(' ', '_');
      switch (key) {
        case null:
        case '':
          break;
        case 'gender' || 'gender_age' || 'flatmate_gender':
          add(mate, _mateSideFactors, 'flatmate_gender');
        case 'lifestyle':
          for (final part in const [
            'smoking',
            'drinking',
            'food',
            'cooking',
            'cleanliness',
          ]) {
            add(mate, _mateSideFactors, part);
          }
        default:
          add(flat, _flatSideFactors, key);
      }
    }
    return (flat: flat, mate: mate);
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
    if (storedSide == 'tenant') {
      final r = splitTenantMatchFactors(ranked);
      final m = splitTenantMatchFactors(mustHave);
      final f = splitTenantMatchFactors(flexible);
      final rows = <Map<String, Object?>>[];
      for (final entry in [
        ('tenant', r.flat, m.flat, f.flat),
        ('flatmate', r.mate, m.mate, f.mate),
      ]) {
        final (name, rank, must, flex) = entry;
        if (rank.isEmpty && must.isEmpty) {
          continue;
        }
        rows.add({
          'user_id': id,
          'side': name,
          'ranked': rank,
          'must_have': must,
          'flexible': [
            for (final key in flex)
              if (!must.contains(key)) key,
          ],
        });
      }
      if (rows.isEmpty) {
        return;
      }
      await client.from('match_preferences').upsert(rows);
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
    await client.from('match_preferences').upsert({
      'user_id': id,
      'side': storedSide,
      'ranked': rankedKeys,
      'must_have': must,
      'flexible': flex,
    });
  }

  static Future<Map<String, dynamic>?> loadMatch(String side) async {
    final id = userId;
    final client = _client;
    if (id == null || client == null) {
      return null;
    }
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
  }

  static Future<Map<String, dynamic>?> ownContacts() async {
    final id = userId;
    final client = _client;
    if (id == null || client == null) {
      return null;
    }
    try {
      final row = await client
          .from('account_contacts')
          .select()
          .eq('user_id', id)
          .maybeSingle();
      if (row == null) {
        return null;
      }
      return Map<String, dynamic>.from(row);
    } on Object catch (error) {
      debugPrint('account_contacts: $error');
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
    } on Object catch (error) {
      debugPrint('account_identity: $error');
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
    } on Object catch (error) {
      debugPrint('role_tenant: $error');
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
    } on Object catch (error) {
      debugPrint('identity_checks: $error');
      return null;
    }
  }

  static Future<void> mirrorOwner({
    String? ownerType,
    String? relation,
    String? propertiesCount,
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
    final row = <String, Object?>{'user_id': id};
    const types = {'individual', 'joint_owners', 'company', 'builder'};
    if (ownerType != null && types.contains(ownerType)) {
      row['owner_type'] = ownerType;
    }
    const relations = {
      'self_owned',
      'family_owned',
      'power_of_attorney',
      'caretaker',
    };
    if (relation != null && relations.contains(relation)) {
      row['relation_to_property'] = relation;
    }
    const counts = {'1', '2_to_5', '6_to_20', 'over_20'};
    if (propertiesCount != null && counts.contains(propertiesCount)) {
      row['properties_count'] = propertiesCount;
    }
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
    final reply = switch (responseTime) {
      'Replies within 2 hours' => 'within_2_hours',
      'Replies within 24 hours' => 'within_24_hours',
      'Replies within 2 days' => 'within_2_days',
      _ => responseTime,
    };
    if (reply == 'within_2_hours' ||
        reply == 'within_24_hours' ||
        reply == 'within_2_days') {
      row['response_time'] = reply;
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
    const tenantLabels = {
      'Working professional': 'working_professionals',
      'Student': 'students',
      'Any': 'any',
    };
    final picked = [
      for (final item in preferredTenants)
        if (tenants.contains(tenantLabels[item] ?? item))
          tenantLabels[item] ?? item,
    ];
    if (picked.isNotEmpty) {
      row['preferred_tenant_types'] = picked;
    }
    if (row.length == 1) {
      return;
    }
    try {
      await startRole('owner');
      await client.from('role_owner').upsert(row);
    } on Object catch (error) {
      debugPrint('role_owner: $error');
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
    String? brokerType,
    bool strict = false,
    String? officeAddress,
    List<String> deals = const [],
    String? commissionModel,
    num? commissionValue,
    String? chargedTo,
    bool? reraRegistered,
    String? reraState,
    String? reraValidTill,
  }) async {
    final id = userId;
    final client = _client;
    if (id == null || client == null) {
      return;
    }
    final agency = agencyName?.trim() ?? '';
    final row = <String, Object?>{'user_id': id};
    if (brokerType == 'individual' || brokerType == 'agency') {
      row['broker_type'] = brokerType;
    }
    if (agency.isNotEmpty && agency.length <= 120) {
      row['agency_name'] = agency;
    }
    final address = officeAddress?.trim() ?? '';
    if (address.isNotEmpty && address.length <= 300) {
      row['office_address'] = address;
    }
    final rera = reraNumber?.trim() ?? '';
    if (RegExp(r'^[A-Za-z0-9/-]{5,40}$').hasMatch(rera)) {
      row['rera_number'] = rera;
    }
    if (reraRegistered != null) {
      row['rera_registered'] = reraRegistered;
    }
    const states = {
      'maharashtra',
      'karnataka',
      'gujarat',
      'telangana',
      'tamil_nadu',
      'delhi',
      'haryana',
      'uttar_pradesh',
      'west_bengal',
      'other',
    };
    if (reraState != null && states.contains(reraState)) {
      row['rera_state'] = reraState;
    }
    final till = DateTime.tryParse(reraValidTill ?? '');
    if (till != null) {
      final month = till.month.toString().padLeft(2, '0');
      final day = till.day.toString().padLeft(2, '0');
      row['rera_valid_till'] = '${till.year}-$month-$day';
    }
    const dealCodes = {
      'residential_rent',
      'pg',
      'flatmates',
      'commercial_rent',
      'resale',
      'new_projects',
    };
    final pickedDeals = [
      for (final item in deals)
        if (dealCodes.contains(item)) item,
    ];
    if (pickedDeals.isNotEmpty) {
      row['deals_in'] = pickedDeals;
    }
    const fees = {
      'no_fee',
      'fixed_amount',
      'percent_of_rent',
      'days_of_rent',
      'one_month_rent',
    };
    if (commissionModel != null && fees.contains(commissionModel)) {
      row['commission_model'] = commissionModel;
    }
    if (commissionValue != null && commissionValue >= 0) {
      row['commission_value'] = commissionValue;
    }
    if (chargedTo == 'tenant' || chargedTo == 'owner' || chargedTo == 'both') {
      row['commission_charged_to'] = chargedTo;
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
    if (row.length == 1) {
      return;
    }
    try {
      await startRole('broker');
      await client.from('role_broker').upsert(row);
      await mirrorIdentity(publicName: fullName);
      await mirrorContacts(mobile: phone);
    } on Object catch (error) {
      debugPrint('role_broker: $error');
      if (strict) {
        rethrow;
      }
      return;
    }
  }

  static Future<void> mirrorPg(Map<String, String> answers) async {
    final id = userId;
    final client = _client;
    if (id == null || client == null || answers.isEmpty) {
      return;
    }
    List<String> many(String key, Set<String> allowed) => [
      for (final item in (answers[key] ?? '').split(','))
        if (allowed.contains(item)) item,
    ];
    int? number(String key) => int.tryParse(answers[key] ?? '');
    final row = <String, Object?>{'user_id': id};
    const operators = {'individual', 'partnership', 'company'};
    final operator = answers['operator_type'];
    if (operator != null && operators.contains(operator)) {
      row['operator_type'] = operator;
    }
    final name = answers['business_name']?.trim() ?? '';
    if (name.length >= 2 && name.length <= 120) {
      row['business_name'] = name;
    }
    const holding = {'owned', 'leased', 'both'};
    final building = answers['property_holding'];
    if (building != null && holding.contains(building)) {
      row['property_holding'] = building;
    }
    final pgs = number('pg_count');
    if (pgs != null && pgs >= 1 && pgs <= 500) {
      row['pg_count'] = pgs;
    }
    final beds = number('total_beds');
    if (beds != null && beds >= 1) {
      row['total_beds'] = beds;
    }
    final city = answers['city']?.trim() ?? '';
    if (city.length >= 2) {
      row['operating_cities'] = [city];
    }
    final area = answers['area']?.trim() ?? '';
    if (area.length >= 2) {
      row['operating_localities'] = [area];
    }
    const fors = {'boys', 'girls', 'co_living'};
    final pgFor = answers['pg_for'];
    if (pgFor != null && fors.contains(pgFor)) {
      row['pg_for'] = pgFor;
    }
    final sharing = many('sharing_types', {
      'single',
      'double',
      'triple',
      'four_plus',
      'dormitory',
    });
    if (sharing.isNotEmpty) {
      row['sharing_types'] = sharing;
    }
    const meals = {'none', 'breakfast', 'two_meals', 'three_meals'};
    final meal = answers['meals_provided'];
    if (meal != null && meals.contains(meal)) {
      row['meals_provided'] = meal;
    }
    const mealTypes = {'veg', 'non_veg', 'both'};
    final mealType = answers['meal_type'];
    if (mealType != null && mealTypes.contains(mealType)) {
      row['meal_type'] = mealType;
    }
    final services = many('services', {
      'wifi',
      'housekeeping',
      'laundry',
      'power_backup',
      'ac',
      'hot_water',
      'cctv',
      'warden',
      'biometric_entry',
      'parking',
      'gym',
      'tv',
      'fridge',
      'ro_water',
    });
    if (services.isNotEmpty) {
      row['services'] = services;
    }
    const visitors = {'not_allowed', 'common_area_daytime', 'allowed'};
    final visit = answers['visitors_policy'];
    if (visit != null && visitors.contains(visit)) {
      row['visitors_policy'] = visit;
    }
    final notice = number('notice_period_days');
    if (notice != null && notice >= 0 && notice <= 90) {
      row['notice_period_days'] = notice;
    }
    final deposit = number('security_deposit_months');
    if (deposit != null && deposit >= 0 && deposit <= 6) {
      row['security_deposit_months'] = deposit;
    }
    if (answers['smoking_allowed'] == 'yes' ||
        answers['smoking_allowed'] == 'no') {
      row['smoking_allowed'] = answers['smoking_allowed'] == 'yes';
    }
    if (answers['drinking_allowed'] == 'yes' ||
        answers['drinking_allowed'] == 'no') {
      row['drinking_allowed'] = answers['drinking_allowed'] == 'yes';
    }
    const residents = {'students', 'working_professionals', 'both'};
    final suited = answers['preferred_residents'];
    if (suited != null && residents.contains(suited)) {
      row['preferred_residents'] = suited;
    }
    const replies = {'within_2_hours', 'within_24_hours', 'within_2_days'};
    final reply = answers['response_time'];
    if (reply != null && replies.contains(reply)) {
      row['response_time'] = reply;
    }
    if (row.length == 1) {
      return;
    }
    try {
      await startRole('pg_owner');
      await client.from('role_pg_owner').upsert(row);
    } on Object catch (error) {
      debugPrint('role_pg_owner: $error');
    }
  }

  static Future<void> mirrorRoleDocument({
    required String role,
    required String docType,
    required String storagePath,
    bool strict = false,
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
    } on Object catch (error) {
      debugPrint('role_documents: $error');
      if (strict) {
        rethrow;
      }
      return;
    }
  }

  /// Whether this account may publish without ID and ownership uploads.
  static Future<Map<String, dynamic>> listingVerificationState() async {
    final client = _client;
    if (client == null || userId == null) {
      return const {
        'ok': false,
        'trial': false,
        'has_id': false,
        'has_ownership': false,
        'ready': false,
      };
    }
    try {
      final raw = await client.rpc<dynamic>('listing_verification_state');
      if (raw is Map) {
        return Map<String, dynamic>.from(raw);
      }
    } on Object catch (error) {
      debugPrint('listing_verification_state: $error');
    }
    return const {
      'ok': false,
      'trial': false,
      'has_id': false,
      'has_ownership': false,
      'ready': false,
    };
  }

  static Future<Map<String, dynamic>> saveListingVerificationDocs({
    String? idPath,
    String? ownershipPath,
  }) async {
    final client = _client;
    if (client == null || userId == null) {
      return listingVerificationState();
    }
    try {
      final raw = await client.rpc<dynamic>(
        'save_listing_verification_docs',
        params: {'p_id_path': idPath, 'p_ownership_path': ownershipPath},
      );
      if (raw is Map) {
        return Map<String, dynamic>.from(raw);
      }
    } on Object catch (error) {
      debugPrint('save_listing_verification_docs: $error');
    }
    return listingVerificationState();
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
    } on Object catch (error) {
      debugPrint('shared_home_housemates: $error');
      return;
    }
  }

  /// Saves the tenant's own yes or no to "find me as a flatmate". It writes
  /// that one flag only. What the tenant is looking for stays exactly as they
  /// answered it, because the finder lists every opted-in tenant.
  /// Saves "About me" on the person's own role row: `role_tenant.about_me`
  /// for a tenant, `role_owner.bio` for an owner. Returns null when saved,
  /// else a sentence to show.
  static Future<String?> saveAbout(String role, String text) async {
    final id = userId;
    final client = _client;
    if (id == null || client == null) {
      return 'Sign in to save About me.';
    }
    final (table, column) = role == 'owner'
        ? ('role_owner', 'bio')
        : ('role_tenant', 'about_me');
    try {
      await client
          .from(table)
          .update({column: text.isEmpty ? null : text})
          .eq('user_id', id);
      return null;
    } on Object catch (error) {
      final lower = error.toString().toLowerCase();
      if (lower.contains('contact')) {
        return 'Remove phone numbers, emails and links, then save.';
      }
      debugPrint('saveAbout: $error');
      return 'About me did not save. Try again.';
    }
  }

  static Future<void> setRoommateSeeker(bool posted) async {
    final id = userId;
    final client = _client;
    if (id == null || client == null) {
      return;
    }
    try {
      await startRole('tenant');
      await client.from('role_tenant').upsert({
        'user_id': id,
        'discoverable_as_flatmate': posted,
      });
    } on Object catch (error) {
      debugPrint('role_tenant: $error');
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
    } on Object catch (error) {
      debugPrint('roommate_card: $error');
      return const [];
    }
  }

  /// Keeps [list_roommate_seekers] order and membership.
  ///
  /// A card only fills a blank field. People who are only on `roommate_card`
  /// (the viewer, blocked users, or anyone outside the filters) are not added.
  static List<Map<String, dynamic>> mergeSeekerRows(
    List<Map<String, dynamic>> legacy,
    List<Map<String, dynamic>> cards,
  ) {
    final byId = <String, Map<String, dynamic>>{};
    for (final card in cards) {
      final id = card['user_id']?.toString() ?? '';
      if (id.isNotEmpty) {
        byId[id] = card;
      }
    }
    return [
      for (final row in legacy)
        _cardRow(row, byId[row['user_id']?.toString() ?? '']),
    ];
  }

  static Map<String, dynamic> _cardRow(
    Map<String, dynamic> listed,
    Map<String, dynamic>? card,
  ) {
    final row = Map<String, dynamic>.from(listed);
    if (card == null) {
      return row;
    }
    final lifestyle = card['lifestyle'] is Map
        ? Map<String, dynamic>.from(card['lifestyle'] as Map)
        : const <String, dynamic>{};
    void fill(String key, Object? value) {
      if (!_blank(row[key]) || _blank(value)) {
        return;
      }
      row[key] = value;
    }

    fill('display_name', card['public_name']);
    fill('photo_url', card['avatar_path']);
    fill('age', card['age']);
    fill('public_bio', card['about']);
    fill('about', card['about']);
    fill('city', card['city']);
    fill('localities', card['localities']);
    fill('budget_min_inr', card['budget_min_inr']);
    fill('budget_max_inr', card['budget_max_inr']);
    fill('move_in_date', card['move_in_date']);
    fill('gender', RegistrationCodec.seekerGender(card['gender']?.toString()));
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
    if (_blank(row['verified']) && card['id_verified'] == true) {
      row['verified'] = true;
    }
    return row;
  }

  static bool _blank(Object? value) {
    if (value == null) {
      return true;
    }
    if (value is String) {
      return value.trim().isEmpty;
    }
    if (value is List) {
      return value.isEmpty;
    }
    return false;
  }

  static Future<Map<String, dynamic>?> ownProfileDetails() async {
    final id = userId;
    final client = _client;
    if (id == null || client == null) {
      return null;
    }
    try {
      final row = await client
          .from('profile_details')
          .select(
            'smoking, drinking, food, cooking, pets, city, '
            'budget_min_inr, budget_max_inr, localities, looking_for, '
            'move_in_label, tags',
          )
          .eq('user_id', id)
          .maybeSingle();
      if (row == null) {
        return null;
      }
      return Map<String, dynamic>.from(row);
    } on Object catch (error) {
      debugPrint('profile_details: $error');
      return null;
    }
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
    } on Object catch (error) {
      debugPrint('role_tenant_lifestyle: $error');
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
    } on Object catch (error) {
      debugPrint('roommate_card: $error');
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
    } on Object catch (error) {
      debugPrint('member_profile: $error');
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
      try {
        await client.from('profiles').upsert({
          'user_id': id,
          'display_name': public,
        });
      } on Object catch (error) {
        debugPrint('profiles.display_name: $error');
      }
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
    final existing = await ownTenant();
    final already = existing?['discoverable_as_flatmate'];
    final keepListed = already == false
        ? false
        : draft.tags.contains(roommateGoalTag) || already == true;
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
    if (keepListed) {
      final looking = RegistrationCodec.lookingForAll(draft.lookingFor);
      if (!looking.contains('flatmate')) {
        looking.add('flatmate');
      }
      // "Let other seekers find me" only applies once looking_for includes
      // a flatmate, so looking_for is saved first.
      extra['looking_for'] = looking;
      extra['discoverable_as_flatmate'] = true;
    }
    final sizes = answeredBhk(draft.tags);
    if (sizes.isNotEmpty) {
      extra['bhk_preference'] = sizes;
    }
    final moveIn = draft.moveInLabel.trim();
    final flex = answeredFlexibility(draft.tags) ?? moveInFlexibility(moveIn);
    if (flex != null) {
      extra['move_in_flexibility'] = flex;
    }
    final moveDay = homiziDayIso(moveIn);
    if (moveDay != null) {
      extra['move_in_date'] = moveDay;
    }
    final stay = answeredStay(draft.tags);
    if (stay != null) {
      extra['stay_duration'] = stay;
    }
    final household = answeredHousehold(draft.tags);
    if (household != null) {
      extra['household_type'] = household;
    }
    final people = answeredOccupants(draft.tags);
    if (household == 'friends_group' && people != null) {
      extra['occupants_count'] = people;
    }
    extra.remove('user_id');
    if (extra.isNotEmpty) {
      await saveAskedAnswers(role: 'tenant', fields: extra);
    }
  }

  static Future<void> _owner(ProfileCreateDraft draft) async {
    final tenants = [
      for (final tag in draft.tags)
        if (tag.startsWith('owner_tenant:'))
          tag.substring('owner_tenant:'.length),
    ];
    await mirrorOwner(
      ownerType: profileTagged(draft.tags, 'owner_type'),
      relation: profileTagged(draft.tags, 'owner_rel'),
      propertiesCount: profileTagged(draft.tags, 'owner_count'),
      responseTime: profileTagged(draft.tags, 'owner_reply'),
      preferredTenants: tenants,
      bio: draft.about,
    );
    final proof = profileTagged(draft.tags, 'owner_doc');
    if (proof != null && proof.contains('/')) {
      await mirrorRoleDocument(
        role: 'owner',
        docType: 'ownership_proof',
        storagePath: proof,
      );
    }
  }

  static Future<void> _broker(ProfileCreateDraft draft) async {
    List<String> codes(String prefix) => [
      for (final tag in draft.tags)
        if (tag.startsWith('$prefix:')) tag.substring(prefix.length + 1),
    ];

    final years = int.tryParse(profileTagged(draft.tags, 'broker_years') ?? '');
    final amount = num.tryParse(
      profileTagged(draft.tags, 'broker_amount') ?? '',
    );
    final rera = profileTagged(draft.tags, 'broker_rera');
    await mirrorBroker(
      brokerType: profileTagged(draft.tags, 'broker_type'),
      agencyName: profileTagged(draft.tags, 'broker_agency'),
      officeAddress: profileTagged(draft.tags, 'broker_address'),
      years: years,
      cities: codes('broker_city'),
      localities: codes('broker_area'),
      deals: codes('broker_deal'),
      commissionModel: profileTagged(draft.tags, 'broker_fee'),
      commissionValue: amount,
      chargedTo: profileTagged(draft.tags, 'broker_payer'),
      reraRegistered: rera == null ? null : rera == 'yes',
      reraNumber: profileTagged(draft.tags, 'broker_rera_no'),
      reraState: profileTagged(draft.tags, 'broker_rera_state'),
      reraValidTill: profileTagged(draft.tags, 'broker_rera_till'),
      fullName: profilePublicName(draft),
    );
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

/// Allowed `bhk_preference` codes. The catalog has no `any`.
const bhkCodes = <String>['1rk', '1bhk', '2bhk', '3bhk', '4bhk_plus'];

/// Allowed `stay_duration` codes. There is no "not sure" code.
const stayDurationCodes = <String>[
  'under_6_months',
  '6_to_11_months',
  '1_to_2_years',
  'over_2_years',
];

/// Sizes the person tapped. `bhk:any` means they chose every allowed size.
/// Nothing is returned when they have not answered.
List<String> answeredBhk(Iterable<String> tags) {
  final picked = <String>[];
  var any = false;
  for (final tag in tags) {
    if (!tag.startsWith('bhk:')) {
      continue;
    }
    final code = tag.substring(4);
    if (code == 'any') {
      any = true;
    } else if (bhkCodes.contains(code) && !picked.contains(code)) {
      picked.add(code);
    }
  }
  if (any) {
    return bhkCodes;
  }
  return [
    for (final code in bhkCodes)
      if (picked.contains(code)) code,
  ];
}

/// A phrase such as "2 BHK" mapped to a catalog code. An unmatched phrase
/// is not a size, and an empty list is not filled in.
List<String> bhkPreference(Iterable<String> raw) {
  final found = <String>[];
  void add(String code) {
    if (!found.contains(code)) {
      found.add(code);
    }
  }

  for (final item in raw) {
    final key = item.toLowerCase().replaceAll(RegExp(r'[^a-z0-9]'), '');
    if (key.contains('4bhk') || key.contains('4plus') || key == '5bhk') {
      add('4bhk_plus');
    } else if (key.contains('3bhk')) {
      add('3bhk');
    } else if (key.contains('2bhk')) {
      add('2bhk');
    } else if (key.contains('1bhk')) {
      add('1bhk');
    } else if (key.contains('1rk') || key.contains('studio')) {
      add('1rk');
    }
  }
  return found;
}

String? answeredStay(Iterable<String> tags) {
  final code = profileTagged(tags.toList(), 'stay');
  if (code != null && stayDurationCodes.contains(code)) {
    return code;
  }
  return null;
}

String? answeredFlexibility(Iterable<String> tags) {
  final code = profileTagged(tags.toList(), 'flex');
  if (code == 'exact_date' || code == 'flexible') {
    return code;
  }
  return null;
}

String? answeredHousehold(Iterable<String> tags) {
  final code = profileTagged(tags.toList(), 'household');
  if (code == 'single' || code == 'friends_group') {
    return code;
  }
  return null;
}

int? answeredOccupants(Iterable<String> tags) {
  final raw = profileTagged(tags.toList(), 'occupants');
  final count = int.tryParse(raw ?? '');
  if (count == null || count < 2 || count > 20) {
    return null;
  }
  return count;
}

/// How long they will stay, only when a tag or a stated length maps to a
/// catalog code. An unanswered draft returns null.
String? stayDurationFor(ProfileCreateDraft draft) {
  final picked = answeredStay(draft.tags);
  if (picked != null) {
    return picked;
  }
  for (final answer in [...draft.tags, ...draft.lookingFor]) {
    final code = stayDurationOrNull(answer);
    if (code != null) {
      return code;
    }
  }
  return null;
}

String? stayDurationOrNull(Object? answer) {
  if (answer is int) {
    return _monthsToStay(answer);
  }
  final text = answer?.toString().trim().toLowerCase() ?? '';
  if (text.isEmpty) {
    return null;
  }
  final folded = text
      .replaceAll(RegExp(r'[^a-z0-9]+'), '_')
      .replaceAll(RegExp(r'^_|_$'), '');
  const codes = {
    'under_6_months',
    '6_to_11_months',
    '1_to_2_years',
    'over_2_years',
  };
  if (codes.contains(folded)) {
    return folded;
  }
  if (text.contains('over') && text.contains('year')) {
    return 'over_2_years';
  }
  if (text.contains('under') && text.contains('6')) {
    return 'under_6_months';
  }
  final years = RegExp(r'(\d+)\s*years?').firstMatch(text);
  if (years != null) {
    final count = int.tryParse(years.group(1)!);
    if (count == null) {
      return null;
    }
    if (count > 2) {
      return 'over_2_years';
    }
    return '1_to_2_years';
  }
  final months = RegExp(r'(\d+)\s*months?').firstMatch(text);
  if (months == null) {
    return null;
  }
  final count = int.tryParse(months.group(1)!);
  if (count == null) {
    return null;
  }
  return _monthsToStay(count);
}

String _monthsToStay(int months) {
  if (months < 6) {
    return 'under_6_months';
  }
  if (months <= 11) {
    return '6_to_11_months';
  }
  if (months <= 24) {
    return '1_to_2_years';
  }
  return 'over_2_years';
}

/// True when the signup budget step has every answer `submit_role_registration`
/// requires. A typed move-in date counts as exact; otherwise they pick.
bool registrationBudgetReady(ProfileCreateDraft draft) {
  if (answeredBhk(draft.tags).isEmpty ||
      (engineShowsDetail(EngineDetail.stayDuration) &&
          answeredStay(draft.tags) == null)) {
    return false;
  }
  final household = answeredHousehold(draft.tags);
  if (household == null) {
    return false;
  }
  if (engineShowsDetail(EngineDetail.occupantsCount) &&
      household == 'friends_group' &&
      answeredOccupants(draft.tags) == null) {
    return false;
  }
  return (answeredFlexibility(draft.tags) ??
          moveInFlexibility(draft.moveInLabel)) !=
      null;
}

/// A calendar day the person typed is `exact_date`. Anything else is not
/// an answer, so the wizard asks exact versus flexible.
String? moveInFlexibility(String moveInLabel) {
  if (homiziDayIso(moveInLabel) != null) {
    return 'exact_date';
  }
  return null;
}

/// Copies answers already stored on `role_tenant` onto the draft so the
/// wizard does not ask them again.
ProfileCreateDraft withSavedTenantAnswers(
  ProfileCreateDraft draft,
  Map<String, dynamic>? tenant,
) {
  if (tenant == null) {
    return draft;
  }
  var tags = draft.tags;
  if (answeredBhk(tags).isEmpty) {
    final sizes = tenant['bhk_preference'];
    final codes = <String>[
      for (final item in sizes is List ? sizes : const [])
        if (bhkCodes.contains(item.toString())) item.toString(),
    ];
    if (codes.toSet().containsAll(bhkCodes)) {
      tags = [...tags, 'bhk:any'];
    } else {
      tags = [...tags, for (final code in codes) 'bhk:$code'];
    }
  }
  if (answeredStay(tags) == null) {
    final stay = tenant['stay_duration']?.toString();
    if (stay != null && stayDurationCodes.contains(stay)) {
      tags = [...tags, 'stay:$stay'];
    }
  }
  if (answeredFlexibility(tags) == null) {
    final flex = tenant['move_in_flexibility']?.toString();
    if (flex == 'exact_date' || flex == 'flexible') {
      tags = [...tags, 'flex:$flex'];
    }
  }
  if (answeredHousehold(tags) == null) {
    final household = tenant['household_type']?.toString();
    if (household == 'single' || household == 'friends_group') {
      tags = [...tags, 'household:$household'];
    }
  }
  if (answeredOccupants(tags) == null) {
    final count = tenant['occupants_count'];
    final people = count is int ? count : int.tryParse('${count ?? ''}');
    if (people != null && people >= 2 && people <= 20) {
      tags = [...tags, 'occupants:$people'];
    }
  }
  if (identical(tags, draft.tags)) {
    return draft;
  }
  return draft.copyWith(tags: tags);
}

/// Labels from `registration_fields` and `registration_documents`.
/// Items the profile wizard can ask for.
///
/// Aadhaar, the selfie, their consent, and a verified mobile are finished on
/// the Verify page and in staff review. Listing them after registration
/// opened a step that had nothing to answer.
List<String> registrationAnswerableMissing(List<String> missing) {
  const later = {'kyc', 'selfie', 'consent_kyc', 'mobile_verified'};
  return [
    for (final key in missing)
      if (!later.contains(key)) key,
  ];
}

String registrationMissingLabel(String key) {
  const labels = <String, String>{
    'relation_to_property': 'Your relation to the property',
    'properties_count': 'How many homes do you rent out?',
    'preferred_tenant_types': 'Preferred tenants',
    'owner_response_time': 'You usually reply',
    'owner_type': 'You own as',
    'owner_company_name': 'Company name',
    'owner_company_reg': 'Company registration no. (CIN)',
    'document:ownership_proof': 'Proof you own the home',
    'document:power_of_attorney': 'Power of attorney',
    'document:owner_authorization_letter':
        'Letter from the owner allowing you to rent it out',
    'document:company_registration': 'Company registration',
    'document:right_to_operate':
        'Building ownership proof or a lease that allows a PG',
    'document:lease_agreement': 'Lease that allows running a PG',
    'document:rera_certificate': 'RERA certificate',
    'broker_type': 'You work as',
    'agency_name': 'Agency name',
    'office_address': 'Office address',
    'years_experience': 'Years in real estate',
    'broker_cities': 'Cities you cover',
    'broker_localities': 'Areas you cover',
    'deals_in': 'You deal in',
    'commission_model': 'How you charge',
    'commission_value': 'Amount',
    'commission_charged_to': 'Fee is paid by',
    'rera_registered': 'Are you RERA registered?',
    'rera_number': 'RERA number',
    'rera_state': 'RERA state',
    'rera_valid_till': 'Valid till',
    'operator_type': 'You run the PG as',
    'pg_business_name': 'PG / brand name',
    'pg_legal_name': 'Registered business name',
    'property_holding': 'The building is',
    'pg_count': 'Number of PGs',
    'total_beds': 'Total beds across PGs',
    'pg_cities': 'Cities',
    'pg_localities': 'Areas',
    'pg_for': 'PG for',
    'sharing_types': 'Sharing offered',
    'meals_provided': 'Meals',
    'meal_type': 'Food served',
    'pg_services': 'Included services',
    'visitors_policy': 'Visitors',
    'notice_period_days': 'Notice period (days)',
    'security_deposit_months': 'Security deposit (months)',
    'pg_smoking_allowed': 'Smoking allowed',
    'pg_drinking_allowed': 'Drinking allowed',
    'preferred_residents': 'Best suited for',
    'pg_response_time': 'You usually reply',
    'mobile_verified': 'Verified mobile number',
  };
  return labels[key] ?? key.replaceFirst('document:', '').replaceAll('_', ' ');
}

/// The field keys a get_registration_plan result asks, or null when there is
/// no plan to go by. The plan already leaves out questions that are not asked
/// for the role or do not apply to the saved answers.
Set<String>? askedFieldKeys(Map<String, dynamic>? plan) {
  final steps = plan?['steps'];
  if (steps is! List) {
    return null;
  }
  final keys = <String>{};
  for (final step in steps) {
    final fields = step is Map ? step['fields'] : null;
    if (fields is! List) {
      continue;
    }
    for (final field in fields) {
      final key = field is Map ? field['key'] : null;
      if (key is String && key.isNotEmpty) {
        keys.add(key);
      }
    }
  }
  return keys.isEmpty ? null : keys;
}
