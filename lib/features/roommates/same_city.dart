import 'package:homizi/features/roommates/finder/viewer_roommate_answers.dart';

/// Whether a flatmate in [personCity] may be shown to a viewer in
/// [viewerCity].
///
/// Deep, 19 Dec 2026: flatmates see only people in their own city. A viewer
/// with no saved city sees everyone, because there is nothing to compare.
/// Once the viewer has a city, a person with no city or another city is left
/// out. "ahmedbad" and "Ahmedabad, Gujarat" count as Ahmedabad.
bool showFlatmateInCity(String viewerCity, Object? personCity) {
  final mine = canonicalRoommateCity(viewerCity).toLowerCase();
  if (mine.isEmpty) {
    return true;
  }
  final theirs = canonicalRoommateCity(
    personCity?.toString() ?? '',
  ).toLowerCase();
  return theirs.isNotEmpty && theirs == mine;
}
