import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:homizi/core/routing/route_paths.dart';
import 'package:homizi/core/theme/homizi_theme.dart';
import 'package:homizi/features/fit/factor_row.dart';
import 'package:homizi/features/fit/fit_result.dart';
import 'package:homizi/features/listings/domain/listing_draft.dart';
import 'package:homizi/features/listings/domain/listing_payload.dart';
import 'package:homizi/features/listings/domain/listing_wizard.dart';
import 'package:homizi/features/listings/domain/room_share_plan.dart';
import 'package:homizi/features/post_property/post_listing_path.dart';
import 'package:homizi/features/roles/role_provider.dart';
import 'package:homizi/features/shared_home/shared_home_paths.dart';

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

  test('a room sharer posts from Find a flatmate, not a sharing chooser', () {
    // "One person · Single room" is picked on HostSharedHome; the old
    // "What are you sharing?" page is gone.
    expect(postPropertyLocation(HomiziRole.roommate), SharedHomePaths.host);
    expect(
      postListingPath(HomiziRole.roommate),
      '${RoutePaths.postRoomList}?kind=shared',
    );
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
    expect(find.text("The owner hasn't said yet"), findsOneWidget);
  });
}
