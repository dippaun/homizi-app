import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:homizi/core/ids/uuid_id.dart';
import 'package:homizi/features/fit/fit_providers.dart';
import 'package:homizi/features/fit/fit_result.dart';
import 'package:homizi/features/fit/seeker_host_fit.dart';
import 'package:homizi/features/roles/role_provider.dart';

/// The one server fit for a chat, chosen exactly as [ChatFitBadge] chooses
/// the thread header's score, so the inbox pill and the header never differ:
/// - you host homes: the seeker's score on the home the chat is about
///   (`seeker_fit_by_home_for_host`), else on your best home;
/// - a host or broker with no home in their city: nothing;
/// - about a home: your `flat_fit` on it;
/// - otherwise: your `flatmate_fit` with the person.
/// Null while loading or when the server has no score.
FitResult? watchChatFit(
  WidgetRef ref, {
  required String? otherUserId,
  String? listingId,
}) {
  final other = (otherUserId ?? '').trim();
  final listing = (listingId ?? '').trim();
  if (other.isNotEmpty) {
    final host = ref.watch(seekerHostFitProvider(other));
    if (host.isLoading) {
      return null;
    }
    final asHost = host.asData?.value;
    if (asHost != null && !asHost.result.hasScore) {
      return null;
    }
    if (asHost != null && isUuid(listing) && listing != asHost.listingId) {
      // A chat about another of your homes: that home's score.
      final home = ref.watch(
        seekerHomeFitProvider(seekerHomeFitKey(other, listing)),
      );
      if (home.isLoading) {
        return null;
      }
      final fit = home.asData?.value;
      if (fit != null) {
        return fit.hasScore ? fit : null;
      }
    }
    if (asHost != null && (listing.isEmpty || listing == asHost.listingId)) {
      return asHost.result;
    }
  }
  final role = ref.watch(currentRoleProvider);
  if (role == HomiziRole.host || role == HomiziRole.broker) {
    return null;
  }
  if (isUuid(listing)) {
    return watchListingFit(ref, listing);
  }
  if (isUuid(other)) {
    return watchFlatmateFit(ref, other);
  }
  return null;
}
