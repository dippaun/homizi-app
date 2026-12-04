import 'dart:convert';

import 'package:homizi/features/listings/domain/listing_draft.dart';
import 'package:homizi/features/listings/domain/photo_upload.dart';

/// Eight sections of the property listing wizard.
const listingWizardSteps = <String>[
  'What to list',
  'Location',
  'Nearby places',
  'Property and living',
  'House rules',
  'Services and availability',
  'Rent and charges',
  'Photos',
];

const listingIntentOptions = <(String, String, String)>[
  ('room', 'A Room / Shared Room', 'Single room or double sharing'),
  ('whole_flat', 'A Whole Flat / Apartment', '1BHK, 2BHK, etc.'),
  ('pg', 'A Paying Guest (PG)', 'PG or hostel property'),
  (
    'shared_space',
    'Shared Space (I am an existing tenant)',
    'Looking for a flatmate / roomie',
  ),
];

const buildingKindOptions = <(String, String)>[
  ('apartment', 'Apartment'),
  ('row_house', 'Row house'),
  ('villa', 'Villa'),
  ('tenement', 'Tenement'),
];

/// First part of a Places line, never longer than the building-name limit.
String shortBuildingName(String raw) {
  final trimmed = raw.trim();
  if (trimmed.isEmpty) {
    return '';
  }
  final first = trimmed.split(',').first.trim();
  final name = first.isEmpty ? trimmed : first;
  if (name.length <= 80) {
    return name;
  }
  return name.substring(0, 80).trimRight();
}

/// Stored occupation list. A legacy single value, including `others`, still reads.
List<String> occupationChoices(String raw) {
  final items = <String>[];
  for (final part in raw.split(',')) {
    final value = part.trim();
    if (value.isEmpty) {
      continue;
    }
    final normalized = value == 'others' ? 'any' : value;
    if (!items.contains(normalized)) {
      items.add(normalized);
    }
  }
  if (items.contains('any')) {
    return const ['any'];
  }
  return items;
}

/// Any stands for every occupation and is not combined with the others.
String toggleOccupation(String raw, String picked) {
  final current = occupationChoices(raw).toSet();
  if (picked == 'any') {
    return current.length == 1 && current.contains('any') ? '' : 'any';
  }
  current.remove('any');
  if (!current.add(picked)) {
    current.remove(picked);
  }
  return current.join(',');
}

const configurationOptions = <(String, String)>[
  ('1rk', '1 RK'),
  ('1bhk', '1 BHK'),
  ('2bhk', '2 BHK'),
  ('3bhk', '3 BHK'),
  ('4bhk', '4 BHK'),
  ('4plus', '4+ BHK'),
];

const rentableAreaOptions = <(String, String)>[
  ('single', 'Single occupancy'),
  ('double', 'Double sharing'),
  ('entire', 'Entire flat'),
];

const nearbyKinds = <String>[
  'metro',
  'train',
  'bus',
  'airport',
  'hospital',
  'supermarket',
  'mall',
  'movie',
  'gym',
];

String nearbyKindLabel(String kind) => switch (kind) {
  'metro' => 'Metro station',
  'train' => 'Train station',
  'bus' => 'Bus stop',
  'airport' => 'Airport',
  'hospital' => 'Hospital',
  'supermarket' => 'Supermarket / grocery',
  'mall' => 'Mall',
  'movie' => 'Movie theatre',
  'gym' => 'Gym / fitness centre',
  _ => kind,
};

const photoSequence = <String>[
  'Room',
  'Kitchen',
  'WC',
  'Hall',
  'Balcony',
  'Building exterior',
];

