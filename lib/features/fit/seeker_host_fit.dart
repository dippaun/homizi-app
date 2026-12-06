import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:homizi/core/config/app_config_provider.dart';
import 'package:homizi/core/ids/uuid_id.dart';
import 'package:homizi/features/account/account_providers.dart';
import 'package:homizi/features/fit/fit_providers.dart';
import 'package:homizi/features/fit/fit_result.dart';
import 'package:homizi/features/fit/match_badge.dart';
import 'package:homizi/features/session/sign_in_source.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// A seeker's score against the viewer's own home, from the rules engine's
/// `seeker_fit_for_host` (flat_fit run for the seeker). The owner then sees
/// the same number the seeker sees on that home. Nothing is scored here.
class SeekerHostFit {
  const SeekerHostFit({
    required this.listingId,
    required this.listingTitle,
    required this.result,
  });

  final String listingId;
  final String listingTitle;
  final FitResult result;
}

/// Null when the viewer has no home the seeker could be scored against.
final seekerHostFitProvider = FutureProvider.family<SeekerHostFit?, String>((
  ref,
  userId,
) async {
  ref.watch(fitEpochProvider);
  final config = ref.watch(appConfigProvider);
  if (!isUuid(userId) ||
      !config.connectsToSupabase ||
      ref.watch(forceDemoModeProvider) ||
      !ref.watch(signedInProvider)) {
    return null;
  }
  try {
    final raw = await Supabase.instance.client.rpc<dynamic>(
      'seeker_fit_for_host',
      params: {
        'p_user_ids': [userId],
      },
    );
    final rows = raw is List ? raw : const <dynamic>[];
    for (final row in rows) {
      if (row is! Map) {
        continue;
      }
      final listing = '${row['listing_id'] ?? ''}';
      final score = row['score'];
      if ('${row['user_id']}' != userId || !isUuid(listing) || score is! num) {
        continue;
      }
      return SeekerHostFit(
        listingId: listing,
        listingTitle: '${row['listing_title'] ?? ''}',
        result: FitResult(
          id: listing,
          kind: 'listing',
          score: score.round(),
          band: '${row['band'] ?? ''}',
          estimated: row['estimated'] == true,
          missesMust: row['misses_must'] == true,
          factors: const [],
        ),
      );
    }
    return null;
  } on Object {
    return null;
  }
});

/// The chat header score. For the owner of [listingId] it is the seeker's
/// score on that home, the same number the seeker sees. Otherwise it is the
/// viewer's own `flat_fit` (or `flatmate_fit` when there is no home).
class ChatFitBadge extends ConsumerWidget {
  const ChatFitBadge({
    required this.otherUserId,
    this.listingId,
    this.badgeKey,
    super.key,
  });

  final String otherUserId;
  final String? listingId;
  final Key? badgeKey;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final listing = (listingId ?? '').trim();
    final host = ref.watch(seekerHostFitProvider(otherUserId));
    if (host.isLoading) {
      return const SizedBox.shrink();
    }
    final asHost = host.asData?.value;
    if (asHost != null &&
        asHost.result.hasScore &&
        (listing.isEmpty || listing == asHost.listingId)) {
      return MatchBadge(fit: asHost.result, compact: true, badgeKey: badgeKey);
    }
    if (isUuid(listing)) {
      return ListingFitBadge(
        listingId: listing,
        badgeKey: badgeKey,
        hideWithoutScore: true,
      );
    }
    if (isUuid(otherUserId)) {
      return FlatmateFitBadge(
        userId: otherUserId,
        badgeKey: badgeKey,
        hideWithoutScore: true,
      );
    }
    return const SizedBox.shrink();
  }
}
