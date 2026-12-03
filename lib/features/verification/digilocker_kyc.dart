import 'package:homizi/features/verification/kyc_launcher.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// What digilocker-kyc reported. A missing function is treated as keys
/// missing so sign-up can finish without a made-up verification.
class DigilockerAvailability {
  const DigilockerAvailability({required this.available});

  final bool available;

  bool get keysMissing => !available;
}

Future<DigilockerAvailability> digilockerAvailability(
  SupabaseClient client,
) async {
  try {
    final response = await client.functions.invoke(
      'digilocker-kyc',
      body: const {'action': 'status'},
    );
    return _fromBody(response.data);
  } on FunctionException catch (error) {
    return _fromBody(error.details);
  } catch (_) {
    return const DigilockerAvailability(available: false);
  }
}

/// Opens the DigiLocker authorize page. Null when the keys are missing or
/// the server did not return a URL. Never marks the person verified.
Future<Uri?> digilockerAuthorizeUrl(SupabaseClient client) async {
  try {
    final response = await client.functions.invoke(
      'digilocker-kyc',
      body: {'action': 'start', 'return_url': kycReturnUrl()},
    );
    final data = response.data;
    if (data is! Map || data['ok'] != true) {
      return null;
    }
    final raw = data['authorize_url'];
    final uri = raw is String ? Uri.tryParse(raw) : null;
    if (uri == null || uri.scheme != 'https') {
      return null;
    }
    return uri;
  } on FunctionException {
    return null;
  } catch (_) {
    return null;
  }
}

DigilockerAvailability _fromBody(Object? raw) {
  if (raw is Map &&
      raw['available'] == true &&
      raw['reason'] != 'not_configured') {
    return const DigilockerAvailability(available: true);
  }
  return const DigilockerAvailability(available: false);
}
