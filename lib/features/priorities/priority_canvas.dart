import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:homizi/core/backend/registration_repository.dart';
import 'package:homizi/core/format/inr.dart';
import 'package:homizi/features/priorities/priority_preferences.dart';
import 'package:homizi/features/roommates/roomie/priority_match.dart';
import 'package:homizi/features/session/session_controller.dart';

/// Words and pictures for the canvas priorities pages. Every line is built
/// from the person's own saved answers; an unanswered row says so.

/// The rules engine weights rank positions 26, 22, 18, 14, 10, 6, 4 (and 4
/// below that). The bar under a row is that weight against rank 1.
const priorityRankWeights = [26, 22, 18, 14, 10, 6, 4];

double priorityWeightShare(int index) {
  final weight = index < priorityRankWeights.length
      ? priorityRankWeights[index]
      : priorityRankWeights.last;
  return weight / priorityRankWeights.first;
}

String tenantArt(SearchPriorities p, PriorityCriterion c) => switch (c) {
  PriorityCriterion.budget => 'fee_fixed',
  PriorityCriterion.location => 'work_office',
  PriorityCriterion.occupancy =>
    p.occupancy == 'shared' ? 'share_double' : 'share_single',
  PriorityCriterion.propertyType =>
    p.propertyTypes.length == 1 && p.propertyTypes.first == 'pg'
        ? 'home_pg'
        : 'home_flat',
  PriorityCriterion.moveIn => 'fee_days',
  PriorityCriterion.gender => switch (p.gender) {
    'women' => 'live_women',
    'men' => 'live_men',
    _ => 'live_any',
  },
  PriorityCriterion.lifestyle =>
    p.food == 'vegetarian'
        ? 'food_veg'
        : p.smoking == 'no'
        ? 'smoke_no'
        : 'tidy_very',
  PriorityCriterion.furnishing => switch (p.furnishing) {
    'semi_furnished' => 'semi_furnished',
    'unfurnished' => 'unfurnished',
    _ => 'furnished',
  },
};

/// Bold row title, e.g. "Budget under ₹15,000".
String tenantRowTitle(SearchPriorities p, PriorityCriterion c) {
  if (!priorityCriterionAnswered(p, c)) {
    return criterionTitle(c);
  }
  return switch (c) {
    PriorityCriterion.budget => 'Budget under ${formatInr(p.budgetMaxInr)}',
    PriorityCriterion.location =>
      p.locations.isEmpty
          ? 'Anywhere in ${p.city.trim()}'
          : 'Near ${[p.locations.join(', '), if (p.city.trim().isNotEmpty) p.city.trim()].join(', ')}',
    PriorityCriterion.occupancy => switch (p.occupancy) {
      'shared' => 'Shared room',
      'any' => 'Single or shared room',
      _ => 'Room of my own',
    },
    PriorityCriterion.propertyType =>
      p.propertyTypes.map(propertyTypeLabel).join(' / '),
    PriorityCriterion.moveIn => 'Move in from ${dayLabel(p.moveIn)}',
    PriorityCriterion.gender => switch (p.gender) {
      'women' => 'Women flatmates',
      'men' => 'Men flatmates',
      'same' => 'Flatmates of my gender',
      _ => 'Any flatmates',
    },
    PriorityCriterion.lifestyle => lifestyleLine(p),
    PriorityCriterion.furnishing => switch (p.furnishing) {
      'semi_furnished' => 'Semi-furnished',
      'unfurnished' => 'Unfurnished',
      _ => 'Furnished room',
    },
  };
}

/// The small line under the title, e.g. "Rent per month".
String tenantRowLine(SearchPriorities p, PriorityCriterion c) {
  if (!priorityCriterionAnswered(p, c)) {
    return priorityUnsetLabel;
  }
  return switch (c) {
    PriorityCriterion.budget => 'Rent per month',
    PriorityCriterion.location => 'Where you want to live',
    PriorityCriterion.occupancy => 'Who shares your room',
    PriorityCriterion.propertyType => 'Kind of home',
    PriorityCriterion.moveIn => 'When you need it',
    PriorityCriterion.gender => 'Who you live with',
    PriorityCriterion.lifestyle => 'Habits at home',
    PriorityCriterion.furnishing =>
      p.furnishing == 'unfurnished'
          ? 'Bring your own'
          : 'Bed, wardrobe and desk',
  };
}

