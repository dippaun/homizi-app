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
import 'package:homizi/features/discovery/listing_detail_screen.dart';
import 'package:homizi/features/priorities/priority_routes.dart';
import 'package:homizi/features/requirements/requirement_form_screen.dart';
import 'package:homizi/ui/design/hz_social.dart';
import 'package:homizi/core/config/app_config.dart';
import 'package:homizi/core/config/app_config_provider.dart';
import 'package:homizi/features/inventory/demo_inventory_gateway.dart';
import 'package:homizi/features/inventory/inventory_providers.dart';

const dir = '/tmp/shots';

Future<void> fonts() async {
  final root = Platform.environment['FLUTTER_ROOT'] ?? '';
  final files = Directory('assets/fonts').listSync().whereType<File>().toList();
  for (final family in ['PlusJakartaSans', 'Inter', 'Fraunces']) {
    final loader = FontLoader(family);
    for (final f in files) {
      final n = f.path.split('/').last;
      if (n.startsWith(family) && n.endsWith('.ttf')) {
        loader.addFont(
          Future.value(ByteData.sublistView(f.readAsBytesSync())),
        );
      }
    }
    await loader.load();
  }
  final icons = File(
    '$root/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf',
  );
  if (icons.existsSync()) {
    final l = FontLoader('MaterialIcons')
      ..addFont(Future.value(ByteData.sublistView(icons.readAsBytesSync())));
    await l.load();
  }
}

void main() {
  Future<void> shot(
    WidgetTester tester,
    String name,
    Widget child, {
    double height = 844,
    double ratio = 2,
  }) async {
    await tester.runAsync(fonts);
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = Size(390, height);
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      RepaintBoundary(key: const Key('shot'), child: child),
    );
    for (var round = 0; round < 3; round++) {
      for (var i = 0; i < 12; i++) {
        await tester.pump(const Duration(milliseconds: 100));
      }
      await tester.runAsync(() async {
        for (final e in find.byType(Image).evaluate()) {
          await precacheImage(
            (e.widget as Image).image,
            e,
            onError: (_, _) {},
          );
        }
        await Future<void>.delayed(const Duration(milliseconds: 100));
      });
    }
    await tester.pump(const Duration(milliseconds: 100));
    final b = tester.renderObject<RenderRepaintBoundary>(
      find.byKey(const Key('shot')),
    );
    await tester.runAsync(() async {
      final image = await b.toImage(pixelRatio: ratio);
      final data = await image.toByteData(format: ui.ImageByteFormat.png);
      File('$dir/$name.png').writeAsBytesSync(data!.buffer.asUint8List());
    });
    tester.takeException();
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 10));
    tester.takeException();
  }

  Widget app(Widget home) => MaterialApp(
    debugShowCheckedModeBanner: false,
    theme: HomiziTheme.light(),
    home: home,
  );

  Widget routed(String location) => ProviderScope(
    child: MaterialApp.router(
      debugShowCheckedModeBanner: false,
      theme: HomiziTheme.light(),
      routerConfig: GoRouter(
        initialLocation: location,
        routes: [
          GoRoute(
            path: RoutePaths.home,
            builder: (_, _) => const Scaffold(body: Text('Home')),
          ),
          ...priorityRoutes(),
        ],
      ),
    ),
  );

  Widget requirement() => ProviderScope(
    overrides: [
      appConfigProvider.overrideWithValue(
        const AppConfig(
          environment: AppEnvironment.staging,
          supabaseUrl: '',
          supabaseAnonKey: '',
          policyVersion: '2026-10-11-draft',
        ),
      ),
      inventoryGatewayProvider.overrideWith((ref) => DemoInventoryGateway()),
    ],
    child: app(const RequirementFormScreen()),
  );

  testWidgets('empty', (t) async {
    await shot(
      t,
      '0-home-empty',
      app(
        Scaffold(
          backgroundColor: Colors.white,
          body: ListView(
            padding: const EdgeInsets.all(20),
            children: [
              HzEmptyPage(
                art: 'glass_2bhk',
                badge: 'New homes added daily',
                title: 'No homes near you',
                italic: 'yet',
                body: 'Homes in your area show up here.',
                steps: const [
                  ('step_areas', 'Add areas', 'Nearby localities'),
                  ('paid_tenant', 'Stretch budget', 'Even by ₹2,000'),
                  ('step_rules', 'Post a brief', 'Owners find you'),
                ],
                cta: 'Widen my search',
                onCta: () {},
              ),
            ],
          ),
        ),
      ),
    );
  });
  for (final tall in [false, true]) {
    final s = tall ? '-full' : '';
    final r = tall ? 1.0 : 2.0;
    testWidgets('listing$s', (t) async {
      await shot(
        t,
        '1-listing$s',
        ProviderScope(
          child: app(const ListingDetailScreen(listingId: 'lst_koramangala')),
        ),
        height: tall ? 2600 : 844,
        ratio: r,
      );
    });
    testWidgets('brief$s', (t) async {
      await shot(
        t,
        '2-brief$s',
        requirement(),
        height: tall ? 1560 : 844,
        ratio: r,
      );
    });
    testWidgets('rank$s', (t) async {
      await shot(
        t,
        '3-rank$s',
        routed(RoutePaths.priorities),
        height: tall ? 2000 : 844,
        ratio: r,
      );
    });
  }
  testWidgets('saved', (t) async {
    await shot(t, '4-saved', routed(RoutePaths.prioritiesSaved));
  });
}
