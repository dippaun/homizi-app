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
