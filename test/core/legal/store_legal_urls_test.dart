import 'package:flutter_test/flutter_test.dart';
import 'package:homizi/core/config/app_config.dart';
import 'package:homizi/core/legal/store_legal_urls.dart';

void main() {
  test('store legal urls default to homizi.in and reject a bad override', () {
    expect(StoreLegalUrls.privacy, 'https://homizi.in/privacy');
    expect(StoreLegalUrls.terms, 'https://homizi.in/terms');
    expect(StoreLegalUrls.deleteAccount, 'https://homizi.in/delete-account');
    expect(
      StoreLegalUrls.resolve('', StoreLegalUrls.defaultPrivacy),
      StoreLegalUrls.defaultPrivacy,
    );
    expect(
      StoreLegalUrls.resolve(
        'http://homizi.in/privacy',
        StoreLegalUrls.defaultPrivacy,
      ),
      StoreLegalUrls.defaultPrivacy,
    );
    expect(
      StoreLegalUrls.resolve(
        'https://homizi.in/privacy-v2',
        StoreLegalUrls.defaultPrivacy,
      ),
      'https://homizi.in/privacy-v2',
    );
    expect(StoreLegalUrls.privacy, isNot(contains('github.io')));
    expect(StoreLegalUrls.terms, isNot(contains('github.io')));
    expect(StoreLegalUrls.deleteAccount, isNot(contains('github.io')));
  });

  test('reviewer sign-in is production only and qa sign-in stays staging', () {
    final prod = AppConfig.parse(
      rawEnvironment: 'prod',
      supabaseUrl: 'https://example.supabase.co',
      supabaseAnonKey: 'sb_publishable_example',
      policyVersion: '2026-10-11-draft',
      stagingTestPassword: 'REDACTED_STAGING_PASSWORD',
    );
    expect(prod.allowsDevOtp, isFalse);
    expect(prod.usesHostedEmailOtp, isTrue);
    expect(prod.usesHostedPhoneOtp, isTrue);
    expect(prod.allowsQaServerSignIn, isFalse);
    expect(prod.allowsReviewerSignIn, isTrue);
    expect(prod.stagingTestPassword, isEmpty);
    expect(isStoreReviewerEmail(' Reviewer@Homizi.in '), isTrue);
    expect(isStoreReviewerEmail('qa+reviewer@homizi.in'), isFalse);

    final staging = AppConfig.parse(
      rawEnvironment: 'staging',
      supabaseUrl: 'https://example.supabase.co',
      supabaseAnonKey: 'sb_publishable_example',
      policyVersion: '2026-10-11-draft',
    );
    expect(staging.allowsReviewerSignIn, isFalse);
    expect(staging.allowsQaServerSignIn, isTrue);
    expect(staging.allowsDevOtp, isTrue);
  });
}
