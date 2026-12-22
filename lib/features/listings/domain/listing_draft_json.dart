import 'package:homizi/features/listings/domain/listing_draft.dart';

/// Listing draft as JSON for the device store, so a long listing form
/// survives a reload. Photo bytes are left out: they are too large for
/// browser storage, so photos are added again after a reload.
Map<String, Object?> listingDraftToJson(ListingDraft draft) => {
  'v': 1,
  'bedroomPrivacy': draft.bedroomPrivacy,
  'id': draft.id,
  'title': draft.title,
  'city': draft.city,
  'locality': draft.locality,
  'rentText': draft.rentText,
  'depositText': draft.depositText,
  'maintenanceText': draft.maintenanceText,
  'brokerageText': draft.brokerageText,
  'furnishing': draft.furnishing,
  'propertyType': draft.propertyType,
  'occupancy': draft.occupancy,
  'amenities': draft.amenities,
  'restrictions': draft.restrictions,
  'suitability': draft.suitability,
  'addressLine': draft.addressLine,
  'landmark': draft.landmark,
  'areaText': draft.areaText,
  'preferredTenants': draft.preferredTenants,
  'parking': draft.parking,
  'petsAllowed': draft.petsAllowed,
  'nonVegAllowed': draft.nonVegAllowed,
  'gatedSociety': draft.gatedSociety,
  'floorText': draft.floorText,
  'totalFloorsText': draft.totalFloorsText,
  'listedBy': draft.listedBy,
  'brokerageTerms': draft.brokerageTerms,
  'listingIntent': draft.listingIntent,
  'buildingName': draft.buildingName,
  'buildingKind': draft.buildingKind,
  'configuration': draft.configuration,
  'rentableArea': draft.rentableArea,
  'nearby': [
    for (final p in draft.nearby)
      {'kind': p.kind, 'name': p.name, 'km': p.km, 'minutes': p.minutes},
  ],
  'nearbyEdited': draft.nearbyEdited,
  'latitude': draft.latitude,
  'longitude': draft.longitude,
  'parkingKind': draft.parkingKind,
  'propertyAgeText': draft.propertyAgeText,
  'wcType': draft.wcType,
  'bathroomsText': draft.bathroomsText,
  'waterSupply': draft.waterSupply,
  'waterHours': draft.waterHours,
  'inFlatAmenities': draft.inFlatAmenities,
  'petsChoice': draft.petsChoice,
  'smokingChoice': draft.smokingChoice,
  'occupantSchedule': draft.occupantSchedule,
  'guestsAllowed': draft.guestsAllowed,
  'drinkingAllowed': draft.drinkingAllowed,
  'nonVegChoice': draft.nonVegChoice,
  'partyingAllowed': draft.partyingAllowed,
  'suitableFor': draft.suitableFor,
  'friendlyTags': draft.friendlyTags,
  'genderPreference': draft.genderPreference,
  'preferredOccupation': draft.preferredOccupation,
  'cookService': draft.cookService,
  'maidService': draft.maidService,
  'flatmatesBrief': draft.flatmatesBrief,
  'linkFlatmateProfiles': draft.linkFlatmateProfiles,
  'possessionDate': draft.possessionDate,
  'highlights': draft.highlights,
  'oneTimeChargesText': draft.oneTimeChargesText,
  'electricityText': draft.electricityText,
  'waterChargeText': draft.waterChargeText,
  'wifiChargeText': draft.wifiChargeText,
  'otherMonthlyText': draft.otherMonthlyText,
  'pgJson': draft.pgJson,
  'posterKind': draft.posterKind,
  'flatNo': draft.flatNo,
  'pincode': draft.pincode,
  'shareJson': draft.shareJson,
};

