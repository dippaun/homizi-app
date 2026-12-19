import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:homizi/core/l10n/translate.dart';
import 'package:homizi/core/media/photo_source.dart';
import 'package:homizi/core/routing/route_paths.dart';
import 'package:homizi/core/theme/homizi_colors.dart';
import 'package:homizi/core/widgets/homizi_back.dart';
import 'package:homizi/core/widgets/state_views.dart';
import 'package:homizi/features/discovery/discovery_controller.dart';
import 'package:homizi/features/discovery/domain/listing.dart';
import 'package:homizi/features/discovery/domain/listing_match.dart';
import 'package:homizi/features/fit/fit_providers.dart';
import 'package:homizi/features/fit/match_badge.dart';
import 'package:homizi/features/matching/homizi_ai_loader.dart';
import 'package:homizi/features/roommates/finder/finder_controller.dart';
import 'package:homizi/features/roommates/finder/roommate_qualities.dart';
import 'package:homizi/features/shared_home/domain/occupancy.dart';
import 'package:homizi/features/shared_home/occupancy_search_screen.dart';
import 'package:homizi/features/shared_home/shared_home_paths.dart';
import 'package:homizi/features/shared_home/shared_home_providers.dart';
import 'package:homizi/features/shared_home/shared_home_widgets.dart';
import 'package:homizi/features/shell/min_touch.dart';
import 'package:homizi/shared/widgets/homizi_match_card.dart';
import 'package:homizi/ui/kit/handoff_layout.dart';

bool isSharedRoomListing(Listing listing) => isSharedHomeListing(listing);

/// Shared homes ranked by actual room availability ("Matching homes for
/// you" / "Room options for you"). The match % on every card comes from the
/// shared listing scorer, the same one the detail screen uses.
class SharedRoomsScreen extends ConsumerWidget {
  const SharedRoomsScreen({super.key, this.entry = OccupancyEntry.roomie});

  final OccupancyEntry entry;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final roomie = entry == OccupancyEntry.roomie;
    final homes = ref.watch(sharedHomesProvider);
    final need = ref.watch(occupancyNeedProvider);
    // Order by the rules engine's own score (flat_fit). A home without a
    // server score ranks after the ones that have one and shows no badge.
    final scores = watchListingScores(ref, [
      for (final home in homes.homes) home.listing.id,
    ]);
    final ranked = rankSharedHomes(
      homes.homes,
      need,
      (home) =>
          ListingMatch(score: scores[home.listing.id] ?? -1, factors: const []),
    );
    final list = _HomesList(
      ranked: ranked,
      need: need,
      state: homes,
      entry: entry,
    );
    final title = roomie ? 'Room options for you' : 'Matching homes for you';
    return MinTouchScope(
      child: HandoffScaffold(
        scaffoldKey: const Key('flatmate-rooms-screen'),
        bar: HandoffBar(
          title: homiziText(context, title),
          subtitle: homiziText(context, 'Join a home that already has people.'),
          leading: const HomiziBackButton(),
          trailing: HandoffPill(
            label: homiziText(context, 'Filter'),
            icon: Icons.groups_outlined,
            tone: HandoffTone.roommate,
            onTap: () => context.push(
              roomie ? SharedHomePaths.roomie : SharedHomePaths.search,
            ),
          ),
        ),
        body: roomie
            ? DefaultTabController(
                length: 2,
                child: Column(
                  children: [
                    _Tabs(homes: ranked.where((r) => r.fit.fits).length),
                    Expanded(
                      child: TabBarView(children: [list, const _NewRoomies()]),
                    ),
                  ],
                ),
              )
            : list,
      ),
    );
  }
}

class _Tabs extends ConsumerWidget {
  const _Tabs({required this.homes});

  final int homes;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final roomies = ref.watch(finderProvider.select((s) => s.deck.length));
    return TabBar(
      key: const Key('shared-tabs'),
      labelColor: HomiziColors.brandDeepRed,
      indicatorColor: HomiziColors.brandOrange,
      unselectedLabelColor: HomiziColors.inkSoft,
      tabs: [
        Tab(
          key: const Key('shared-tab-homes'),
          text: '${homiziText(context, 'Shared homes')} ($homes)',
        ),
        Tab(
          key: const Key('shared-tab-roomies'),
          text: roomies == 0
              ? homiziText(context, 'New roomies')
              : '${homiziText(context, 'New roomies')} ($roomies)',
        ),
      ],
    );
  }
}

class _HomesList extends ConsumerWidget {
  const _HomesList({
    required this.ranked,
    required this.need,
    required this.state,
    required this.entry,
  });

