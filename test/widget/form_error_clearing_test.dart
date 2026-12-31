import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:homizi/core/config/app_config.dart';
import 'package:homizi/core/config/app_config_provider.dart';
import 'package:homizi/core/routing/route_paths.dart';
import 'package:homizi/core/theme/homizi_theme.dart';
import 'package:homizi/features/auth/login_screen.dart';
import 'package:homizi/features/broker/broker_registration_screen.dart';
import 'package:homizi/features/inventory/demo_inventory_gateway.dart';
import 'package:homizi/features/inventory/inventory_providers.dart';
import 'package:homizi/features/listings/domain/listing_draft.dart';
import 'package:homizi/features/listings/domain/listing_wizard.dart';
import 'package:homizi/features/listings/domain/photo_upload.dart';
import 'package:homizi/features/listings/listing_draft_controller.dart';
import 'package:homizi/features/listings/listing_editor_screen.dart';
import 'package:homizi/features/listings/photo_file_picker.dart';

const _demoConfig = AppConfig(
  environment: AppEnvironment.dev,
  supabaseUrl: '',
  supabaseAnonKey: '',
  policyVersion: '2026-10-11-draft',
  demoSkipLogin: true,
);

/// Not demo mode, so Continue stops at a missing answer.
const _liveConfig = AppConfig(
  environment: AppEnvironment.dev,
  supabaseUrl: '',
  supabaseAnonKey: '',
  policyVersion: '2026-10-11-draft',
);

const _badPhoto = 'Use a JPEG, PNG, or WebP photo.';
const _noRent = 'Enter a monthly rent in rupees.';

ListingDraft _bandraDraft() {
  return ListingDraft(
    title: 'Private Room in 2BHK',
    city: 'Mumbai',
    locality: 'Bandra West',
    listingIntent: 'room',
    buildingName: 'Sea View Residency',
    buildingKind: 'apartment',
    floorText: '5',
    totalFloorsText: '12',
    configuration: '2bhk',
    areaText: '800',
    rentableArea: 'single',
    nearby: declaredNearbyPlaces(),
    parkingKind: 'bike',
    propertyAgeText: '5',
    wcType: 'shared',
    waterSupply: 'municipal',
    waterHours: '24/7',
    petsChoice: false,
    guestsAllowed: true,
    nonVegChoice: true,
    drinkingAllowed: false,
    partyingAllowed: false,
    suitableFor: const ['bachelors'],
    genderPreference: 'any',
    preferredOccupation: 'working_professional',
    cookService: false,
    maidService: true,
    flatmatesBrief: 'Two working professionals, one male and one female.',
    possessionDate: '1 Dec 2026',
    highlights: 'Well-lit room, close to the metro.',
    rentText: '25000',
    depositText: '75000',
    brokerageText: '25000',
    oneTimeChargesText: '5000',
    maintenanceText: '2000',
    electricityText: '1500',
    wifiChargeText: '500',
    furnishing: 'furnished',
  );
}

class _BandraDraft extends ListingDraftController {
  @override
  ListingDraft build() => _bandraDraft();
}

class _NoRentDraft extends ListingDraftController {
  @override
  ListingDraft build() => _bandraDraft().copyWith(rentText: '');
}

class _NoAreaDraft extends ListingDraftController {
  @override
  ListingDraft build() =>
      _bandraDraft().copyWith(areaText: '', photos: wizardSamplePhotos);
}

class _TwoRoomPhotosDraft extends ListingDraftController {
  @override
  ListingDraft build() => _bandraDraft().copyWith(
    photos: [
      wizardSamplePhotos.first,
      wizardSamplePhotos.first.copyWith(isPrimary: false),
    ],
  );
}

/// Hands back a file with no image type, which the wizard refuses.
class _NotAPhotoPicker implements PhotoFilePicker {
  @override
  Future<PickedListingPhoto?> pick() async => PickedListingPhoto(
    bytes: Uint8List.fromList(const [1, 2, 3]),
    contentType: null,
  );
}

