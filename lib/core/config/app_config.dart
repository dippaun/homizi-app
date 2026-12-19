/// Runtime configuration. Values come from `--dart-define` or
/// `--dart-define-from-file` (see README). Nothing here is a secret store:
/// the anon key is a public client key, and an empty pair means demo mode.
enum AppEnvironment { dev, staging, prod }

class AppConfig {
  const AppConfig({
    required this.environment,
    required this.supabaseUrl,
    required this.supabaseAnonKey,
    required this.policyVersion,
    this.stagingPasswordAuth = false,
    this.stagingTestPassword = '',
    this.sentryDsn = '',
    this.osmTileUrl = defaultOsmTileUrl,
    this.osmUserAgent = defaultOsmUserAgent,
    this.firebaseApiKey = '',
    this.firebaseAppId = '',
    this.firebaseMessagingSenderId = '',
    this.firebaseProjectId = '',
    this.firebaseVapidKey = '',
    this.razorpayKeyId = '',
    this.revenueCatPublicKey = '',
    this.mapsApiKey = '',
    this.demoSkipLogin = false,
    this.demoLogin = false,
    this.hcaptchaSiteKey = '',
    this.phoneTestNumbers = '',
    this.requireIdentityForContact = false,
  });

  final AppEnvironment environment;
  final String supabaseUrl;
  final String supabaseAnonKey;

  /// Consent text version recorded when someone continues from sign-in.
  final String policyVersion;

  /// Staging-only email and password sign-up. Ignored outside staging.
  final bool stagingPasswordAuth;

  /// Password for the throwaway mailbox [stagingTestEmail].
  /// [parse] stores this only when [environment] is staging. A production
  /// build keeps it empty, so the test login cannot run.
  final String stagingTestPassword;

  /// Empty unless the build was compiled with `SENTRY_DSN`. Error reporting
  /// stays off for every other build. This value is not a Supabase key.
  final String sentryDsn;

  /// Raster tile template. The default is the public OpenStreetMap server.
  /// Swap it for a MapTiler or Stadia URL without a code change.
  final String osmTileUrl;

  /// Sent as the tile User-Agent on Android and iOS. Browsers ignore it.
  final String osmUserAgent;

  /// Public Firebase web/app ids. Empty means push stays off.
  final String firebaseApiKey;
  final String firebaseAppId;
  final String firebaseMessagingSenderId;
  final String firebaseProjectId;
  final String firebaseVapidKey;

  /// Publishable Razorpay test key (`rzp_test_…`). Empty means the demo gateway.
  /// A live key is refused in [parse].
  final String razorpayKeyId;

  /// RevenueCat public SDK key (`test_…` Test Store, `rcb_…` Web Billing, or a
  /// store key). Empty means HOMIZI Premium runs on the on-device demo
  /// service. A secret key (`sk_…`) is refused in [parse].
  final String revenueCatPublicKey;

  static const defaultOsmTileUrl =
      'https://tile.openstreetmap.org/{z}/{x}/{y}.png';

  static const defaultOsmUserAgent =
      'HOMIZI/1.0 (in.homizi.app; contact: hello@homizi.in)';

  /// A hosted or local Supabase project is used only when both values exist.
  bool get connectsToSupabase =>
      supabaseUrl.isNotEmpty && supabaseAnonKey.isNotEmpty;

  /// The development OTP is refused in prod so a release build has no backdoor.
  bool get allowsDevOtp => environment != AppEnvironment.prod;

  /// Staging and production email a 6-digit code when a project is connected.
  /// A link in that email is only a fallback. Development and demo keep the
  /// on-device code. Production still refuses `000000`.
  bool get usesHostedEmailOtp =>
      connectsToSupabase && environment != AppEnvironment.dev;

  /// Same connection rule as [usesHostedEmailOtp]. SMS links a phone to the
  /// signed-in user, or signs in a phone that is already verified.
  bool get usesHostedPhoneOtp => usesHostedEmailOtp;

