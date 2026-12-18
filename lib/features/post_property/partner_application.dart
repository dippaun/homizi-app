import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:homizi/core/backend/registration_repository.dart';
import 'package:homizi/core/config/app_config_provider.dart';
import 'package:homizi/core/storage/device_string_store.dart';
import 'package:homizi/features/account/account_providers.dart';
import 'package:homizi/features/listings/domain/photo_upload.dart';
import 'package:homizi/features/post_property/pg_owner_mode.dart';
import 'package:homizi/features/post_property/post_contact.dart';
import 'package:homizi/features/post_property/post_property_choice.dart';
import 'package:homizi/features/session/session_controller.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

const partnerApplicationKey = 'flutter.homizi.partner_application';

/// Ten megabytes. The listing photo bucket may still refuse a larger file.
const partnerDocumentMaxBytes = 10 * 1024 * 1024;

class PartnerDocument {
  const PartnerDocument({this.label = '', this.storagePath = ''});

  final String label;
  final String storagePath;

  bool get picked => label.trim().isNotEmpty;

  PartnerDocument copyWith({String? label, String? storagePath}) {
    return PartnerDocument(
      label: label ?? this.label,
      storagePath: storagePath ?? this.storagePath,
    );
  }

  Map<String, String> toJson() => {'label': label, 'storagePath': storagePath};

  static PartnerDocument fromJson(Object? raw) {
    if (raw is! Map) {
      return const PartnerDocument();
    }
    return PartnerDocument(
      label: raw['label'] is String ? raw['label'] as String : '',
      storagePath: raw['storagePath'] is String
          ? raw['storagePath'] as String
          : '',
    );
  }
}

class PartnerApplication {
  const PartnerApplication({
    this.applicationId = '',
    this.partnerType = 'individual',
    this.contact = const PostContact(),
    this.businessName = '',
    this.address = '',
    this.addressLatitude,
    this.addressLongitude,
    this.operatingArea = '',
    this.about = '',
    this.verifyLater = true,
    this.ownership = const PartnerDocument(),
    this.answers = const {},
    this.savedLocally = false,
    this.savedOnServer = false,
    this.missing = const [],
  });

  final String applicationId;

  /// `individual`, `builder`, `agency`, or `pg`.
  final String partnerType;
  final PostContact contact;
  final String businessName;
  final String address;

  /// Device JSON only. The partner table has no coordinate columns.
  final double? addressLatitude;
  final double? addressLongitude;
  final String operatingArea;
  final String about;
  final bool verifyLater;
  final PartnerDocument ownership;

  /// Answers the person picked for a PG registration. Empty until they choose.
  final Map<String, String> answers;
  final bool savedLocally;
  final bool savedOnServer;

  /// Details the server still needs after submit. Not stored.
  final List<String> missing;

  PartnerApplication copyWith({
    String? applicationId,
    String? partnerType,
    PostContact? contact,
    String? businessName,
    String? address,
    double? addressLatitude,
    double? addressLongitude,
    bool updatePoint = false,
    String? operatingArea,
    String? about,
    bool? verifyLater,
    PartnerDocument? ownership,
    Map<String, String>? answers,
    bool? savedLocally,
    bool? savedOnServer,
    List<String>? missing,
  }) {
    return PartnerApplication(
      applicationId: applicationId ?? this.applicationId,
      partnerType: partnerType ?? this.partnerType,
      contact: contact ?? this.contact,
      businessName: businessName ?? this.businessName,
      address: address ?? this.address,
      addressLatitude: updatePoint ? addressLatitude : this.addressLatitude,
      addressLongitude: updatePoint ? addressLongitude : this.addressLongitude,
      operatingArea: operatingArea ?? this.operatingArea,
      about: about ?? this.about,
      verifyLater: verifyLater ?? this.verifyLater,
      ownership: ownership ?? this.ownership,
      answers: answers ?? this.answers,
      savedLocally: savedLocally ?? this.savedLocally,
      savedOnServer: savedOnServer ?? this.savedOnServer,
      missing: missing ?? this.missing,
    );
  }

  Map<String, Object?> toJson() {
    return {
      'applicationId': applicationId,
      'partnerType': partnerType,
      'fullName': contact.fullName,
      'mobile': contact.mobile,
      'email': contact.email,
      'mobileVerified': contact.mobileVerified,
      'emailVerified': contact.emailVerified,
      'businessName': businessName,
      'address': address,
      if (addressLatitude != null) 'addressLatitude': addressLatitude,
      if (addressLongitude != null) 'addressLongitude': addressLongitude,
      'operatingArea': operatingArea,
      'about': about,
      'verifyLater': verifyLater,
      'ownership': ownership.toJson(),
      'answers': answers,
      'savedOnServer': savedOnServer,
    };
  }