ListingDraft listingDraftFromJson(Map<String, Object?> j) => ListingDraft(
  bedroomPrivacy: j['bedroomPrivacy'] is String
      ? j['bedroomPrivacy'] as String
      : '',
  id: j['id'] as String?,
  title: j['title'] is String ? j['title'] as String : '',
  city: j['city'] is String ? j['city'] as String : '',
  locality: j['locality'] is String ? j['locality'] as String : '',
  rentText: j['rentText'] is String ? j['rentText'] as String : '',
  depositText: j['depositText'] is String ? j['depositText'] as String : '',
  maintenanceText: j['maintenanceText'] is String
      ? j['maintenanceText'] as String
      : '',
  brokerageText: j['brokerageText'] is String
      ? j['brokerageText'] as String
      : '',
  furnishing: j['furnishing'] is String ? j['furnishing'] as String : '',
  propertyType: j['propertyType'] is String ? j['propertyType'] as String : '',
  occupancy:
      (j['occupancy'] as num?)?.toInt() ?? const ListingDraft().occupancy,
  amenities: [
    for (final v in _list(j['amenities']))
      if (v is String) v,
  ],
  restrictions: [
    for (final v in _list(j['restrictions']))
      if (v is String) v,
  ],
  suitability: [
    for (final v in _list(j['suitability']))
      if (v is String) v,
  ],
  addressLine: j['addressLine'] is String ? j['addressLine'] as String : '',
  landmark: j['landmark'] is String ? j['landmark'] as String : '',
  areaText: j['areaText'] is String ? j['areaText'] as String : '',
  preferredTenants: [
    for (final v in _list(j['preferredTenants']))
      if (v is String) v,
  ],
  parking: j['parking'] == true,
  petsAllowed: j['petsAllowed'] == true,
  nonVegAllowed: j['nonVegAllowed'] == true,
  gatedSociety: j['gatedSociety'] == true,
  floorText: j['floorText'] is String ? j['floorText'] as String : '',
  totalFloorsText: j['totalFloorsText'] is String
      ? j['totalFloorsText'] as String
      : '',
  listedBy: j['listedBy'] is String ? j['listedBy'] as String : '',
  brokerageTerms: j['brokerageTerms'] is String
      ? j['brokerageTerms'] as String
      : '',
  listingIntent: j['listingIntent'] is String
      ? j['listingIntent'] as String
      : '',
  buildingName: j['buildingName'] is String ? j['buildingName'] as String : '',
  buildingKind: j['buildingKind'] is String ? j['buildingKind'] as String : '',
  configuration: j['configuration'] is String
      ? j['configuration'] as String
      : '',
  rentableArea: j['rentableArea'] is String ? j['rentableArea'] as String : '',
  nearby: [
    for (final p in _list(j['nearby']))
      if (p is Map)
        NearbyPlace(
          kind: '${p['kind'] ?? ''}',
          name: '${p['name'] ?? ''}',
          km: (p['km'] as num?)?.toDouble(),
          minutes: (p['minutes'] as num?)?.toInt(),
        ),
  ],
  nearbyEdited: j['nearbyEdited'] == true,
  latitude: (j['latitude'] as num?)?.toDouble(),
  longitude: (j['longitude'] as num?)?.toDouble(),
  parkingKind: j['parkingKind'] is String ? j['parkingKind'] as String : '',
  propertyAgeText: j['propertyAgeText'] is String
      ? j['propertyAgeText'] as String
      : '',
  wcType: j['wcType'] is String ? j['wcType'] as String : '',
  bathroomsText: j['bathroomsText'] is String
      ? j['bathroomsText'] as String
      : '',
  waterSupply: j['waterSupply'] is String ? j['waterSupply'] as String : '',
  waterHours: j['waterHours'] is String ? j['waterHours'] as String : '',
  inFlatAmenities: [
    for (final v in _list(j['inFlatAmenities']))
      if (v is String) v,
  ],
  petsChoice: j['petsChoice'] as bool?,
  smokingChoice: j['smokingChoice'] as bool?,
  occupantSchedule: j['occupantSchedule'] is String
      ? j['occupantSchedule'] as String
      : '',
  guestsAllowed: j['guestsAllowed'] as bool?,
  drinkingAllowed: j['drinkingAllowed'] as bool?,
  nonVegChoice: j['nonVegChoice'] as bool?,
  partyingAllowed: j['partyingAllowed'] as bool?,
  suitableFor: [
    for (final v in _list(j['suitableFor']))
      if (v is String) v,
  ],
  friendlyTags: [
    for (final v in _list(j['friendlyTags']))
      if (v is String) v,
  ],
  genderPreference: j['genderPreference'] is String
      ? j['genderPreference'] as String
      : '',
  preferredOccupation: j['preferredOccupation'] is String
      ? j['preferredOccupation'] as String
      : '',
  cookService: j['cookService'] as bool?,
  maidService: j['maidService'] as bool?,
  flatmatesBrief: j['flatmatesBrief'] is String
      ? j['flatmatesBrief'] as String
      : '',
  linkFlatmateProfiles: j['linkFlatmateProfiles'] == true,
  possessionDate: j['possessionDate'] is String
      ? j['possessionDate'] as String
      : '',
  highlights: j['highlights'] is String ? j['highlights'] as String : '',
  oneTimeChargesText: j['oneTimeChargesText'] is String
      ? j['oneTimeChargesText'] as String
      : '',
  electricityText: j['electricityText'] is String
      ? j['electricityText'] as String
      : '',
  waterChargeText: j['waterChargeText'] is String
      ? j['waterChargeText'] as String
      : '',
  wifiChargeText: j['wifiChargeText'] is String
      ? j['wifiChargeText'] as String
      : '',
  otherMonthlyText: j['otherMonthlyText'] is String
      ? j['otherMonthlyText'] as String
      : '',
  pgJson: j['pgJson'] is String ? j['pgJson'] as String : '',
  posterKind: j['posterKind'] is String ? j['posterKind'] as String : '',
  flatNo: j['flatNo'] is String ? j['flatNo'] as String : '',
  pincode: j['pincode'] is String ? j['pincode'] as String : '',
  shareJson: j['shareJson'] is String ? j['shareJson'] as String : '',
);

List<Object?> _list(Object? value) => value is List ? value : const [];