  /// Email and password on the hosted staging project. Production ignores the flag.
  bool get allowsStagingPassword =>
      environment == AppEnvironment.staging &&
      connectsToSupabase &&
      stagingPasswordAuth;

  /// Throwaway staging sign-in for [stagingTestEmail] with [stagingTestCode].
  /// Production is false because [stagingTestPassword] is cleared outside staging.
  bool get allowsStagingTestLogin =>
      environment == AppEnvironment.staging &&
      connectsToSupabase &&
      stagingTestPassword.isNotEmpty;

  /// Staging only. A `qa+…@homizi.in` mailbox signs in with the test code
  /// through the `qa-test-signin` edge function, so no password is compiled
  /// into a public build. Production and dev builds never use it.
  bool get allowsQaServerSignIn =>
      environment == AppEnvironment.staging && connectsToSupabase;

  /// Production only. [reviewerEmail] signs in through `reviewer-signin`.
  /// The code is a Supabase secret, not a value in this build. Staging keeps
  /// that mailbox on the normal emailed code. `000000` is still refused.
  bool get allowsReviewerSignIn =>
      environment == AppEnvironment.prod && connectsToSupabase;

  bool get reportsErrors => sentryDsn.trim().isNotEmpty;

  /// Identity verification has no in-app switch. Badges come from the server.
  bool get showsDemoIdBadge => false;

  /// Push is inert until every public Firebase field is compiled in.
  bool get firebaseConfigured =>
      firebaseApiKey.isNotEmpty &&
      firebaseAppId.isNotEmpty &&
      firebaseMessagingSenderId.isNotEmpty &&
      firebaseProjectId.isNotEmpty;

  /// HOMIZI Premium talks to RevenueCat only when a public key is compiled in.
  bool get premiumConfigured => revenueCatPublicKey.isNotEmpty;

  /// A Test Store or Web Billing sandbox key. No real money moves.
  bool get premiumSandboxKey =>
      revenueCatPublicKey.startsWith('test_') ||
      revenueCatPublicKey.startsWith('rcb_sb_');

  /// Checkout opens only for a test key. Demo mode is the fallback.
  bool get razorpayTestCheckout => razorpayKeyId.startsWith('rzp_test_');

  /// Google Maps key from `--dart-define=MAPS_API_KEY`. Empty in source.
  /// Never log this value. Agent C's provider is the only caller that uses it.
  final String mapsApiKey;

  /// Places and Routes stay off until a key is compiled in.
  bool get mapsEnabled => mapsApiKey.trim().isNotEmpty;

  /// When true, the app opens on home and signs in a demo role with no OTP screen.
  /// Login screens stay in the app for when this flag is off.
  final bool demoSkipLogin;

  /// Testing login for `demo@homizi.in`, `9979099873`, and the seeded
  /// people in `demoPersonas`, with code `123456`.
  ///
  /// Off unless the build is compiled with `DEMO_LOGIN=true`. It does not
  /// replace `test5@homizi.in`. Seeded people sign in as themselves. The
  /// `demo@homizi.in` address still opens a fresh profile.
  final bool demoLogin;

  /// Public hCaptcha site key. Empty means the security check stays off.
  /// The secret is never compiled into the app.
  final String hcaptchaSiteKey;

  bool get captchaEnabled => hcaptchaSiteKey.trim().isNotEmpty;

  /// Staging-only `+E164:123456` pairs, comma-separated. Empty outside staging.
  /// Production builds drop the define in [parse].
  final String phoneTestNumbers;

  /// When true, chat, interest, and contact sharing still require Aadhaar
  /// and a selfie. Off until Digio is live.
  /// `--dart-define=REQUIRE_IDENTITY_FOR_CONTACT=true` turns it on.
  final bool requireIdentityForContact;

  bool get hasPhoneTestNumbers =>
      environment == AppEnvironment.staging &&
      phoneTestNumbers.trim().isNotEmpty;

