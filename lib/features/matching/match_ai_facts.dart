import 'package:homizi/features/discovery/domain/listing.dart';
import 'package:homizi/features/discovery/domain/listing_match.dart';
import 'package:homizi/features/matching/domain/intelligent_match.dart' as demo;
import 'package:homizi/features/matching/match_ai.dart';
import 'package:homizi/features/matching/match_engine.dart';
import 'package:homizi/features/office/office_location.dart';
import 'package:homizi/features/priorities/priority_preferences.dart';
import 'package:homizi/features/roles/role_provider.dart';
import 'package:homizi/features/roommates/domain/roommate_traits.dart';
import 'package:homizi/features/roommates/finder/finder_models.dart';
import 'package:homizi/features/roommates/roomie/priority_match.dart';
import 'package:homizi/features/seekers/domain/seeker_profile.dart';

/// Saved answers only. Blank and "undisclosed" stay out.
Map<String, String> matchAiAnswered({
  required SearchPriorities priorities,
  HostTenantPriorities? host,
  bool hostRole = false,
  OfficeLocation? office,
}) {
  final out = <String, String>{};
  void put(String key, String value) {
    final text = value.trim();
    if (text.isEmpty || text == 'undisclosed' || text == 'any') {
      return;
    }
    out.putIfAbsent(key, () => text);
  }

  if (priorities.saved) {
    if (priorities.budgetMinInr > 0 || priorities.budgetMaxInr > 0) {
      put('budget', '${priorities.budgetMinInr}-${priorities.budgetMaxInr}');
    }
    put('city', priorities.city);
    if (priorities.locations.isNotEmpty) {
      put('location', priorities.locations.join(', '));
    }
    put('occupancy', priorities.occupancy);
    put('gender', priorities.gender);
    if (priorities.propertyTypes.isNotEmpty) {
      put('property_type', priorities.propertyTypes.join(', '));
    }
    put('furnishing', priorities.furnishing);
    put('smoking', priorities.smoking);
    put('drinking', priorities.drinking);
    put('food', priorities.food);
    put('pets', priorities.pets);
    put('schedule', priorities.schedule);
    put('work', priorities.workStyle);
    put('tidy', priorities.tidy);
    put('guests', priorities.guests);
    put('cooking', priorities.cooking);
    if (priorities.moveInYear > 0) {
      put(
        'move_in',
        '${priorities.moveInYear}-${priorities.moveInMonth}-${priorities.moveInDay}',
      );
    }
  }
  if (hostRole && host != null && host.saved) {
    if (host.budgetMinInr > 0 || host.budgetMaxInr > 0) {
      put('budget', '${host.budgetMinInr}-${host.budgetMaxInr}');
    }
    put('gender', host.gender);
    if (host.active.contains(HostCriterion.vegetarian)) {
      put('food', 'vegetarian');
    }
    if (host.active.contains(HostCriterion.nonSmoker)) {
      put('smoking', 'no');
    }
    if (host.active.contains(HostCriterion.nonDrinker)) {
      put('drinking', 'no');
    }
  }
  final savedOffice = office;
  if (savedOffice != null && savedOffice.label.trim().length >= 2) {
    put('commute', savedOffice.label.trim());
    put('office', savedOffice.label.trim());
  }
  return out;
}

bool matchAiHostRole(HomiziRole? role) {
  return role == HomiziRole.host || role == HomiziRole.broker;
}

String matchAiBio(String bio, String note) {
  final parts = [bio.trim(), note.trim()].where((part) => part.isNotEmpty);
  final text = parts.join('\n');
  if (text.length <= 500) {
    return text;
  }
  return text.substring(0, 500);
}

Map<String, String> listingCandidateFacts(Listing listing) {
  final out = <String, String>{};
  void put(String key, String value) {
    final text = value.trim();
    if (text.isNotEmpty) {
      out[key] = text;
    }
  }

  put('city', listing.city);
  put('location', listing.locality);
  put('property_type', listing.propertyType);
  put('furnishing', listing.furnishing);
  if (listing.rentInr > 0) {
    put('budget', listing.rentInr.toString());
  }
  if (listing.occupancyMax > 0) {
    put('occupancy', listing.occupancyMax > 1 ? 'shared' : 'single');
  }
  put('food', listing.nonVegAllowed ? 'non_vegetarian' : 'vegetarian');
  put('pets', listing.petsAllowed ? 'ok' : 'avoid');
  final rules = listing.restrictions.join(' ').toLowerCase();
  if (rules.contains('no smoking')) {
    put('smoking', 'no');
  }
  return out;
}

Map<String, String> personCandidateFacts({
  required String city,
  required RoommateTraits traits,
}) {
  final out = <String, String>{};
  void put(String key, String? value) {
    final text = value?.trim() ?? '';
    if (text.isEmpty || text == 'any' || text == 'undisclosed') {
      return;
    }
    out[key] = text;
  }

  put('city', city.isNotEmpty ? city : traits.city);
  if (traits.localities.isNotEmpty) {
    put('location', traits.localities.join(', '));
  }
  final low = traits.budgetMinInr ?? 0;
  final high = traits.budgetMaxInr ?? 0;
  if (low > 0 || high > 0) {
    put('budget', '$low-$high');
  }
  put('occupancy', traits.occupancy);
  put('gender', traits.gender);
  put('food', _foodWire(traits.food));
  put('smoking', _smokeWire(traits.smoking));
  put('pets', _petWire(traits.pets));
  put('schedule', traits.sleep);
  put('work', traits.wfh);
  put('cooking', traits.cooking);
  put('guests', traits.guests);
  return out;
}

