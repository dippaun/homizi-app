import 'package:homizi/core/network/daily_limit.dart';
import 'package:homizi/core/widgets/homizi_date_field.dart';
import 'package:homizi/features/discovery/domain/listing.dart';
import 'package:homizi/features/discovery/domain/listing_filters.dart';
import 'package:homizi/features/listings/domain/poster_kind.dart';

const interestRpcParams = <String>['p_target_type', 'p_target_id', 'p_action'];

const mutualMatchRpcParams = <String>['p_other_user_id'];

const contactVisibilityRpcParams = <String>['p_match_id'];

const grantConsentRpcParams = <String>['p_match_id', 'p_scope'];

const revokeConsentRpcParams = <String>['p_match_id'];

const contactShareScopes = <String>['phone', 'email', 'phone_and_email'];

Map<String, dynamic> interestParams({
  required String targetId,
  required String action,
  String targetType = 'property',
}) {
  return {
    'p_target_type': targetType,
    'p_target_id': targetId,
    'p_action': action,
  };
}

Map<String, dynamic> mutualMatchParams(String otherUserId) {
  return {'p_other_user_id': otherUserId};
}

Map<String, dynamic> contactVisibilityParams(String matchId) {
  return {'p_match_id': matchId};
}

String? normalizeContactScope(Object? raw) {
  if (raw is! String) {
    return null;
  }
  final scope = raw.trim().toLowerCase();
  if (contactShareScopes.contains(scope)) {
    return scope;
  }
  return null;
}

Map<String, dynamic> grantContactConsentParams({
  required String matchId,
  required String scope,
}) {
  return {'p_match_id': matchId, 'p_scope': scope};
}

Map<String, dynamic> revokeContactConsentParams(String matchId) {
  return {'p_match_id': matchId};
}

class ConsentRpcResult {
  const ConsentRpcResult({required this.ok, this.error});

  final bool ok;
  final String? error;
}

ConsentRpcResult parseConsentResponse(Object? raw) {
  final body = _map(raw);
  if (body == null || body['ok'] != true) {
    return ConsentRpcResult(ok: false, error: _string(body?['error']));
  }
  return const ConsentRpcResult(ok: true);
}

String consentErrorMessage(String? code) {
  switch (code) {
    case 'unauthenticated':
      return 'Sign in before sharing contact.';
    case 'not_participant':
      return 'You can only share contact on an active match.';
    case 'blocked':
      return 'Contact stays hidden because one of you blocked the other.';
    default:
      return 'The server did not update your contact share.';
  }
}

/// Own share scopes only. Another person's row, and any phone or email
/// stuffed into the payload, are ignored.
Map<String, String> ownSharesFromConsentRows(
  List<Map<String, dynamic>> rows,
  String userId,
) {
  final shares = <String, String>{};
  for (final row in rows) {
    if (row['granted_by'] != userId || row['revoked_at'] != null) {
      continue;
    }
    final matchId = row['match_id'];
    final scope = normalizeContactScope(row['scope']);
    if (matchId is String && scope != null) {
      shares[matchId] = scope;
    }
  }
  return shares;
}

class InterestRpcResult {
  const InterestRpcResult({required this.ok, this.error, this.matchId});

  final bool ok;
  final String? error;
  final String? matchId;
}

class MutualMatchRpcResult {
  const MutualMatchRpcResult({required this.ok, this.error, this.matchId});

  final bool ok;
  final String? error;
  final String? matchId;
}

InterestRpcResult parseInterestResponse(Object? raw) {
  final body = _map(raw);
  if (body == null || body['ok'] != true) {
    return InterestRpcResult(ok: false, error: _string(body?['error']));
  }
  final match = body['match'];
  String? matchId;
  if (match is Map && match['ok'] == true) {
    matchId = _string(match['match_id']);
  }
  return InterestRpcResult(ok: true, matchId: matchId);
}

MutualMatchRpcResult parseMutualMatchResponse(Object? raw) {
  final body = _map(raw);
  if (body == null || body['ok'] != true) {
    return MutualMatchRpcResult(ok: false, error: _string(body?['error']));
  }
  return MutualMatchRpcResult(ok: true, matchId: _string(body['match_id']));
}