  /// Six-digit code for a staging test mobile, or null when SMS should be sent.
  String? phoneTestCode(String raw) {
    if (!hasPhoneTestNumbers) {
      return null;
    }
    final phone = _indianE164(raw);
    if (phone == null) {
      return null;
    }
    for (final part in phoneTestNumbers.split(',')) {
      final piece = part.trim();
      if (piece.isEmpty) {
        continue;
      }
      final colon = piece.indexOf(':');
      if (colon <= 0 || colon >= piece.length - 1) {
        continue;
      }
      final listed = _indianE164(piece.substring(0, colon));
      final code = piece.substring(colon + 1).trim();
      if (listed == phone && RegExp(r'^\d{6}$').hasMatch(code)) {
        return code;
      }
    }
    return null;
  }

  /// The checked-in staging file uses a placeholder password that starts with
  /// [stagingPlaceholderPrefix]. A real password is supplied only as a local
  /// define and is never committed. Only the prefix is compared, so the full
  /// placeholder text never lands in a public web bundle.
  bool get hasUsableStagingPassword {
    final password = stagingTestPassword.trim();
    return allowsStagingTestLogin &&
        password.isNotEmpty &&
        !password.startsWith(stagingPlaceholderPrefix);
  }

  static const stagingPlaceholderPrefix = 'REDACTED_';

  static const devOtp = '000000';

  /// Throwaway staging mailbox. Production never signs in as this address
  /// with [stagingTestCode].
  static const stagingTestEmail = 'test@homizi.in';

  /// The one App Review mailbox. Production sends its code to
  /// `reviewer-signin`. The code itself is not in the app.
  static const reviewerEmail = 'reviewer@homizi.in';

  /// Code that selects the staging test password for [stagingTestEmail], a
  /// `qa+…@homizi.in` mailbox, and `test<N>@homizi.in` (N from 1 to 9999).
  /// It is not a hosted email OTP, and production ignores it.
  static const stagingTestCode = '000000';

  static const _rawEnvironment = String.fromEnvironment(
    'APP_ENV',
    defaultValue: 'dev',
  );
  static const _rawUrl = String.fromEnvironment('SUPABASE_URL');
  static const _rawAnonKey = String.fromEnvironment('SUPABASE_ANON_KEY');
  static const _rawPublishableKey = String.fromEnvironment(
    'SUPABASE_PUBLISHABLE_KEY',
  );
  static const _rawPolicy = String.fromEnvironment(
    'POLICY_VERSION',
    defaultValue: '2026-10-11-draft',
  );
  static const _rawStagingPassword = String.fromEnvironment(
    'STAGING_PASSWORD_AUTH',
  );
  static const _rawStagingTestPassword = String.fromEnvironment(
    'STAGING_TEST_PASSWORD',
  );
  static const _rawSentryDsn = String.fromEnvironment('SENTRY_DSN');
  static const _rawOsmTileUrl = String.fromEnvironment('OSM_TILE_URL');
  static const _rawOsmUserAgent = String.fromEnvironment('OSM_USER_AGENT');
  static const _rawFirebaseApiKey = String.fromEnvironment('FIREBASE_API_KEY');
  static const _rawFirebaseAppId = String.fromEnvironment('FIREBASE_APP_ID');
  static const _rawFirebaseSender = String.fromEnvironment(
    'FIREBASE_MESSAGING_SENDER_ID',
  );
  static const _rawFirebaseProject = String.fromEnvironment(
    'FIREBASE_PROJECT_ID',
  );
  static const _rawFirebaseVapid = String.fromEnvironment('FIREBASE_VAPID_KEY');
  static const _rawRazorpayKeyId = String.fromEnvironment('RAZORPAY_KEY_ID');
  static const _rawRevenueCatPublicKey = String.fromEnvironment(
    'REVENUECAT_PUBLIC_KEY',
  );
  static const _rawMapsApiKey = String.fromEnvironment('MAPS_API_KEY');
  static const _rawDemoSkipLogin = String.fromEnvironment('DEMO_SKIP_LOGIN');
  static const _rawDemoLogin = String.fromEnvironment('DEMO_LOGIN');
  static const _rawHcaptchaSiteKey = String.fromEnvironment(
    'HCAPTCHA_SITE_KEY',
  );
  static const _rawPhoneTestNumbers = String.fromEnvironment(
    'PHONE_TEST_NUMBERS',
  );
  static const _rawRequireIdentityForContact = String.fromEnvironment(
    'REQUIRE_IDENTITY_FOR_CONTACT',
  );