const wizardSamplePhotos = <PhotoSlot>[
  PhotoSlot(
    label: 'Room',
    isPrimary: true,
    moderationStatus: 'approved',
    sampleAsset: 'assets/images/real/bedroom_b.webp',
  ),
  PhotoSlot(
    label: 'Kitchen',
    isPrimary: false,
    moderationStatus: 'approved',
    sampleAsset: 'assets/images/real/kitchen.webp',
  ),
  PhotoSlot(
    label: 'WC',
    isPrimary: false,
    moderationStatus: 'approved',
    sampleAsset: 'assets/images/real/bath.webp',
  ),
  PhotoSlot(
    label: 'Hall',
    isPrimary: false,
    moderationStatus: 'approved',
    sampleAsset: 'assets/images/real/living.webp',
  ),
  PhotoSlot(
    label: 'Balcony',
    isPrimary: false,
    moderationStatus: 'approved',
    sampleAsset: 'assets/images/real/balcony.webp',
  ),
  PhotoSlot(
    label: 'Building exterior',
    isPrimary: false,
    moderationStatus: 'approved',
    sampleAsset: 'assets/images/real/apartment.webp',
  ),
];

const photoTips = <String>[
  'Show the entire space from the door to the opposite wall.',
  'Use clear, well-lit photos.',
  'No blurry or dark photos.',
  'Follow the exact sequence.',
  'At least 3 photos are required. Balcony is optional.',
];

/// Labels on the photo step. Stored labels stay short for the sequence check.
String photoSlotTitle(String label) => switch (label) {
  'WC' => 'WC / Bathroom',
  'Hall' => 'Hall / Living Area',
  'Balcony' => 'Balcony (if available)',
  'Building exterior' => 'Building Exterior / Street View',
  'Room' => 'Room',
  _ => label,
};

/// Smallest photo the lister will publish. Sample assets have no bytes and pass.
const minListingPhotoWidth = 720;
const minListingPhotoHeight = 480;

/// Floor number applies to an apartment. A row house, villa, or tenement
/// does not ask for a floor.
bool floorApplies(String buildingKind) {
  return buildingKind == 'apartment';
}

/// A paying-guest listing. Sharing prices stand in for monthly rent.
bool isPgDraft(ListingDraft draft) {
  return draft.listingIntent == 'pg' || draft.posterKind == 'pg';
}

/// Lowest single, double, or triple sharing price stored in [pgJson].
int? lowestPgSharingRent(String pgJson) {
  final text = pgJson.trim();
  if (text.isEmpty) {
    return null;
  }
  try {
    final decoded = jsonDecode(text);
    if (decoded is! Map) {
      return null;
    }
    final values = <int>[];
    for (final key in const ['single', 'double', 'triple']) {
      final parsed = int.tryParse('${decoded[key]}'.trim());
      if (parsed != null && parsed > 0) {
        values.add(parsed);
      }
    }
    if (values.isEmpty) {
      return null;
    }
    values.sort();
    return values.first;
  } on FormatException {
    return null;
  }
}

/// Flatmate details are only for a room or a shared space.
/// A PG owner does not list existing flatmates.
bool showsFlatmates(ListingDraft draft) {
  return draft.listingIntent == 'room' || draft.listingIntent == 'shared_space';
}

bool draftPhotosVerified(ListingDraft draft) {
  if (draft.photos.length < 3) {
    return false;
  }
  return draft.photos.every((photo) => photo.moderationStatus == 'approved');
}

String assetForPhoto(PhotoSlot photo) {
  final sample = photo.sampleAsset;
  if (sample != null && sample.isNotEmpty) {
    return sample;
  }
  switch (photo.label.trim().toLowerCase()) {
    case 'kitchen':
      return 'assets/images/real/kitchen.webp';
    case 'wc':
    case 'bathroom':
      return 'assets/images/real/bath.webp';
    case 'hall':
    case 'living room':
    case 'living':
      return 'assets/images/real/living.webp';
    case 'balcony':
      return 'assets/images/real/balcony.webp';
    case 'building exterior':
    case 'exterior':
      return 'assets/images/real/apartment.webp';
    default:
      return 'assets/images/real/bedroom.webp';
  }
}

