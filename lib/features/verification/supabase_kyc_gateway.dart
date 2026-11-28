import 'package:homizi/core/backend/registration_repository.dart';
import 'package:homizi/features/verification/domain/kyc_rules.dart';
import 'package:homizi/features/verification/kyc_gateway.dart';
import 'package:homizi/features/verification/kyc_launcher.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// Reads the start-kyc `refresh` answer. Returns null (keep the stored row)
/// unless the server sent back a verification record.
KycSnapshot? kycRefreshSnapshot(
  Object? raw,
  KycSnapshot Function(Map<String, dynamic> row) toSnapshot,
) {
  if (raw is! Map || raw['ok'] != true || raw['verification'] is! Map) {
    return null;
  }
  return toSnapshot(Map<String, dynamic>.from(raw['verification'] as Map));
}

/// True when start-kyc says the Digio secrets are not set yet.
bool kycNotConfigured(Object? raw) =>
    raw is Map &&
    (raw['reason'] == 'not_configured' ||
        raw['error'] == 'verification_unavailable');

class SupabaseKycGateway implements KycGateway {
  SupabaseKycGateway(this._client);

  final SupabaseClient _client;

  static const _columns =
      'verification_status, provider, provider_reference, document_kind, masked_last4, aadhaar_status, face_status, started_at';

  @override
  Future<bool> available() async {
    try {
      final response = await _client.functions.invoke(
        'start-kyc',
        body: {'action': 'status'},
      );
      final data = response.data;
      return data is Map && data['available'] == true;
    } catch (_) {
      // Not deployed, no secrets, offline: all mean "coming soon".
      return false;
    }
  }

  @override
  Future<KycSnapshot> current() async {
    try {
      final check = await RegistrationRepository.identityCheck();
      if (check != null) {
        return _fromIdentityCheck(check);
      }
      final row = await _client
          .from('identity_verifications')
          .select(_columns)
          .maybeSingle();
      if (row == null) {
        return KycSnapshot.notStarted;
      }
      final stored = _snapshot(Map<String, dynamic>.from(row));
      if (!stored.isPending || stored.providerReference == null) {
        return stored;
      }
      return await _refresh() ?? stored;
    } catch (_) {
      return KycSnapshot.notStarted;
    }
  }

  /// While a check is pending, asks start-kyc to read the result straight
  /// from Digio (server to server) so the screen can finish even before the
  /// webhook lands. Any error keeps the stored row. It cannot mark anyone
  /// verified from the app: the server only saves what Digio returns.
  Future<KycSnapshot?> _refresh() async {
    try {
      final response = await _client.functions.invoke(
        'start-kyc',
        body: {'action': 'refresh'},
      );
      return kycRefreshSnapshot(response.data, _snapshot);
    } catch (_) {
      return null;
    }
  }

  @override
  Future<KycSnapshot> giveConsent(KycDocumentKind kind) async {
    final raw = await _client.rpc<dynamic>(
      'record_kyc_consent',
      params: {'p_document_kind': kind.wire},
    );
    return _fromRpc(raw);
  }

  @override
  Future<KycSnapshot> start(KycDocumentKind kind, {String? returnUrl}) async {
    try {
      final response = await _client.functions.invoke(
        'start-kyc',
        body: {
          'document_kind': kind.wire,
          'return_url': returnUrl ?? kycReturnUrl(),
        },
      );
      return _fromStart(response.data);
    } on FunctionException catch (error) {
      return _fromStart(error.details);
    } catch (_) {
      return KycSnapshot.comingSoon;
    }
  }

  @override
  Future<KycSnapshot> deleteMine() async {
    final raw = await _client.rpc<dynamic>('delete_my_verification');
    if (raw is Map && raw['ok'] == true) {
      return KycSnapshot.notStarted;
    }
    throw const KycFailure('Verification data was not deleted.');
  }

  KycSnapshot _fromStart(Object? raw) {
    if (raw is! Map) {
      return KycSnapshot.comingSoon;
    }
    final body = Map<String, dynamic>.from(raw);
    if (kycNotConfigured(body)) {
      return KycSnapshot.comingSoon;
    }
    if (body['error'] == 'consent_required') {
      throw const KycFailure('Consent is required before verification.');
    }
    if (body['error'] == 'already_verified') {
      throw const KycFailure('You are already verified.');
    }
    if (body['error'] == 'digio_unavailable' ||
        body['error'] == 'start_failed') {
      throw const KycFailure(
        'Digio could not open the check just now. Please try again in a minute.',
      );
    }
    if (body['ok'] != true || body['verification'] is! Map) {
      return KycSnapshot.comingSoon;
    }
    final gateway = body['gateway_url'];
    return _snapshot(
      Map<String, dynamic>.from(body['verification'] as Map),
      gatewayUrl: gateway is String && gateway.startsWith('https://')
          ? gateway
          : null,
    );
  }

  KycSnapshot _fromRpc(Object? raw) {
    if (raw is! Map) {
      throw const KycFailure('The verification service did not answer.');
    }
    final body = Map<String, dynamic>.from(raw);
    if (body['ok'] != true || body['verification'] is! Map) {
      throw const KycFailure('Consent was not recorded.');
    }
    return _snapshot(Map<String, dynamic>.from(body['verification'] as Map));
  }

  KycSnapshot _fromIdentityCheck(Map<String, dynamic> row) {
    final status = row['status'] as String? ?? 'not_started';
    final state = switch (status) {
      'verified' => KycCheckState.verified,
      'pending' => KycCheckState.inProgress,
      'failed' => KycCheckState.failed,
      _ => KycCheckState.notStarted,
    };
    final last4 = row['id_last4'] as String?;
    return KycSnapshot(
      status: status,
      aadhaarStatus: state,
      faceStatus: state,
      documentKind: row['method'] as String?,
      providerReference: row['provider_ref'] as String?,
      maskedLast4: last4 == null ? null : maskedLast4OrNull(last4),
      message: _message(state, state, status),
    );
  }

  KycSnapshot _snapshot(Map<String, dynamic> row, {String? gatewayUrl}) {
    final status = row['verification_status'] as String? ?? 'not_started';
    final aadhaar = kycCheckStateFromWire(row['aadhaar_status'] as String?);
    final face = kycCheckStateFromWire(row['face_status'] as String?);
    final masked = row['masked_last4'] as String?;
    final reference = row['provider_reference'] as String?;
    final started = row['started_at'];
    return KycSnapshot(
      startedAt: started is String ? DateTime.tryParse(started) : null,
      status: status,
      aadhaarStatus: aadhaar,
      faceStatus: face,
      documentKind: row['document_kind'] as String?,
      providerReference: reference != null && !looksLikeRawAadhaar(reference)
          ? reference
          : null,
      maskedLast4: masked == null ? null : maskedLast4OrNull(masked),
      gatewayUrl: gatewayUrl,
      message: _message(aadhaar, face, status),
    );
  }

  String _message(KycCheckState aadhaar, KycCheckState face, String status) {
    if (aadhaar == KycCheckState.verified && face == KycCheckState.verified) {
      return 'Verified. HOMIZI stored the result and the last 4 digits only.';
    }
    if (aadhaar == KycCheckState.failed || face == KycCheckState.failed) {
      return 'Verification did not finish. You can try again.';
    }
    if (aadhaar == KycCheckState.inProgress ||
        face == KycCheckState.inProgress ||
        status == 'pending') {
      return 'Verification is in progress.';
    }
    if (status == 'consent_given') {
      return kycConsentCopy;
    }
    return 'No identity check has been started.';
  }
}
