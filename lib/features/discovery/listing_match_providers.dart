import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:homizi/core/backend/registration_repository.dart';
import 'package:homizi/core/config/app_config.dart';
import 'package:homizi/core/config/app_config_provider.dart';
import 'package:homizi/features/account/account_providers.dart';
import 'package:homizi/features/discovery/discovery_controller.dart';
import 'package:homizi/features/discovery/domain/listing.dart';
import 'package:homizi/features/discovery/domain/listing_match.dart';
import 'package:homizi/features/discovery/listing_match_remote.dart';
import 'package:homizi/features/inventory/inventory_providers.dart';
import 'package:homizi/features/matching/match_engine.dart';
import 'package:homizi/features/matching/match_inputs.dart';
import 'package:homizi/features/office/office_repository.dart';
import 'package:homizi/features/profile_create/profile_create_store.dart';
import 'package:homizi/features/roommates/roomie/roomie_store.dart';
import 'package:homizi/features/search_properties/search_store.dart';
import 'package:homizi/features/session/session_controller.dart';
import 'package:homizi/features/session/sign_in_source.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

final savedRequirementProvider = FutureProvider<DetailedRequirement?>((
  ref,
) async {
  final config = ref.watch(appConfigProvider);
  final forceDemo = ref.watch(forceDemoModeProvider);
  if (!config.connectsToSupabase || forceDemo) {
    final draft = await ref
        .watch(inventoryGatewayProvider)
        .loadLatestRequirement();
    if (draft == null || draft.city.trim().isEmpty) {
      return null;
    }
    return detailedRequirementFromDraft(draft);
  }
  return _loadSupabaseRequirement();
});

final activeRequirementProvider = Provider<DetailedRequirement>((ref) {
  // The last Search Properties search is the seeker's most explicit ask, so
  // its results and the homes they open are scored against it.
  final search = ref.watch(savedPropertySearchProvider).asData?.value;
  if (search != null) {
    final asked = search.toRequirement();
    if (asked.isSpecified) {
      return asked;
    }
  }
  final saved = ref.watch(savedRequirementProvider).asData?.value;
  if (saved != null && saved.isSpecified) {
    return saved;
  }
  final config = ref.watch(appConfigProvider);
  final forceDemo = ref.watch(forceDemoModeProvider);
  final contact = ref.watch(sessionProvider).contact.trim().toLowerCase();
  if (!config.connectsToSupabase ||
      forceDemo ||
      contact == AppConfig.stagingTestEmail) {
    return demoTenantRequirement;
  }
  return const DetailedRequirement();
});

/// The shared listing → seeker scorer. Every listing percent comes from
/// [scoreMatch], so a card and the screen it opens agree. The provider
/// rebuilds when the saved search, priorities, office, or roomie brief change.
final listingScorerProvider = Provider<ListingMatch Function(Listing)>((ref) {
  if (!ref.watch(signedInProvider)) {
    return (_) => const ListingMatch.hidden();
  }
  if (!ref.watch(searchPrioritiesProvider).saved) {
    return (_) => const ListingMatch.hidden();
  }
  final seeker = _seeker(ref);
  final hosts = ref.watch(hostMatchFactsProvider).asData?.value ?? const {};
  final computedAt = DateTime.now();
  return (listing) => listingMatchFromReport(
    scoreMatch(
      seeker: seeker,
      subject: matchSubjectFromListing(
        listing,
        host: hosts[listing.hostUserId],
      ),
      computedAt: computedAt,
    ),
  );
});

/// The poster's saved smoking and move-in, used when the listing left them
/// blank. Signup already asked, so the sheet should not call them unlisted.
final hostMatchFactsProvider = FutureProvider<Map<String, HostMatchFacts>>((
  ref,
) async {
  final cards = await RegistrationRepository.listRoommateCards();
  final facts = <String, HostMatchFacts>{};
  for (final card in cards) {
    final id = card['user_id']?.toString() ?? '';
    if (id.isEmpty) {
      continue;
    }
    facts[id] = hostFactsFromCard(card);
  }
  return facts;
});

