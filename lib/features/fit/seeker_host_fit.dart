import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:homizi/core/config/app_config_provider.dart';
import 'package:homizi/core/ids/uuid_id.dart';
import 'package:homizi/features/account/account_providers.dart';
import 'package:homizi/features/fit/fit_providers.dart';
import 'package:homizi/features/fit/fit_result.dart';
import 'package:homizi/features/fit/host_fit_rpc.dart';
import 'package:homizi/features/fit/match_badge.dart';
import 'package:homizi/features/fit/why_this_match_sheet.dart';
import 'package:homizi/features/roles/role_provider.dart';
import 'package:homizi/features/session/sign_in_source.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// A seeker's score against the viewer's own home, from the rules engine's
/// `seeker_fit_reasons_for_host` (flat_fit run for the seeker, plus the
/// owner-safe factors behind it). The owner then sees the same number the
/// seeker sees on that home. Nothing is scored here.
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
/// When the viewer has homes but the database has no real score for the
/// seeker ([isHostFitFiller]), the result has no score (`hasScore` false).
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
    final rows = await seekerFitRows(Supabase.instance.client, [userId]);
    return seekerHostFitFromRows(rows, userId);
  } on Object {
    return null;
  }
});

/// [userId]'s row from [seekerFitRows] as a [SeekerHostFit]. The database's
/// 0% stand-in ([isHostFitFiller]: the host has homes, none in the seeker's
/// city) comes back with no score, so nothing shows it as 0% and the chat
/// does not fall back to another kind of score. Null when there is no row.
SeekerHostFit? seekerHostFitFromRows(
  Iterable<Map<dynamic, dynamic>> rows,
  String userId,
) {
  for (final row in rows) {
    final listing = '${row['listing_id'] ?? ''}';
    final score = row['score'];
    if ('${row['user_id']}' != userId || !isUuid(listing) || score is! num) {
      continue;
    }
    final title = '${row['listing_title'] ?? ''}';
    if (isHostFitFiller(row)) {
      return SeekerHostFit(
        listingId: listing,
        listingTitle: title,
        result: FitResult(
          id: listing,
          kind: 'seeker',
          score: null,
          band: 'unknown',
          estimated: false,
          missesMust: false,
          factors: const [],
        ),
      );
    }
    final result = fitResultFromRow(row, kind: 'seeker');
    if (result == null) {
      continue;
    }
    return SeekerHostFit(
      listingId: listing,
      listingTitle: title,
      result: result,
    );
  }
  return null;
}

/// The [seekerHomeFitProvider] key for a seeker and one of the viewer's homes.
String seekerHomeFitKey(String userId, String listingId) =>
    '${userId.trim()}|${listingId.trim()}';

/// A seeker's score on ONE of the viewer's own homes (the home a chat is
/// about), from `seeker_fit_by_home_for_host`: the same engine, gate and
/// owner-safe factors as [seekerHostFitProvider], which only gives the best
/// home. Null when that home is not the viewer's, is in another city, or the
/// function is not on the database yet.
final seekerHomeFitProvider = FutureProvider.family<FitResult?, String>((
  ref,
  key,
) async {
  ref.watch(fitEpochProvider);
  final parts = key.split('|');
  if (parts.length != 2 || !isUuid(parts[0]) || !isUuid(parts[1])) {
    return null;
  }
  final config = ref.watch(appConfigProvider);
  if (!config.connectsToSupabase ||
      ref.watch(forceDemoModeProvider) ||
      !ref.watch(signedInProvider)) {
    return null;
  }
  try {
    final raw = await Supabase.instance.client.rpc<dynamic>(
      'seeker_fit_by_home_for_host',
      params: {
        'p_user_ids': [parts[0]],
      },
    );
    return seekerHomeFitFromRows(
      [
        for (final row in raw is List ? raw : const <dynamic>[])
          if (row is Map) row,
      ],
      userId: parts[0],
      listingId: parts[1],
    );
  } on Object {
    return null;
  }
});

/// The row of [rows] (from `seeker_fit_by_home_for_host`) for [userId] on
/// [listingId], or null.
FitResult? seekerHomeFitFromRows(
  Iterable<Map<dynamic, dynamic>> rows, {
  required String userId,
  required String listingId,
}) {
  for (final row in rows) {
    if ('${row['user_id']}' == userId &&
        '${row['listing_id']}' == listingId &&
        row['score'] is num) {
      return fitResultFromRow(row, kind: 'seeker');
    }
  }
  return null;
}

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
    if (asHost != null && !asHost.result.hasScore) {
      // The viewer hosts homes, none in this seeker's city: no score, and no
      // 0% badge. The Tenant briefs card shows no percent either.
      return const SizedBox.shrink();
    }
    if (asHost != null && isUuid(listing) && listing != asHost.listingId) {
      // A chat about another of the viewer's homes: that home's score.
      final home = ref.watch(
        seekerHomeFitProvider(seekerHomeFitKey(otherUserId, listing)),
      );
      if (home.isLoading) {
        return const SizedBox.shrink();
      }
      final fit = home.asData?.value;
      if (fit != null) {
        if (!fit.hasScore) {
          return const SizedBox.shrink();
        }
        return MatchBadge(
          fit: fit,
          ring: true,
          badgeKey: badgeKey,
          onTap: fit.factors.isEmpty
              ? null
              : () => showWhyThisMatch(context, fit),
        );
      }
    }
    if (asHost != null && (listing.isEmpty || listing == asHost.listingId)) {
      return MatchBadge(
        fit: asHost.result,
        ring: true,
        badgeKey: badgeKey,
        onTap: asHost.result.factors.isEmpty
            ? null
            : () => showWhyThisMatch(context, asHost.result),
      );
    }
    final role = ref.watch(currentRoleProvider);
    if (role == HomiziRole.host || role == HomiziRole.broker) {
      // A host or broker is scored only against their own published homes.
      // Their own flatmate or listing fit would show a stray ~0% here.
      return const SizedBox.shrink();
    }
    if (isUuid(listing)) {
      return ListingFitBadge(
        listingId: listing,
        badgeKey: badgeKey,
        hideWithoutScore: true,
        ring: true,
      );
    }
    if (isUuid(otherUserId)) {
      return FlatmateFitBadge(
        userId: otherUserId,
        badgeKey: badgeKey,
        hideWithoutScore: true,
        ring: true,
      );
    }
    return const SizedBox.shrink();
  }
}
