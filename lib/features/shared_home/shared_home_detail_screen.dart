import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:homizi/core/format/inr.dart';
import 'package:homizi/core/l10n/translate.dart';
import 'package:homizi/core/routing/route_paths.dart';
import 'package:homizi/core/theme/homizi_colors.dart';
import 'package:homizi/core/widgets/homizi_back.dart';
import 'package:homizi/core/widgets/state_views.dart';
import 'package:homizi/features/nearby/nearby_places_preview.dart';
import 'package:homizi/features/shared_home/domain/occupancy.dart';
import 'package:homizi/features/shared_home/shared_home_paths.dart';
import 'package:homizi/features/shared_home/shared_home_providers.dart';
import 'package:homizi/features/shared_home/shared_home_widgets.dart';
import 'package:homizi/ui/kit/handoff_layout.dart';

/// "Home & housemate details": rooms, who lives there, the housemate, and
/// the same match % as the card.
class SharedHomeDetailScreen extends ConsumerWidget {
  const SharedHomeDetailScreen({required this.homeId, super.key});

  final String homeId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(sharedHomesProvider);
    final home = state.byId(homeId);
    final missing = home == null;
    return HandoffScaffold(
      scaffoldKey: const Key('shared-detail-screen'),
      bar: missing
          ? HandoffBar(
              title: homiziText(context, 'Home & housemate details'),
              leading: const HomiziBackButton(),
            )
          : null,
      body: missing
          ? (state.loading
                ? const LoadingState(message: 'Loading this home…')
                : EmptyState(
                    title: 'This home is not available',
                    message: 'It may have been rented or taken down.',
                    actionLabel: 'See other homes',
                    onAction: () =>
                        context.pushReplacement(SharedHomePaths.results()),
                  ))
          : _Body(home: home),
    );
  }
}

class _Body extends ConsumerWidget {
  const _Body({required this.home});