  final List<RankedHome> ranked;
  final OccupancyNeed need;
  final SharedHomesState state;
  final OccupancyEntry entry;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final fits = [
      for (final row in ranked)
        if (row.fit.fits) row,
    ];
    final others = [
      for (final row in ranked)
        if (!row.fit.fits) row,
    ];
    final people = need.people == 1 ? '1 person' : '${need.people} people';
    return ListView(
      key: const Key('flatmate-rooms-list'),
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 28),
      children: [
        Material(
          color: HomiziColors.white,
          shape: RoundedRectangleBorder(
            side: const BorderSide(color: HomiziColors.line),
            borderRadius: BorderRadius.circular(14),
          ),
          child: ListTile(
            key: const Key('occ-summary'),
            leading: const Icon(Icons.tune, color: HomiziColors.brandOrange),
            title: Text(
              '${homiziText(context, people)} · ${homiziText(context, need.occupancy.label)}',
            ),
            subtitle: Text('${budgetLine(need)} · ${need.locality}'),
            trailing: TextButton(
              key: const Key('occ-edit'),
              onPressed: () => context.pushReplacement(
                entry == OccupancyEntry.roomie
                    ? SharedHomePaths.roomie
                    : SharedHomePaths.search,
              ),
              child: Text(
                homiziText(context, 'Edit'),
                style: const TextStyle(color: HomiziColors.brandDeepRed),
              ),
            ),
          ),
        ),
        if (state.loading) ...[
          const SizedBox(height: 12),
          const LinearProgressIndicator(key: Key('shared-loading')),
          const SizedBox(height: 6),
          Text(homiziText(context, 'Loading homes listed on HOMIZI…')),
        ],
        if (state.error != null) ...[
          const SizedBox(height: 12),
          Material(
            color: HomiziColors.errorWash,
            borderRadius: BorderRadius.circular(12),
            child: ListTile(
              key: const Key('shared-error'),
              leading: const Icon(Icons.wifi_off, color: HomiziColors.error),
              title: Text(homiziText(context, 'Listed homes did not load')),
              subtitle: Text(
                homiziText(context, 'Sample homes are still shown below.'),
              ),
              trailing: TextButton(
                key: const Key('shared-retry'),
                onPressed: () {
                  unawaited(ref.read(discoveryProvider.notifier).refresh());
                },
                child: Text(homiziText(context, 'Retry')),
              ),
            ),
          ),
        ],
        const SizedBox(height: 16),
        if (fits.isEmpty)
          EmptyState(
            key: const Key('shared-empty'),
            title: 'No home fits that yet',
            message:
                'Try flexible occupancy, a smaller group, or another locality.',
            actionLabel: 'Change my search',
            onAction: () => context.pushReplacement(
              entry == OccupancyEntry.roomie
                  ? SharedHomePaths.roomie
                  : SharedHomePaths.search,
            ),
          ),
        for (final row in fits) ...[
          SharedHomeCard(row: row, need: need),
          const SizedBox(height: 16),
        ],
        if (others.isNotEmpty) ...[
          Text(
            homiziText(context, 'Other homes (rooms do not fit your ask)'),
            key: const Key('shared-others'),
            style: Theme.of(
              context,
            ).textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 10),
          for (final row in others) ...[
            SharedHomeCard(row: row, need: need),
            const SizedBox(height: 16),
          ],
        ],
      ],
    );
  }
}

/// One shared home: photo with match %, occupancy details and housemate.
class SharedHomeCard extends ConsumerWidget {
  const SharedHomeCard({required this.row, required this.need, super.key});