Map<String, String> seekerCandidateFacts(SeekerPublicProfile profile) {
  final out = <String, String>{};
  void put(String key, String value) {
    final text = value.trim();
    if (text.isNotEmpty) {
      out[key] = text;
    }
  }

  put('city', profile.city);
  if (profile.localities.isNotEmpty) {
    put('location', profile.localities.join(', '));
  }
  if (profile.budgetMinInr > 0 || profile.budgetMaxInr > 0) {
    put('budget', '${profile.budgetMinInr}-${profile.budgetMaxInr}');
  }
  put('furnishing', profile.furnishing);
  put('property_type', profile.roomType);
  if (profile.lifestyleKnown) {
    put('smoking', profile.smokes ? 'yes' : 'no');
    put('pets', profile.hasPets ? 'required' : 'avoid');
    put('food', profile.wantsNonVeg ? 'non_vegetarian' : 'vegetarian');
  }
  return out;
}

Map<String, String> listingAnswers(Listing listing) {
  final facts = listingCandidateFacts(listing);
  final summary = listing.summary.trim();
  if (summary.isNotEmpty) {
    facts['about'] = summary.length <= 500
        ? summary
        : summary.substring(0, 500);
  }
  if (listing.restrictions.isNotEmpty) {
    facts['rules'] = listing.restrictions.join(', ');
  }
  return facts;
}

List<MatchAiFactor> factorsFromListingMatch(ListingMatch match) {
  return [
    for (final factor in match.factors)
      MatchAiFactor(
        id: factor.label.toLowerCase().replaceAll(RegExp(r'[^a-z0-9]+'), '_'),
        label: factor.label,
        points: factor.points,
        maxPoints: factor.maxPoints ?? factor.points,
        matched: factor.matched,
        detail: factor.detail,
        gap: factor.gap ? 'gap' : 'none',
      ),
  ];
}

List<MatchAiFactor> factorsFromReport(MatchReport? report) {
  if (report == null) {
    return const [];
  }
  return [
    for (final factor in report.factors)
      MatchAiFactor(
        id: factor.id.name,
        label: factor.label,
        points: factor.points,
        maxPoints: factor.maxPoints,
        matched: factor.matched,
        detail: factor.detail,
        gap: factor.gap.name,
      ),
  ];
}

List<MatchAiFactor> factorsFromBreakdown(demo.MatchBreakdown breakdown) {
  return [
    for (final factor in breakdown.factors)
      MatchAiFactor(
        id: factor.id,
        label: factor.label,
        points: factor.barPercent,
        maxPoints: 100,
        matched: factor.matched,
        detail: factor.matched ? factor.matchedLine : factor.missLine,
      ),
  ];
}

MatchAiRequest listingExplainRequest({
  required Listing listing,
  required ListingMatch match,
  required Map<String, String> viewer,
  required String bio,
  MatchAiPlace? place,
}) {
  return MatchAiRequest(
    targetKind: 'listing',
    targetId: listing.id,
    viewer: viewer,
    viewerBio: bio,
    other: listingAnswers(listing),
    otherText: listing.summary.trim(),
    factors: factorsFromListingMatch(match),
    shownPercent: match.showBadge ? match.score : null,
    place: place,
  );
}

int listingTie(MatchAiProfile? profile, Listing listing) {
  return aiTieBreakScore(
    profile: profile,
    candidate: listingCandidateFacts(listing),
  );
}

Map<String, int> listingTieMap(
  MatchAiProfile? profile,
  Iterable<Listing> listings,
) {
  if (profile == null || profile.rankHints.isEmpty) {
    return const {};
  }
  return {
    for (final listing in listings) listing.id: listingTie(profile, listing),
  };
}

int personTie(MatchAiProfile? profile, FinderPerson person) {
  return aiTieBreakScore(
    profile: profile,
    candidate: personCandidateFacts(
      city: person.traits.city,
      traits: person.traits,
    ),
  );
}

int seekerTie(MatchAiProfile? profile, SeekerPublicProfile profileRow) {
  return aiTieBreakScore(
    profile: profile,
    candidate: seekerCandidateFacts(profileRow),
  );
}

String? _foodWire(String? raw) {
  return switch (raw?.trim()) {
    'veg' => 'vegetarian',
    'non_veg' => 'non_vegetarian',
    'eggetarian' => 'both',
    'any' => null,
    _ => raw,
  };
}

String? _smokeWire(String? raw) {
  return switch (raw?.trim()) {
    'never' => 'no',
    'regularly' => 'yes',
    'sometimes' => 'occasional',
    _ => raw,
  };
}

String? _petWire(String? raw) {
  return switch (raw?.trim()) {
    'none' => 'avoid',
    'has' => 'required',
    'ok' => 'ok',
    _ => raw,
  };
}
