import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:homizi/core/routing/route_paths.dart';
import 'package:homizi/core/theme/homizi_theme.dart';
import 'package:homizi/features/discovery/search_deck_screen.dart';
import 'package:homizi/features/session/session_controller.dart';
import 'package:homizi/features/shell/homizi_nav.dart';

import '../fixtures/tenant_session.dart';

void main() {
  final dir = Platform.environment['HOMIZI_CAPTURE_DIR'];
  if (dir == null || dir.isEmpty) {
    test('best matches swipe capture stays out of CI', () {
      expect(Platform.environment.containsKey('HOMIZI_CAPTURE_DIR'), isFalse);
    });
    return;
  }

  // The old matches deck (/search/matches) became the canvas Results on the
  // Search tab in Jan 2027. These shots cover its swipe and list modes.
  testWidgets('best matches swipe screenshots at 390x844', (tester) async {
    await tester.runAsync(_loadFonts);
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final router = GoRouter(
      initialLocation: RoutePaths.explore,
      routes: [
        GoRoute(
          path: RoutePaths.explore,
          builder: (context, state) => const SearchDeckScreen(),
        ),
        for (final path in const [
          RoutePaths.home,
          RoutePaths.filters,
          RoutePaths.deepSearch,
          RoutePaths.matches,
          RoutePaths.saved,
          RoutePaths.profile,
          RoutePaths.requirement,
        ])
          GoRoute(
            path: path,
            builder: (context, state) => Scaffold(body: Text(path)),
          ),
      ],
    );
    addTearDown(router.dispose);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [sessionProvider.overrideWith(TenantSession.new)],
        child: MaterialApp.router(
          theme: HomiziTheme.light(),
          routerConfig: router,
          builder: (context, child) {
            return RepaintBoundary(
              key: const Key('shot-frame'),
              child: Column(
                children: [
                  Expanded(child: child ?? const SizedBox.shrink()),
                  HomiziBottomNav(path: RoutePaths.explore, router: router),
                ],
              ),
            );
          },
        ),
      ),
    );
    for (var i = 0; i < 10; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 250)),
    );
    await tester.pump(const Duration(milliseconds: 100));

    Future<void> shoot(String name) async {
      await tester.pump();
      final boundary = tester.renderObject<RenderRepaintBoundary>(
        find.byKey(const Key('shot-frame')),
      );
      await tester.runAsync(() async {
        final image = await boundary.toImage(pixelRatio: 2);
        final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
        final file = File('$dir/$name.png');
        await file.parent.create(recursive: true);
        await file.writeAsBytes(bytes!.buffer.asUint8List());
        image.dispose();
      });
    }

    await shoot('01-deck');
    final list = find.byKey(const Key('search-mode-list'));
    if (list.evaluate().isNotEmpty) {
      await tester.tap(list);
      await tester.pump(const Duration(milliseconds: 300));
      await shoot('02-list');
    }
  });
}

Future<void> _loadFonts() {
  final jakarta = FontLoader('PlusJakartaSans')
    ..addFont(rootBundle.load('assets/fonts/PlusJakartaSans-Regular.ttf'))
    ..addFont(rootBundle.load('assets/fonts/PlusJakartaSans-Medium.ttf'))
    ..addFont(rootBundle.load('assets/fonts/PlusJakartaSans-SemiBold.ttf'))
    ..addFont(rootBundle.load('assets/fonts/PlusJakartaSans-Bold.ttf'))
    ..addFont(rootBundle.load('assets/fonts/PlusJakartaSans-ExtraBold.ttf'));
  final inter = FontLoader('Inter')
    ..addFont(rootBundle.load('assets/fonts/Inter-Regular.ttf'))
    ..addFont(rootBundle.load('assets/fonts/Inter-Medium.ttf'))
    ..addFont(rootBundle.load('assets/fonts/Inter-SemiBold.ttf'))
    ..addFont(rootBundle.load('assets/fonts/Inter-Bold.ttf'));
  return Future.wait([jakarta.load(), inter.load()]);
}
