import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:homizi/core/theme/homizi_theme.dart';
import 'package:homizi/core/widgets/current_user_avatar.dart';
import 'package:homizi/features/inventory/demo_inventory_gateway.dart';
import 'package:homizi/features/inventory/inventory_gateway.dart';
import 'package:homizi/features/inventory/inventory_providers.dart';
import 'package:homizi/features/listings/domain/listing_draft.dart';
import 'package:homizi/features/post_property/pg_add_screen.dart';
import 'package:homizi/features/post_property/pg_listing.dart';

class _Recording extends DemoInventoryGateway {
  final saved = <ListingDraft>[];

  @override
  Future<ListingWriteResult> saveListing(
    ListingDraft draft, {
    ListingPhotoProgress? onPhotos,
  }) {
    saved.add(draft);
    return super.saveListing(draft, onPhotos: onPhotos);
  }
}

void main() {
  Future<_Recording> pump(WidgetTester tester) async {
    tester.view.physicalSize = const Size(800, 2400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final gateway = _Recording();
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          inventoryGatewayProvider.overrideWith((ref) => gateway),
          ownCityProvider.overrideWith((ref) async => ''),
        ],
        child: MaterialApp(
          theme: HomiziTheme.light(),
          home: const PgAddScreen(),
        ),
      ),
    );
    await tester.pumpAndSettle();
    return gateway;
  }

  testWidgets('fields start empty and an empty form is not saved', (
    tester,
  ) async {
    final gateway = await pump(tester);

    for (final key in ['pg-add-name', 'pg-add-area', 'pg-add-address']) {
      final field = tester.widget<TextField>(find.byKey(Key(key)));
      expect(field.controller!.text, isEmpty);
    }

    await tester.ensureVisible(find.byKey(const Key('pg-add-submit')));
    await tester.tap(find.byKey(const Key('pg-add-submit')));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('pg-add-error')), findsOneWidget);
    expect(gateway.saved, isEmpty);
  });

  testWidgets('Add PG saves a PG listing through the inventory gateway', (
    tester,
  ) async {
    final gateway = await pump(tester);

    await tester.enterText(find.byKey(const Key('pg-add-name')), 'Lotus PG');
    await tester.enterText(find.byKey(const Key('pg-add-area')), 'Kothrud');
    await tester.enterText(find.byKey(const Key('pg-add-city')), 'Pune');
    await tester.enterText(
      find.byKey(const Key('pg-add-address')),
      'Lane 4, Paud Road',
    );
    await tester.ensureVisible(find.byKey(const Key('pg-add-gender-girls')));
    await tester.tap(find.byKey(const Key('pg-add-gender-girls')));
    await tester.ensureVisible(find.byKey(const Key('pg-add-double')));
    await tester.enterText(find.byKey(const Key('pg-add-double')), '9000');
    await tester.ensureVisible(find.byKey(const Key('pg-add-meals-yes')));
    await tester.tap(find.byKey(const Key('pg-add-meals-yes')));
    await tester.ensureVisible(find.byKey(const Key('pg-add-amenity-wifi')));
    await tester.tap(find.byKey(const Key('pg-add-amenity-wifi')));
    await tester.pumpAndSettle();

    await tester.ensureVisible(find.byKey(const Key('pg-add-submit')));
    await tester.tap(find.byKey(const Key('pg-add-submit')));
    await tester.pumpAndSettle();

    expect(gateway.saved, hasLength(1));
    final draft = gateway.saved.single;
    expect(draft.title, 'Lotus PG');
    expect(draft.locality, 'Kothrud');
    expect(draft.propertyType, 'pg');
    expect(draft.listingIntent, 'pg');
    expect(draft.posterKind, 'pg');
    expect(draft.rentText, '9000');
    expect(draft.addressLine, 'Lane 4, Paud Road');
    expect(draft.amenities, ['wifi']);
    final details = PgListingDetails.decode(draft.pgJson);
    expect(details.gender, 'girls');
    expect(details.doublePrice, '9000');
    expect(details.meals, isTrue);

    expect(find.byKey(const Key('pg-add-done')), findsOneWidget);
    expect(find.byKey(const Key('pg-add-photos')), findsOneWidget);
  });
}