  final RankedHome row;
  final OccupancyNeed need;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final home = row.home;
    final saved = ref.watch(
      discoveryProvider.select((s) => s.savedIds.contains(home.id)),
    );
    final free = home.occupancy.freePlaces;
    return HomiziMatchCard(
      tapKey: Key('shared-room-${home.id}'),
      title: home.listing.title,
      price: home.priceLine,
      locality: home.place,
      photos: home.listing.photoAssets,
      photoSeed: home.id,
      verified: home.listing.listingVerified || home.listing.hostVerified,
      matchBadge: ListingFitBadge(
        listingId: home.listing.id,
        badgeKey: Key('shared-match-${home.id}'),
        hideWithoutScore: true,
      ),
      onTap: () => context.push(SharedHomePaths.home(home.id)),
      chips: [
        HomiziCardChip(home.tag),
        if (free != null) HomiziCardChip(free == 1 ? '1 spot' : '$free spots'),
        if (home.sample) const HomiziCardChip('Sample home'),
      ],
      actions: [
        if (!home.sample)
          HomiziCardAction(
            actionKey: Key('shared-save-${home.id}'),
            tooltip: saved ? 'Remove from saved' : 'Save home',
            icon: saved ? Icons.favorite : Icons.favorite_border,
            filled: saved,
            onPressed: () async {
              final notice = await ref
                  .read(discoveryProvider.notifier)
                  .toggleSave(home.id);
              if (context.mounted) {
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(content: Text(homiziText(context, notice.message))),
                );
              }
            },
          ),
      ],
      footer: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _LivingHere(
            key: Key('shared-occupancy-${home.id}'),
            mates: home.occupancy.housemates,
            living: home.occupancy.currentlyLiving,
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Icon(
                row.fit.fits ? Icons.check_circle : Icons.info_outline,
                size: 18,
                color: row.fit.fits
                    ? HomiziColors.success
                    : HomiziColors.warning,
              ),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  homiziText(context, row.fit.line),
                  key: Key('shared-fit-${home.id}'),
                  style: const TextStyle(
                    color: HomiziColors.muted,
                    fontSize: 13,
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// Faces of the people who live there, "2 living here" and who they are.
class _LivingHere extends StatelessWidget {
  const _LivingHere({required this.mates, required this.living, super.key});

  final List<Housemate> mates;
  final int? living;

  @override
  Widget build(BuildContext context) {
    final count = living ?? mates.length;
    final faces = mates.take(3).toList();
    final jobs = [
      for (final m in mates)
        if (m.occupation.trim().isNotEmpty) m.occupation.trim(),
    ];
    final who = jobs.isEmpty
        ? ''
        : ' · with ${jobs.length == 1 ? jobs.first : '${jobs.length} ${jobs.toSet().length == 1 ? '${jobs.first}s' : 'people'}'}';
    return Row(
      children: [
        if (faces.isNotEmpty)
          SizedBox(
            width: 22.0 * (faces.length - 1) + 30,
            height: 30,
            child: Stack(
              children: [
                for (var i = 0; i < faces.length; i++)
                  Positioned(
                    left: 22.0 * i,
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        border: Border.all(color: HomiziColors.white, width: 2),
                      ),
                      child: ShAvatar(initial: faces[i].initial, size: 26),
                    ),
                  ),
              ],
            ),
          ),
        if (faces.isNotEmpty) const SizedBox(width: 8),
        Expanded(
          child: Text.rich(
            TextSpan(
              children: [
                TextSpan(
                  text: count <= 0
                      ? homiziText(context, 'Ask who lives here')
                      : homiziText(context, '$count living here'),
                  style: const TextStyle(
                    fontWeight: FontWeight.w700,
                    color: HomiziColors.ink,
                  ),
                ),
                TextSpan(
                  text: who,
                  style: const TextStyle(color: HomiziColors.muted),
                ),
              ],
            ),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(fontSize: 13),
          ),
        ),
      ],
    );
  }
}

class _NewRoomies extends ConsumerStatefulWidget {
  const _NewRoomies();

  @override
  ConsumerState<_NewRoomies> createState() => _NewRoomiesState();
}

class _NewRoomiesState extends ConsumerState<_NewRoomies> {
  @override
  void initState() {
    super.initState();
    unawaited(Future.microtask(ref.read(finderProvider.notifier).ensureLoaded));
  }

  @override
  Widget build(BuildContext context) {
    final snapshot = ref.watch(finderProvider);
    final loading = snapshot.loading && snapshot.people.isEmpty;
    if (!loading && snapshot.error != null && snapshot.people.isEmpty) {
      return ErrorState(
        title: 'Roomies did not load',
        message: snapshot.error!,
        onRetry: () => unawaited(ref.read(finderProvider.notifier).load()),
      );
    }
    final deck = snapshot.deck;
    return HomiziAiMatchGate(
      loading: loading,
      kind: HomiziAiKind.roommates,
      child: deck.isEmpty
          ? EmptyState(
              title: 'No new roomies right now',
              message:
                  'Open the roommate finder to change the city or filters.',
              actionLabel: 'Open roommate finder',
              onAction: () => context.go(RoutePaths.roommate),
            )
          : ListView.separated(
              key: const Key('shared-roomies-list'),
              padding: const EdgeInsets.fromLTRB(20, 12, 20, 28),
              itemCount: deck.length,
              separatorBuilder: (context, index) => const SizedBox(height: 10),
              itemBuilder: (context, index) {
                final person = deck[index];
                return HomiziMatchCard(
                  cardKey: Key('shared-roomie-${person.id}'),
                  title: person.name,
                  price: person.seeker.budgetLabel,
                  locality: person.seeker.localityLabel,
                  person: true,
                  photos: [
                    personPortrait(
                      personId: person.id,
                      photoRef: person.seeker.photoRef,
                      gallery: person.gallery,
                    ),
                  ],
                  photoSeed: person.id,
                  verified: person.seeker.trust.anyIdentity,
                  matchBadge: FlatmateFitBadge(
                    userId: person.id,
                    badgeKey: Key('shared-roomie-match-${person.id}'),
                    hideWithoutScore: true,
                  ),
                  onTap: () =>
                      context.push(RoutePaths.roommatePerson(person.id)),
                  chips: [
                    if ([
                      if (person.seeker.age > 0) '${person.seeker.age}',
                      if (person.seeker.profession.trim().isNotEmpty)
                        person.seeker.profession.trim(),
                    ].isNotEmpty)
                      HomiziCardChip(
                        [
                          if (person.seeker.age > 0) '${person.seeker.age}',
                          if (person.seeker.profession.trim().isNotEmpty)
                            person.seeker.profession.trim(),
                        ].join(' · '),
                      ),
                  ],
                  qualityIcons: roommateQualitySymbols(person),
                );
              },
            ),
    );
  }
}
