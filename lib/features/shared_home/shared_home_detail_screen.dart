import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:homizi/core/format/inr.dart';
import 'package:homizi/core/l10n/translate.dart';
import 'package:homizi/core/routing/route_paths.dart';
import 'package:homizi/core/widgets/homizi_back.dart';
import 'package:homizi/core/widgets/listing_widgets.dart';
import 'package:homizi/core/widgets/state_views.dart';
import 'package:homizi/core/widgets/water_score.dart';
import 'package:homizi/features/discovery/domain/listing_match.dart';
import 'package:homizi/features/nearby/nearby_places_preview.dart';
import 'package:homizi/features/shared_home/domain/occupancy.dart';
import 'package:homizi/features/shared_home/shared_home_paths.dart';
import 'package:homizi/features/shared_home/shared_home_providers.dart';
import 'package:homizi/features/shared_home/shared_home_widgets.dart';
import 'package:homizi/shared/widgets/homizi_match_card.dart';
import 'package:homizi/ui/design/hz.dart';
import 'package:homizi/ui/design/hz_social.dart';

/// "Home & housemate details": rooms, who lives there, the housemate, and
/// the same match % as the card. The canvas shared home page.
class SharedHomeDetailScreen extends ConsumerWidget {
  const SharedHomeDetailScreen({required this.homeId, super.key});

  final String homeId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(sharedHomesProvider);
    final home = state.byId(homeId);
    return Scaffold(
      key: const Key('shared-detail-screen'),
      backgroundColor: Colors.white,
      body: home != null
          ? _Body(home: home)
          : SafeArea(
              bottom: false,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  HzTitleBar(
                    plain: 'Home &',
                    italic: 'housemates',
                    onBack: () => HomiziBackButton.leave(context),
                  ),
                  Expanded(
                    child: state.loading
                        ? const LoadingState(message: 'Loading this home…')
                        : SingleChildScrollView(
                            padding: const EdgeInsets.fromLTRB(20, 8, 20, 110),
                            child: HzEmptyPage(
                              art: 'glass_room',
                              badge: 'Rooms in your city',
                              title: 'This home is not',
                              italic: 'available',
                              body: 'It may have been rented or taken down.',
                              steps: const [],
                              cta: 'See other homes',
                              onCta: () => context.pushReplacement(
                                SharedHomePaths.results(),
                              ),
                            ),
                          ),
                  ),
                ],
              ),
            ),
    );
  }
}

class _Body extends ConsumerWidget {
  const _Body({required this.home});

