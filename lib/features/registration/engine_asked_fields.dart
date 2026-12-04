/// Which sign-up questions the rules engine asks, after the trim in
/// `supabase/migrations/20261210100000_trim_unused_signup_questions.sql`
/// (not applied until Deep says yes).
///
/// Profile, roommate and seeker views use this to hide details that the
/// sign-up no longer collects and that flat_fit / flatmate_fit never read
/// (occupation, company, bio, cleaning style, stay duration, surname, the
/// owner / PG / broker business questions). It decides what is *shown*;
/// it never computes a match %.
///
/// Keep this list in step with registration_fields.asked_for.
library;

enum EngineDetail {
  occupation,
  company,
  bio,
  cleaningStyle,
  stayDuration,
  surname,
  email,
  hostBusinessDetails,
  occupantsCount,
}

const _droppedEverywhere = <EngineDetail>{
  EngineDetail.occupation,
  EngineDetail.company,
  EngineDetail.bio,
  EngineDetail.cleaningStyle,
  EngineDetail.stayDuration,
  EngineDetail.surname,
  EngineDetail.email,
  EngineDetail.hostBusinessDetails,
  EngineDetail.occupantsCount,
};

/// True when [detail] is still collected by the engine's sign-up plan.
bool engineShowsDetail(EngineDetail detail) =>
    !_droppedEverywhere.contains(detail);

/// Line prefixes of host profile "Property details" that come from the
/// owner / PG / broker sign-up business questions (no longer asked).
const _hostBusinessPrefixes = <String>[
  'You own as',
  'Relation',
  'Homes rented out',
  'Reply time',
  'Ownership proof saved',
  'You work as',
  'Agency',
  'Office',
  'How you charge',
  'Fee paid by',
  'Fee amount',
  'Deals in',
  'Cities',
  'Areas',
  'Years in real estate',
  'RERA',
  'Company',
];

/// Drops host business-question lines from profile "Property details".
/// Listing lines (rent, locality, city) stay.
List<String> engineVisibleHostDetailLines(List<String> lines) {
  if (engineShowsDetail(EngineDetail.hostBusinessDetails)) {
    return lines;
  }
  return [
    for (final line in lines)
      if (!_hostBusinessPrefixes.any(
        (prefix) =>
            line.trim() == prefix || line.trim().startsWith('$prefix ·'),
      ))
        line,
  ];
}
