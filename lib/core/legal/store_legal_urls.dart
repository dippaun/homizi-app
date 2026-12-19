/// Public legal pages on the HOMIZI website.
///
/// Store listings and the in-app pages use these addresses. Override a single
/// page with `--dart-define=LEGAL_PRIVACY_URL=https://...` (also
/// `LEGAL_TERMS_URL` and `LEGAL_DELETE_ACCOUNT_URL`). A blank or non-https
/// value keeps the default. Nothing here is a GitHub Pages URL.
class StoreLegalUrls {
  const StoreLegalUrls._();

  static const defaultPrivacy = 'https://homizi.in/privacy';
  static const defaultTerms = 'https://homizi.in/terms';
  static const defaultDeleteAccount = 'https://homizi.in/delete-account';

  static const _privacy = String.fromEnvironment('LEGAL_PRIVACY_URL');
  static const _terms = String.fromEnvironment('LEGAL_TERMS_URL');
  static const _delete = String.fromEnvironment('LEGAL_DELETE_ACCOUNT_URL');

  static String get privacy => resolve(_privacy, defaultPrivacy);

  static String get terms => resolve(_terms, defaultTerms);

  static String get deleteAccount => resolve(_delete, defaultDeleteAccount);

  /// https URL with a host, or [fallback].
  static String resolve(String raw, String fallback) {
    final value = raw.trim();
    if (value.isEmpty) {
      return fallback;
    }
    final uri = Uri.tryParse(value);
    if (uri == null || uri.scheme != 'https' || uri.host.isEmpty) {
      return fallback;
    }
    return value;
  }
}
