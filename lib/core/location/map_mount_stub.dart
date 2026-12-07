/// VM and tests never load the Maps JavaScript API.
void mountOfficeMap(
  Object element,
  String apiKey,
  double latitude,
  double longitude,
  String label, [
  bool showPin = true,
]) {}

void mountAreaMap(
  Object element,
  String apiKey,
  double latitude,
  double longitude,
  double radiusMeters,
  bool showPin,
  bool interactive,
) {}
