import 'dart:convert';

import 'package:homizi/features/trust/user_badges.dart';

/// Paying-guest terms the PG owner saved in the wizard (`wizard:pg`).
class ListingPg {
  const ListingPg({
    this.single,
    this.double,
    this.triple,
    this.meals,
    this.gender = '',
    this.curfew = '',
    this.rules = '',
    this.visitors = '',
    this.rooms,
    this.bedsPerRoom,
  });

  /// Monthly rent per bed. Null when that sharing is not offered.
  final int? single;
  final int? double;
  final int? triple;

  /// True when meals are included. Null when the owner did not say.
  final bool? meals;

  /// `girls`, `boys`, or `any`. Empty when not said.
  final String gender;
  final String curfew;
  final String rules;

  /// `not_allowed`, `common_area`, or `allowed`. Empty when not said.
  final String visitors;

  /// Rooms in the PG and beds in each. Null when the owner did not say.
  final int? rooms;
  final int? bedsPerRoom;

  /// Rooms times beds per room. Null unless both were given.
  int? get beds {
    final r = rooms;
    final b = bedsPerRoom;
    return r != null && b != null ? r * b : null;
  }

  String get visitorsLabel => switch (visitors) {
    'not_allowed' => 'No visitors',
    'common_area' => 'Visitors in the common area',
    'allowed' => 'Visitors allowed',
    _ => '',
  };

  int? get lowest {
    final prices = [single, double, triple].whereType<int>().toList()..sort();
    return prices.isEmpty ? null : prices.first;
  }

  String get genderLabel => switch (gender) {
    'girls' || 'female' => 'Girls only',
    'boys' || 'male' => 'Boys only',
    'any' || 'coed' || 'co_living' => 'Boys and girls',
    _ => '',
  };

  String get mealsLabel => switch (meals) {
    true => 'Meals included',
    false => 'No meals',
    null => '',
  };

  bool get isEmpty =>
      lowest == null &&
      meals == null &&
      gender.isEmpty &&
      curfew.isEmpty &&
      rules.isEmpty &&
      visitors.isEmpty &&
      rooms == null &&
      bedsPerRoom == null;
}

/// Reads the `wizard:pg` JSON. Returns null for blank or broken JSON.
ListingPg? parseListingPg(String? raw) {
  final text = (raw ?? '').trim();
  if (text.isEmpty) {
    return null;
  }
  Object? decoded;
  try {
    decoded = jsonDecode(text);
  } on FormatException {
    return null;
  }
  if (decoded is! Map) {
    return null;
  }
  int? price(Object? value) {
    final parsed = value is num
        ? value.toInt()
        : int.tryParse('${value ?? ''}'.replaceAll(RegExp('[^0-9]'), ''));
    return parsed != null && parsed > 0 ? parsed : null;
  }

  String text0(Object? value) => value is String ? value.trim() : '';
  int? count(Object? value, int max) {
    final parsed = value is num
        ? value.toInt()
        : int.tryParse('${value ?? ''}');
    return parsed != null && parsed > 0 && parsed <= max ? parsed : null;
  }

  final meals = decoded['meals'];
  final pg = ListingPg(
    single: price(decoded['single']),
    double: price(decoded['double']),
    triple: price(decoded['triple']),
    meals: meals is bool
        ? meals
        : (meals == 'yes' ? true : (meals == 'no' ? false : null)),
    gender: text0(decoded['gender']),
    curfew: text0(decoded['curfew']),
    rules: text0(decoded['rules']),
    visitors: text0(decoded['visitors']),
    rooms: count(decoded['rooms'], 500),
    bedsPerRoom: count(decoded['beds_per_room'], 12),
  );
  return pg.isEmpty ? null : pg;
}

/// A nearby place the host saved on the listing.
///
/// [km] is the distance the host entered. Callers must not invent one.
class ListingNearby {
  const ListingNearby({
    required this.kind,
    required this.name,
    required this.km,
    this.minutes,
  });