void main() {
  void tall(WidgetTester tester) {
    tester.view.physicalSize = const Size(800, 4000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
  }

  Future<void> openWizard(
    WidgetTester tester,
    ListingDraftController Function() draft, {
    AppConfig config = _demoConfig,
  }) async {
    tall(tester);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          appConfigProvider.overrideWithValue(config),
          listingDraftProvider.overrideWith(draft),
          inventoryGatewayProvider.overrideWith(
            (ref) => DemoInventoryGateway(),
          ),
          photoFilePickerProvider.overrideWith((ref) => _NotAPhotoPicker()),
        ],
        child: MaterialApp(
          theme: HomiziTheme.light(),
          home: const ListingEditorScreen(),
        ),
      ),
    );
    await tester.pump();
    await tester.pump();
  }

  Future<void> next(WidgetTester tester) async {
    await tester.tap(find.byKey(const Key('listing-continue')));
    await tester.pumpAndSettle();
  }

  testWidgets(
    'a refused photo error stays until the person moves to another step',
    (tester) async {
      await openWizard(tester, _BandraDraft.new);
      for (var step = 0; step < 7; step++) {
        await next(tester);
      }
      expect(find.text('8/8'), findsOneWidget);

      await tester.tap(find.byKey(const Key('listing-photo-slot-Room')));
      await tester.pumpAndSettle();
      expect(find.text(_badPhoto), findsOneWidget);

      // Nothing done yet: the error stays.
      await tester.pump(const Duration(seconds: 2));
      expect(find.text(_badPhoto), findsOneWidget);

      await tester.tap(find.byKey(const Key('listing-flow-back')));
      await tester.pumpAndSettle();
      expect(find.text('7/8'), findsOneWidget);
      expect(find.text(_badPhoto), findsNothing);

      await next(tester);
      expect(find.text('8/8'), findsOneWidget);
      expect(find.text(_badPhoto), findsNothing);
    },
  );

  testWidgets('a missing-rent note clears once the rent is typed', (
    tester,
  ) async {
    await openWizard(tester, _NoRentDraft.new, config: _liveConfig);
    for (var step = 0; step < 6; step++) {
      await next(tester);
    }
    expect(find.text('7/8'), findsOneWidget);

    await next(tester);
    expect(find.text('7/8'), findsOneWidget);
    expect(find.text(_noRent), findsOneWidget);

    final rent = find.descendant(
      of: find.byKey(const Key('listing-rent')),
      matching: find.byType(EditableText),
    );
    await tester.enterText(rent, '25000');
    await tester.pumpAndSettle();
    expect(find.text(_noRent), findsNothing);
  });

  testWidgets('moving back a step clears the wizard note', (tester) async {
    await openWizard(tester, _NoRentDraft.new, config: _liveConfig);
    for (var step = 0; step < 7; step++) {
      await next(tester);
    }
    expect(find.text(_noRent), findsOneWidget);

    await tester.tap(find.byKey(const Key('listing-flow-back')));
    await tester.pumpAndSettle();
    expect(find.text('6/8'), findsOneWidget);
    expect(find.text(_noRent), findsNothing);
  });

  testWidgets('a photo action clears the refused photo error', (tester) async {
    await openWizard(tester, _TwoRoomPhotosDraft.new);
    for (var step = 0; step < 7; step++) {
      await next(tester);
    }
    expect(find.text('8/8'), findsOneWidget);

    await tester.tap(find.byKey(const Key('listing-photo-slot-Kitchen')));
    await tester.pumpAndSettle();
    expect(find.text(_badPhoto), findsOneWidget);

    await tester.tap(find.byKey(const Key('listing-photo-make-cover')).first);
    await tester.pumpAndSettle();
    expect(find.text(_badPhoto), findsNothing);
  });

  testWidgets('a sign-in error clears when the contact is edited', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(
      ProviderScope(
        child: MaterialApp(
          theme: HomiziTheme.light(),
          home: const LoginScreen(),
        ),
      ),
    );
    await tester.pump();

    final contact = find.byKey(const Key('contact-field'));
    await tester.enterText(contact, 'meera@');
    await tester.pump();
    await tester.pump();
    await tester.tap(find.text('Send code').last);
    await tester.pumpAndSettle();
    final error = find.textContaining('valid email');
    expect(error, findsWidgets);

    await tester.pump(const Duration(seconds: 1));
    expect(error, findsWidgets);

    await tester.enterText(contact, 'meera@homizi.in');
    await tester.pump();
    await tester.pump();
    expect(error, findsNothing);
  });

  testWidgets('broker sign-up errors clear when a field is edited', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(900, 2400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final router = GoRouter(
      initialLocation: RoutePaths.brokerRegister,
      routes: [
        GoRoute(
          path: RoutePaths.brokerRegister,
          builder: (context, state) => const BrokerRegistrationScreen(),
        ),
      ],
    );
    addTearDown(router.dispose);
    await tester.pumpWidget(
      ProviderScope(
        child: MaterialApp.router(
          theme: HomiziTheme.light(),
          routerConfig: router,
        ),
      ),
    );
    await tester.pump();
    await tester.pump();

    await tester.ensureVisible(find.byKey(const Key('broker-save')));
    await tester.tap(find.byKey(const Key('broker-save')));
    await tester.pumpAndSettle();
    final errors = find.byWidgetPredicate(
      (widget) =>
          widget.key is ValueKey<String> &&
          (widget.key! as ValueKey<String>).value.startsWith('broker-error-'),
    );
    expect(errors, findsWidgets);

    await tester.enterText(find.byKey(const Key('broker-name')), 'Ravi Kumar');
    await tester.pump();
    expect(errors, findsNothing);

    await tester.ensureVisible(find.byKey(const Key('broker-save')));
    await tester.tap(find.byKey(const Key('broker-save')));
    await tester.pumpAndSettle();
    expect(errors, findsWidgets);

    await tester.tap(find.byKey(const Key('broker-city-Mumbai')));
    await tester.pump();
    expect(errors, findsNothing);
  });

  testWidgets('the post flow drops its missing-area line once area is typed', (
    tester,
  ) async {
    tall(tester);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          appConfigProvider.overrideWithValue(_liveConfig),
          listingDraftProvider.overrideWith(_NoAreaDraft.new),
          inventoryGatewayProvider.overrideWith(
            (ref) => DemoInventoryGateway(),
          ),
        ],
        child: MaterialApp(
          theme: HomiziTheme.light(),
          home: const ListingEditorScreen(postFlow: true),
        ),
      ),
    );
    await tester.pump();
    await tester.pump();
    const noArea = 'Enter the total area in sq ft.';
    // Property type, then Photos, then Location asks for the area.
    for (var i = 0; i < 4 && find.text(noArea).evaluate().isEmpty; i++) {
      await tester.tap(find.byKey(const Key('post-owner-continue')));
      await tester.pumpAndSettle();
    }
    expect(find.text(noArea), findsOneWidget);

    final area = find.descendant(
      of: find.byKey(const Key('listing-area')),
      matching: find.byType(EditableText),
    );
    await tester.enterText(area, '1050');
    await tester.pumpAndSettle();
    expect(find.text(noArea), findsNothing);
  });
}
