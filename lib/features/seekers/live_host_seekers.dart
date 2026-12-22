import 'package:homizi/core/ids/uuid_id.dart';
import 'package:homizi/core/media/avatar_ref.dart';
import 'package:homizi/core/supabase/missing_relation.dart';
import 'package:homizi/features/fit/fit_result.dart';
import 'package:homizi/features/fit/host_fit_rpc.dart';
import 'package:homizi/features/owner/owner_gateway.dart';
import 'package:homizi/features/owner/owner_models.dart';
import 'package:homizi/features/seekers/domain/host_property.dart';
import 'package:homizi/features/seekers/domain/seeker_profile.dart';
import 'package:homizi/features/seekers/host_match_deck.dart';
import 'package:homizi/features/seekers/host_seeker_cards.dart';
import 'package:homizi/features/seekers/host_seeker_score.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// One row of `seeker_fit_reasons_for_host`: the rules engine's score for a
/// seeker against the host's home, with the owner-safe factors behind it.
/// Nothing here is scored on the device.
class LiveSeekerFit {
  const LiveSeekerFit({
    required this.userId,
    required this.listingId,
    required this.score,
    required this.missesMust,
    this.result,
  });

  final String userId;
  final String listingId;
  final int score;
  final bool missesMust;

  /// The same row with its factors, for the reasons an owner reads.
  final FitResult? result;
}

/// The host's own homes (`list_my_listings`), the live seekers they can see
/// (`host_live_seekers`) and the engine's score for each
/// (`seeker_fit_for_host`).
class LiveHostSeekers {
  const LiveHostSeekers({
    required this.properties,
    required this.seekers,
    required this.fits,
    this.fitsByHome = const {},
  });

  final List<HostProperty> properties;
  final List<SeekerPublicProfile> seekers;

  /// Each seeker's best home (`seeker_fit_reasons_for_host`).
  final Map<String, LiveSeekerFit> fits;

  /// Each seeker's score for each of the host's homes in their city
  /// (`seeker_fit_by_home_for_host`), keyed by [homeFitKey]. Empty before
  /// that function is on the database: then only the best home has a score.
  final Map<String, LiveSeekerFit> fitsByHome;
}

/// The [LiveHostSeekers.fitsByHome] key for a seeker and a home.
String homeFitKey(String userId, String listingId) => '$userId|$listingId';

/// The score for [userId] on [listingId]: the per-home row when there is
/// one, else the best-home row when it is for that home.
LiveSeekerFit? liveFitFor({
  required String userId,
  required String listingId,
  required Map<String, LiveSeekerFit> fits,
  Map<String, LiveSeekerFit> fitsByHome = const {},
}) {
  final byHome = fitsByHome[homeFitKey(userId, listingId)];
  if (byHome != null) {
    return byHome;
  }
  final best = fits[userId];
  return best != null && best.listingId == listingId ? best : null;
}

Map<String, LiveSeekerFit> _fitsFromRows(
  Iterable<Map<String, dynamic>> rows,
) {
  final out = <String, LiveSeekerFit>{};
  for (final row in rows) {
    final user = '${row['user_id'] ?? ''}';
    final listing = '${row['listing_id'] ?? ''}';
    final score = row['score'];
    if (!isUuid(user) || !isUuid(listing) || score is! num) {
      continue;
    }
    out[homeFitKey(user, listing)] = LiveSeekerFit(
      userId: user,
      listingId: listing,
      score: score.round(),
      missesMust: row['misses_must'] == true,
      result: fitResultFromRow(row, kind: 'seeker'),
    );
  }
  return out;
}

/// A home the owner owns, for the picker. Only real fields: the title they
/// typed, else the place, else the city.
HostProperty hostPropertyForOwnerListing(OwnerListing home) {
  final title = home.title.trim();
  final locality = home.locality.trim();
  final city = home.city.trim();
  final label = title.isNotEmpty
      ? title
      : locality.isNotEmpty
      ? locality
      : city;
  return HostProperty(
    id: home.id,
    label: label,
    city: city,
    locality: locality,
    rentInr: home.rentInr,
    propertyType: '',
    furnishing: '',
    amenities: const [],
    live: home.status == 'published',
  );
}

