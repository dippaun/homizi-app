import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:homizi/core/theme/homizi_theme.dart';
import 'package:homizi/features/fit/factor_row.dart';
import 'package:homizi/features/fit/fit_result.dart';
import 'package:homizi/features/listings/domain/listing_draft.dart';
import 'package:homizi/features/listings/domain/listing_payload.dart';
import 'package:homizi/features/listings/domain/listing_wizard.dart';
import 'package:homizi/features/listings/domain/room_share_plan.dart';
import 'package:homizi/features/post_property/room_share_start.dart';

void main() {
  const privatePlan = RoomSharePlan(
    roomsForRent: 1,
    occupancy: [1],
    privateRoom: true,
  );

  test('a private room post is stored as private_room', () {
    final draft = ListingDraft(
      listingIntent: 'shared_space',
      configuration: '2bhk',
      rentableArea: 'single',
      shareJson: privatePlan.encode(),
    );
    expect(storedPropertyType(draft), 'private_room');
  });

  test('a private room keeps its flag through encode and decode', () {
    expect(RoomSharePlan.decode(privatePlan.encode()).privateRoom, isTrue);
    expect(
      RoomSharePlan.decode(const RoomSharePlan().encode()).privateRoom,
      isFalse,
    );
  });

  test('double occupancy is never a private room', () {
    final draft = ListingDraft(
      listingIntent: 'shared_space',
      configuration: '2bhk',
      rentableArea: 'double',
      shareJson: privatePlan.copyWith(occupancy: [2]).encode(),
    );
    expect(storedPropertyType(draft), 'shared_room');
  });

  test('the suggested title says Private room', () {
    expect(
      suggestedListingTitle(
        intent: 'shared_space',
        city: 'Pune',
        locality: 'Kothrud',
        privateRoom: true,
      ),
      'Private room in Kothrud, Pune',
    );
  });

  testWidgets('room share start offers a Private room tile', (tester) async {
    await tester.pumpWidget(
      ProviderScope(
        child: MaterialApp(
          theme: HomiziTheme.light(),
          home: const RoomShareStart(),
        ),
      ),
    );
    await tester.pump();
    expect(find.byKey(const Key('room-share-shared')), findsOneWidget);
    expect(find.byKey(const Key('room-share-private')), findsOneWidget);
    expect(find.byKey(const Key('room-share-full')), findsOneWidget);
    expect(find.text('Private room'), findsOneWidget);
  });

  testWidgets('a row that reads Not answered is a gap, not a tick', (
    tester,
  ) async {
    const factor = FitFactor(
      key: 'move_in',
      label: 'Move-in',
      mine: '1 Jan',
      theirs: 'Not answered',
      state: 'full',
      must: false,
      inferred: false,
      learned: 1,
      weight: 3,
    );
    expect(isGapFactor(factor), isTrue);
    await tester.pumpWidget(
      MaterialApp(
        theme: HomiziTheme.light(),
        home: const Scaffold(body: FactorRow(factor: factor)),
      ),
    );
    expect(find.byIcon(Icons.check_circle), findsNothing);
    expect(find.text('Not counted'), findsOneWidget);
    expect(find.text("Left out: this home doesn't say"), findsOneWidget);
  });
}
