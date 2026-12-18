import 'package:flutter_test/flutter_test.dart';
import 'package:homizi/core/config/app_config.dart';
import 'package:homizi/features/registration/test_photo.dart';

AppConfig _config(AppEnvironment env) => AppConfig(
  environment: env,
  supabaseUrl: 'https://example.supabase.co',
  supabaseAnonKey: 'anon',
  policyVersion: '2026-10-11-draft',
);

void main() {
  test('test photo only for staging fresh-tester mailboxes', () {
    final staging = _config(AppEnvironment.staging);
    expect(offersTestPhoto(staging, 'qa+owner1217@homizi.in'), isTrue);
    expect(offersTestPhoto(staging, 'test12@homizi.in'), isTrue);
    expect(offersTestPhoto(staging, 'test@homizi.in'), isFalse);
    expect(offersTestPhoto(staging, 'meera@gmail.com'), isFalse);
    expect(offersTestPhoto(staging, null), isFalse);
    expect(
      offersTestPhoto(_config(AppEnvironment.prod), 'qa+owner1217@homizi.in'),
      isFalse,
    );
    expect(
      offersTestPhoto(_config(AppEnvironment.dev), 'test12@homizi.in'),
      isFalse,
    );
  });

  test('test photo is a PNG', () async {
    final bytes = await testProfilePhotoPng();
    expect(bytes.sublist(0, 4), [0x89, 0x50, 0x4E, 0x47]);
  });
}