  /// metro, station, train, supermarket, hospital, or gym.
  final String kind;
  final String name;
  final double km;
  final int? minutes;
}

/// `name|km|minutes` as stored on `near:<kind>` feature rows.
///
/// Returns null when the distance was not saved. A missing distance is not
/// filled in.
ListingNearby? parseListingNearby(String kind, String raw) {
  final parts = raw.split('|');
  if (parts.length < 2) {
    return null;
  }
  final name = parts[0].trim();
  final km = double.tryParse(parts[1].trim());
  if (name.isEmpty || km == null || km <= 0) {
    return null;
  }
  final minutes = parts.length > 2 ? int.tryParse(parts[2].trim()) : null;
  return ListingNearby(
    kind: kind.trim(),
    name: name,
    km: km,
    minutes: minutes != null && minutes > 0 ? minutes : null,
  );
}

/// Public listing shape used by the demo client.
/// Contact fields are intentionally absent. The server function
/// `get_contact_visibility` is the only place a phone or email may appear.
class Listing {
  const Listing({
    required this.id,
    required this.hostUserId,
    required this.title,
    required this.city,
    required this.locality,
    required this.rentInr,
    required this.depositInr,
    required this.furnishing,
    required this.propertyType,
    required this.hostDisplayName,
    required this.amenities,
    required this.summary,
    this.bedrooms = 2,
    this.bedroomsGiven = true,
    this.maintenanceInr = 0,
    this.brokerageInr = 0,
    this.occupancyMax = 1,
    this.availableFromIso,
    this.restrictions = const [],
    this.suitability = const [],
    this.friendlyTags = const [],
    this.photoAssets = const [],
    this.hostAvatarUrl,
    this.hostVerified = false,
    this.hostOccupation = '',
    this.hostKind = 'Host',
    this.demoReciprocal = false,
    this.trust = const UserBadges(),
    this.replyWithinHours,
    this.areaSqft,
    this.preferredTenants = const [],
    this.parking = false,
    this.petsAllowed = false,
    this.nonVegAllowed = false,
    this.gatedSociety = false,
    this.floorNo,
    this.totalFloors,
    this.photoCountOverride,
    this.publishedAtIso,
    this.approxLatitude,
    this.approxLongitude,
    this.listingVerified = false,
    this.bathroom = '',
    this.bathrooms,
    this.leaseMonths,
    this.nearbyPlaces = const [],
    this.pg,
  });

  final String id;
  final String hostUserId;
  final String title;
  final String city;
  final String locality;
  final int rentInr;
  final int depositInr;
  final int maintenanceInr;
  final int brokerageInr;
  final int occupancyMax;

  /// `yyyy-mm-dd` when the home is free. Null means it is free now.
  final String? availableFromIso;
  final List<String> restrictions;
  final List<String> suitability;

  /// Host-declared tags such as couple_friendly or lgbtq_friendly.
  final List<String> friendlyTags;
  final String furnishing;
  final String propertyType;
  final String hostDisplayName;
  final List<String> amenities;
  final String summary;
  final int bedrooms;

  /// False when the home never said how many bedrooms it has. [bedrooms]
  /// is then 0 and no BHK is shown.
  final bool bedroomsGiven;

  /// Bundled demo photos, or absolute https URLs from the seed catalog.
  final List<String> photoAssets;

  /// Profile image. An absolute URL or a bundled asset path.
  final String? hostAvatarUrl;
  final bool hostVerified;
  final String hostOccupation;

  /// Owner, flatmate, or host. A claim, not a government check.
  final String hostKind;

  /// Demo-only flag so the matches screen can illustrate a reciprocal like.
  final bool demoReciprocal;

  /// Phone, email, profile, and the demo ID badge. Contact values are absent.
  final UserBadges trust;

  /// Server-computed mean reply time, in hours. Null when there is no reply yet.
  final int? replyWithinHours;

  /// Built-up area. Null when the host has not entered it.
  final int? areaSqft;

