import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:homizi/core/backend/registration_repository.dart';
import 'package:homizi/features/personalize/personalization.dart';
import 'package:homizi/features/profile_create/profile_create_store.dart';
import 'package:homizi/features/roommates/roomie/roomie_store.dart';

/// City the member saved, not the browse header's Ahmedabad default.
///
/// `account_identity.current_city` wins, then the tenant search city, then
/// the profile draft.
final savedViewerCityProvider = FutureProvider<String>((ref) async {
  final identity = await RegistrationRepository.ownIdentity();
  final current = identity?['current_city']?.toString().trim() ?? '';
  if (current.length >= 2) {
    return current;
  }
  final tenant = await RegistrationRepository.ownTenant();
  final search = tenant?['search_city']?.toString().trim() ?? '';
  if (search.length >= 2) {
    return search;
  }
  final store = ref.read(profileCreateStoreProvider);
  await store.restoreDevice();
  final profile = store.draft.city.trim();
  if (profile.length >= 2) {
    return profile;
  }
  return '';
});

/// Saved account or profile city.
///
/// A saved priority city and a personalization city follow. Empty means
/// nothing was saved yet; feeds then use the browse header city.
final viewerCityProvider = Provider<String>((ref) {
  final saved = ref.watch(savedViewerCityProvider).asData?.value.trim() ?? '';
  if (saved.length >= 2) {
    return saved;
  }
  final priorities = ref.watch(searchPrioritiesProvider);
  if (priorities.saved && priorities.city.trim().length >= 2) {
    return priorities.city.trim();
  }
  final personal = ref.watch(personalizationProvider).city.trim();
  if (personal.length >= 2) {
    return personal;
  }
  return '';
});
