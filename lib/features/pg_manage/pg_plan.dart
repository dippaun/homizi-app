import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:homizi/core/config/app_config_provider.dart';
import 'package:homizi/core/ids/uuid_id.dart';
import 'package:homizi/features/account/account_providers.dart';
import 'package:homizi/features/discovery/domain/listing.dart';
import 'package:homizi/features/pg_manage/pg_manage_gateway.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// The rooms the owner SAID the PG has when listing it (`wizard:pg`: rooms,
/// beds in each room, price per bed). It is a plan, not occupancy: no bed in
/// it is "filled". Rooms & beds (pg_rooms / pg_beds) stays the one source of
/// truth for beds and residents; the plan only lets the owner create those
/// rows in one tap instead of seeing "No beds added yet" over a listing that
/// says "6 rooms and 18 beds".
class PgPlan {
  const PgPlan({
    required this.rooms,
    required this.bedsPerRoom,
    required this.rentPerBedInr,
  });

  /// The plan in a PG's `wizard:pg` terms. Null unless rooms, beds in each
  /// room and a price for that sharing are all known: nothing is guessed.
  static PgPlan? of(ListingPg? pg) {
    final rooms = pg?.rooms;
    final beds = pg?.bedsPerRoom;
    if (pg == null || rooms == null || beds == null) {
      return null;
    }
    final rent = switch (beds) {
      1 => pg.single,
      2 => pg.double,
      3 => pg.triple,
      _ => null,
    };
    final price = rent ?? pg.lowest;
    if (price == null || price < 500) {
      return null;
    }
    return PgPlan(rooms: rooms, bedsPerRoom: beds, rentPerBedInr: price);
  }

  final int rooms;
  final int bedsPerRoom;
  final int rentPerBedInr;

  int get beds => rooms * bedsPerRoom;

  /// Room names: Room 1, Room 2…
  List<String> get roomLabels => [
    for (var i = 1; i <= rooms; i++) 'Room $i',
  ];
}

/// Creates the planned rooms, each with its open beds, through the same
/// [PgManageGateway.addRoom] the "Add a room" sheet uses.
Future<void> setUpPgRooms(
  PgManageGateway gateway,
  String propertyId,
  PgPlan plan,
) async {
  for (final label in plan.roomLabels) {
    await gateway.addRoom(
      propertyId,
      label: label,
      sharing: plan.bedsPerRoom,
      rentPerBedInr: plan.rentPerBedInr,
    );
  }
}

/// The listing's plan for one PG, read from its own `wizard:pg` feature row.
/// Null without the database, on any error, or when the plan is incomplete.
final pgPlanProvider = FutureProvider.autoDispose.family<PgPlan?, String>((
  ref,
  propertyId,
) async {
  final config = ref.watch(appConfigProvider);
  if (!config.connectsToSupabase ||
      ref.watch(forceDemoModeProvider) ||
      !isUuid(propertyId)) {
    return null;
  }
  try {
    final row = await Supabase.instance.client
        .from('property_features')
        .select('value')
        .eq('property_id', propertyId)
        .eq('feature_key', 'wizard:pg')
        .maybeSingle();
    final value = row?['value'];
    return PgPlan.of(parseListingPg(value is String ? value : null));
  } on Object {
    return null;
  }
});