  /// `family`, `bachelors`, `female`, or `any`.
  final List<String> preferredTenants;
  final bool parking;
  final bool petsAllowed;
  final bool nonVegAllowed;
  final bool gatedSociety;
  final int? floorNo;
  final int? totalFloors;

  /// Usable photo count from the server. Demo cards use [photoAssets].
  final int? photoCountOverride;

  /// When the home was published, `yyyy-mm-dd` or a full timestamp.
  final String? publishedAtIso;

  /// Locality-level public point. Never a building coordinate.
  final double? approxLatitude;
  final double? approxLongitude;

  /// The listing itself was reviewed. Separate from the owner's identity check.
  final bool listingVerified;

  /// attached, private, or shared. Empty means the host has not said.
  final String bathroom;

  /// How many bathrooms the host said the home has. Null when not said.
  final int? bathrooms;

  /// Minimum lease in months. Null means the host has not said.
  final int? leaseMonths;

  /// Places the host saved. Empty when none were saved.
  final List<ListingNearby> nearbyPlaces;

  /// PG sharing prices, meals, gender, curfew and rules. Null for other homes.
  final ListingPg? pg;

  String get heroTag => 'listing-hero-$id';

  int get photoCount => photoCountOverride ?? photoAssets.length;

  DateTime? get publishedAt {
    final value = publishedAtIso;
    if (value == null || value.length < 10) {
      return null;
    }
    return DateTime.tryParse(value);
  }

  String get preferredTenantsLabel {
    final labels = [
      for (final key in preferredTenants) preferredTenantLabel(key),
    ];
    return labels.join(', ');
  }

  DateTime? get availableOn {
    final value = availableFromIso;
    if (value == null || value.length < 10) {
      return null;
    }
    final parts = value.substring(0, 10).split('-');
    if (parts.length != 3) {
      return null;
    }
    final year = int.tryParse(parts[0]);
    final month = int.tryParse(parts[1]);
    final day = int.tryParse(parts[2]);
    if (year == null || month == null || day == null) {
      return null;
    }
    return DateTime(year, month, day);
  }

  String get bhkLabel {
    if (propertyType == 'pg' || pg != null) {
      return 'PG';
    }
    if (propertyType == 'studio' || (bedroomsGiven && bedrooms <= 0)) {
      return 'Studio';
    }
    if (propertyType == 'shared_room') {
      return 'Shared room';
    }
    if (propertyType == 'private_room') {
      return 'Private room';
    }
    if (propertyType == 'room_in_2bhk') {
      return '1 room in 2BHK';
    }
    if (propertyType == 'room_in_3bhk') {
      return '1 room in 3BHK';
    }
    if (propertyType == 'room_in_4bhk') {
      return '1 room in 4BHK';
    }
    if (!bedroomsGiven) {
      return '';
    }
    return '$bedrooms BHK';
  }

  /// "2 BHK · Furnished", leaving out any part the home did not give.
  String get specLine => [
    bhkLabel,
    furnishingLabel,
  ].where((part) => part.trim().isNotEmpty).join(' · ');

  String get furnishingLabel => switch (furnishing) {
    'unfurnished' => 'Unfurnished',
    'semi_furnished' => 'Semi-furnished',
    'furnished' => 'Furnished',
    _ => furnishing,
  };

  String get propertyTypeLabel => propertyTypeLabelOf(propertyType);

