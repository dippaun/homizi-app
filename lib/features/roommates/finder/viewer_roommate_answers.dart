import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:homizi/core/backend/registration_repository.dart';
import 'package:homizi/core/location/city_locality_field.dart';
import 'package:homizi/core/location/place_autocomplete_field.dart';
import 'package:homizi/features/roommates/domain/roommate_traits.dart';
import 'package:homizi/features/session/session_controller.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// City and traits saved on the signed-in account.
///
/// [ready] means this object was read for [userId]. An empty [city] is a real
/// answer: that account has not saved a city. It is not a cue to reuse another
/// account's city.
class ViewerRoommateAnswers {
  const ViewerRoommateAnswers({
    required this.ready,
    required this.userId,
    required this.city,
    required this.traits,
  });

  final bool ready;
  final String userId;
  final String city;
  final RoommateTraits traits;

  static const unavailable = ViewerRoommateAnswers(
    ready: false,
    userId: '',
    city: '',
    traits: RoommateTraits(city: ''),
  );
}

/// Loads the current auth user's own city. Device caches are not consulted.
///
/// Tests replace this with a fixed answer for one user id.
final viewerRoommateAnswersLoaderProvider =
    Provider<Future<ViewerRoommateAnswers> Function()>((ref) {
      ref.watch(sessionProvider.select((session) => session.userId));
      return loadViewerRoommateAnswers;
    });

Future<ViewerRoommateAnswers> loadViewerRoommateAnswers() async {
  final id = RegistrationRepository.userId;
  if (id == null) {
    return ViewerRoommateAnswers.unavailable;
  }
  final city = canonicalRoommateCity(await _ownCity());
  return ViewerRoommateAnswers(
    ready: true,
    userId: id,
    city: city,
    traits: RoommateTraits(city: city),
  );
}

/// Catalogue spelling of a city the account actually saved.
///
/// "ahmedbad" is the same city as Ahmedabad. A blank value stays blank.
/// Delhi and Delhi NCR stay different cities.
String canonicalRoommateCity(String raw) {
  final head = raw.split(',').first.trim();
  if (head.length < 2) {
    return '';
  }
  for (final name in catalogCities) {
    if (name.toLowerCase() == head.toLowerCase()) {
      return name;
    }
  }
  final hit = closestCatalogPlace(head, catalogCitySuggestions());
  final label = (hit?.city ?? '').trim();
  if (label.isEmpty) {
    return head;
  }
  return label;
}

bool sameRoommateCity(String a, String b) {
  final left = canonicalRoommateCity(a);
  final right = canonicalRoommateCity(b);
  if (left.isEmpty || right.isEmpty) {
    return false;
  }
  return left.toLowerCase() == right.toLowerCase();
}

Future<String> _ownCity() async {
  final reads = <Future<String?> Function()>[
    // Same order as the server's person_city: current city, then the
    // tenant search city, so Home, Search and Roommate show one city.
    () async => (await RegistrationRepository.ownIdentity())?['current_city']
        ?.toString(),
    () async =>
        (await RegistrationRepository.ownTenant())?['search_city']?.toString(),
    () async => (await _ownColumn('profile_details', 'city')),
    () async => (await _ownColumn('tenant_preferences', 'city')),
    () async => (await _ownColumn('roommate_profiles', 'city')),
  ];
  for (final read in reads) {
    try {
      final value = (await read())?.trim() ?? '';
      if (value.length >= 2) {
        return value;
      }
    } on Object {
      continue;
    }
  }
  return '';
}

Future<String?> _ownColumn(String table, String column) async {
  final id = RegistrationRepository.userId;
  final SupabaseClient? client;
  try {
    client = Supabase.instance.client;
  } on Object {
    return null;
  }
  if (id == null) {
    return null;
  }
  final row = await client
      .from(table)
      .select(column)
      .eq('user_id', id)
      .maybeSingle();
  return row?[column]?.toString();
}