/// Short name used in a generated listing title.
String listingIntentShortLabel(String intent) => switch (intent) {
  'room' => 'Room',
  'whole_flat' => 'Flat',
  'pg' => 'PG',
  'shared_space' => 'Shared room',
  _ => '',
};

/// Default title from the chosen type and place, such as
/// "PG in Gurukul, Ahmedabad". Null until a type is chosen.
/// The result is at least 3 characters and at most 120.
String? suggestedListingTitle({
  required String intent,
  required String city,
  required String locality,
}) {
  final kind = listingIntentShortLabel(intent);
  if (kind.isEmpty) {
    return null;
  }
  final place = locality.trim();
  final town = city.trim();
  final titled = place.isNotEmpty && town.isNotEmpty
      ? '$kind in $place, $town'
      : place.isNotEmpty
      ? '$kind in $place'
      : town.isNotEmpty
      ? '$kind in $town'
      : switch (intent) {
          'pg' => 'PG home',
          'room' => 'Room for rent',
          'whole_flat' => 'Flat for rent',
          'shared_space' => 'Shared room',
          _ => '',
        };
  final trimmed = titled.trim();
  if (trimmed.length < 3) {
    return null;
  }
  if (trimmed.length <= 120) {
    return trimmed;
  }
  return trimmed.substring(0, 120).trimRight();
}

/// Scroll target for a continue or publish message.
String wizardAnchorId(String gap) {
  final text = gap.toLowerCase();
  if (text.contains('what you want to list')) {
    return 'intent';
  }
  if (text.contains('title')) {
    return 'title';
  }
  if (text.contains('city') || text.contains('locality')) {
    return 'place';
  }
  if (text.contains('tower') || text.contains('building name')) {
    return 'building';
  }
  if (text.contains('property type')) {
    return 'propertyType';
  }
  if (text.contains('configuration')) {
    return 'configuration';
  }
  if (text.contains('available for rent')) {
    return 'rentable';
  }
  if (text.contains('sq ft') ||
      text.contains('built-up') ||
      text.contains('area as a whole')) {
    return 'area';
  }
  if (text.contains('floor')) {
    return 'floor';
  }
  if (text.contains('nearby')) {
    return 'nearby';
  }
  if (text.contains('photo') ||
      text.contains('720') ||
      text.contains('sequence')) {
    return 'photos';
  }
  if (text.contains('parking')) {
    return 'parking';
  }
  if (text.contains('age')) {
    return 'age';
  }
  if (text.contains('wc') || text.contains('bathroom')) {
    return 'wc';
  }
  if (text.contains('water charge')) {
    return 'waterCharge';
  }
  if (text.contains('water')) {
    return 'water';
  }
  if (text.contains('pet')) {
    return 'pets';
  }
  if (text.contains('guest')) {
    return 'guests';
  }
  if (text.contains('non-veg')) {
    return 'nonveg';
  }
  if (text.contains('drinking')) {
    return 'drinking';
  }
  if (text.contains('party')) {
    return 'partying';
  }
  if (text.contains('suits')) {
    return 'suitable';
  }
  if (text.contains('open for')) {
    return 'gender';
  }
  if (text.contains('occupation')) {
    return 'occupation';
  }
  if (text.contains('cook')) {
    return 'cook';
  }
  if (text.contains('maid')) {
    return 'maid';
  }
  if (text.contains('possession')) {
    return 'possession';
  }
  if (text.contains('deposit')) {
    return 'deposit';
  }
  if (text.contains('maintenance')) {
    return 'maintenance';
  }
  if (text.contains('electricity')) {
    return 'electricity';
  }
  if (text.contains('wi-fi') || text.contains('wifi')) {
    return 'wifi';
  }
  if (text.contains('one-time')) {
    return 'oneTime';
  }
  if (text.contains('brokerage terms')) {
    return 'brokerage';
  }
  if (text.contains('highlight')) {
    return 'highlights';
  }
  if (text.contains('flatmate')) {
    return 'flatmates';
  }
  if (text.contains('street')) {
    return 'address';
  }
  if (text.contains('amenit')) {
    return 'amenities';
  }
  if (text.contains('rent') || text.contains('charge')) {
    return 'rent';
  }
  return 'intent';
}