String interestErrorMessage(String? code) {
  switch (code) {
    case 'unauthenticated':
      return 'Sign in before continuing.';
    case 'not_found':
      return 'That listing is not available.';
    case 'not_visible':
      return 'That listing is not published.';
    case 'self':
      return 'You cannot like your own listing.';
    case 'blocked':
      return 'This person is blocked.';
    case 'rate_limited':
      return 'Too many actions. Try again in a little while.';
    case 'daily_limit':
      return dailyLikesMessage;
    default:
      return 'The server did not record that action.';
  }
}

/// Columns the explore feed may select. Street address and contact stay out.
/// Select list for a property search. Photos-only and bedroom filters are
/// inner embeds so rows that miss them never leave the database.
String listingSearchSelect(ListingFilters filters) {
  final parts = <String>[...publicListingColumns];
  if (bedroomConstraint(filters).active) {
    parts.add('property_features!inner(feature_key,value)');
  }
  if (filters.photosOnly) {
    parts.add('property_photos!inner(id)');
  }
  return parts.join(', ');
}

const publicListingColumns = <String>[
  'id',
  'host_user_id',
  'title',
  'locality',
  'city',
  'rent_inr',
  'deposit_inr',
  'maintenance_inr',
  'brokerage_inr',
  'furnishing',
  'property_type',
  'occupancy_max',
  'available_from',
  'published_at',
  'area_sqft',
  'preferred_tenants',
  'parking',
  'pets_allowed',
  'non_veg_allowed',
  'gated_society',
  'floor_no',
  'total_floors',
  'approx_latitude',
  'approx_longitude',
  'listing_verified',
  'listed_by',
];

const privateListingKeys = <String>{
  'phone',
  'email',
  'address_line',
  'landmark',
  'latitude',
  'longitude',
  'aadhaar',
  'date_of_birth',
};

/// Public card fields only. Street address and contact columns are ignored.
Listing listingFromPropertyRow(
  Map<String, dynamic> row, {
  required String hostName,
  List<Map<String, dynamic>> features = const [],
  bool hostVerified = false,
  int? photoCount,
  List<String> photoAssets = const [],
  String? hostAvatarUrl,
}) {
  final grouped = _featureGroups(features);
  final bedrooms = int.tryParse(grouped.bedrooms ?? '');
  final tenants = [
    for (final item in _stringList(row['preferred_tenants']))
      if (preferredTenantKeys.contains(item)) item,
  ];
  return Listing(
    id: _string(row['id']) ?? '',
    hostUserId: _string(row['host_user_id']) ?? '',
    title: _string(row['title']) ?? 'Home',
    city: _string(row['city']) ?? '',
    locality: _string(row['locality']) ?? '',
    rentInr: _asInt(row['rent_inr']),
    depositInr: _asInt(row['deposit_inr']),
    maintenanceInr: _asInt(row['maintenance_inr']),
    brokerageInr: _asInt(row['brokerage_inr']),
    occupancyMax: _occupancy(row['occupancy_max']),
    availableFromIso:
        _isoDate(row['available_from']) ??
        homiziDayIso(_featureValue(features, 'wizard:possession') ?? ''),
    // A missing value stays empty and the card hides that row.
    furnishing: _string(row['furnishing']) ?? '',
    propertyType: _string(row['property_type']) ?? '',
    hostDisplayName: hostName.trim().isNotEmpty
        ? hostName.trim()
        : _pgName(row, features) ?? 'Host',
    amenities: grouped.amenities,
    restrictions: grouped.restrictions,
    suitability: grouped.suitability,
    friendlyTags: grouped.friendlyTags,
    bedrooms: bedrooms ?? _impliedBedrooms(_string(row['property_type'])) ?? 0,
    bedroomsGiven:
        bedrooms != null ||
        _impliedBedrooms(_string(row['property_type'])) != null,
    summary:
        'Published home. The street address and contact details are not on this card.',
    hostVerified: hostVerified,
    photoAssets: photoAssets,
    hostAvatarUrl: hostAvatarUrl,
    areaSqft: _positiveOrNull(row['area_sqft']),
    preferredTenants: tenants,
    parking: row['parking'] == true,
    petsAllowed: row['pets_allowed'] == true,
    nonVegAllowed: row['non_veg_allowed'] == true,
    gatedSociety: row['gated_society'] == true,
    floorNo: _nullableInt(row['floor_no']),
    totalFloors: _nullableInt(row['total_floors']),
    photoCountOverride: photoCount,
    publishedAtIso: _timestamp(row['published_at']),
    approxLatitude: _approx(row['approx_latitude']),
    approxLongitude: _approx(row['approx_longitude']),
    listingVerified: row['listing_verified'] == true,
    hostKind: posterKindLabel(
      posterKindFromSignals(
        stored: _featureValue(features, 'wizard:poster'),
        listedBy: _string(row['listed_by']),
        propertyType: _string(row['property_type']),
      ),
    ),
    demoReciprocal: _koramangalaDemo(
      id: _string(row['id']) ?? '',
      title: _string(row['title']) ?? '',
    ),
    nearbyPlaces: listingNearbyFromFeatures(features),
    pg: parseListingPg(_featureValue(features, 'wizard:pg')),
    // The wizard's washroom answer (separate or shared) fills Baths.
    bathroom: _featureValue(features, 'wizard:wc') ?? '',
    bathrooms: listingBathroomCount(_featureValue(features, 'wizard:baths')),
  );
}

