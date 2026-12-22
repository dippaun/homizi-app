import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:homizi/core/config/app_config.dart';
import 'package:homizi/core/config/app_config_provider.dart';
import 'package:homizi/core/theme/homizi_theme.dart';
import 'package:homizi/features/home/home_screen.dart';
import 'package:homizi/features/owner/demo_listing_memory.dart';
import 'package:homizi/features/owner/demo_owner_gateway.dart';
import 'package:homizi/features/owner/owner_dashboard_screen.dart';
import 'package:homizi/features/owner/owner_models.dart';
import 'package:homizi/features/owner/owner_providers.dart';
import 'package:homizi/features/post_property/pg_owner_home.dart';
import 'package:homizi/features/post_property/pg_owner_mode.dart';
import 'package:homizi/features/roles/partner_dashboard_screen.dart';
import 'package:homizi/features/roles/role_provider.dart';
import 'package:homizi/features/session/session_controller.dart';
import 'package:homizi/features/session/session_state.dart';

const _demoConfig = AppConfig(
  environment: AppEnvironment.dev,
  supabaseUrl: '',
  supabaseAnonKey: '',
  policyVersion: '2026-10-11-draft',
);

class _Session extends SessionController {
  _Session(this.wire);

  final String wire;

  @override
  SessionState build() {
    return SessionState(
      phase: SessionPhase.ready,
      userId: '11111111-1111-4111-8111-111111111111',
      contact: 'qa@homizi.in',
      role: AccountRole.host,
      homiziWire: wire,
    );
  }
}

class _Pg extends PgOwnerMode {
  _Pg(this.on);

  final bool on;

  @override
  Future<bool> build() async => on;
}

OwnerListing _row(String type) => OwnerListing(
  id: '41000000-0000-4000-8000-10000000000${type == 'pg' ? 2 : 1}',
  title: type == 'pg' ? 'Sai Comfort PG' : '2 BHK in Baner',
  locality: 'Baner',
  city: 'Pune',
  rentInr: 18000,
  status: 'published',
  chip: 'live',
  views: 42,
  saves: 6,
  interests: 3,
  visitRequests: 1,
  propertyType: type,
);

Future<void> _pumpHome(
  WidgetTester tester, {
  required String wire,
  required bool pg,
  required List<OwnerListing> rows,
}) async {
  tester.view.physicalSize = const Size(390, 1600);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  final router = GoRouter(
    routes: [
      GoRoute(path: '/', builder: (context, state) => const HomeScreen()),
    ],
  );
  addTearDown(router.dispose);
  await tester.pumpWidget(const SizedBox());
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        appConfigProvider.overrideWithValue(_demoConfig),
        sessionProvider.overrideWith(() => _Session(wire)),
        pgOwnerModeProvider.overrideWith(() => _Pg(pg)),
        ownerGatewayProvider.overrideWith(
          (ref) => DemoOwnerGateway(DemoListingMemory()),
        ),
        ownerListingsProvider.overrideWith((ref) async => rows),
      ],
      child: MaterialApp.router(
        theme: HomiziTheme.light(),
        routerConfig: router,
      ),
    ),
  );
  for (var i = 0; i < 6; i++) {
    await tester.pump(const Duration(milliseconds: 200));
  }
}

/// The old hub header: a dark box with "Hi, <name>" and three stat tiles.
void _expectNoOldHeader() {
  expect(find.byKey(const Key('home-host-header')), findsNothing);
  expect(find.byKey(const Key('home-host-role')), findsNothing);
  expect(find.textContaining('Hi, '), findsNothing);
  expect(find.byKey(const Key('home-my-listings')), findsNothing);
  expect(find.text('Your listings in'), findsNothing);
}

void main() {
  test('each listing role maps to its canvas home', () {
    expect(
      hostCanvasHome(HomiziRole.host, pgOwner: false),
      isA<OwnerDashboardScreen>(),
    );
    expect(
      hostCanvasHome(HomiziRole.host, pgOwner: true),
      isA<PgOwnerHome>(),
    );
    expect(
      hostCanvasHome(HomiziRole.broker, pgOwner: false),
      isA<PartnerDashboardScreen>(),
    );
  });

  final cases = <String, ({String wire, bool pg, String type, Type screen})>{
    'owner': (
      wire: 'host',
      pg: false,
      type: 'flat',
      screen: OwnerDashboardScreen,
    ),
    'PG owner': (wire: 'host', pg: true, type: 'pg', screen: PgOwnerHome),
    'broker': (
      wire: 'broker',
      pg: false,
      type: 'flat',
      screen: PartnerDashboardScreen,
    ),
  };

  cases.forEach((label, role) {
    testWidgets('/home for a $label with listings is the canvas home', (
      tester,
    ) async {
      await _pumpHome(
        tester,
        wire: role.wire,
        pg: role.pg,
        rows: [_row(role.type)],
      );
      expect(find.byKey(const Key('home-screen')), findsOneWidget);
      expect(find.byType(role.screen), findsOneWidget);
      _expectNoOldHeader();
    });

    testWidgets('/home for a fresh $label is the canvas empty page', (
      tester,
    ) async {
      await _pumpHome(tester, wire: role.wire, pg: role.pg, rows: const []);
      expect(find.byType(role.screen), findsOneWidget);
      _expectNoOldHeader();
      final empty = switch (label) {
        'PG owner' => find.byKey(const Key('pg-owner-empty')),
        'broker' => find.byKey(const Key('partner-empty')),
        _ => find.text('List my first home'),
      };
      expect(empty, findsOneWidget);
      if (label == 'broker') {
        // PartnerHomeEmpty is the title and the empty page only.
        expect(find.byKey(const Key('broker-tile-listings')), findsNothing);
      }
    });
  });
}