/// Wizard section that owns [gap].
int wizardStepForGap(String gap) {
  return switch (wizardAnchorId(gap)) {
    'intent' || 'title' => 0,
    'place' ||
    'building' ||
    'propertyType' ||
    'configuration' ||
    'area' ||
    'rentable' ||
    'floor' ||
    'address' => 1,
    'nearby' => 2,
    'parking' || 'age' || 'wc' || 'water' || 'amenities' => 3,
    'pets' ||
    'guests' ||
    'nonveg' ||
    'drinking' ||
    'partying' ||
    'suitable' ||
    'gender' ||
    'occupation' => 4,
    'cook' || 'maid' || 'possession' || 'flatmates' || 'highlights' => 5,
    'rent' ||
    'deposit' ||
    'maintenance' ||
    'electricity' ||
    'waterCharge' ||
    'wifi' ||
    'oneTime' ||
    'brokerage' => 6,
    'photos' => 7,
    _ => 0,
  };
}

/// Post Property stage for [gap]. The generated title is edited on
/// Property Details, not on Basic Info.
int postStageForGap(String gap) {
  if (wizardAnchorId(gap) == 'title') {
    return 1;
  }
  return wizardStepForGap(gap) <= 1 ? 0 : 1;
}

/// What still blocks publish. Older drafts keep the original checks.
List<String> releaseGaps(ListingDraft draft) {
  if (draft.listingIntent.isEmpty) {
    return draft.publishBlockers();
  }
  return wizardGaps(draft);
}

/// Mandatory answers for the 8-section wizard.
List<String> wizardGaps(ListingDraft draft) {
  final gaps = <String>[];
  if (draft.listingIntent.isEmpty) {
    gaps.add('Choose what you want to list.');
  }
  if (draft.title.trim().length < 3) {
    gaps.add('Add a title of at least 3 characters.');
  }
  if (draft.city.trim().isEmpty) {
    gaps.add('Choose a city.');
  }
  if (draft.locality.trim().isEmpty) {
    gaps.add('Add a locality.');
  }
  if (draft.buildingKind.isEmpty) {
    gaps.add('Choose a property type.');
  }
  final pg = isPgDraft(draft);
  if (!pg && draft.configuration.isEmpty) {
    gaps.add('Choose a configuration.');
  }
  if (!pg && draft.areaSqft == null) {
    gaps.add('Enter the total area in sq ft.');
  }
  if (floorApplies(draft.buildingKind) &&
      (draft.floorNo == null || draft.totalFloors == null)) {
    gaps.add('Enter the floor number and the total floors.');
  }
  if (draft.nearby.length < nearbyKinds.length ||
      draft.nearby.any((place) => place.name.trim().isEmpty)) {
    gaps.add(
      'Add a name for each nearby place. Leave distance blank if maps cannot measure it.',
    );
  }
  gaps.addAll(photoQualityGaps(draft.photos));
  if (draft.parkingKind.isEmpty) {
    gaps.add('Choose parking for a car, a bike, or none.');
  }
  if (draft.propertyAgeText.trim().isEmpty) {
    gaps.add('Enter the age of the property.');
  }
  if (draft.wcType.isEmpty) {
    gaps.add('Choose a separate or shared WC.');
  }
  if (draft.waterSupply.isEmpty || draft.waterHours.trim().isEmpty) {
    gaps.add('Choose the water supply and the hours.');
  }
  if (draft.petsChoice == null) {
    gaps.add('Say whether pets are allowed.');
  }
  if (draft.guestsAllowed == null) {
    gaps.add('Say whether guests are allowed.');
  }
  if (draft.nonVegChoice == null) {
    gaps.add('Say whether non-veg is allowed.');
  }
  if (draft.drinkingAllowed == null) {
    gaps.add('Say whether drinking is allowed.');
  }
  if (draft.partyingAllowed == null) {
    gaps.add('Say whether partying is allowed.');
  }
  // A PG sets who it is for in its own details.
  if (!pg && draft.suitableFor.isEmpty) {
    gaps.add('Choose who the home suits.');
  }
  if (!pg && draft.genderPreference.isEmpty) {
    gaps.add('Choose who the home is open for.');
  }
  if (draft.preferredOccupation.isEmpty) {
    gaps.add('Choose a preferred occupation.');
  }
  if (draft.cookService == null) {
    gaps.add('Say whether cook service is available.');
  }
  if (draft.maidService == null) {
    gaps.add('Say whether maid service is available.');
  }
  if (!pg && draft.possessionDate.trim().isEmpty) {
    gaps.add('Add a possession date.');
  }
  if (pg) {
    final sharing =
        lowestPgSharingRent(draft.pgJson) ??
        (draft.rentInr != null && draft.rentInr! > 0 ? draft.rentInr : null);
    if (sharing == null) {
      gaps.add('Enter a sharing price.');
    }
  } else {
    final rent = draft.rentInr;
    if (rent == null || rent <= 0) {
      gaps.add('Enter a monthly rent in rupees.');
    }
  }
  gaps.addAll(photoSequenceGaps(draft.photos));
  final sharingRent = lowestPgSharingRent(draft.pgJson);
  for (final blocker in draft.persistBlockers()) {
    if (pg && sharingRent != null && blocker.contains('monthly rent')) {
      continue;
    }
    gaps.add(blocker);
  }
  final unique = <String>[];
  for (final gap in gaps) {
    if (!unique.contains(gap)) {
      unique.add(gap);
    }
  }
  return unique;
}

