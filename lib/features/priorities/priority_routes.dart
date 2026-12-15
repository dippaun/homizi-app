import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:homizi/core/format/inr.dart';
import 'package:homizi/core/format/place_label.dart';
import 'package:homizi/core/l10n/translate.dart';
import 'package:homizi/core/routing/route_paths.dart';
import 'package:homizi/core/theme/homizi_colors.dart';
import 'package:homizi/core/widgets/homizi_back.dart';
import 'package:homizi/core/widgets/saved_summary.dart';
import 'package:homizi/features/discovery/discovery_controller.dart';
import 'package:homizi/features/discovery/domain/listing.dart';
import 'package:homizi/features/fit/fit_providers.dart';
import 'package:homizi/features/fit/fit_result.dart';
import 'package:homizi/features/fit/why_this_match_sheet.dart';
import 'package:homizi/features/priorities/priorities_screen.dart';
import 'package:homizi/features/priorities/priority_preferences.dart';
import 'package:homizi/features/priorities/priority_widgets.dart';
import 'package:homizi/features/roommates/roomie/priority_match.dart';
import 'package:homizi/features/roommates/roomie/roomie_store.dart';
import 'package:homizi/features/shared_home/shared_home_widgets.dart';
import 'package:homizi/shared/widgets/homizi_match_card.dart';

List<RouteBase> priorityRoutes() {
  return [
    GoRoute(
      path: RoutePaths.priorities,
      builder: (context, state) => PrioritiesScreen(
        side: state.uri.queryParameters['side'],
        focus: state.uri.queryParameters['focus'],
        editing: state.uri.queryParameters['edit'] == '1',
      ),
    ),
    GoRoute(
      path: RoutePaths.prioritiesSaved,
      builder: (context, state) => PrioritiesSavedScreen(
        host: state.uri.queryParameters['side'] == 'host',
      ),
    ),
  ];
}

/// The confirmation after Save: "Your priorities summary".
class PrioritiesSavedScreen extends ConsumerWidget {
  const PrioritiesSavedScreen({this.host = false, super.key});

  final bool host;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final sync = ref.watch(prioritySyncProvider);
    final where = switch (sync) {
      PrioritySync.account =>
        'Saved to your HOMIZI account. Matches use it now.',
      PrioritySync.failed =>
        'Not saved to your account yet. Go back and tap Save again.',
      _ => 'Priorities are saved on this device for this demo session.',
    };
    return RepaintBoundary(
      key: const Key('priority-saved-shot'),
      child: Scaffold(
        backgroundColor: HomiziColors.white,
        appBar: AppBar(
          automaticallyImplyLeading: false,
          backgroundColor: HomiziColors.white,
          foregroundColor: HomiziColors.ink,
          leading: HomiziBackButton(
            // Back to the priorities screen (and so to wherever it was
            // opened from), not straight to Home.
            onPressed: () {
              if (context.canPop()) {
                context.pop();
              } else {
                context.go(RoutePaths.home);
              }
            },
          ),
          title: Text(homiziText(context, 'Your priorities summary')),
        ),
        body: host ? _HostSummary(where: where) : _TenantSummary(where: where),
      ),
    );
  }
}

class _Saved extends StatelessWidget {
  const _Saved({required this.where});

