import 'dart:async';

// Captures role screens for design review. Run with HOMIZI_CAPTURE_DIR set:
//   HOMIZI_CAPTURE_DIR=/tmp/cap flutter test tool/capture/role_screens_test.dart
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:homizi/app.dart';
import 'package:homizi/features/post_property/pg_owner_mode.dart';
import 'package:homizi/features/roles/flatmate_mode.dart';
import 'package:homizi/features/session/session_controller.dart';
import 'package:homizi/features/session/session_state.dart';

class _RoleSession extends SessionController {
  _RoleSession(this.wire);

  final String wire;

  @override
  SessionState build() {
    final host = wire == 'host' || wire == 'broker' || wire == 'pg_owner';
    return SessionState(
      phase: SessionPhase.ready,
      contact: 'meera@homizi.in',
      role: host ? AccountRole.host : AccountRole.tenant,
      homiziWire: wire == 'tenant_flatmate' ? 'tenant' : wire,
      policyVersion: '2026-10-11-draft',
    );
  }
}

class _PgOwnerOn extends PgOwnerMode {
  @override
  Future<bool> build() async => true;
}

Future<void> _fonts() async {
  for (final (family, files) in const [
    (
      'PlusJakartaSans',
      [
        'PlusJakartaSans-Regular.ttf',
        'PlusJakartaSans-Medium.ttf',
        'PlusJakartaSans-SemiBold.ttf',
        'PlusJakartaSans-Bold.ttf',
        'PlusJakartaSans-ExtraBold.ttf',
      ],
    ),
    (
      'Inter',
      [
        'Inter-Regular.ttf',
        'Inter-Medium.ttf',
        'Inter-SemiBold.ttf',
        'Inter-Bold.ttf',
      ],
    ),
  ]) {
    final loader = FontLoader(family);
    for (final name in files) {
      final bytes = await File('assets/fonts/$name').readAsBytes();
      loader.addFont(Future.value(ByteData.sublistView(bytes)));
    }
    await loader.load();
  }
  // Material icon glyphs, when the font is on the box.
  final icons = File(
    Platform.environment['MATERIAL_ICONS_FONT'] ??
        '/home/box/flutter/bin/cache/artifacts/material_fonts/'
            'MaterialIcons-Regular.otf',
  );
  if (icons.existsSync()) {
    final loader = FontLoader('MaterialIcons')
      ..addFont(Future.value(ByteData.sublistView(icons.readAsBytesSync())));
    await loader.load();
  }
}

Future<void> _shoot(WidgetTester tester, String name) async {
  final dir = Platform.environment['HOMIZI_CAPTURE_DIR'] ?? '/tmp/cap';
  for (var i = 0; i < 10; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
  final view = tester.binding.renderViews.single;
  final layer = view.debugLayer! as OffsetLayer;
  await tester.runAsync(() async {
    final image = await layer.toImage(Offset.zero & view.size, pixelRatio: 2);
    final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
    final file = File('$dir/$name.png');
    await file.parent.create(recursive: true);
    await file.writeAsBytes(bytes!.buffer.asUint8List());
    image.dispose();
  });
}

void main() {
  final routes = (Platform.environment['CAP_ROUTES'] ?? '').split(',');
  for (final spec in routes.where((r) => r.contains('='))) {
    final parts = spec.split('=');
    final name = parts[0];
    final wire = parts[1].split('@')[0];
    final path = parts[1].split('@')[1];
    testWidgets('capture $name', (tester) async {
      await tester.runAsync(_fonts);
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            sessionProvider.overrideWith(() => _RoleSession(wire)),
            // Home searcher who also looks for a flatmate.
            if (wire == 'pg_owner')
              pgOwnerModeProvider.overrideWith(_PgOwnerOn.new),
            if (wire == 'tenant_flatmate')
              discoverableAsFlatmateProvider.overrideWith((ref) async => true),
          ],
          child: const HomiziApp(),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));
      final ctx = tester.element(find.byType(Navigator).first);
      // A pushed page (a chat thread) keeps the page under it, as in the app.
      if (name.startsWith('push-')) {
        unawaited(GoRouter.of(ctx).push(path));
      } else {
        GoRouter.of(ctx).go(path);
      }
      await _shoot(tester, name);
      final dynamic e = tester.takeException();
      if (e != null) {
        // ignore: avoid_print
        print('EXCEPTION $name: $e');
      }
    });
  }
}