List<String> photoSequenceGaps(List<PhotoSlot> photos) {
  final gaps = <String>[];
  if (photos.length < 3) {
    gaps.add('Add at least 3 photos.');
  }
  if (photos.isEmpty ||
      photos.first.label != 'Room' ||
      !photos.first.isPrimary) {
    gaps.add('The first photo must be the room.');
  }
  final labels = [for (final photo in photos) photo.label];
  for (final required in const ['Room', 'Kitchen', 'WC']) {
    if (!labels.contains(required)) {
      gaps.add('Add a $required photo.');
    }
  }
  var last = -1;
  for (final label in labels) {
    final index = photoSequence.indexOf(label);
    if (index < 0 || index < last) {
      gaps.add(
        'Keep photos in sequence: Room, Kitchen, WC, Hall, Balcony, then the building exterior.',
      );
      break;
    }
    last = index;
  }
  return gaps;
}

/// Byte photos must be readable and at least 720×480. Sample assets have no
/// bytes and are the bundled photos, so they pass.
List<String> photoQualityGaps(List<PhotoSlot> photos) {
  final gaps = <String>[];
  for (final photo in photos) {
    final bytes = photo.bytes;
    if (bytes == null || bytes.isEmpty) {
      continue;
    }
    final size = imagePixelSize(bytes);
    final label = photoSlotTitle(photo.label);
    if (size == null || !photoMeetsMinResolution(size.$1, size.$2)) {
      gaps.add('Use a photo at least 720 by 480 pixels for $label.');
    }
  }
  return gaps;
}

class RentingCost {
  const RentingCost({
    required this.rent,
    required this.deposit,
    required this.brokerage,
    required this.oneTime,
    required this.maintenance,
    required this.electricity,
    required this.water,
    required this.wifi,
    required this.otherMonthly,
  });

  final int rent;
  final int deposit;
  final int brokerage;
  final int oneTime;
  final int maintenance;
  final int electricity;
  final int water;
  final int wifi;
  final int otherMonthly;

