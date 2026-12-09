import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// Guards Deep's rule that nothing deploys without his yes, and that no
/// password is compiled into a public web build.
void main() {
  test('Release artifacts runs only by hand', () {
    final yaml = File('.github/workflows/distribute.yml').readAsStringSync();
    final on = RegExp(
      r'^on:\n((?:  .*\n)+)',
      multiLine: true,
    ).firstMatch(yaml)!.group(1)!;
    expect(on.trim(), 'workflow_dispatch:');
  });

  test('GitHub Pages deploy runs only by hand', () {
    final yaml = File('.github/workflows/pages.yml').readAsStringSync();
    final on = RegExp(
      r'^on:\n((?:  .*\n)+)',
      multiLine: true,
    ).firstMatch(yaml)!.group(1)!;
    expect(on.trim(), 'workflow_dispatch:');
  });

  test('no workflow passes the tester password to a web build', () {
    for (final file in Directory('.github/workflows').listSync()) {
      final text = File(file.path).readAsStringSync();
      expect(
        text.contains('secrets.STAGING_TEST_PASSWORD'),
        isFalse,
        reason: '${file.path} must not read the tester password',
      );
    }
  });

  test('the Pages build script blanks the tester password', () {
    final script = File('tool/build_pages_web.sh').readAsStringSync();
    expect(script, contains("config['STAGING_TEST_PASSWORD'] = ''"));
    expect(script.contains('--dart-define="STAGING_TEST_PASSWORD'), isFalse);
  });
}