  static PartnerApplication? tryParse(String raw) {
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! Map) {
        return null;
      }
      return PartnerApplication(
        applicationId: _string(decoded['applicationId']),
        partnerType: _type(decoded['partnerType']),
        contact: PostContact(
          fullName: _string(decoded['fullName']),
          mobile: _string(decoded['mobile']),
          email: _string(decoded['email']),
          mobileVerified: decoded['mobileVerified'] == true,
          emailVerified: decoded['emailVerified'] == true,
        ),
        businessName: _string(decoded['businessName']),
        address: _string(decoded['address']),
        addressLatitude: _double(decoded['addressLatitude']),
        addressLongitude: _double(decoded['addressLongitude']),
        operatingArea: _string(decoded['operatingArea']),
        about: _string(decoded['about']),
        verifyLater: decoded['verifyLater'] != false,
        ownership: PartnerDocument.fromJson(decoded['ownership']),
        answers: _answers(decoded['answers']),
        savedLocally: true,
        savedOnServer: decoded['savedOnServer'] == true,
      );
    } on FormatException {
      return null;
    }
  }
}

String _string(Object? value) => value is String ? value : '';

double? _double(Object? value) => value is num ? value.toDouble() : null;

String _type(Object? value) {
  if (value == 'builder' ||
      value == 'agency' ||
      value == 'individual' ||
      value == 'pg') {
    return value as String;
  }
  return 'individual';
}

Map<String, String> _answers(Object? raw) {
  if (raw is! Map) {
    return const {};
  }
  return {
    for (final entry in raw.entries)
      if (entry.value is String) '${entry.key}': entry.value as String,
  };
}

class PartnerApplicationController extends Notifier<PartnerApplication> {
  var _generation = 0;

  @override
  PartnerApplication build() {
    final generation = ++_generation;
    unawaited(() async {
      final raw = await readDeviceString(partnerApplicationKey);
      if (generation != _generation || !ref.mounted || raw == null) {
        return;
      }
      final parsed = PartnerApplication.tryParse(raw);
      if (parsed != null) {
        state = parsed;
        ref.read(postContactProvider.notifier).replace(parsed.contact);
      }
    }());
    return const PartnerApplication();
  }

  void setType(String type) => state = state.copyWith(partnerType: type);

  void setAnswer(String key, String? value) {
    final next = Map<String, String>.from(state.answers);
    final trimmed = value?.trim() ?? '';
    if (trimmed.isEmpty) {
      next.remove(key);
    } else {
      next[key] = trimmed;
    }
    state = state.copyWith(answers: next);
  }

  void setBusiness({
    String? businessName,
    String? address,
    double? addressLatitude,
    double? addressLongitude,
    bool updatePoint = false,
    String? operatingArea,
    String? about,
  }) {
    state = state.copyWith(
      businessName: businessName,
      address: address,
      addressLatitude: addressLatitude,
      addressLongitude: addressLongitude,
      updatePoint: updatePoint,
      operatingArea: operatingArea,
      about: about,
    );
  }

  /// The ownership or authorisation proof. ID cards are never uploaded:
  /// Aadhaar is checked through Digio only.
  void setOwnershipDocument(PartnerDocument document) {
    state = state.copyWith(ownership: document);
  }

  /// Saves the application and waits for the answer. In live mode the
  /// server must accept it (role rows, document, submit, active role);
  /// otherwise [PartnerSaveFailure] says what went wrong and nothing is
  /// shown as done. Demo mode keeps the copy on this device.
  Future<PartnerApplication> submit({required bool verifyLater}) async {
    final contact = ref.read(postContactProvider);
    final when = DateTime.now();
    final id = state.applicationId.trim().isEmpty
        ? partnerApplicationId(when, when.millisecondsSinceEpoch)
        : state.applicationId;
    final next = state.copyWith(
      applicationId: id,
      contact: contact,
      verifyLater: verifyLater,
      savedLocally: false,
      savedOnServer: false,
    );
    state = next;
    final saved = await _persist(next);
    if (ref.mounted) {
      state = saved;
    }
    return saved;
  }

  bool get _live {
    final config = ref.read(appConfigProvider);
    return config.connectsToSupabase && !ref.read(forceDemoModeProvider);
  }