/// Short words under a saved disc, e.g. "Under ₹15k".
String tenantShortLabel(SearchPriorities p, PriorityCriterion c) {
  if (!priorityCriterionAnswered(p, c)) {
    return switch (c) {
      PriorityCriterion.budget => 'Add budget',
      PriorityCriterion.location => 'Add area',
      PriorityCriterion.occupancy => 'Add sharing',
      PriorityCriterion.propertyType => 'Add home type',
      PriorityCriterion.moveIn => 'Add move-in',
      PriorityCriterion.gender => 'Add flatmates',
      PriorityCriterion.lifestyle => 'Add habits',
      PriorityCriterion.furnishing => 'Add furnishing',
    };
  }
  return switch (c) {
    PriorityCriterion.budget => 'Under ${shortInr(p.budgetMaxInr)}',
    PriorityCriterion.location =>
      p.locations.isEmpty
          ? p.city.trim()
          : p.locations.length == 1
          ? p.locations.first
          : '${p.locations.first} +${p.locations.length - 1}',
    PriorityCriterion.occupancy => switch (p.occupancy) {
      'shared' => 'Shared room',
      'any' => 'Single or shared',
      _ => 'Own room',
    },
    PriorityCriterion.propertyType =>
      p.propertyTypes.map(propertyTypeLabel).join(' / '),
    PriorityCriterion.moveIn => 'From ${p.moveIn.day} ${_month(p.moveIn)}',
    PriorityCriterion.gender => switch (p.gender) {
      'women' => 'Women flatmates',
      'men' => 'Men flatmates',
      'same' => 'Same gender',
      _ => 'Any flatmates',
    },
    PriorityCriterion.lifestyle =>
      p.food == 'vegetarian'
          ? 'Veg home'
          : p.smoking == 'no'
          ? 'No smoking'
          : 'Habits',
    PriorityCriterion.furnishing => switch (p.furnishing) {
      'semi_furnished' => 'Semi-furnished',
      'unfurnished' => 'Unfurnished',
      _ => 'Furnished',
    },
  };
}

/// A floating tag over the header picture, e.g. "Budget".
String tenantTag(SearchPriorities p, PriorityCriterion c) => switch (c) {
  PriorityCriterion.budget => 'Budget',
  PriorityCriterion.location => 'Area',
  PriorityCriterion.occupancy => 'Sharing',
  PriorityCriterion.propertyType => 'Home type',
  PriorityCriterion.moveIn => 'Move-in',
  PriorityCriterion.gender => 'Flatmates',
  PriorityCriterion.lifestyle => p.food == 'vegetarian' ? 'Veg' : 'Habits',
  PriorityCriterion.furnishing => 'Furnished',
};

const _monthShort = [
  'Jan',
  'Feb',
  'Mar',
  'Apr',
  'May',
  'Jun',
  'Jul',
  'Aug',
  'Sep',
  'Oct',
  'Nov',
  'Dec',
];

String _month(DateTime day) => _monthShort[day.month - 1];

/// ₹15,000 → ₹15k; ₹12,500 → ₹12.5k.
String shortInr(int value) {
  if (value < 1000) {
    return formatInr(value);
  }
  final k = value / 1000;
  final text = k == k.roundToDouble()
      ? k.round().toString()
      : k.toStringAsFixed(1);
  return '₹${text}k';
}

String hostArt(HostCriterion c) => switch (c) {
  HostCriterion.budget => 'fee_fixed',
  HostCriterion.moveIn => 'fee_days',
  HostCriterion.workingProfessional => 'job_working',
  HostCriterion.vegetarian => 'food_veg',
  HostCriterion.genderAge => 'live_any',
  HostCriterion.nonSmoker => 'smoke_no',
  HostCriterion.nonDrinker => 'drink_no',
  HostCriterion.longStay => 'who_family',
};