  factory AppConfig.fromDefines() {
    final publishable = _rawPublishableKey.trim();
    final anon = _rawAnonKey.trim();
    return AppConfig.parse(
      rawEnvironment: _rawEnvironment,
      supabaseUrl: _rawUrl,
      supabaseAnonKey: publishable.isNotEmpty ? publishable : anon,
      policyVersion: _rawPolicy,
      stagingPasswordAuth: _rawStagingPassword.trim().toLowerCase() == 'true',
      // The define is empty in analysis, and non-empty only in a compiled build.
      // ignore: avoid_redundant_argument_values
      stagingTestPassword: _rawStagingTestPassword,
      // ignore: avoid_redundant_argument_values
      sentryDsn: _rawSentryDsn,
      // ignore: avoid_redundant_argument_values
      osmTileUrl: _rawOsmTileUrl,
      // ignore: avoid_redundant_argument_values
      osmUserAgent: _rawOsmUserAgent,
      // ignore: avoid_redundant_argument_values
      firebaseApiKey: _rawFirebaseApiKey,
      // ignore: avoid_redundant_argument_values
      firebaseAppId: _rawFirebaseAppId,
      // ignore: avoid_redundant_argument_values
      firebaseMessagingSenderId: _rawFirebaseSender,
      // ignore: avoid_redundant_argument_values
      firebaseProjectId: _rawFirebaseProject,
      // ignore: avoid_redundant_argument_values
      firebaseVapidKey: _rawFirebaseVapid,
      // ignore: avoid_redundant_argument_values
      razorpayKeyId: _rawRazorpayKeyId,
      // ignore: avoid_redundant_argument_values
      revenueCatPublicKey: _rawRevenueCatPublicKey,
      // ignore: avoid_redundant_argument_values
      mapsApiKey: _rawMapsApiKey,
      demoSkipLogin: _rawDemoSkipLogin.trim().toLowerCase() == 'true',
      demoLogin: _rawDemoLogin.trim().toLowerCase() == 'true',
      // ignore: avoid_redundant_argument_values
      hcaptchaSiteKey: _rawHcaptchaSiteKey,
      // ignore: avoid_redundant_argument_values
      phoneTestNumbers: _rawPhoneTestNumbers,
      requireIdentityForContact:
          _rawRequireIdentityForContact.trim().toLowerCase() == 'true',
    );
  }