/// A PG with no public owner name shows the PG's own name, not "Host".
String? _pgName(Map<String, dynamic> row, List<Map<String, dynamic>> features) {
  final pg =
      row['listed_by'] == 'pg' ||
      row['property_type'] == 'pg' ||
      _featureValue(features, 'wizard:poster') == 'pg';
  if (!pg) {
    return null;
  }
  final name = (_featureValue(features, 'wizard:tower') ?? '').trim();
  return name.isEmpty ? null : name;
}

/// Host-saved `near:<kind>` rows. A row without a distance is dropped.
List<ListingNearby> listingNearbyFromFeatures(
  List<Map<String, dynamic>> features,
) {
  final places = <ListingNearby>[];
  for (final row in features) {
    final key = _string(row['feature_key']) ?? '';
    if (!key.startsWith('near:')) {
      continue;
    }
    final place = parseListingNearby(
      key.substring('near:'.length),
      _string(row['value']) ?? '',
    );
    if (place != null) {
      places.add(place);
    }
  }
  return places;
}

class PreciseAddress {
  const PreciseAddress.hidden()
    : revealed = false,
      line = null,
      landmark = null,
      exactLatitude = null,
      exactLongitude = null;

  const PreciseAddress.revealed({
    required this.line,
    this.landmark,
    this.exactLatitude,
    this.exactLongitude,
  }) : revealed = true;

  final bool revealed;
  final String? line;
  final String? landmark;

  /// Building point from private details. Null until a visit is agreed.
  final double? exactLatitude;
  final double? exactLongitude;

  bool get showsLine => revealed && line != null && line!.trim().isNotEmpty;

  bool get showsExactPoint =>
      revealed && exactLatitude != null && exactLongitude != null;
}

/// Address text is kept only when the server says the visit gate is open.
PreciseAddress parsePreciseAddress(Object? raw) {
  final body = _map(raw);
  if (body == null || body['revealed'] != true || body['ok'] == false) {
    return const PreciseAddress.hidden();
  }
  final line = _string(body['address_line'])?.trim();
  if (line == null || line.isEmpty) {
    return const PreciseAddress.hidden();
  }
  final landmark = _string(body['landmark'])?.trim();
  return PreciseAddress.revealed(
    line: line,
    landmark: landmark == null || landmark.isEmpty ? null : landmark,
    exactLatitude: _approx(body['latitude']),
    exactLongitude: _approx(body['longitude']),
  );
}

Map<String, dynamic>? _map(Object? raw) {
  if (raw is Map<String, dynamic>) {
    return raw;
  }
  if (raw is Map) {
    return raw.map((key, value) => MapEntry(key.toString(), value));
  }
  return null;
}

String? _string(Object? value) => value is String ? value : null;

/// The wizard's `wizard:baths` answer. Null when blank or not 0 to 20.
int? listingBathroomCount(String? raw) {
  final value = int.tryParse((raw ?? '').trim());
  return value != null && value >= 0 && value <= 20 ? value : null;
}

String? _featureValue(List<Map<String, dynamic>> features, String key) {
  for (final row in features) {
    if (row['feature_key'] == key && row['value'] is String) {
      return row['value'] as String;
    }
  }
  return null;
}

class _FeatureGroups {
  const _FeatureGroups({
    required this.amenities,
    required this.restrictions,
    required this.suitability,
    required this.friendlyTags,
    this.bedrooms,
  });

  final List<String> amenities;
  final List<String> restrictions;
  final List<String> suitability;
  final List<String> friendlyTags;
  final String? bedrooms;
}

