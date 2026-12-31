import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:homizi/core/config/app_config_provider.dart';
import 'package:homizi/core/ids/uuid_id.dart';
import 'package:homizi/features/account/account_providers.dart';
import 'package:homizi/features/owner/owner_providers.dart';
import 'package:homizi/features/seekers/domain/seeker_profile.dart';
import 'package:homizi/features/seekers/live_host_seekers.dart';
import 'package:homizi/features/session/session_controller.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// A seeker with the server's fit for one of the owner's homes.
class OwnerTopSeeker {
  const OwnerTopSeeker({
    required this.profile,
    required this.score,
    required this.total,
  });

  final SeekerPublicProfile profile;
  final int score;

  /// How many seekers have a real score for the owner's homes.
  final int total;
}

/// The owner's best seekers across their live homes, highest fit first,
/// from the same live load as Interested Seekers (`host_live_seekers`,
/// `seeker_fit_reasons_for_host`, `host_seeker_cards`). Empty in demo mode
/// and signed out, so the section stays hidden.
final ownerTopSeekersProvider =
    FutureProvider.autoDispose<List<OwnerTopSeeker>>((ref) async {
      final config = ref.watch(appConfigProvider);
      final self = ref.watch(sessionProvider).userId;
      if (!config.connectsToSupabase ||
          ref.watch(forceDemoModeProvider) ||
          self == null ||
          !isUuid(self)) {
        return const [];
      }
      try {
        final data = await loadLiveHostSeekers(
          owner: ref.watch(ownerGatewayProvider),
          client: Supabase.instance.client,
        );
        final live = {
          for (final home in data.properties)
            if (home.live) home.id,
        };
        final rows = <(SeekerPublicProfile, int)>[
          for (final seeker in data.seekers)
            if (data.fits[seeker.userId] case final fit?
                when live.contains(fit.listingId) && !fit.missesMust)
              (seeker, fit.score),
        ]..sort((a, b) => b.$2.compareTo(a.$2));
        return [
          for (final row in rows)
            OwnerTopSeeker(profile: row.$1, score: row.$2, total: rows.length),
        ];
      } on Object {
        return const [];
      }
    });
