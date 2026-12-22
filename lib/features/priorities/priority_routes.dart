import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:homizi/core/format/inr.dart';
import 'package:homizi/core/format/place_label.dart';
import 'package:homizi/core/l10n/translate.dart';
import 'package:homizi/core/routing/route_paths.dart';
import 'package:homizi/core/theme/homizi_colors.dart';
import 'package:homizi/core/widgets/saved_summary.dart';
import 'package:homizi/features/discovery/discovery_controller.dart';
import 'package:homizi/features/discovery/domain/listing.dart';
import 'package:homizi/features/fit/fit_providers.dart';
import 'package:homizi/features/fit/fit_result.dart';
import 'package:homizi/features/fit/why_this_match_sheet.dart';
import 'package:homizi/features/priorities/priorities_screen.dart';
import 'package:homizi/features/priorities/priority_preferences.dart';
import 'package:homizi/features/roommates/roomie/priority_match.dart';
import 'package:homizi/features/roommates/roomie/roomie_store.dart';
import 'package:homizi/shared/widgets/homizi_match_card.dart';
import 'package:homizi/ui/design/hz.dart';
import 'package:homizi/ui/design/hz_signup.dart';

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
        backgroundColor: Colors.white,
        body: SafeArea(
          bottom: false,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 10, 20, 0),
                child: Align(
                  alignment: Alignment.centerLeft,
                  child: Tooltip(
                    message: homiziText(context, 'Back'),
                    child: HzBackButton(
                      // Back to the priorities screen (and so to wherever it
                      // was opened from), not straight to Home.
                      onPressed: () {
                        if (context.canPop()) {
                          context.pop();
                        } else {
                          context.go(RoutePaths.home);
                        }
                      },
                    ),
                  ),
                ),
              ),
              Expanded(
                child: host
                    ? _HostSummary(where: where)
                    : _TenantSummary(where: where),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Ring, "YOUR MATCH RULES", "Priorities *saved*" and where it was saved.
class _Saved extends StatelessWidget {
  const _Saved({required this.where, required this.count});

  final String where;
  final int count;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        SizedBox(
          height: 120,
          child: Center(
            child: Container(
              width: 104,
              height: 104,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: Colors.white,
                border: Border.all(color: Hz.orange, width: 3),
                boxShadow: const [
                  BoxShadow(
                    color: Color(0x33F75620),
                    blurRadius: 30,
                    spreadRadius: 6,
                  ),
                ],
              ),
              child: Stack(
                clipBehavior: Clip.none,
                children: [
                  const Center(child: HzArt('step_rules', size: 70)),
                  Positioned(
                    right: -2,
                    bottom: -2,
                    child: Container(
                      width: 30,
                      height: 30,
                      decoration: BoxDecoration(
                        color: Hz.orange,
                        shape: BoxShape.circle,
                        border: Border.all(color: Colors.white, width: 3),
                      ),
                      child: const Icon(
                        Icons.check_rounded,
                        size: 16,
                        color: Colors.white,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
        const SizedBox(height: 16),
        Text(
          homiziText(context, 'Your match rules').toUpperCase(),
          style: Hz.label.copyWith(color: Hz.accent),
        ),
        const SizedBox(height: 6),
        Text.rich(
          TextSpan(
            children: [
              TextSpan(text: '${homiziText(context, 'Priorities')} '),
              TextSpan(
                text: homiziText(context, 'saved'),
                style: Hz.serif.copyWith(fontSize: 30),
              ),
            ],
          ),
          textAlign: TextAlign.center,
          style: Hz.display.copyWith(fontSize: 28),
        ),
        const SizedBox(height: 8),
        if (count > 0)
          Text(
            homiziText(
              context,
              'Every home and flatmate now shows a match % from your $count priorities.',
            ),
            textAlign: TextAlign.center,
            style: const TextStyle(
              fontSize: 15,
              height: 1.45,
              color: Hz.muted,
            ),
          ),
        const SizedBox(height: 6),
        Text(
          homiziText(context, where),
          key: const Key('priority-saved-where'),
          textAlign: TextAlign.center,
          style: const TextStyle(fontSize: 12.5, color: Hz.muted),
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
      padding: EdgeInsets.fromLTRB(
        20,
        0,
        20,
        24 + MediaQuery.paddingOf(context).bottom,
      ),
      children: [
        _Saved(where: where, count: rows.length),
        const SizedBox(height: 20),
        _RuleGrid(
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
        const SizedBox(height: 22),
        Text(
          homiziText(context, 'Match preview (based on your priorities)'),
          style: Hz.display.copyWith(fontSize: 17),
        ),
        const SizedBox(height: 10),
        if (discovery.loading && discovery.listings.isEmpty)
          Padding(
            key: const Key('priority-preview-loading'),
            padding: const EdgeInsets.symmetric(vertical: 12),
            child: Row(
              children: [
                const SizedBox(
                  width: 16,
                  height: 16,
                  child: CircularProgressIndicator(strokeWidth: 2),
                ),
                const SizedBox(width: 10),
                Text(
                  homiziText(context, 'Finding homes that fit…'),
                  style: const TextStyle(color: Hz.muted),
                ),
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
            style: const TextStyle(color: Hz.muted),
          )
        else
          for (final row in preview)
            _PreviewCard(listing: row.listing, fit: row.fit),
        const SizedBox(height: 12),
        const _BetterMatches(),
        const SizedBox(height: 22),
        HzSignupButton(
          buttonKey: const Key('priority-find-matches'),
          label: 'Show my matches',
          onPressed: () => context.go(RoutePaths.explore),
        ),
        const SizedBox(height: 12),
        _OutlineButton(
          buttonKey: const Key('priority-edit-again'),
          label: 'Change my answers',
          onPressed: () {
            final router = GoRouter.of(context);
            if (router.canPop()) {
              router.pop();
            } else {
              router.go(RoutePaths.priorities);
            }
          },
        ),
        const SizedBox(height: 4),
        Center(
          child: TextButton(
            key: const Key('priority-saved-home'),
            style: TextButton.styleFrom(foregroundColor: Hz.muted),
            onPressed: () => context.go(RoutePaths.home),
            child: Text(homiziText(context, 'Back to Home')),
          ),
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
    final rows = p.activeOrdered;
    return ListView(
      key: const Key('priority-summary'),
      padding: EdgeInsets.fromLTRB(
        20,
        0,
        20,
        24 + MediaQuery.paddingOf(context).bottom,
      ),
      children: [
        _Saved(where: where, count: rows.length),
        const SizedBox(height: 18),
        Text(
          homiziText(context, 'Preferred tenant profile').toUpperCase(),
          textAlign: TextAlign.center,
          style: Hz.label,
        ),
        if (p.propertyLabel.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(top: 4),
            child: Text(
              '${homiziText(context, 'For')} ${p.propertyLabel}',
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 13, color: Hz.muted),
            ),
          ),
        const SizedBox(height: 14),
        _RuleGrid(
          children: [
            for (final c in rows)
              _SummaryRow(
                rowKey: Key('priority-summary-${hostCriterionWire(c)}'),
                rank: rows.indexOf(c) + 1,
                label: hostCriterionTitle(c),
                value: p.valueLine(c),
                mustHave: p.isMustHave(c),
                onAdd: () => context.push(RoutePaths.priorities),
              ),
          ],
        ),
        const SizedBox(height: 16),
        Text(
          homiziText(
            context,
            'Top match profiles now rank seekers by this list. A must-have miss moves a seeker to Other profiles.',
          ),
          textAlign: TextAlign.center,
          style: const TextStyle(fontSize: 13.5, height: 1.45, color: Hz.ink),
        ),
        const SizedBox(height: 22),
        HzSignupButton(
          buttonKey: const Key('priority-see-top-matches'),
          label: 'See Top Match Profiles',
          onPressed: () => context.push(RoutePaths.hostTopMatches),
        ),
        const SizedBox(height: 12),
        _OutlineButton(
          buttonKey: const Key('priority-saved-done'),
          label: 'Done',
          onPressed: () => context.go(RoutePaths.home),
        ),
      ],
    );
  }
}

/// The saved rules as circles in rows, with the must-have legend under.
class _RuleGrid extends StatelessWidget {
  const _RuleGrid({required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    if (children.isEmpty) {
      return const SizedBox.shrink();
    }
    return Column(
      children: [
        Wrap(
          alignment: WrapAlignment.center,
          spacing: 6,
          runSpacing: 14,
          children: children,
        ),
        const SizedBox(height: 14),
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              width: 12,
              height: 12,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                border: Border.all(color: Hz.orange, width: 2),
              ),
            ),
            const SizedBox(width: 6),
            Text(
              homiziText(context, 'Orange ring = must-have'),
              style: const TextStyle(fontSize: 12.5, color: Hz.muted),
            ),
          ],
        ),
      ],
    );
  }
}

class _OutlineButton extends StatelessWidget {
  const _OutlineButton({
    required this.buttonKey,
    required this.label,
    required this.onPressed,
  });

  final Key buttonKey;
  final String label;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.white,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: const BorderSide(color: Hz.line, width: 1.5),
      ),
      child: InkWell(
        key: buttonKey,
        borderRadius: BorderRadius.circular(16),
        onTap: onPressed,
        child: SizedBox(
          height: 54,
          child: Center(
            child: Text(
              homiziText(context, label),
              style: const TextStyle(
                fontFamily: 'PlusJakartaSans',
                fontSize: 17,
                fontWeight: FontWeight.w700,
                color: Hz.ink,
              ),
            ),
          ),
        ),
      ),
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
    final filled = SavedField(
      label: label,
      icon: savedFieldIcon(label),
      value: value,
    ).filled;
    return Semantics(
      label: homiziText(
        context,
        '$rank. ${filled ? '$label: $value' : label}. '
        '${mustHave ? 'Must have' : 'Flexible'}',
      ),
      excludeSemantics: true,
      child: GestureDetector(
        key: rowKey,
        onTap: filled ? null : onAdd,
        child: SizedBox(
          width: 82,
          child: Column(
            children: [
              Stack(
                clipBehavior: Clip.none,
                children: [
                  Container(
                    width: 60,
                    height: 60,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: mustHave ? Hz.wash : Colors.white,
                      border: Border.all(
                        color: mustHave ? Hz.orange : Hz.line,
                        width: mustHave ? 2.5 : 1.5,
                      ),
                    ),
                    child: Icon(
                      savedFieldIcon(label),
                      size: 26,
                      color: filled ? Hz.orange : Hz.muted,
                    ),
                  ),
                  Positioned(
                    right: -4,
                    top: -4,
                    child: Container(
                      width: 20,
                      height: 20,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: mustHave ? Hz.accent : const Color(0xFFE8E2DC),
                        border: Border.all(color: Colors.white, width: 2),
                      ),
                      child: Text(
                        '$rank',
                        style: TextStyle(
                          fontSize: 10.5,
                          fontWeight: FontWeight.w800,
                          color: mustHave ? Colors.white : Hz.ink,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              Text(
                homiziText(context, filled ? value : 'Add $label'),
                textAlign: TextAlign.center,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 12.5,
                  height: 1.25,
                  fontWeight: FontWeight.w700,
                  color: filled ? Hz.ink : Hz.accent,
                ),
              ),
            ],
          ),
        ),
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
        color: const Color(0xFFF3FAF5),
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
