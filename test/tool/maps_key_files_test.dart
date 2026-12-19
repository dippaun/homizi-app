import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

void main() {
  test('mobile maps wiring has no committed key', () {
    final manifest = File(
      'android/app/src/main/AndroidManifest.xml',
    ).readAsStringSync();
    expect(manifest, contains('com.google.android.geo.API_KEY'));
    expect(manifest, contains('\${MAPS_API_KEY}'));
    expect(manifest, isNot(contains('AIza')));

    final gradle = File('android/app/build.gradle.kts').readAsStringSync();
    expect(gradle, contains('HOMIZI_MAPS_ANDROID_KEY'));
    expect(gradle, contains('dart-defines'));
    expect(gradle, contains('The value is not printed'));
    expect(gradle, isNot(contains('AIza')));

    final plist = File('ios/Runner/Info.plist').readAsStringSync();
    expect(plist, contains('<key>MAPS_API_KEY</key>'));
    expect(plist, contains('<key>GMSApiKey</key>'));
    expect(plist, isNot(contains('AIza')));

    final project = File(
      'ios/Runner.xcodeproj/project.pbxproj',
    ).readAsStringSync();
    expect(project, contains('ios_inject_maps_key.sh'));
  });

  test('maps define script writes a key file without printing it', () {
    final dir = Directory.systemTemp.createTempSync('homizi-maps');
    addTearDown(() => dir.deleteSync(recursive: true));
    const key = 'test-maps-key-not-real';
    final out = File('${dir.path}/maps.json');
    final result = Process.runSync(
      'python3',
      ['tool/maps_dart_define.py', out.path],
      environment: {
        'HOMIZI_MAPS_API_KEY': key,
        'PATH': Platform.environment['PATH'] ?? '',
      },
    );
    expect(result.exitCode, 0);
    expect(result.stdout, contains('maps-define: on'));
    expect(result.stdout, isNot(contains(key)));
    expect(result.stderr, isNot(contains(key)));
    expect(out.readAsStringSync(), contains(key));

    final off = Process.runSync(
      'python3',
      ['tool/maps_dart_define.py', '${dir.path}/absent.json'],
      environment: {'PATH': Platform.environment['PATH'] ?? ''},
    );
    expect(off.exitCode, 0);
    expect(off.stdout, contains('maps-define: off'));
    expect(File('${dir.path}/absent.json').existsSync(), isFalse);
  });

  test('ios inject writes the built plist and does not print the key', () {
    final dir = Directory.systemTemp.createTempSync('homizi-ios-maps');
    addTearDown(() => dir.deleteSync(recursive: true));
    final plist = File('${dir.path}/Info.plist');
    plist.writeAsStringSync(
      '<?xml version="1.0" encoding="UTF-8"?>\n'
      '<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" '
      '"http://www.apple.com/DTDs/PropertyList-1.0.dtd">\n'
      '<plist version="1.0"><dict>'
      '<key>MAPS_API_KEY</key><string></string>'
      '<key>GMSApiKey</key><string></string>'
      '</dict></plist>\n',
    );
    const key = 'test-ios-maps-key-not-real';
    final result = Process.runSync(
      'python3',
      ['tool/ios_inject_maps_key.py', '--write', plist.path],
      environment: {
        'HOMIZI_MAPS_IOS_KEY': key,
        'PATH': Platform.environment['PATH'] ?? '',
      },
    );
    expect(result.exitCode, 0);
    expect(result.stdout, contains('maps-ios: on'));
    expect(result.stdout, isNot(contains(key)));
    final written = plist.readAsStringSync();
    expect(written, contains(key));
  });
}