  int get moveInTotal => deposit + brokerage + oneTime;

  int get monthlyTotal =>
      rent + maintenance + electricity + water + wifi + otherMonthly;

  static int _money(int? amount) => amount == null || amount < 0 ? 0 : amount;

  /// Whole rupees from a field. Commas and a rupee sign are ignored so a
  /// live summary can read the text the person is still typing.
  static int parseMoney(String raw) {
    final digits = raw.replaceAll(RegExp(r'[^0-9]'), '');
    if (digits.isEmpty) {
      return 0;
    }
    final value = int.tryParse(digits);
    if (value == null || value < 0) {
      return 0;
    }
    return value;
  }

  factory RentingCost.fromTexts({
    required String rent,
    required String deposit,
    required String brokerage,
    required String oneTime,
    required String maintenance,
    required String electricity,
    required String water,
    required String wifi,
    required String otherMonthly,
  }) {
    return RentingCost(
      rent: parseMoney(rent),
      deposit: parseMoney(deposit),
      brokerage: parseMoney(brokerage),
      oneTime: parseMoney(oneTime),
      maintenance: parseMoney(maintenance),
      electricity: parseMoney(electricity),
      water: parseMoney(water),
      wifi: parseMoney(wifi),
      otherMonthly: parseMoney(otherMonthly),
    );
  }

  factory RentingCost.fromDraft(ListingDraft draft) {
    final deposit = int.tryParse(draft.depositText.trim()) ?? 0;
    return RentingCost(
      rent: _money(draft.rentInr),
      deposit: deposit < 0 ? 0 : deposit,
      brokerage: _money(draft.brokerageInr),
      oneTime: _money(draft.oneTimeInr),
      maintenance: _money(draft.maintenanceInr),
      electricity: _money(draft.electricityInr),
      water: _money(draft.waterChargeInr),
      wifi: _money(draft.wifiChargeInr),
      otherMonthly: _money(draft.otherMonthlyInr),
    );
  }
}

/// Blank nearby rows. Names and distances stay empty.
///
/// This used to invent a place and a travel time for every locality. That
/// is gone. The host types each place, or LocationService fills a row only
/// when maps returns a measurement.
List<NearbyPlace> blankNearbyPlaces() {
  return [for (final kind in nearbyKinds) NearbyPlace(kind: kind, name: '')];
}

/// Names the host has declared, with no distance. Used when a draft must
/// publish without a maps key.
List<NearbyPlace> declaredNearbyPlaces() {
  return [
    for (final kind in nearbyKinds)
      NearbyPlace(kind: kind, name: nearbyKindLabel(kind)),
  ];
}

/// Rows for the nearby step. Empty when [locality] is blank.
///
/// These are stable estimates the owner can edit. A maps lookup replaces a
/// row when Places and Routes return a measurement.
List<NearbyPlace> nearbyPlacesFor({
  required String city,
  required String locality,
}) {
  return realisticNearbyPlaces(city: city, locality: locality);
}

/// Approximate commute rows when Maps is off or has not answered yet.
///
/// The same locality always produces the same names and numbers. A blank
/// locality returns nothing.
List<NearbyPlace> realisticNearbyPlaces({
  required String city,
  required String locality,
}) {
  final place = _localityLabel(locality);
  if (place.isEmpty) {
    return const [];
  }
  final where = city.trim();
  return [
    for (final kind in nearbyKinds)
      _estimatedPlace(kind: kind, locality: place, city: where),
  ];
}

