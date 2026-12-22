import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:homizi/core/config/app_config_provider.dart';
import 'package:homizi/core/ids/uuid_id.dart';
import 'package:homizi/core/l10n/translate.dart';
import 'package:homizi/core/routing/route_paths.dart';
import 'package:homizi/core/widgets/water_score.dart';
import 'package:homizi/features/account/account_providers.dart';
import 'package:homizi/features/owner/owner_providers.dart';
import 'package:homizi/features/seekers/domain/seeker_profile.dart';
import 'package:homizi/features/seekers/live_host_seekers.dart';
import 'package:homizi/features/session/session_controller.dart';
import 'package:homizi/ui/design/hz.dart';
import 'package:homizi/ui/design/hz_owner.dart';
import 'package:homizi/ui/design/hz_social.dart';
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

/// "Seekers for you" on the owner home: the top three, each with the
/// seeker's own fit % (the number the seeker sees for this home).
class OwnerTopSeekers extends ConsumerWidget {
  const OwnerTopSeekers({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final rows = ref.watch(ownerTopSeekersProvider).asData?.value ?? const [];
    if (rows.isEmpty) {
      return const SizedBox.shrink();
    }
    final total = rows.first.total;
    return Column(
      key: const Key('owner-top-seekers'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        HzDeskHead(
          'Seekers for you',
          link: total > 3 ? 'See all $total' : 'See all',
          onLink: () => context.push(RoutePaths.hostSeekers),
        ),
        for (final row in rows.take(3))
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 10),
            child: _SeekerRow(row: row),
          ),
      ],
    );
  }
}

class _SeekerRow extends StatelessWidget {
  const _SeekerRow({required this.row});

  final OwnerTopSeeker row;

  @override
  Widget build(BuildContext context) {
    final profile = row.profile;
    final name = profile.name.trim().isEmpty ? 'Seeker' : profile.name.trim();
    final line = [
      if (profile.occupationLabel.trim().isNotEmpty) profile.occupationLabel,
      if (profile.hasBudget) profile.budgetText,
      if (profile.moveInLabel.trim().isNotEmpty)
        'moves ${profile.moveInLabel.trim()}',
    ].join(' · ');
    return InkWell(
      key: Key('owner-top-seeker-${profile.id}'),
      borderRadius: BorderRadius.circular(18),
      onTap: () => context.push(RoutePaths.hostSeekers),
      child: Container(
        padding: const EdgeInsets.all(12),
        decoration: Hz.card(radius: 18),
        child: Row(
          children: [
            HzRing(photo: profile.photoAsset, name: name, size: 48),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    profile.age == null
                        ? homiziText(context, name)
                        : '${homiziText(context, name)}, ${profile.age}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: Hz.display.copyWith(fontSize: 15, letterSpacing: 0),
                  ),
                  if (line.isNotEmpty)
                    Text(
                      homiziText(context, line),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontSize: 12, color: Hz.muted),
                    ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            HomiziWaterScore(
              key: Key('owner-top-seeker-fit-${profile.id}'),
              percent: row.score,
              size: 46,
            ),
          ],
        ),
      ),
    );
  }
}
