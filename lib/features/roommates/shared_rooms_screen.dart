import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:homizi/core/l10n/translate.dart';
import 'package:homizi/core/media/photo_source.dart';
import 'package:homizi/core/routing/route_paths.dart';
import 'package:homizi/core/widgets/homizi_back.dart';
import 'package:homizi/core/widgets/listing_widgets.dart';
import 'package:homizi/core/widgets/state_views.dart';
import 'package:homizi/core/widgets/water_score.dart';
import 'package:homizi/features/discovery/discovery_controller.dart';
import 'package:homizi/features/discovery/domain/listing.dart';
import 'package:homizi/features/discovery/domain/listing_match.dart';
import 'package:homizi/features/fit/fit_providers.dart';
import 'package:homizi/features/fit/match_badge.dart';
import 'package:homizi/features/homi_house/homi_house_routes.dart';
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
import 'package:homizi/ui/design/hz.dart';
import 'package:homizi/ui/design/hz_social.dart';

bool isSharedRoomListing(Listing listing) => isSharedHomeListing(listing);

/// Shared homes ranked by actual room availability ("Rooms with
/// flatmates"). The match % on every card comes from the shared listing
/// scorer, the same one the detail screen uses.
class SharedRoomsScreen extends ConsumerStatefulWidget {
  const SharedRoomsScreen({super.key, this.entry = OccupancyEntry.roomie});

  final OccupancyEntry entry;

  @override
  ConsumerState<SharedRoomsScreen> createState() => _SharedRoomsScreenState();
}

class _SharedRoomsScreenState extends ConsumerState<SharedRoomsScreen> {
  var _tab = 0;

  @override
  Widget build(BuildContext context) {
    final entry = widget.entry;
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
      scores: scores,
    );
    final roomies = roomie
        ? ref.watch(finderProvider.select((s) => s.deck.length))
        : 0;
    final fitting = ranked.where((r) => r.fit.fits).length;
    return MinTouchScope(
      child: Scaffold(
        key: const Key('flatmate-rooms-screen'),
        backgroundColor: Colors.white,
        body: SafeArea(
          bottom: false,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              HzTitleBar(
                plain: 'Rooms with',
                italic: 'flatmates',
                subtitle: 'Join a home that already has people',
                onBack: () => HomiziBackButton.leave(context),
                trailing: HzIconButton(
                  buttonKey: const Key('flatmate-rooms-filter'),
                  icon: Icons.tune_rounded,
                  label: 'Filter',
                  onPressed: () => context.push(
                    roomie ? SharedHomePaths.roomie : SharedHomePaths.search,
                  ),
                ),
              ),
              if (roomie)
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 20),
                  child: HzTabs(
                    key: const Key('shared-tabs'),
                    selected: _tab,
                    onSelected: (index) => setState(() => _tab = index),
                    tabs: [
                      HzTab(
                        key: const Key('shared-tab-homes'),
                        label:
                            '${homiziText(context, 'Shared homes')} ($fitting)',
                      ),
                      HzTab(
                        key: const Key('shared-tab-roomies'),
                        label: roomies == 0
                            ? homiziText(context, 'New roomies')
                            : '${homiziText(context, 'New roomies')} ($roomies)',
                      ),
                    ],
                  ),
                ),
              Expanded(child: roomie && _tab == 1 ? const _NewRoomies() : list),
            ],
          ),
        ),
      ),
    );
  }
}

class _HomesList extends ConsumerWidget {
  const _HomesList({
    required this.ranked,
    required this.need,
    required this.state,
    required this.entry,
    required this.scores,
  });

