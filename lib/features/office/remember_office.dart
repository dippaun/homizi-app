import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:homizi/core/ids/uuid_id.dart';
import 'package:homizi/core/location/location_models.dart';
import 'package:homizi/features/office/office_location.dart';
import 'package:homizi/features/office/office_repository.dart';
import 'package:homizi/features/profile_create/profile_create_store.dart';

/// Writes the workplace captured in registration or search so commute
/// screens can reuse it. A later "Change office" is the only re-prompt.
Future<void> rememberWorkplace(
  WidgetRef ref,
  PlaceSuggestion place, {
  TransportMode? transport,
  int? maxCommuteMinutes,
}) async {
  final label = place.label.trim();
  if (label.length < 2) {
    return;
  }
  if (!place.hasCoordinates && !place.manual) {
    return;
  }
  final typed = place.manual && !place.hasCoordinates;
  final centre = typed ? _cityCentre(ref) : null;
  final repo = ref.read(officeRepositoryProvider);
  try {
    await repo.load();
  } on Object {
    // A missing store still keeps the copy we are about to write.
  }
  final current = repo.primary;
  final sameLabel =
      current != null &&
      current.label.trim().toLowerCase() == label.toLowerCase();
  final samePoint =
      place.latitude == null ||
      (current?.latitude == place.latitude &&
          current?.longitude == place.longitude);
  if (!(sameLabel && samePoint)) {
    final storedId = current?.id ?? '';
    await repo.save(
      OfficeLocation(
        id: isUuid(storedId) ? storedId : newOfficeId(),
        label: label,
        placeId: place.placeId ?? current?.placeId,
        latitude: place.latitude ?? centre?.latitude ?? current?.latitude,
        longitude: place.longitude ?? centre?.longitude ?? current?.longitude,
        nearbyNotes: [
          if (typed && centre != null) 'Approximate: city centre',
          ...?current?.nearbyNotes.where(
            (note) => note != 'Approximate: city centre',
          ),
        ],
        transport: transport ?? current?.transport ?? TransportMode.car,
        maxCommuteMinutes:
            maxCommuteMinutes ?? current?.maxCommuteMinutes ?? 45,
        primary: true,
      ),
    );
  }
  ref.read(officeRevisionProvider.notifier).bump();
  await _rememberCompany(ref, label);
}

GeoFix? _cityCentre(WidgetRef ref) {
  final draft = ref.read(profileCreateStoreProvider).draft.city;
  return cityCentreFor(draft);
}

Future<void> _rememberCompany(WidgetRef ref, String label) async {
  final company = label.length > 120 ? label.substring(0, 120) : label;
  final store = ref.read(profileCreateStoreProvider);
  await store.restoreDevice();
  if (store.draft.companyName.trim() == company) {
    return;
  }
  await store.save(store.draft.copyWith(companyName: company));
}