  final SharedHome home;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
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
    final occupancy = home.occupancy;
    final photos = home.listing.photoAssets;
    final top = MediaQuery.paddingOf(context).top;
    final mates = occupancy.housemates;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Expanded(
          child: ListView(
            key: const Key('shared-detail-list'),
            padding: const EdgeInsets.only(bottom: 24),
            children: [
              SizedBox(
                height: 300 + top,
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    ListingPhoto(
                      asset: photos.isEmpty ? null : photos.first,
                      semanticLabel: home.listing.title,
                      fallbackAsset: homiziFallbackPhoto(
                        photos.isEmpty ? 'shared-home' : photos.first,
                      ),
                    ),
                    Positioned(
                      top: top + 12,
                      left: 20,
                      child: HzBackButton(
                        onPressed: () => HomiziBackButton.leave(context),
                      ),
                    ),
                    if (photos.length > 1)
                      Positioned(
                        right: 20,
                        bottom: 16,
                        child: _GlassPill(
                          icon: Icons.photo_outlined,
                          label: '${photos.length} photos',
                        ),
                      ),
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 18, 20, 0),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Wrap(
                      spacing: 8,
                      runSpacing: 6,
                      children: [
                        if (free != null)
                          _SoftTag(
                            free == 1 ? '1 room free' : '$free rooms free',
                            strong: true,
                          ),
                        _SoftTag(home.tag),
                        if (home.sample) const _SoftTag('Sample home'),
                      ],
                    ),
                    const SizedBox(height: 10),
                    Text(
                      home.listing.title,
                      style: Hz.display.copyWith(fontSize: 24, height: 1.2),
                    ),
                    const SizedBox(height: 6),
                    Row(
                      children: [
                        const Icon(
                          Icons.location_on_outlined,
                          size: 16,
                          color: Hz.muted,
                        ),
                        const SizedBox(width: 4),
                        Expanded(
                          child: Text(
                            '${home.place} · ${formatInr(share)} / ${homiziText(context, 'month your share')}',
                            style: const TextStyle(
                              fontSize: 14,
                              color: Hz.muted,
                            ),
                          ),
                        ),
                      ],
                    ),
                    if (photos.length > 1) ...[
                      const SizedBox(height: 12),
                      SizedBox(
                        height: 52,
                        child: ListView.separated(
                          scrollDirection: Axis.horizontal,
                          itemCount: photos.length.clamp(0, 6),
                          separatorBuilder: (_, _) => const SizedBox(width: 8),
                          itemBuilder: (context, index) => ClipRRect(
                            borderRadius: BorderRadius.circular(12),
                            child: SizedBox(
                              width: 64,
                              child: ListingPhoto(asset: photos[index]),
                            ),
                          ),
                        ),
                      ),
                    ],
                    const SizedBox(height: 14),
                    Row(
                      key: const Key('shared-detail-occupancy'),
                      children: [
                        Expanded(
                          child: _CountTile(
                            art: 'glass_3bhk',
                            value: '${occupancy.totalRooms}',
                            label: 'Total rooms',
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: _CountTile(
                            art: 'glass_flatmates',
                            value: occupancy.currentlyLiving == null
                                ? '–'
                                : '${occupancy.currentlyLiving}',
                            label: 'Living now',
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: _CountTile(
                            art: 'home_room',
                            value: occupancy.vacantRooms == null
                                ? '–'
                                : '${occupancy.vacantRooms}',
                            label: 'Vacant rooms',
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: _CountTile(
                            art: 'home_shared_room',
                            value: '${occupancy.totalCapacity}',
                            label: 'Capacity',
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 16),
                    _MatchCard(match: match, fitLine: fit.line, fits: fit.fits),
                    const SizedBox(height: 18),
                    Text(
                      homiziText(context, 'Who lives here'),
                      style: Hz.display.copyWith(fontSize: 19),
                    ),
                    const SizedBox(height: 10),
                    if (mates.isEmpty)
                      HzEmptyLine(
                        homiziText(
                          context,
                          occupancy.currentlyLiving == 0
                              ? 'Nobody lives here yet. You would be the first.'
                              : 'The host has not added who lives here yet.',
                        ),
                        art: 'glass_flatmates',
                      )
                    else
                      DecoratedBox(
                        decoration: Hz.card(),
                        child: Column(
                          children: [
                            for (var i = 0; i < mates.length; i++) ...[
                              if (i > 0)
                                const Divider(
                                  height: 1,
                                  indent: 16,
                                  endIndent: 16,
                                  color: Color(0xFFF0E6DE),
                                ),
                              _Housemate(mate: mates[i]),
                            ],
                          ],
                        ),
                      ),
                    const SizedBox(height: 18),
                    Text(
                      homiziText(context, 'About the home'),
                      style: Hz.display.copyWith(fontSize: 19),
                    ),
                    if (home.listing.summary.isNotEmpty) ...[
                      const SizedBox(height: 8),
                      Text(
                        home.listing.summary,
                        style: const TextStyle(
                          fontSize: 14.5,
                          color: Hz.muted,
                          height: 1.5,
                        ),
                      ),
                    ],
                    const SizedBox(height: 12),
                    NearbyPlacesPreview(
                      cacheKey: home.listing.id,
                      city: home.listing.city,
                      locality: home.listing.locality,
                      latitude: home.listing.approxLatitude,
                      longitude: home.listing.approxLongitude,
                      listing: home.listing,
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        DecoratedBox(
          decoration: const BoxDecoration(
            color: Colors.white,
            border: Border(top: BorderSide(color: Color(0xFFEEE9E4))),
          ),
          child: SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 12, 20, 12),
              child: Row(
                children: [
                  if (!home.sample) ...[
                    Expanded(
                      flex: 2,
                      child: _OutlineButton(
                        buttonKey: const Key('shared-full-listing'),
                        label: 'Full listing',
                        onPressed: () =>
                            context.push(RoutePaths.listing(home.id)),
                      ),
                    ),
                    const SizedBox(width: 10),
                  ],
                  Expanded(
                    flex: 3,
                    child: open != null
                        ? HzCta(
                            buttonKey: const Key('shared-view-request'),
                            label: 'View your request',
                            onPressed: () =>
                                context.push(SharedHomePaths.request(open!.id)),
                          )
                        : full
                        ? _OutlineButton(
                            buttonKey: const Key('shared-request-join'),
                            label: 'This home is full',
                          )
                        : HzCta(
                            buttonKey: const Key('shared-request-join'),
                            label: 'Ask to join',
                            onPressed: () =>
                                context.push(SharedHomePaths.join(home.id)),
                          ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }
}

/// "Your match here": the water score, the fit line and each factor.
class _MatchCard extends StatelessWidget {
  const _MatchCard({
    required this.match,
    required this.fitLine,
    required this.fits,
  });

  final ListingMatch match;
  final String fitLine;
  final bool fits;

  @override
  Widget build(BuildContext context) {
    final factors = match.factors;
    final matched = factors.where((f) => f.matched).length;
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 12),
      decoration: BoxDecoration(
        color: const Color(0xFFFFF8F4),
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: const Color(0xFFF5DDD0)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              if (match.score > 0) ...[
                HomiziWaterScore(
                  key: const Key('shared-detail-match'),
                  percent: match.score,
                ),
                const SizedBox(width: 14),
              ],
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text.rich(
                      TextSpan(
                        children: [
                          TextSpan(text: '${homiziText(context, 'Your')} '),
                          TextSpan(
                            text: homiziText(context, 'match'),
                            style: Hz.serif.copyWith(fontSize: 19),
                          ),
                          TextSpan(text: ' ${homiziText(context, 'here')}'),
                        ],
                      ),
                      style: Hz.display.copyWith(fontSize: 18),
                    ),
                    const SizedBox(height: 4),
                    if (factors.isNotEmpty)
                      Text(
                        '$matched of ${factors.length} ${homiziText(context, 'things match')}',
                        style: const TextStyle(
                          fontSize: 12.5,
                          color: Hz.muted,
                        ),
                      ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _Mark(ok: fits),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  homiziText(context, fitLine),
                  key: const Key('shared-detail-fit'),
                  style: const TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                    color: Hz.ink,
                  ),
                ),
              ),
            ],
          ),
          for (final factor in factors) ...[
            const Divider(height: 20, color: Color(0xFFF5DDD0)),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _Mark(ok: factor.matched),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        homiziText(context, factor.label),
                        style: const TextStyle(
                          fontSize: 14.5,
                          fontWeight: FontWeight.w600,
                          color: Hz.ink,
                        ),
                      ),
                      if (factor.detail.trim().isNotEmpty)
                        Text(
                          homiziText(context, factor.detail),
                          style: const TextStyle(
                            fontSize: 12.5,
                            color: Hz.muted,
                          ),
                        ),
                    ],
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

class _Mark extends StatelessWidget {
  const _Mark({required this.ok});

  final bool ok;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 22,
      height: 22,
      decoration: BoxDecoration(
        color: ok ? const Color(0xFFE6F4EA) : const Color(0xFFFDECEC),
        shape: BoxShape.circle,
      ),
      child: Icon(
        ok ? Icons.check_rounded : Icons.priority_high_rounded,
        size: 14,
        color: ok ? const Color(0xFF14632F) : Hz.danger,
      ),
    );
  }
}

class _CountTile extends StatelessWidget {
  const _CountTile({
    required this.art,
    required this.value,
    required this.label,
  });

  final String art;
  final String value;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(4, 10, 4, 10),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFF0E6DE)),
      ),
      child: Column(
        children: [
          HzArt(art, size: 38),
          const SizedBox(height: 4),
          Text(value, style: Hz.display.copyWith(fontSize: 18)),
          Text(
            homiziText(context, label),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(fontSize: 11, color: Hz.muted),
          ),
        ],
      ),
    );
  }
}

class _SoftTag extends StatelessWidget {
  const _SoftTag(this.label, {this.strong = false});

  final String label;
  final bool strong;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
      decoration: BoxDecoration(
        color: strong ? const Color(0xFFFFF1EB) : const Color(0xFFF1ECE8),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Text(
        homiziText(context, label),
        style: TextStyle(
          fontSize: 11.5,
          fontWeight: FontWeight.w700,
          color: strong ? const Color(0xFFB3330F) : Hz.ink,
        ),
      ),
    );
  }
}

class _GlassPill extends StatelessWidget {
  const _GlassPill({required this.icon, required this.label});

  final IconData icon;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: BoxDecoration(
        color: const Color(0xEBFFFFFF),
        borderRadius: BorderRadius.circular(99),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 14, color: Hz.ink),
          const SizedBox(width: 6),
          Text(
            homiziText(context, label),
            style: const TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w700,
              color: Hz.ink,
            ),
          ),
        ],
      ),
    );
  }
}

/// `.btn.sec`: white with a thin warm border. No [onPressed] draws it muted.
class _OutlineButton extends StatelessWidget {
  const _OutlineButton({
    required this.buttonKey,
    required this.label,
    this.onPressed,
  });

  final Key buttonKey;
  final String label;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      enabled: onPressed != null,
      child: GestureDetector(
        key: buttonKey,
        onTap: onPressed,
        child: Container(
          height: 54,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: Hz.line, width: 1.5),
          ),
          child: Text(
            homiziText(context, label),
            style: TextStyle(
              fontFamily: 'PlusJakartaSans',
              fontSize: 17,
              fontWeight: FontWeight.w700,
              color: onPressed == null ? Hz.muted : Hz.ink,
            ),
          ),
        ),
      ),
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
      ...mate.tags,
    ].join(' · ');
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
      child: Row(
        children: [
          ShAvatar(initial: mate.initial, size: 42),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '${mate.displayName} (${homiziText(context, 'Existing tenant')})',
                  style: Hz.display.copyWith(fontSize: 15),
                ),
                if (line.isNotEmpty)
                  Text(
                    line,
                    style: const TextStyle(fontSize: 12.5, color: Hz.muted),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