/// [card] (from `host_seeker_cards`) adds the shown age, the photo URL, the
/// ID badge and the food, smoking and pets answers. Without it the card
/// shows only what `host_live_seekers` sent.
SeekerPublicProfile seekerProfileFromLive(
  HostLiveSeeker seeker, {
  HostSeekerCard? card,
}) {
  final raw = seeker.occupation.trim().isNotEmpty
      ? seeker.occupation.trim()
      : (card?.occupation ?? '').trim();
  final profession = switch (raw) {
    'working_professional' || 'working' => 'working',
    'student' => 'student',
    _ => '',
  };
  final moveIn = seeker.preferences.moveIn ?? card?.moveIn;
  final photo = (card?.photoUrl ?? '').isNotEmpty
      ? card!.photoUrl
      : displayAvatarRef(seeker.photoRef) ?? '';
  return SeekerPublicProfile(
    id: seeker.userId,
    userId: seeker.userId,
    name: seeker.name,
    city: seeker.city,
    localities: seeker.preferences.localities,
    budgetMinInr: seeker.preferences.budgetMinInr ?? 0,
    budgetMaxInr: seeker.preferences.budgetMaxInr ?? 0,
    roomType: seeker.preferences.occupancy == 'shared' ? 'shared' : '',
    furnishing: '',
    amenities: const [],
    seekerKind: 'tenant',
    about: '',
    profession: profession,
    occupation: raw,
    photoAsset: photo,
    moveIn: moveIn,
    moveInLabel: moveIn == null ? '' : _day(moveIn),
    age: card?.age,
    verified: card?.verified ?? false,
    lifestyleKnown: card?.lifestyleKnown ?? false,
    wantsNonVeg: card?.wantsNonVeg ?? false,
    smokes: card?.smokes ?? false,
    hasPets: card?.hasPets ?? false,
  );
}

String _day(DateTime day) {
  const months = [
    'Jan',
    'Feb',
    'Mar',
    'Apr',
    'May',
    'Jun',
    'Jul',
    'Aug',
    'Sep',
    'Oct',
    'Nov',
    'Dec',
  ];
  return '${day.day} ${months[day.month - 1]} ${day.year}';
}

Future<LiveHostSeekers> loadLiveHostSeekers({
  required OwnerGateway owner,
  required SupabaseClient client,
}) async {
  final homes = await owner.myListings();
  final properties = [
    for (final home in homes) hostPropertyForOwnerListing(home),
  ];
  var live = <HostLiveSeeker>[];
  try {
    final raw = await client.rpc<dynamic>('host_live_seekers');
    live = [
      for (final row in raw is List ? raw : const <dynamic>[])
        if (row is Map)
          ?hostSeekerFromRow(
            requirement: Map<String, dynamic>.from(row),
            profile: Map<String, dynamic>.from(row),
          ),
    ];
  } on Object catch (error) {
    if (!isMissingRelation(error)) {
      rethrow;
    }
  }
  final fits = <String, LiveSeekerFit>{};
  final ids = [
    for (final seeker in live)
      if (isUuid(seeker.userId)) seeker.userId,
  ];
  if (ids.isNotEmpty) {
    try {
      final rows = await seekerFitRows(client, ids);
      for (final row in rows) {
        final user = '${row['user_id'] ?? ''}';
        final listing = '${row['listing_id'] ?? ''}';
        final score = row['score'];
        if (!isUuid(user) || !isUuid(listing) || score is! num) {
          continue;
        }
        fits[user] = LiveSeekerFit(
          userId: user,
          listingId: listing,
          score: score.round(),
          missesMust: row['misses_must'] == true,
          result: fitResultFromRow(row, kind: 'seeker'),
        );
      }
    } on Object catch (error) {
      if (!isMissingRelation(error)) {
        rethrow;
      }
    }
  }
  final cards = await loadHostSeekerCards(client, ids);
  var fitsByHome = const <String, LiveSeekerFit>{};
  if (ids.isNotEmpty) {
    try {
      final raw = await client.rpc<dynamic>(
        'seeker_fit_by_home_for_host',
        params: {'p_user_ids': ids},
      );
      fitsByHome = _fitsFromRows([
        for (final row in raw is List ? raw : const <dynamic>[])
          if (row is Map) Map<String, dynamic>.from(row),
      ]);
    } on Object {
      // Not on the database yet: the best-home scores stay.
    }
  }
  return LiveHostSeekers(
    properties: properties,
    seekers: [
      for (final seeker in live)
        seekerProfileFromLive(seeker, card: cards[seeker.userId]),
    ],
    fits: fits,
    fitsByHome: fitsByHome,
  );
}