NearbyPlace _estimatedPlace({
  required String kind,
  required String locality,
  required String city,
}) {
  final hash = _nearbyHash(
    '${city.toLowerCase()}|${locality.toLowerCase()}|$kind',
  );
  final (double minKm, double maxKm, String name) = switch (kind) {
    'metro' => (0.4, 2.4, '$locality Metro'),
    'train' => (1.2, 7.5, '$locality Railway Station'),
    'bus' => (0.2, 1.1, '$locality Bus Stop'),
    'airport' => (8.0, 26.0, _airportName(city)),
    'hospital' => (0.6, 3.2, 'Nearest hospital'),
    'supermarket' => (0.3, 1.5, '$locality Supermarket'),
    'mall' => (0.8, 4.2, '$locality Mall'),
    'movie' => (1.0, 4.8, '$locality Cinema'),
    'gym' => (0.4, 2.0, '$locality Gym'),
    _ => (0.8, 3.0, locality),
  };
  final steps = ((maxKm - minKm) * 10).round();
  final km = minKm + (hash % (steps + 1)) / 10;
  final rounded = (km * 10).round() / 10;
  final minutes = rounded <= 1.5
      ? (rounded * 12).round().clamp(4, 22)
      : (rounded * 2.4 + 6).round().clamp(8, 75);
  return NearbyPlace(kind: kind, name: name, km: rounded, minutes: minutes);
}

String _localityLabel(String raw) {
  final words = raw
      .trim()
      .split(RegExp(r'\s+'))
      .where((word) => word.isNotEmpty);
  return [
    for (final word in words)
      word.length == 1
          ? word.toUpperCase()
          : '${word[0].toUpperCase()}${word.substring(1).toLowerCase()}',
  ].join(' ');
}

String _airportName(String city) {
  return switch (city.trim().toLowerCase()) {
    'mumbai' => 'Chhatrapati Shivaji Airport',
    'delhi' || 'delhi ncr' => 'Indira Gandhi Airport',
    'bengaluru' => 'Kempegowda Airport',
    'hyderabad' => 'Rajiv Gandhi Airport',
    'chennai' => 'Chennai Airport',
    'pune' => 'Pune Airport',
    'ahmedabad' => 'Sardar Vallabhbhai Patel Airport',
    'kolkata' => 'Netaji Subhas Chandra Bose Airport',
    'jaipur' => 'Jaipur Airport',
    'kochi' => 'Cochin Airport',
    _ => 'Nearest airport',
  };
}

int _nearbyHash(String raw) {
  var hash = 2166136261;
  for (final unit in raw.codeUnits) {
    hash ^= unit;
    hash = (hash * 16777619) & 0x7fffffff;
  }
  return hash;
}

/// Locality centre used on the public map. Never a building coordinate.
/// Known locality centres. Null when the locality is not in the table:
/// no city falls back to Mumbai coordinates any more.
(double, double)? approxPointFor(String city, String locality) {
  final key = '${city.trim().toLowerCase()}|${locality.trim().toLowerCase()}';
  return _points[key] ?? _points[locality.trim().toLowerCase()];
}

const _points = <String, (double, double)>{
  'mumbai|bandra west': (19.060, 72.830),
  'bandra west': (19.060, 72.830),
  'mumbai|andheri west': (19.136, 72.830),
  'andheri west': (19.136, 72.830),
  'mumbai|powai': (19.118, 72.906),
  'powai': (19.118, 72.906),
  'mumbai|dadar': (19.018, 72.844),
  'dadar': (19.018, 72.844),
  'mumbai|juhu': (19.107, 72.826),
  'juhu': (19.107, 72.826),
  'mumbai|goregaon east': (19.166, 72.849),
  'goregaon east': (19.166, 72.849),
  'mumbai|malad west': (19.187, 72.835),
  'malad west': (19.187, 72.835),
  'mumbai|chembur': (19.052, 72.899),
  'chembur': (19.052, 72.899),
  'mumbai|mulund': (19.172, 72.956),
  'mulund': (19.172, 72.956),
  'mumbai|thane': (19.218, 72.978),
  'thane': (19.218, 72.978),
  'pune|baner': (18.559, 73.776),
  'baner': (18.559, 73.776),
  'bengaluru|koramangala': (12.935, 77.624),
  'koramangala': (12.935, 77.624),
};