  final String where;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        const Icon(Icons.check_circle, color: HomiziColors.success, size: 28),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                homiziText(context, 'Priorities saved'),
                style: const TextStyle(
                  color: HomiziColors.ink,
                  fontSize: 20,
                  fontWeight: FontWeight.w700,
                ),
              ),
              Text(
                homiziText(context, where),
                key: const Key('priority-saved-where'),
                style: const TextStyle(
                  color: HomiziColors.inkSoft,
                  fontSize: 12,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _TenantSummary extends ConsumerWidget {
  const _TenantSummary({required this.where});

  final String where;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final p = ref.watch(searchPrioritiesProvider);
    final discovery = ref.watch(discoveryProvider);
    // Percents come only from flat_fit (the rules engine). A home that is
    // still loading is left out, never scored in the app.
    final ranked = <({Listing listing, FitResult fit})>[
      for (final listing in discovery.listings)
        if (watchListingFit(ref, listing.id) case final fit?)
          if (fit.hasScore) (listing: listing, fit: fit),
    ]..sort((a, b) => (b.fit.score ?? 0).compareTo(a.fit.score ?? 0));
    final preview = ranked.take(3).toList();
    final rows = p.saved ? p.activeOrdered : const <PriorityCriterion>[];
    return ListView(
      key: const Key('priority-summary'),
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
      children: [
        _Saved(where: where),
        const SizedBox(height: 16),
        ShSection(
          child: Column(
            children: [
              for (final c in rows)
                _SummaryRow(
                  rowKey: Key('priority-summary-${criterionWire(c)}'),
                  rank: rows.indexOf(c) + 1,
                  label: criterionTitle(c),
                  value: criterionValue(p, c),
                  mustHave: p.isMustHave(c),
                  onAdd: () => context.push(
                    '${RoutePaths.priorities}?focus=${criterionWire(c)}',
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        const _BetterMatches(),
        const SizedBox(height: 16),
        Text(
          homiziText(context, 'Match preview (based on your priorities)'),
          style: Theme.of(context).textTheme.titleMedium?.copyWith(
            color: HomiziColors.brandDeepRed,
            fontWeight: FontWeight.w700,
          ),
        ),
        const SizedBox(height: 8),
        if (discovery.loading && discovery.listings.isEmpty)
          Padding(
            key: const Key('priority-preview-loading'),
            padding: const EdgeInsets.all(16),
            child: Row(
              children: [
                const Icon(Icons.hourglass_top, color: HomiziColors.muted),
                const SizedBox(width: 8),
                Text(homiziText(context, 'Finding homes that fit…')),
              ],
            ),
          )
        else if (preview.isEmpty)
          Text(
            homiziText(
              context,
              discovery.error != null
                  ? 'Homes could not be loaded right now. Find matches to try again.'
                  : 'No homes to preview yet. Find matches to search.',
            ),
            key: const Key('priority-preview-empty'),
            style: const TextStyle(color: HomiziColors.muted),
          )
        else
          for (final row in preview)
            _PreviewCard(listing: row.listing, fit: row.fit),
        const SizedBox(height: 16),
        ShGradientButton(
          buttonKey: const Key('priority-find-matches'),
          label: 'Find Matches Now',
          icon: Icons.chevron_right,
          onPressed: () => context.go(RoutePaths.explore),
        ),
        const SizedBox(height: 8),
        OutlinedButton(
          key: const Key('priority-edit-again'),
          style: OutlinedButton.styleFrom(
            foregroundColor: HomiziColors.brandDeepRed,
            minimumSize: const Size.fromHeight(46),
          ),
          onPressed: () {
            final router = GoRouter.of(context);
            if (router.canPop()) {
              router.pop();
            } else {
              router.go(RoutePaths.priorities);
            }
          },
          child: Text(homiziText(context, 'Edit priorities')),
        ),
        TextButton(
          key: const Key('priority-saved-home'),
          onPressed: () => context.go(RoutePaths.home),
          child: Text(homiziText(context, 'Back to Home')),
        ),
      ],
    );
  }
}

class _HostSummary extends ConsumerWidget {
  const _HostSummary({required this.where});

  final String where;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final p = ref.watch(hostTenantPrioritiesProvider);
    return ListView(
      key: const Key('priority-summary'),
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
      children: [
        _Saved(where: where),
        const SizedBox(height: 16),
        ShSection(
          title: 'Preferred tenant profile',
          icon: Icons.badge_outlined,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (p.propertyLabel.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Text(
                    '${homiziText(context, 'For')} ${p.propertyLabel}',
                    style: const TextStyle(color: HomiziColors.inkSoft),
                  ),
                ),
              for (final c in p.activeOrdered)
                _SummaryRow(
                  rowKey: Key('priority-summary-${hostCriterionWire(c)}'),
                  rank: p.activeOrdered.indexOf(c) + 1,
                  label: hostCriterionTitle(c),
                  value: p.valueLine(c),
                  mustHave: p.isMustHave(c),
                  onAdd: () => context.push(RoutePaths.priorities),
                ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        Text(
          homiziText(
            context,
            'Top match profiles now rank seekers by this list. A must-have miss moves a seeker to Other profiles.',
          ),
          style: const TextStyle(color: HomiziColors.ink),
        ),
        const SizedBox(height: 16),
        ShGradientButton(
          buttonKey: const Key('priority-see-top-matches'),
          label: 'See Top Match Profiles',
          icon: Icons.groups_outlined,
          onPressed: () => context.push(RoutePaths.hostTopMatches),
        ),
        const SizedBox(height: 8),
        OutlinedButton(
          key: const Key('priority-saved-done'),
          style: OutlinedButton.styleFrom(
            foregroundColor: HomiziColors.brandDeepRed,
            minimumSize: const Size.fromHeight(46),
          ),
          onPressed: () => context.go(RoutePaths.home),
          child: Text(homiziText(context, 'Done')),
        ),
      ],
    );
  }
}

class _SummaryRow extends StatelessWidget {
  const _SummaryRow({
    required this.rowKey,
    required this.rank,
    required this.label,
    required this.value,
    required this.mustHave,
    required this.onAdd,
  });

  final Key rowKey;
  final int rank;
  final String label;
  final String value;
  final bool mustHave;
  final VoidCallback onAdd;

  @override
  Widget build(BuildContext context) {
    return Padding(
      key: rowKey,
      padding: const EdgeInsets.symmetric(vertical: 5),
      child: Row(
        children: [
          PriorityBadge(rank: rank),
          const SizedBox(width: 10),
          Expanded(
            child:
                SavedField(
                  label: label,
                  icon: savedFieldIcon(label),
                  value: value,
                ).filled
                ? Row(
                    children: [
                      Icon(
                        savedFieldIcon(label),
                        size: 18,
                        color: HomiziColors.logoOrange,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          homiziText(context, '$label: $value'),
                          style: const TextStyle(
                            color: HomiziColors.ink,
                            fontWeight: FontWeight.w700,
                            fontSize: 14,
                          ),
                        ),
                      ),
                    ],
                  )
                : Align(
                    alignment: Alignment.centerLeft,
                    child: ActionChip(
                      avatar: Icon(
                        savedFieldIcon(label),
                        size: 16,
                        color: HomiziColors.logoOrange,
                      ),
                      label: Text(homiziText(context, 'Add $label')),
                      onPressed: onAdd,
                    ),
                  ),
          ),
          const SizedBox(width: 6),
          PriorityTypeChip(mustHave: mustHave),
        ],
      ),
    );
  }
}

class _BetterMatches extends StatelessWidget {
  const _BetterMatches();

  @override
  Widget build(BuildContext context) {
    const lines = [
      'Matches based on your priority ranking',
      'A home that misses a must-have stays out of the top band',
      'Flexible preferences still count, just less',
    ];
    return Container(
      key: const Key('priority-better-matches'),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: HomiziColors.successWash,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.auto_awesome, color: HomiziColors.success),
              const SizedBox(width: 8),
              Text(
                homiziText(context, 'Get better matches'),
                style: const TextStyle(
                  color: HomiziColors.ink,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          for (final line in lines)
            Padding(
              padding: const EdgeInsets.only(bottom: 4),
              child: Row(
                children: [
                  const Icon(
                    Icons.check_circle,
                    color: HomiziColors.success,
                    size: 18,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      homiziText(context, line),
                      style: const TextStyle(
                        color: HomiziColors.ink,
                        fontSize: 13,
                      ),
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

class _PreviewCard extends StatelessWidget {
  const _PreviewCard({required this.listing, required this.fit});

  final Listing listing;
  final FitResult fit;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: HomiziMatchCard(
        cardKey: Key('priority-preview-${listing.id}'),
        title: listing.title,
        price: '${formatInr(listing.rentInr)}/mo',
        locality: listingCardPlaceLine(listing.locality, listing.city),
        photos: listing.photoAssets,
        photoSeed: listing.id,
        verified: listing.listingVerified || listing.hostVerified,
        matchPercent: fit.score,
        matchKey: Key('priority-preview-match-${listing.id}'),
        onMatchTap: () => unawaited(showWhyThisMatch(context, fit)),
        onTap: () => context.push(RoutePaths.listing(listing.id)),
        chips: [
          if (listing.specLine.isNotEmpty) HomiziCardChip(listing.specLine),
          if (listing.listingVerified || listing.hostVerified)
            const HomiziCardChip('Verified', verified: true),
        ],
      ),
    );
  }
}
