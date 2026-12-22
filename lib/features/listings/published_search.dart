import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:homizi/core/widgets/current_user_avatar.dart';
import 'package:homizi/core/widgets/homizi_date_field.dart';
import 'package:homizi/features/discovery/domain/discovery_state.dart';
import 'package:homizi/features/discovery/domain/listing.dart';
import 'package:homizi/features/listings/domain/listing_draft.dart';
import 'package:homizi/features/listings/domain/listing_payload.dart';
import 'package:homizi/features/listings/domain/listing_wizard.dart';
import 'package:homizi/features/listings/domain/poster_kind.dart';
import 'package:homizi/features/session/session_controller.dart';

/// A home published from this device. Search reads [listing].
class PublishedHome {
  const PublishedHome({
    required this.listing,
    required this.cost,
    required this.photosVerified,
  });

  final Listing listing;
  final RentingCost cost;
  final bool photosVerified;
}

class PublishedSearch extends Notifier<List<PublishedHome>> {
  @override
  List<PublishedHome> build() => const [];

  void remember(ListingDraft draft, {bool hostVerified = true}) {
    // The poster is the signed-in person, never a sample owner.
    final userId = ref.read(sessionProvider).userId ?? '';
    final name = ref.read(ownPublicNameProvider).value ?? '';
    final photo = ref.read(currentUserPhotoProvider).value?.url ?? '';
    final home = publishedHomeFromDraft(
      draft,
      hostVerified: hostVerified,
      hostUserId: userId,
      hostName: name,
      hostAvatarUrl: photo,
    );
    if (home == null) {
      return;
    }
    state = [
      home,
      for (final item in state)
        if (item.listing.id != home.listing.id) item,
    ];
  }

  PublishedHome? byId(String id) {
    for (final home in state) {
      if (home.listing.id == id) {
        return home;
      }
    }
    return null;
  }
}

final publishedSearchProvider =
    NotifierProvider<PublishedSearch, List<PublishedHome>>(PublishedSearch.new);

PublishedHome? publishedHomeFromDraft(
  ListingDraft draft, {
  bool hostVerified = true,
  String hostUserId = '',
  String hostName = '',
  String hostAvatarUrl = '',
}) {
  final id = draft.id;
  if (id == null || id.isEmpty) {
    return null;
  }
  final photosVerified = draftPhotosVerified(draft);
  final point = draft.latitude != null && draft.longitude != null
      // Public map points stay locality-level: snapped to 3 decimals.
      ? (
          (draft.latitude! * 1000).roundToDouble() / 1000,
          (draft.longitude! * 1000).roundToDouble() / 1000,
        )
      : approxPointFor(draft.city, draft.locality);
  final deposit = int.tryParse(draft.depositText.trim()) ?? 0;
  return PublishedHome(
    photosVerified: photosVerified,
    cost: RentingCost.fromDraft(draft),
    listing: Listing(
      id: id,
      hostUserId: hostUserId.isEmpty ? 'demo-host-rohan' : hostUserId,
      title: draft.title.trim().isEmpty ? 'Untitled home' : draft.title.trim(),
      city: draft.city.trim(),
      locality: draft.locality.trim(),
      rentInr: draft.rentInr ?? 0,
      depositInr: deposit < 0 ? 0 : deposit,
      furnishing: draft.furnishing,
      propertyType: storedPropertyType(draft),
      hostDisplayName: hostUserId.isEmpty
          ? 'Rohan S.'
          : (hostName.isEmpty ? 'You' : hostName),
      amenities: [for (final key in draft.amenities) listingAmenityLabel(key)],
      summary: _summary(draft),
      bedrooms: _bedrooms(draft.configuration),
      maintenanceInr: draft.maintenanceInr ?? 0,
      brokerageInr: draft.brokerageInr ?? 0,
      occupancyMax: draft.occupancy,
      availableFromIso: _possession(draft.possessionDate),
      restrictions: _rules(draft),
      suitability: [
        for (final key in draft.suitableFor) _suitableLabel(key),
        for (final key in occupationChoices(draft.preferredOccupation))
          if (_occupation(key).isNotEmpty) _occupation(key),
      ],
      friendlyTags: [
        for (final key in draft.friendlyTags)
          if (listingFriendlyTags.contains(key)) key,
      ],
      photoAssets: [
        for (final photo in orderedPhotoSlots(draft.photos))
          if (photo.moderationStatus != 'rejected' &&
              assetForPhoto(photo).isNotEmpty)
            assetForPhoto(photo),
      ],
      hostAvatarUrl: hostUserId.isEmpty
          ? 'assets/avatars/avatar_01.webp'
          : hostAvatarUrl,
      hostVerified: hostVerified,
      hostOccupation: [
        for (final key in occupationChoices(draft.preferredOccupation))
          if (_occupation(key).isNotEmpty) _occupation(key),
      ].join(', '),
      hostKind: posterKindLabel(
        draft.posterKind.trim().isNotEmpty
            ? draft.posterKind
            : posterKindFromSignals(
                listedBy: draft.listedBy,
                propertyType: storedPropertyType(draft),
                intent: draft.listingIntent,
              ),
      ),
      areaSqft: draft.areaSqft,
      parking: storedParking(draft),
      petsAllowed: draft.petsChoice ?? draft.petsAllowed,
      nonVegAllowed: draft.nonVegChoice ?? draft.nonVegAllowed,
      gatedSociety: draft.gatedSociety,
      floorNo: draft.floorNo,
      bathrooms: draft.bathrooms,
      totalFloors: draft.totalFloors,
      publishedAtIso: DateTime.now().toUtc().toIso8601String(),
      approxLatitude: point?.$1,
      approxLongitude: point?.$2,
      listingVerified: photosVerified,
      pg: parseListingPg(draft.pgJson),
      nearbyPlaces: [
        for (final place in draft.nearby)
          if (place.name.trim().isNotEmpty && place.km != null && place.km! > 0)
            ListingNearby(
              kind: place.kind,
              name: place.name.trim(),
              km: place.km!,
              minutes: place.minutes != null && place.minutes! > 0
                  ? place.minutes
                  : null,
            ),
      ],
    ),
  );
}

