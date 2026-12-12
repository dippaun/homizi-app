import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:homizi/core/backend/registration_repository.dart';
import 'package:homizi/features/personalize/personalization.dart';
import 'package:homizi/features/roles/role_provider.dart';
import 'package:homizi/features/roles/spec_role_flow.dart';
import 'package:homizi/features/session/session_controller.dart';
import 'package:homizi/features/session/sign_in_source.dart';

/// True when the signed-in person's own saved answer is "a flatmate" and
/// nothing else. Read for the signed-in account only, so another person's
/// answer on the same device never decides this.
final flatmateSearchAnswerProvider = FutureProvider<bool>((ref) async {
  final uid = ref.watch(sessionProvider.select((session) => session.userId));
  if (uid == null || uid.isEmpty) {
    return false;
  }
  final tenant = await RegistrationRepository.ownTenant();
  final saved = tenant?['looking_for'];
  if (saved is List && saved.isNotEmpty) {
    return specFlatmateSearch(saved);
  }
  // No saved answer yet: use this account's own preferences page answer.
  return ref.read(personalizationProvider).lookingFor == 'flatmate';
});

/// True when the signed-in tenant searches homes and also a flatmate: their
/// own saved "looking for" has a flatmate plus a home type, or they chose to
/// be discoverable as a flatmate. Only saved answers count.
final tenantFlatmateAnswerProvider = FutureProvider<bool>((ref) async {
  final uid = ref.watch(sessionProvider.select((session) => session.userId));
  if (uid == null || uid.isEmpty) {
    return false;
  }
  final tenant = await RegistrationRepository.ownTenant();
  return tenantSearchesHomesAndFlatmates(
    lookingFor: tenant?['looking_for'],
    discoverable: tenant?['discoverable_as_flatmate'],
  );
});

/// Pure rule behind [tenantFlatmateAnswerProvider].
bool tenantSearchesHomesAndFlatmates({
  Object? lookingFor,
  Object? discoverable,
}) {
  final values = <String>[
    if (lookingFor is List) ...lookingFor.map((item) => item.toString()),
  ];
  const homes = {'entire_home', 'private_room', 'shared_room', 'pg'};
  final wantsHomes = values.any(homes.contains);
  if (values.contains('flatmate') && wantsHomes) {
    return true;
  }
  return discoverable == true && !specFlatmateSearch(values);
}

/// A tenant who searches homes and also a flatmate. Never true for a
/// flatmate-only search, and never for another role.
final tenantFlatmateModeProvider = Provider<bool>((ref) {
  if (!ref.watch(signedInProvider)) {
    return false;
  }
  final role = ref.watch(currentRoleProvider);
  if (role != HomiziRole.tenant && role != null) {
    return false;
  }
  if (ref.watch(flatmateModeProvider)) {
    return false;
  }
  return ref.watch(tenantFlatmateAnswerProvider).asData?.value ?? false;
});

/// Looking for a flatmate: the app shows people (the Roommate page and Likes)
/// and never flats. Looking for flats keeps the home search.
final flatmateModeProvider = Provider<bool>((ref) {
  if (!ref.watch(signedInProvider)) {
    return false;
  }
  final role = ref.watch(currentRoleProvider);
  if (role == HomiziRole.roommate) {
    return true;
  }
  if (role != HomiziRole.tenant && role != null) {
    return false;
  }
  return ref.watch(flatmateSearchAnswerProvider).asData?.value ?? false;
});

/// Pages that list flats. Flatmate mode sends these to the Roommate page.
/// Priorities stays open: flatmates set their match % there after sign-up.
bool isFlatBrowsePath(String path) {
  const flatPaths = {
    '/home',
    '/explore',
    '/flats',
    '/search',
    '/search/start',
    '/search/matches',
    '/filters',
  };
  return flatPaths.contains(path);
}