  factory AppConfig.parse({
    required String rawEnvironment,
    required String supabaseUrl,
    required String supabaseAnonKey,
    required String policyVersion,
    bool stagingPasswordAuth = false,
    String stagingTestPassword = '',
    String sentryDsn = '',
    String osmTileUrl = '',
    String osmUserAgent = '',
    String firebaseApiKey = '',
    String firebaseAppId = '',
    String firebaseMessagingSenderId = '',
    String firebaseProjectId = '',
    String firebaseVapidKey = '',
    String razorpayKeyId = '',
    String revenueCatPublicKey = '',
    String mapsApiKey = '',
    bool demoSkipLogin = false,
    bool demoLogin = false,
    String hcaptchaSiteKey = '',
    String phoneTestNumbers = '',
    bool requireIdentityForContact = false,
  }) {
    final key = supabaseAnonKey.trim();
    if (key.startsWith('sb_secret_') ||
        key.toLowerCase().contains('service_role')) {
      throw const FormatException(
        'The Supabase client key must be the public publishable key.',
      );
    }
    final razorpay = razorpayKeyId.trim();
    if (razorpay.startsWith('rzp_live_')) {
      throw const FormatException(
        'Live Razorpay keys are refused. Use a test key or leave it empty.',
      );
    }
    if (razorpay.isNotEmpty && !razorpay.startsWith('rzp_test_')) {
      throw const FormatException(
        'RAZORPAY_KEY_ID must be a test key, or empty for the demo gateway.',
      );
    }
    final revenueCat = revenueCatPublicKey.trim();
    if (revenueCat.isNotEmpty && !_isRevenueCatPublicKey(revenueCat)) {
      throw const FormatException(
        'REVENUECAT_PUBLIC_KEY must be a public SDK key (test_, rcb_, appl_, goog_ or amzn_). Secret keys are refused.',
      );
    }
    final environment = parseEnvironment(rawEnvironment);
    final captcha = hcaptchaSiteKey.trim();
    if (captcha.startsWith('0x')) {
      throw const FormatException(
        'HCAPTCHA_SITE_KEY must be the public site key. The secret stays in the Supabase dashboard.',
      );
    }
    return AppConfig(
      environment: environment,
      supabaseUrl: supabaseUrl.trim(),
      supabaseAnonKey: key,
      policyVersion: policyVersion.trim().isEmpty
          ? '2026-10-11-draft'
          : policyVersion.trim(),
      stagingPasswordAuth: stagingPasswordAuth,
      // Production, dev, and demo builds drop the throwaway password.
      stagingTestPassword: environment == AppEnvironment.staging
          ? stagingTestPassword.trim()
          : '',
      sentryDsn: sentryDsn.trim(),
      osmTileUrl: _tileUrl(osmTileUrl),
      osmUserAgent: osmUserAgent.trim().isEmpty
          ? defaultOsmUserAgent
          : osmUserAgent.trim(),
      firebaseApiKey: firebaseApiKey.trim(),
      firebaseAppId: firebaseAppId.trim(),
      firebaseMessagingSenderId: firebaseMessagingSenderId.trim(),
      firebaseProjectId: firebaseProjectId.trim(),
      firebaseVapidKey: firebaseVapidKey.trim(),
      razorpayKeyId: razorpay,
      revenueCatPublicKey: revenueCat,
      mapsApiKey: mapsApiKey.trim(),
      demoSkipLogin: demoSkipLogin,
      demoLogin: demoLogin,
      hcaptchaSiteKey: captcha,
      phoneTestNumbers: environment == AppEnvironment.staging
          ? phoneTestNumbers.trim()
          : '',
      requireIdentityForContact: requireIdentityForContact,
    );
  }

  static bool _isRevenueCatPublicKey(String key) {
    const prefixes = ['test_', 'rcb_', 'appl_', 'goog_', 'amzn_'];
    return prefixes.any(key.startsWith);
  }

  static String? _indianE164(String raw) {
    var digits = raw.replaceAll(RegExp(r'\D'), '');
    if (digits.length == 12 && digits.startsWith('91')) {
      digits = digits.substring(2);
    } else if (digits.length == 11 && digits.startsWith('0')) {
      digits = digits.substring(1);
    }
    if (!RegExp(r'^[6-9]\d{9}$').hasMatch(digits)) {
      return null;
    }
    return '+91$digits';
  }

  static String _tileUrl(String raw) {
    final url = raw.trim().isEmpty ? defaultOsmTileUrl : raw.trim();
    final usable =
        url.startsWith('https://') &&
        url.contains('{z}') &&
        url.contains('{x}') &&
        url.contains('{y}');
    return usable ? url : defaultOsmTileUrl;
  }

  static AppEnvironment parseEnvironment(String raw) {
    switch (raw.trim().toLowerCase()) {
      case 'dev':
      case 'development':
        return AppEnvironment.dev;
      case 'staging':
        return AppEnvironment.staging;
      case 'prod':
      case 'production':
        return AppEnvironment.prod;
      default:
        throw FormatException(
          'Unknown APP_ENV "$raw". Use dev, staging, or prod.',
        );
    }
  }
}

/// True for the single store-review mailbox, after trim and lowercase.
bool isStoreReviewerEmail(String raw) {
  return raw.trim().toLowerCase() == AppConfig.reviewerEmail;
}