  final List<RankedHome> ranked;
  final OccupancyNeed need;
  final SharedHomesState state;
  final OccupancyEntry entry;
  final Map<String, int> scores;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // A fit is only checked against a need the seeker saved; before that
    // every home is listed together, in server-score order.
    final fits = [
      for (final row in ranked)
        if (!need.saved || row.fit.fits) row,
    ];
    final others = [
      for (final row in ranked)
        if (need.saved && !row.fit.fits) row,
    ];
    final people = need.people == 1 ? '1 person' : '${need.people} people';
    void changeSearch() => context.pushReplacement(
      entry == OccupancyEntry.roomie
          ? SharedHomePaths.roomie
          : SharedHomePaths.search,
    );
    return ListView(
      key: const Key('flatmate-rooms-list'),
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 110),
      children: [
        DecoratedBox(
          key: const Key('occ-summary'),
          decoration: Hz.card(radius: 18),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(12, 10, 6, 10),
            child: Row(
              children: [
                const HzArt('glass_flatmates'),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // Until the seeker saves what they need, the
                      // starting values are not theirs: ask instead.
                      Text(
                        need.saved
                            ? '${homiziText(context, people)} · ${homiziText(context, need.occupancy.label)}'
                            : homiziText(context, 'Tell us what you need'),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: Hz.display.copyWith(fontSize: 14.5),
                      ),
                      Text(
                        need.saved
                            ? '${budgetLine(need)} · ${need.locality}'
                            : homiziText(
                                context,
                                'Room, budget, area and move-in',
                              ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontSize: 12.5, color: Hz.muted),
                      ),
                    ],
                  ),
                ),
                TextButton(
                  key: const Key('occ-edit'),
                  onPressed: changeSearch,
                  child: Text(
                    homiziText(context, 'Edit'),
                    style: const TextStyle(
                      color: Hz.accent,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
        if (need.saved && fits.isNotEmpty) ...[
          const SizedBox(height: 14),
          Text.rich(
            TextSpan(
              children: [
                TextSpan(
                  text: fits.length == 1
                      ? homiziText(context, '1 home')
                      : '${fits.length} ${homiziText(context, 'homes')}',
                  style: const TextStyle(
                    color: Hz.ink,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                TextSpan(
                  text: ' ${homiziText(context, 'with a place open for you')}',
                ),
              ],
            ),
            style: const TextStyle(fontSize: 13, color: Hz.muted),
          ),
        ],
        if (state.loading) ...[
          const SizedBox(height: 12),
          const LinearProgressIndicator(
            key: Key('shared-loading'),
            color: Hz.orange,
            backgroundColor: Hz.wash,
          ),
          const SizedBox(height: 6),
          Text(
            homiziText(context, 'Loading homes listed on HOMIZI…'),
            style: const TextStyle(fontSize: 12.5, color: Hz.muted),
          ),
        ],
        if (state.error != null) ...[
          const SizedBox(height: 12),
          DecoratedBox(
            key: const Key('shared-error'),
            decoration: BoxDecoration(
              color: Hz.dangerWash,
              borderRadius: BorderRadius.circular(16),
            ),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(14, 10, 6, 10),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          homiziText(context, 'Listed homes did not load'),
                          style: const TextStyle(
                            color: Hz.ink,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        Text(
                          homiziText(
                            context,
                            'Check your connection and retry.',
                          ),
                          style: const TextStyle(
                            fontSize: 12.5,
                            color: Hz.muted,
                          ),
                        ),
                      ],
                    ),
                  ),
                  TextButton(
                    key: const Key('shared-retry'),
                    onPressed: () {
                      unawaited(ref.read(discoveryProvider.notifier).refresh());
                    },
                    child: Text(
                      homiziText(context, 'Retry'),
                      style: const TextStyle(
                        color: Hz.danger,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
        const SizedBox(height: 14),
        if (fits.isEmpty && !state.loading)
          HzEmptyPage(
            key: const Key('shared-empty'),
            art: 'glass_room',
            badge: 'Rooms in your city',
            title: 'No rooms open',
            italic: 'yet',
            body:
                'No shared flat has a room that fits you right now. Start your own HOMI house, or change your search.',
            steps: const [
              ('glass_flatmates', 'Start a house', 'Find flatmates'),
              ('paid_tenant', 'Budget', 'Room and rent'),
              ('step_areas', 'Areas', "Where you'd live"),
            ],
            cta: 'Start a HOMI house',
            onCta: () => context.push(HomiHouseRoutes.create),
            secondary: TextButton(
              key: const Key('shared-change-search'),
              onPressed: changeSearch,
              child: Text(
                homiziText(context, 'Change my search'),
                style: const TextStyle(
                  color: Hz.accent,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ),
        for (final row in fits) ...[
          SharedHomeCard(row: row, need: need, score: scores[row.home.id]),
          const SizedBox(height: 16),
        ],
        if (others.isNotEmpty) ...[
          const SizedBox(height: 6),
          Text(
            homiziText(context, 'Other homes (rooms do not fit your ask)'),
            key: const Key('shared-others'),
            style: Hz.display.copyWith(fontSize: 16),
          ),
          const SizedBox(height: 10),
          for (final row in others) ...[
            SharedHomeCard(row: row, need: need, score: scores[row.home.id]),
            const SizedBox(height: 16),
          ],
        ],
      ],
    );
  }
}

/// One shared home, as the canvas card: the room on a warm panel with its
/// tag, then the title, who lives there, open places and the rent.
class SharedHomeCard extends ConsumerWidget {
  const SharedHomeCard({
    required this.row,
    required this.need,
    this.score,
    super.key,
  });

  final RankedHome row;
  final OccupancyNeed need;

  /// The rules engine's score for this home, when it has one.
  final int? score;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final home = row.home;
    final saved = ref.watch(
      discoveryProvider.select((s) => s.savedIds.contains(home.id)),
    );
    final free = home.occupancy.freePlaces;
    final photo = home.listing.photoAssets.isEmpty
        ? null
        : home.listing.photoAssets.first;
    final title = home.listing.title.trim().isEmpty
        ? home.tag
        : home.listing.title.trim();
    final living = home.occupancy.currentlyLiving;
    final counts = [
      if (living != null && living > 0) '$living living',
      if (free != null) free == 1 ? '1 place open' : '$free places open',
    ].join(' · ');
    return Material(
      color: Colors.white,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(20),
        side: const BorderSide(color: Color(0xFFF0E6DE)),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        key: Key('shared-room-${home.id}'),
        onTap: () => context.push(SharedHomePaths.home(home.id)),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SizedBox(
              height: 170,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  if (photo != null)
                    ListingPhoto(
                      asset: photo,
                      semanticLabel: title,
                      fallbackAsset: 'assets/images/choice/glass_room.webp',
                    )
                  else
                    const _RoomArt(),
                  Positioned(
                    left: 12,
                    top: 12,
                    child: Wrap(
                      spacing: 6,
                      children: [
                        _Tag(home.tag),
                        if (home.sample) const _Tag('Sample home'),
                      ],
                    ),
                  ),
                  if (!home.sample)
                    Positioned(
                      right: 10,
                      top: 10,
                      child: Semantics(
                        button: true,
                        label: homiziText(
                          context,
                          saved ? 'Remove from saved' : 'Save home',
                        ),
                        child: GestureDetector(
                          key: Key('shared-save-${home.id}'),
                          onTap: () async {
                            final notice = await ref
                                .read(discoveryProvider.notifier)
                                .toggleSave(home.id);
                            if (context.mounted) {
                              ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(
                                  content: Text(
                                    homiziText(context, notice.message),
                                  ),
                                ),
                              );
                            }
                          },
                          child: Container(
                            width: 38,
                            height: 38,
                            decoration: const BoxDecoration(
                              color: Colors.white,
                              shape: BoxShape.circle,
                              boxShadow: [
                                BoxShadow(
                                  color: Color(0x1A172033),
                                  blurRadius: 12,
                                  offset: Offset(0, 2),
                                ),
                              ],
                            ),
                            child: Icon(
                              saved ? Icons.favorite : Icons.favorite_border,
                              size: 19,
                              color: saved ? Hz.orange : Hz.ink,
                            ),
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(14, 12, 14, 14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Flexible(
                                  child: Text(
                                    title,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: Hz.display.copyWith(fontSize: 17),
                                  ),
                                ),
                                if (home.listing.listingVerified ||
                                    home.listing.hostVerified) ...[
                                  const SizedBox(width: 6),
                                  const Icon(
                                    Icons.verified_user_outlined,
                                    size: 17,
                                    color: Hz.accent,
                                  ),
                                ],
                              ],
                            ),
                            const SizedBox(height: 2),
                            Text(
                              home.place,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontSize: 13,
                                color: Hz.muted,
                              ),
                            ),
                          ],
                        ),
                      ),
                      if (score != null) ...[
                        const SizedBox(width: 10),
                        HomiziWaterScore(
                          key: Key('shared-match-${home.id}'),
                          percent: score,
                          size: 40,
                        ),
                      ],
                    ],
                  ),
                  const SizedBox(height: 8),
                  _LivingHere(
                    key: Key('shared-occupancy-${home.id}'),
                    mates: home.occupancy.housemates,
                    living: living,
                    counts: counts,
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      Icon(
                        row.fit.fits
                            ? Icons.check_circle_rounded
                            : Icons.info_outline_rounded,
                        size: 16,
                        color: row.fit.fits
                            ? const Color(0xFF14632F)
                            : Hz.accent,
                      ),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Text(
                          homiziText(context, row.fit.line),
                          key: Key('shared-fit-${home.id}'),
                          style: const TextStyle(
                            color: Hz.muted,
                            fontSize: 12.5,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Text(
                    home.priceLine,
                    style: Hz.display.copyWith(fontSize: 19),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// A room picture on the warm panel, for a home without a photo yet.
class _RoomArt extends StatelessWidget {
  const _RoomArt();

  @override
  Widget build(BuildContext context) {
    return const DecoratedBox(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xFFFFF6F1), Color(0xFFF8F1EC)],
        ),
      ),
      child: Center(child: HzArt('glass_room', size: 150)),
    );
  }
}

class _Tag extends StatelessWidget {
  const _Tag(this.label);

  final String label;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(99),
        border: Border.all(color: const Color(0xFFF0E6DE)),
      ),
      child: Text(
        homiziText(context, label),
        style: const TextStyle(
          fontSize: 11.5,
          fontWeight: FontWeight.w700,
          color: Color(0xFFB3330F),
        ),
      ),
    );
  }
}

/// Faces of the people who live there, then "2 living · 1 place open".
class _LivingHere extends StatelessWidget {
  const _LivingHere({
    required this.mates,
    required this.living,
    required this.counts,
    super.key,
  });

  final List<Housemate> mates;
  final int? living;
  final String counts;

  @override
  Widget build(BuildContext context) {
    final faces = mates.take(3).toList();
    final jobs = [
      for (final m in mates)
        if (m.occupation.trim().isNotEmpty) m.occupation.trim(),
    ];
    final who = jobs.isEmpty
        ? ''
        : 'with ${jobs.length == 1 ? jobs.first : '${jobs.length} ${jobs.toSet().length == 1 ? '${jobs.first}s' : 'people'}'}';
    final line = counts.isEmpty
        ? homiziText(context, 'Ask who lives here')
        : homiziText(context, counts);
    return Row(
      children: [
        if (faces.isNotEmpty) ...[
          SizedBox(
            width: 20.0 * (faces.length - 1) + 28,
            height: 28,
            child: Stack(
              children: [
                for (var i = 0; i < faces.length; i++)
                  Positioned(
                    left: 20.0 * i,
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        border: Border.all(color: Colors.white, width: 2),
                      ),
                      child: ShAvatar(initial: faces[i].initial, size: 24),
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(width: 8),
        ],
        Expanded(
          child: Text.rich(
            TextSpan(
              children: [
                TextSpan(
                  text: line,
                  style: const TextStyle(
                    fontWeight: FontWeight.w600,
                    color: Hz.ink,
                  ),
                ),
                if (who.isNotEmpty)
                  TextSpan(
                    text: ' · $who',
                    style: const TextStyle(color: Hz.muted),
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
          ? SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(20, 16, 20, 110),
              child: HzEmptyPage(
                art: 'glass_flatmates',
                badge: 'Same city only',
                title: 'No new roomies',
                italic: 'right now',
                body: 'Open the roommate finder to change the city or filters.',
                steps: const [],
                cta: 'Open roommate finder',
                onCta: () => context.go(RoutePaths.roommate),
              ),
            )
          : ListView.separated(
              key: const Key('shared-roomies-list'),
              padding: const EdgeInsets.fromLTRB(20, 12, 20, 110),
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