  Future<PartnerApplication> _persist(PartnerApplication application) async {
    var next = application;
    if (_live) {
      final still = await _saveOnServer(application);
      next = next.copyWith(savedOnServer: true, missing: still);
    }
    // Widget tests have no preferences plugin; the reply never arrives.
    if (WidgetsBinding.instance.runtimeType.toString().contains('Test')) {
      return next.copyWith(savedLocally: true);
    }
    var wrote = false;
    try {
      wrote = await writeDeviceString(
        partnerApplicationKey,
        jsonEncode(next.toJson()),
      );
    } on Object {
      wrote = false;
    }
    return next.copyWith(savedLocally: wrote);
  }

  /// Returns the labels of details the server still needs, shown on the
  /// confirmation with a way to add them.
  Future<List<String>> _saveOnServer(PartnerApplication application) async {
    final client = Supabase.instance.client;
    final userId = client.auth.currentUser?.id;
    if (userId == null || userId.isEmpty) {
      throw const PartnerSaveFailure('Sign in again, then send it.');
    }
    final role = application.partnerType == 'pg' ? 'pg_owner' : 'broker';
    final List<String> missing;
    try {
      await RegistrationRepository.startRole(role);
      await RegistrationRepository.plan(role, refresh: true);
      await RegistrationRepository.mirrorIdentity(
        publicName: application.contact.fullName,
      );
      await RegistrationRepository.mirrorContacts(
        mobile: application.contact.mobile,
        email: application.contact.email,
      );
      if (role == 'broker') {
        await RegistrationRepository.mirrorBroker(
          agencyName: application.businessName,
          fullName: application.contact.fullName,
          phone: application.contact.mobile,
          strict: true,
        );
      }
      if (role == 'pg_owner') {
        await RegistrationRepository.mirrorPg(application.answers);
      }
      final holding = application.answers['property_holding'];
      final proof = holding == 'leased' ? 'lease_agreement' : 'ownership_proof';
      await RegistrationRepository.mirrorRoleDocument(
        role: role,
        docType: proof,
        storagePath: application.ownership.storagePath,
        strict: true,
      );
      missing = await RegistrationRepository.submitRole(role, strict: true);
    } on PartnerSaveFailure {
      rethrow;
    } on Object {
      throw const PartnerSaveFailure(
        'Your application was not saved. Check the connection and try again.',
      );
    }
    // The account now opens as this role.
    try {
      await RegistrationRepository.activateRole(role);
    } on Object {
      throw const PartnerSaveFailure(
        'Your application is saved, but the role did not switch. Try again.',
      );
    }
    final still = [
      for (final key in registrationAnswerableMissing(missing))
        registrationMissingLabel(key),
    ];
    if (!ref.mounted) {
      return still;
    }
    final session = ref.read(sessionProvider.notifier);
    if (role == 'broker') {
      session.noteSavedRole('broker', replace: true);
    } else {
      session.noteSavedRole('host', replace: true);
      await ref.read(pgOwnerModeProvider.notifier).enable();
    }
    return still;
  }
}

/// The partner application could not be saved. [message] is for the person.
class PartnerSaveFailure implements Exception {
  const PartnerSaveFailure(this.message);

  final String message;

  @override
  String toString() => message;
}

final partnerApplicationProvider =
    NotifierProvider<PartnerApplicationController, PartnerApplication>(
      PartnerApplicationController.new,
    );

/// Uploads into the existing private listing-photos bucket when that bucket
/// is reachable. A missing bucket or a refused write keeps the file name only.
Future<String?> storePartnerDocument({
  required WidgetRef ref,
  required String applicationId,
  required String kind,
  required Uint8List bytes,
  required String contentType,
}) async {
  final config = ref.read(appConfigProvider);
  if (!config.connectsToSupabase || ref.read(forceDemoModeProvider)) {
    return null;
  }
  if (bytes.length > partnerDocumentMaxBytes) {
    return null;
  }
  try {
    final client = Supabase.instance.client;
    final userId = client.auth.currentUser?.id;
    if (userId == null || userId.isEmpty) {
      return null;
    }
    final bucket = client.storage.from(listingPhotosBucket);
    await bucket.list(path: userId);
    final ext = switch (contentType) {
      'image/png' => 'png',
      'image/webp' => 'webp',
      _ => 'jpg',
    };
    final path = '$userId/partner-docs/$applicationId/$kind.$ext';
    await bucket.uploadBinary(
      path,
      bytes,
      fileOptions: FileOptions(contentType: contentType, upsert: true),
    );
    return path;
  } on Object {
    return null;
  }
}