  Listing withTrust(UserBadges trust, {int? replyWithinHours}) {
    return Listing(
      id: id,
      hostUserId: hostUserId,
      title: title,
      city: city,
      locality: locality,
      rentInr: rentInr,
      depositInr: depositInr,
      maintenanceInr: maintenanceInr,
      brokerageInr: brokerageInr,
      occupancyMax: occupancyMax,
      availableFromIso: availableFromIso,
      restrictions: restrictions,
      suitability: suitability,
      friendlyTags: friendlyTags,
      furnishing: furnishing,
      propertyType: propertyType,
      hostDisplayName: hostDisplayName,
      amenities: amenities,
      summary: summary,
      bedrooms: bedrooms,
      bedroomsGiven: bedroomsGiven,
      photoAssets: photoAssets,
      hostAvatarUrl: hostAvatarUrl,
      hostVerified: hostVerified,
      hostOccupation: hostOccupation,
      hostKind: hostKind,
      demoReciprocal: demoReciprocal,
      trust: trust,
      replyWithinHours: replyWithinHours ?? this.replyWithinHours,
      areaSqft: areaSqft,
      preferredTenants: preferredTenants,
      parking: parking,
      petsAllowed: petsAllowed,
      nonVegAllowed: nonVegAllowed,
      gatedSociety: gatedSociety,
      floorNo: floorNo,
      totalFloors: totalFloors,
      photoCountOverride: photoCountOverride,
      publishedAtIso: publishedAtIso,
      approxLatitude: approxLatitude,
      approxLongitude: approxLongitude,
      listingVerified: listingVerified,
      bathroom: bathroom,
      bathrooms: bathrooms,
      leaseMonths: leaseMonths,
      nearbyPlaces: nearbyPlaces,
      pg: pg,
    );
  }

  Map<String, Object?> toPublicJson() {
    return {
      'id': id,
      'hostUserId': hostUserId,
      'title': title,
      'city': city,
      'locality': locality,
      'rentInr': rentInr,
      'depositInr': depositInr,
      'maintenanceInr': maintenanceInr,
      'brokerageInr': brokerageInr,
      'furnishing': furnishing,
      'propertyType': propertyType,
      'hostDisplayName': hostDisplayName,
      'amenities': amenities,
      'restrictions': restrictions,
      'suitability': suitability,
      'friendlyTags': friendlyTags,
      'summary': summary,
      if (areaSqft != null) 'areaSqft': areaSqft,
      'preferredTenants': preferredTenants,
      'photoCount': photoCount,
      'approxLatitude': ?approxLatitude,
      'approxLongitude': ?approxLongitude,
    };
  }
}

/// "Posted 2 days ago" from the publish time. Empty when it is not known.
String listingPostedLabel(DateTime? at, DateTime now) {
  if (at == null) {
    return '';
  }
  final days = now.difference(at.toLocal()).inDays;
  if (days <= 0) {
    return 'Posted today';
  }
  if (days == 1) {
    return 'Posted yesterday';
  }
  if (days < 30) {
    return 'Posted $days days ago';
  }
  final months = days ~/ 30;
  if (months < 12) {
    return months == 1 ? 'Posted a month ago' : 'Posted $months months ago';
  }
  return 'Posted over a year ago';
}

const preferredTenantKeys = <String>['family', 'bachelors', 'female', 'any'];

const filterPropertyTypes = <String>[
  'apartment',
  'independent_house',
  'villa',
  'pg',
  'studio',
  'shared_room',
  'private_room',
  'room_in_2bhk',
  'room_in_3bhk',
  'room_in_4bhk',
];

String propertyTypeLabelOf(String propertyType) => switch (propertyType) {
  'apartment' => 'Apartment',
  'independent_house' => 'Independent house',
  'villa' => 'Villa',
  'pg' => 'PG',
  'private_room' => 'Private room',
  'shared_room' => 'Shared room',
  'studio' => 'Studio',
  'room_in_2bhk' => '1 room in 2BHK',
  'room_in_3bhk' => '1 room in 3BHK',
  'room_in_4bhk' => '1 room in 4BHK',
  _ => propertyType,
};

/// Host tags shown as chips on cards and the detail page.
const listingFriendlyTagKeys = <String>['couple_friendly', 'lgbtq_friendly'];

String listingFriendlyTagLabel(String key) => switch (key) {
  'couple_friendly' => 'Couple friendly',
  'lgbtq_friendly' => 'LGBTQ+ friendly',
  _ => key,
};

const furnishingLevels = <String>['unfurnished', 'semi_furnished', 'furnished'];

String preferredTenantLabel(String key) => switch (key) {
  'family' => 'Family',
  'bachelors' => 'Bachelors',
  'female' => 'Women',
  'any' => 'Any',
  _ => key,
};