_FeatureGroups _featureGroups(List<Map<String, dynamic>> features) {
  final amenities = <String>[];
  final restrictions = <String>[];
  final suitability = <String>[];
  final friendlyTags = <String>[];
  String? bedrooms;
  for (final row in features) {
    final key = _string(row['feature_key']) ?? '';
    final value = _string(row['value']) ?? '';
    if (key == 'bedrooms') {
      bedrooms = value;
    } else if (key.startsWith('amenity:')) {
      amenities.add(_featureLabel(key.substring('amenity:'.length)));
    } else if (key.startsWith('restriction:')) {
      restrictions.add(_featureLabel(key.substring('restriction:'.length)));
    } else if (key == 'wizard:smoking') {
      if (value == 'no') {
        restrictions.add('No smoking');
      } else if (value == 'yes') {
        restrictions.add('Smoking allowed');
      }
    } else if (key == 'wizard:schedule') {
      switch (value) {
        case 'early':
          restrictions.add('Early schedule');
        case 'flexible':
          restrictions.add('Flexible schedule');
        case 'night':
          restrictions.add('Night schedule');
      }
    } else if (key.startsWith('suitability:')) {
      suitability.add(_featureLabel(key.substring('suitability:'.length)));
    } else if (key.startsWith('tag:')) {
      final tag = key.substring('tag:'.length);
      if (listingFriendlyTagKeys.contains(tag)) {
        friendlyTags.add(tag);
      }
    }
  }
  return _FeatureGroups(
    amenities: amenities,
    restrictions: restrictions,
    suitability: suitability,
    friendlyTags: friendlyTags,
    bedrooms: bedrooms,
  );
}

String _featureLabel(String key) => switch (key) {
  'lift' => 'Lift',
  'power_backup' => 'Power backup',
  'parking' => 'Parking',
  'wifi' => 'Wifi',
  'washing_machine' => 'Washing machine',
  'water_purifier' => 'Water purifier',
  'balcony' => 'Balcony',
  'security' => 'Security',
  'gym' => 'Gym',
  'wardrobes' => 'Wardrobes',
  'no_pets' => 'No pets',
  'no_smoking' => 'No smoking',
  'no_parties' => 'No loud parties',
  'family' => 'Family',
  'working_professionals' => 'Working professionals',
  'students' => 'Students',
  'couple' => 'Couple',
  _ => key,
};

/// Bedrooms a property type states by itself. Null when the type does not
/// say, so nothing is guessed.
int? _impliedBedrooms(String? propertyType) {
  return switch (propertyType) {
    'studio' => 0,
    'shared_room' || 'private_room' => 1,
    'room_in_2bhk' => 2,
    'room_in_3bhk' => 3,
    'room_in_4bhk' => 4,
    _ => null,
  };
}

int _occupancy(Object? value) {
  final amount = _asInt(value);
  if (amount < 1) {
    return 1;
  }
  return amount;
}

String? _isoDate(Object? value) {
  final text = _string(value);
  if (text == null || text.length < 10) {
    return null;
  }
  return text.substring(0, 10);
}

String? _timestamp(Object? value) {
  if (value is DateTime) {
    return value.toUtc().toIso8601String();
  }
  final text = _string(value);
  if (text == null || text.length < 10) {
    return null;
  }
  return text;
}

/// Public map coordinate. Ignores the private `latitude` / `longitude` keys.
double? _approx(Object? value) {
  final number = switch (value) {
    final num n => n.toDouble(),
    final String text => double.tryParse(text),
    _ => null,
  };
  if (number == null || number.isNaN || number.isInfinite) {
    return null;
  }
  return number;
}

int _asInt(Object? value) {
  if (value is int) {
    return value;
  }
  if (value is num) {
    return value.toInt();
  }
  return 0;
}

int? _nullableInt(Object? value) {
  if (value == null) {
    return null;
  }
  if (value is int) {
    return value;
  }
  if (value is num) {
    return value.toInt();
  }
  return null;
}

int? _positiveOrNull(Object? value) {
  final amount = _nullableInt(value);
  if (amount == null || amount <= 0) {
    return null;
  }
  return amount;
}

bool _koramangalaDemo({required String id, required String title}) {
  const ids = {
    'lst_koramangala',
    '22222222-2222-4222-8222-222222222201',
    'b1019101-0000-4000-8000-000000000101',
  };
  return ids.contains(id) ||
      title.trim().toLowerCase() == 'sunlit 2bhk in koramangala';
}

List<String> _stringList(Object? value) {
  if (value is! List) {
    return const [];
  }
  return [
    for (final item in value)
      if (item is String && item.isNotEmpty) item,
  ];
}
