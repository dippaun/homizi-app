import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:homizi/core/backend/registration_repository.dart';
import 'package:homizi/features/personalize/personalization.dart';
import 'package:homizi/features/roles/role_provider.dart';
import 'package:homizi/features/roles/spec_role_flow.dart';
import 'package:homizi/features/session/session_controller.dart';
import 'package:homizi/features/session/sign_in_source.dart';

/// The signed-in person's own saved "I am looking for" answers. Null when
/// nothing is saved yet or the account is signed out.
final ownLookingForProvider = FutureProvider<List<String>?>((ref) async {
  final uid = ref.watch(sessionProvider.select((session) => session.userId));
  if (uid == null || uid.isEmpty) {
    return null;
  }
  final tenant = await RegistrationRepository.ownTenant();
  final saved = tenant?['looking_for'];
  if (saved is List && saved.isNotEmpty) {
    return [for (final item in saved) item.toString()];
  }
  return null;
});

/// True when the signed-in person said they have a place to share (a
/// home-sharer). Read from their own `role_tenant` row.
final ownHasPlaceToShareProvider = FutureProvider<bool>((ref) async {
  final uid = ref.watch(sessionProvider.select((session) => session.userId));
  if (uid == null || uid.isEmpty) {
    return false;
  }
  final tenant = await RegistrationRepository.ownTenant();
  return tenant?['has_place_to_share'] == true;
});

/// True when the person looks for a flatmate and also for flats. The home
/// search and tab show next to the Roommate page.
final flatsAlsoProvider = Provider<bool>((ref) {
  if (!ref.watch(signedInProvider)) {
    return false;
  }
  return specAlsoSearchFlats(ref.watch(ownLookingForProvider).asData?.value);
});

/// True when the signed-in person's own saved answer is "a flatmate" and
/// nothing else. Read for the signed-in account only, so another person's
/// answer on the same device never decides this.
final flatmateSearchAnswerProvider = FutureProvider<bool>((ref) async {
  final uid = ref.watch(sessionProvider.select((session) => session.userId));
  if (uid == null || uid.isEmpty) {
    return false;
  }
  final saved = await ref.watch(ownLookingForProvider.future);
  if (saved != null && saved.isNotEmpty) {
    return specFlatmateSearch(saved);
  }
  // No saved answer yet: use this account's own preferences page answer.
  return ref.read(personalizationProvider).lookingFor == 'flatmate';
});

/// True when the signed-in tenant chose to be discoverable as a flatmate.
/// Only the saved answer counts. A missing one is not a yes.
final discoverableAsFlatmateProvider = FutureProvider<bool>((ref) async {
  final uid = ref.watch(sessionProvider.select((session) => session.userId));
  if (uid == null || uid.isEmpty) {
    return false;
  }
  final tenant = await RegistrationRepository.ownTenant();
  return tenant?['discoverable_as_flatmate'] == true;
});

/// A person who searches homes and also a flatmate: the saved "looking for"
/// has a flatmate plus a home type ([flatsAlsoProvider]), or they are
/// discoverable as a flatmate. Never true for a flatmate-only search.
final tenantFlatmateModeProvider = Provider<bool>((ref) {
  if (!ref.watch(signedInProvider)) {
    return false;
  }
  if (ref.watch(flatsAlsoProvider)) {
    return true;
  }
  final role = ref.watch(currentRoleProvider);
  if (role != HomiziRole.tenant && role != null) {
    return false;
  }
  if (ref.watch(flatmateModeProvider)) {
    return false;
  }
  return ref.watch(discoverableAsFlatmateProvider).asData?.value ?? false;
});

/// Looking for a flatmate: the app shows people (the Roommate page and Likes)
/// and never flats. Looking for flats keeps the home search.
final flatmateModeProvider = Provider<bool>((ref) {
  if (!ref.watch(signedInProvider)) {
    return false;
  }
  if (ref.watch(flatsAlsoProvider)) {
    return false;
  }
  final role = ref.watch(currentRoleProvider);
  if (role == HomiziRole.roommate) {
    // A home-sharer (has a place to share) gets the sharer bar and the flat
    // search. A flatmate-only seeker keeps the people-only bar. Until the
    // saved answers load, keep the flatmate bar so it does not flicker.
    final sharer = ref.watch(ownHasPlaceToShareProvider);
    final saved = ref.watch(ownLookingForProvider);
    if (!sharer.hasValue || !saved.hasValue) {
      return true;
    }
    if (sharer.value == true) {
      return false;
    }
    final looking = saved.value;
    // No saved answer yet: a roommate account searches for a flatmate.
    return looking == null || looking.isEmpty || specFlatmateSearch(looking);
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