/// Pictures for the engine's factor keys (flat_fit), for the met / missed
/// marks on a home in the live preview.
String? fitFactorArt(String key) => switch (key) {
  'budget' => 'fee_fixed',
  'location' || 'commute' => 'work_office',
  'move_in' => 'fee_days',
  'property_type' || 'bhk' => 'home_flat',
  'furnishing' => 'furnished',
  'food' => 'food_veg',
  'pets' => 'pets_ok',
  'amenities' => 'am_wifi',
  'household' || 'flatmate_gender' => 'live_any',
  'parking' => 'park_car',
  _ => null,
};

/// Must-have amenities a tenant can tick. Only the keys the registration
/// question `wanted_amenities` accepts, which are the same keys owners, PG
/// owners and brokers tick on a listing (`amenity:<key>`), so flat_fit can
/// match every one of them.
const mustAmenitiesInFlat = <(String, String, String)>[
  ('wifi', 'Wi-Fi', 'am_wifi'),
  ('ac', 'AC', 'am_ac'),
  ('washing_machine', 'Washer', 'am_washing'),
  ('gas_pipeline', 'Piped gas', 'am_gas'),
  ('balcony', 'Balcony', 'am_balcony'),
];

const mustAmenitiesInSociety = <(String, String, String)>[
  ('lift', 'Lift', 'am_lift'),
  ('security', 'Security', 'am_security'),
  ('power_backup', 'Power backup', 'am_power'),
  ('gym', 'Gym', 'am_gym'),
  ('parking', 'Car parking', 'park_car'),
];

/// The question allows up to 8 picks.
const mustAmenitiesMax = 8;

String amenityArt(String key) {
  for (final item in [...mustAmenitiesInFlat, ...mustAmenitiesInSociety]) {
    if (item.$1 == key) {
      return item.$3;
    }
  }
  return 'am_wifi';
}

/// Known amenity keys from a saved `role_tenant.wanted_amenities` value.
List<String> mustAmenitiesFrom(Object? raw) {
  final known = {
    for (final item in [...mustAmenitiesInFlat, ...mustAmenitiesInSociety])
      item.$1,
  };
  final out = <String>[];
  for (final item in (raw is List ? raw : const <Object?>[])) {
    final key = '$item'.trim().toLowerCase().replaceAll(RegExp(r'[\s-]+'), '_');
    if (known.contains(key) && !out.contains(key)) {
      out.add(key);
    }
  }
  return out;
}

/// The signed-in tenant's must-have amenities (`role_tenant.wanted_amenities`).
/// The priorities page sets it on load and on save; the saved page reads it.
final mustAmenitiesProvider = NotifierProvider<MustAmenities, List<String>>(
  MustAmenities.new,
);

class MustAmenities extends Notifier<List<String>> {
  var _set = false;

  @override
  List<String> build() {
    ref.watch(sessionProvider.select((session) => session.userId));
    _set = false;
    unawaited(Future<void>.microtask(_load));
    return const [];
  }

  Future<void> _load() async {
    try {
      final row = await RegistrationRepository.ownTenant();
      if (!_set && row != null) {
        state = mustAmenitiesFrom(row['wanted_amenities']);
      }
    } on Object catch (error) {
      debugPrint('wanted_amenities: $error');
    }
  }

  void set(List<String> keys) {
    _set = true;
    state = List.unmodifiable(keys);
  }

  /// Saves the picks on the tenant row the engine reads. A missing column
  /// or a question that is not asked of this person is logged, not fatal.
  Future<void> save(List<String> keys) async {
    set(keys);
    try {
      await RegistrationRepository.saveAnswer(
        role: 'tenant',
        fieldKey: 'wanted_amenities',
        value: keys,
      );
    } on Object catch (error) {
      debugPrint('wanted_amenities save: $error');
    }
  }
}