final savedMatchAnswersProvider = FutureProvider<SavedMatchAnswers>((
  ref,
) async {
  final identity = await RegistrationRepository.ownIdentity();
  final tenant = await RegistrationRepository.ownTenant();
  final lifestyle = await RegistrationRepository.ownLifestyle();
  final store = ref.read(profileCreateStoreProvider);
  return SavedMatchAnswers.fromRows(
    identity: identity,
    tenant: tenant,
    lifestyle: lifestyle,
    pets: store.draft.pets,
    moveInLabel: store.draft.moveInLabel,
    lookingFor: store.draft.lookingFor,
  );
});

SeekerMatchInput _seeker(Ref ref) {
  final search = ref.watch(savedPropertySearchProvider).asData?.value;
  final priorities = ref.watch(searchPrioritiesProvider);
  final savedRequirement = ref.watch(savedRequirementProvider).asData?.value;
  ref.watch(officeRevisionProvider);
  final office =
      ref.watch(savedOfficeProvider).asData?.value ??
      ref.watch(officeRepositoryProvider).primary;
  final brief = ref.watch(roomieProvider).brief;
  final SeekerMatchInput base;
  if (search != null && search.toRequirement().isSpecified) {
    base = seekerFromSearch(search, office: office, brief: brief);
  } else if (priorities.saved) {
    base = seekerFromPriorities(priorities, office: office, brief: brief);
  } else if (savedRequirement != null && savedRequirement.isSpecified) {
    base = seekerFromRequirement(
      savedRequirement,
      office: office,
      brief: brief,
    );
  } else {
    // Signup answers still score a home when no search was saved. An empty
    // seeker stays hidden so a demo brief cannot invent one percent.
    final saved = ref.watch(savedMatchAnswersProvider).asData?.value;
    if (saved == null) {
      return seekerWithSavedOffice(
        const SeekerMatchInput(),
        office,
        brief: brief,
      );
    }
    return seekerWithSavedOffice(
      applySavedAnswers(const SeekerMatchInput(), saved),
      office,
      brief: brief,
    );
  }
  final framed = frameSeeker(base, priorities);
  final saved = ref.watch(savedMatchAnswersProvider).asData?.value;
  if (saved == null) {
    return framed;
  }
  return applySavedAnswers(framed, saved);
}

/// [listingScorerProvider] for every home in the feed, keyed by listing id.
final listingMatchesProvider = Provider<Map<String, ListingMatch>>((ref) {
  final score = ref.watch(listingScorerProvider);
  final listings = ref.watch(discoveryProvider).listings;
  return {for (final listing in listings) listing.id: score(listing)};
});

/// Server scores replace the local breakdown only when the SQL function
/// returns factor rows. Until then the overlay stays empty.
final serverMatchOverlayProvider = FutureProvider<Map<String, ListingMatch>>((
  ref,
) async {
  final config = ref.watch(appConfigProvider);
  final forceDemo = ref.watch(forceDemoModeProvider);
  if (!config.connectsToSupabase || forceDemo) {
    return const {};
  }
  final requirement = ref.watch(activeRequirementProvider);
  final requirementId = requirement.id;
  if (requirementId == null || requirementId.isEmpty) {
    return const {};
  }
  final client = SupabaseServerMatchClient(Supabase.instance.client);
  final listings = ref.watch(discoveryProvider).listings;
  final overlay = <String, ListingMatch>{};
  for (final listing in listings) {
    final remote = await client.requirementListingMatch(
      listingId: listing.id,
      requirementId: requirementId,
    );
    if (remote == null || remote.factors.length < 2) {
      return overlay;
    }
    overlay[listing.id] = remote;
  }
  return overlay;
});

Future<DetailedRequirement?> _loadSupabaseRequirement() async {
  final client = Supabase.instance.client;
  final user = client.auth.currentUser;
  if (user == null) {
    return null;
  }
  try {
    final tenant = await RegistrationRepository.ownTenant();
    if (tenant == null) {
      return null;
    }
    return detailedRequirementFromRow({
      'city': tenant['search_city'],
      'localities': tenant['preferred_localities'],
      'budget_min_inr': tenant['budget_min_inr'],
      'budget_max_inr': tenant['budget_max_inr'],
      'move_in_date': tenant['move_in_date']?.toString(),
      'property_types': tenant['looking_for'],
      'furnishing': tenant['furnishing_preference'],
    });
  } catch (_) {
    return null;
  }
}