DiscoveryState withPublishedHomes(
  DiscoveryState state,
  List<PublishedHome> homes,
) {
  if (homes.isEmpty) {
    return state;
  }
  final ids = <String>{for (final home in homes) home.listing.id};
  return state.copyWith(
    listings: [
      for (final home in homes) home.listing,
      for (final listing in state.listings)
        if (!ids.contains(listing.id)) listing,
    ],
  );
}

List<Listing> mergePublishedListings(List<Listing> extra, List<Listing> rows) {
  if (extra.isEmpty) {
    return rows;
  }
  final ids = <String>{for (final listing in extra) listing.id};
  return [
    ...extra,
    for (final listing in rows)
      if (!ids.contains(listing.id)) listing,
  ];
}

String _summary(ListingDraft draft) {
  final highlights = draft.highlights.trim();
  if (highlights.isNotEmpty) {
    return highlights;
  }
  final place = [
    if (draft.locality.trim().isNotEmpty) draft.locality.trim(),
    if (draft.city.trim().isNotEmpty) draft.city.trim(),
  ].join(', ');
  final building = draft.buildingName.trim();
  final where = building.isEmpty ? place : '$building, $place';
  return 'Listed on HOMIZI. $where. Rent, rules, and nearby places are declared by the host.';
}

int _bedrooms(String configuration) => switch (configuration) {
  '1rk' || '1bhk' => 1,
  '2bhk' => 2,
  '3bhk' => 3,
  '4bhk' => 4,
  '4plus' => 5,
  _ => 1,
};

String? _possession(String raw) => homiziDayIso(raw);

String _suitableLabel(String key) => switch (key) {
  'bachelors' => 'Bachelors',
  'couple' => 'Couple',
  'married' => 'Married',
  _ => key,
};

String _occupation(String key) => switch (key) {
  'working_professional' => 'Working professional',
  'student' => 'Student',
  'actor' => 'Actor / actress',
  'any' || 'others' => 'Any occupation',
  _ => '',
};

List<String> _rules(ListingDraft draft) {
  final rules = <String>[];
  void add(bool? allowed, String whenNo) {
    if (allowed == false) {
      rules.add(whenNo);
    }
  }

  add(draft.petsChoice, 'No pets');
  add(draft.guestsAllowed, 'No guests');
  add(draft.nonVegChoice, 'No non-veg');
  add(draft.drinkingAllowed, 'No drinking');
  add(draft.partyingAllowed, 'No partying');
  if (draft.smokingChoice == false) {
    rules.add('No smoking');
  } else if (draft.smokingChoice == true) {
    rules.add('Smoking allowed');
  }
  switch (draft.occupantSchedule) {
    case 'early':
      rules.add('Early schedule');
    case 'flexible':
      rules.add('Flexible schedule');
    case 'night':
      rules.add('Night schedule');
    default:
      break;
  }
  return rules;
}
