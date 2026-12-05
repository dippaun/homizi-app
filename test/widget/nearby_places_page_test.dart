import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:homizi/core/config/app_config.dart';
import 'package:homizi/core/config/app_config_provider.dart';
import 'package:homizi/core/theme/homizi_theme.dart';
import 'package:homizi/features/discovery/data/demo_catalog.dart';
import 'package:homizi/features/nearby/nearby_places_preview.dart';

void main() {
  testWidgets('with no measured places the nearby preview stays hidden', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final listing = DemoCatalog.byId('lst_koramangala')!;
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          appConfigProvider.overrideWithValue(
            const AppConfig(
              environment: AppEnvironment.dev,
              supabaseUrl: '',
              supabaseAnonKey: '',
              policyVersion: '2026-10-11-draft',
              demoSkipLogin: true,
            ),
          ),
        ],
        child: MaterialApp(
          theme: HomiziTheme.light(),
          home: Scaffold(
            body: NearbyPlacesPreview(
              cacheKey: listing.id,
              city: listing.city,
              locality: listing.locality,
              latitude: listing.approxLatitude,
              longitude: listing.approxLongitude,
              listing: listing,
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    // No maps key in this test, so nothing is measured and nothing is
    // invented: the section is not shown.
    expect(find.byKey(const Key('listing-nearby-places')), findsNothing);
    expect(find.byKey(const Key('nearby-row-metro')), findsNothing);
  });
}