  final SharedHome home;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final text = Theme.of(context).textTheme;
    final need = ref.watch(occupancyNeedProvider);
    final match = ref.watch(sharedHomeScoreProvider)(home);
    final requests = ref.watch(joinRequestsProvider);
    JoinRequest? open;
    for (final row in requests) {
      if (row.homeId == home.id && row.open) {
        open = row;
        break;
      }
    }
    final fit = fitFor(home, need);
    final full = (home.occupancy.freePlaces ?? 1) <= 0;
    final share = home.shareFor(need.occupancy);
    final free = home.occupancy.freePlaces;
    final roomLine = free == null
        ? home.priceLine
        : '${free == 1 ? '1 room free' : '$free rooms free'} · ${home.priceLine}';
    return Column(
      children: [
        Expanded(
          child: ListView(
            key: const Key('shared-detail-list'),
            padding: const EdgeInsets.only(bottom: 24),
            children: [
              SizedBox(
                height: 300,
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    ShHomePhoto(
                      asset: home.listing.photoAssets.isEmpty
                          ? null
                          : home.listing.photoAssets.first,
                      match: match,
                      pillKey: const Key('shared-detail-match'),
                      height: 300,
                    ),
                    const IgnorePointer(
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            begin: Alignment.topCenter,
                            end: Alignment.bottomCenter,
                            colors: [Color(0x00171A21), Color(0xC7171A21)],
                            stops: [0.4, 1],
                          ),
                        ),
                      ),
                    ),
                    Positioned(
                      top: MediaQuery.paddingOf(context).top + 4,
                      left: 4,
                      child: const HomiziBackButton(),
                    ),
                    Positioned(
                      left: 16,
                      right: 16,
                      bottom: 16,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            homiziText(context, 'Home & housemate details'),
                            style: handoffLabel.copyWith(
                              color: HomiziColors.white,
                            ),
                          ),
                          Text(
                            home.listing.title,
                            style: handoffHeadline.copyWith(
                              color: HomiziColors.white,
                              fontSize: 24,
                            ),
                          ),
                          Text(
                            roomLine,
                            style: handoffLabel.copyWith(
                              color: HomiziColors.white,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 14, 16, 0),
                child: Column(
                  children: [
                    Row(
                      children: [
                        Flexible(child: ShTag(label: home.tag)),
                        if (home.sample) ...[
                          const SizedBox(width: 8),
                          const ShSampleChip(),
                        ],
                      ],
                    ),
                    const SizedBox(height: 8),
                    Align(
                      alignment: Alignment.centerLeft,
                      child: Text(
                        '${home.place} · ${home.priceLine}',
                        style: handoffBody,
                      ),
                    ),
                    const SizedBox(height: 12),
                    HandoffSection(
                      child: Row(
                        children: [
                          Icon(
                            fit.fits ? Icons.check_circle : Icons.info_outline,
                            color: fit.fits
                                ? HomiziColors.success
                                : HomiziColors.warning,
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              homiziText(context, fit.line),
                              key: const Key('shared-detail-fit'),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 12),
                    NearbyPlacesPreview(
                      cacheKey: home.listing.id,
                      city: home.listing.city,
                      locality: home.listing.locality,
                      latitude: home.listing.approxLatitude,
                      longitude: home.listing.approxLongitude,
                      listing: home.listing,
                    ),
                    if (home.listing.summary.isNotEmpty) ...[
                      const SizedBox(height: 8),
                      Text(home.listing.summary, style: text.bodyMedium),
                    ],
                    const SizedBox(height: 16),
                    ShSection(
                      title: 'About the home',
                      icon: Icons.home_outlined,
                      child: ShOccupancyTable(
                        occupancy: home.occupancy,
                        shareLine: '${formatInr(share)} / month',
                        tableKey: const Key('shared-detail-occupancy'),
                      ),
                    ),
                    const SizedBox(height: 14),
                    ShSection(
                      title: 'Who lives here',
                      icon: Icons.person_outline,
                      child: home.occupancy.housemates.isEmpty
                          ? Text(
                              homiziText(
                                context,
                                home.occupancy.currentlyLiving == 0
                                    ? 'Nobody lives here yet. You would be the first.'
                                    : 'The host has not added who lives here yet.',
                              ),
                            )
                          : Column(
                              children: [
                                for (final mate in home.occupancy.housemates)
                                  _Housemate(mate: mate),
                              ],
                            ),
                    ),
                    if (!home.sample) ...[
                      const SizedBox(height: 10),
                      OutlinedButton.icon(
                        key: const Key('shared-full-listing'),
                        onPressed: () =>
                            context.push(RoutePaths.listing(home.id)),
                        icon: const Icon(Icons.open_in_new),
                        label: Text(homiziText(context, 'View full listing')),
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ),
        ),
        HandoffBottomBar(
          child: open != null
              ? ShGradientButton(
                  buttonKey: const Key('shared-view-request'),
                  icon: Icons.mark_email_read_outlined,
                  label: 'View your join request',
                  onPressed: () =>
                      context.push(SharedHomePaths.request(open!.id)),
                )
              : ShGradientButton(
                  buttonKey: const Key('shared-request-join'),
                  icon: Icons.send_outlined,
                  label: full ? 'This home is full' : 'Ask to join',
                  onPressed: full
                      ? null
                      : () => context.push(SharedHomePaths.join(home.id)),
                ),
        ),
      ],
    );
  }
}

class _Housemate extends StatelessWidget {
  const _Housemate({required this.mate});

  final Housemate mate;

  @override
  Widget build(BuildContext context) {
    final age = mate.age;
    final line = [
      if (age != null) '$age yrs',
      if (mate.occupation.isNotEmpty) mate.occupation,
    ].join(' | ');
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          ShAvatar(initial: mate.initial, size: 48),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '${mate.displayName} (${homiziText(context, 'Existing tenant')})',
                  style: const TextStyle(
                    fontWeight: FontWeight.w700,
                    color: HomiziColors.ink,
                  ),
                ),
                if (line.isNotEmpty) Text(line),
                const SizedBox(height: 6),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    for (final tag in mate.tags) ShTraitChip(label: tag),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
