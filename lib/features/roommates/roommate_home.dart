import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:homizi/core/format/inr.dart';
import 'package:homizi/core/media/avatar_ref.dart';
import 'package:homizi/core/routing/route_paths.dart';
import 'package:homizi/core/theme/homizi_colors.dart';
import 'package:homizi/core/widgets/glass_surface.dart';
import 'package:homizi/core/widgets/listing_widgets.dart';
import 'package:homizi/features/fit/fit_providers.dart';
import 'package:homizi/features/home/home_kit.dart';
import 'package:homizi/features/homi_house/homi_house_models.dart';
import 'package:homizi/features/homi_house/homi_house_plan.dart';
import 'package:homizi/features/homi_house/homi_house_repository.dart';
import 'package:homizi/features/homi_house/homi_house_routes.dart';
import 'package:homizi/features/homi_house/homi_invites_card.dart';
import 'package:homizi/features/roommates/finder/finder_controller.dart';
import 'package:homizi/features/roommates/finder/finder_models.dart';

/// Home for a person who looks for a flatmate only. Built like the tenant
/// Home, with roommate things only: their Homi House (or create / join),
/// homes in their city with an open bed, and roommates for them. No flats.
class RoommateHome extends ConsumerWidget {
  const RoommateHome({super.key, this.onNotifications});

  final VoidCallback? onNotifications;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final finder = ref.watch(finderProvider);
    final city = finder.city.trim();
    final mine = ref.watch(myHomiHouseProvider);
    final open = ref.watch(openHomiHousesProvider(city)).asData?.value ?? [];
    final people = finder.suggestions.take(8).toList();
    final scores = watchFlatmateScores(ref, [for (final p in people) p.id]);
    return ListView(
      key: const Key('roommate-home'),
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 120),
      children: [
        KitGreeting(onNotifications: onNotifications),
        const SizedBox(height: 18),
        _FindBar(city: city),
        const SizedBox(height: 20),
        const HomiInvitesCard(padding: EdgeInsets.only(bottom: 8)),
        _MyHouseCard(house: mine.asData?.value),
        const SizedBox(height: 24),
        _Head(
          title: city.isEmpty ? 'Open beds' : 'Open beds in $city',
          subtitle: 'See the flat, who lives there and which bed is yours.',
        ),
        const SizedBox(height: 10),
        if (open.isEmpty)
          const _Note(
            text:
                'No Homi Houses with an open bed here yet. Roommates who list their flat show up here.',
          )
        else
          SizedBox(
            height: 300,
            child: ListView.separated(
              key: const Key('roommate-home-open-beds'),
              scrollDirection: Axis.horizontal,
              clipBehavior: Clip.none,
              itemCount: open.length,
              separatorBuilder: (_, _) => const SizedBox(width: 12),
              itemBuilder: (context, i) =>
                  SizedBox(width: 270, child: _OpenHouseCard(house: open[i])),
            ),
          ),
        const SizedBox(height: 24),
        _Head(
          title: 'Roommates for you',
          subtitle: city.isEmpty ? null : 'People looking in $city',
          onSeeAll: () => context.go(RoutePaths.roommate),
        ),
        const SizedBox(height: 10),
        if (people.isEmpty)
          const _Note(
            text:
                'New roommate posts in your city show up here. Turn on "Find me as a flatmate" in Profile so others find you too.',
          )
        else
          SizedBox(
            height: 216,
            child: ListView.separated(
              key: const Key('roommate-home-people'),
              scrollDirection: Axis.horizontal,
              clipBehavior: Clip.none,
              itemCount: people.length,
              separatorBuilder: (_, _) => const SizedBox(width: 12),
              itemBuilder: (context, i) => SizedBox(
                width: 150,
                child: _PersonCard(
                  person: people[i],
                  score: scores[people[i].id],
                ),
              ),
            ),
          ),
        const SizedBox(height: 20),
        FilledButton.icon(
          key: const Key('roommate-home-deck'),
          onPressed: () => context.go(RoutePaths.roommate),
          icon: const Icon(Icons.style_outlined),
          label: const Text('Swipe through roommates'),
        ),
      ],
    );
  }
}

class _FindBar extends StatelessWidget {
  const _FindBar({required this.city});

  final String city;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: HomiziColors.white,
      borderRadius: BorderRadius.circular(18),
      child: InkWell(
        key: const Key('roommate-home-find'),
        borderRadius: BorderRadius.circular(18),
        onTap: () => context.go(RoutePaths.roommate),
        child: Ink(
          decoration: kitCardDecoration(radius: 18),
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
          child: Row(
            children: [
              const Icon(Icons.search, color: HomiziColors.muted),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  city.isEmpty ? 'Find a roommate' : 'Find a roommate in $city',
                  style: const TextStyle(color: HomiziColors.muted),
                ),
              ),
              const Icon(Icons.tune, color: HomiziColors.ink, size: 20),
            ],
          ),
        ),
      ),
    );
  }
}

class _MyHouseCard extends StatelessWidget {
  const _MyHouseCard({required this.house});

  final HomiHouse? house;

  @override
  Widget build(BuildContext context) {
    final h = house;
    return DecoratedBox(
      key: const Key('roommate-home-my-house'),
      decoration: kitCardDecoration(),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: h == null
            ? Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const Row(
                    children: [
                      Icon(
                        Icons.home_work_outlined,
                        color: HomiziColors.primary,
                      ),
                      SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          'Your virtual Homi House',
                          style: TextStyle(
                            fontFamily: 'PlusJakartaSans',
                            fontSize: 17,
                            fontWeight: FontWeight.w800,
                            color: HomiziColors.ink,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  const Text(
                    'Have a flat? Make its plan and share a code with your flatmates. Each face sits on their bed, so a new roommate sees exactly where they would stay.',
                    style: TextStyle(color: HomiziColors.muted, height: 1.35),
                  ),
                  const SizedBox(height: 14),
                  Row(
                    children: [
                      Expanded(
                        child: FilledButton(
                          key: const Key('roommate-home-create-house'),
                          onPressed: () => context.push(HomiHouseRoutes.create),
                          child: const Text('Create house'),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: OutlinedButton(
                          key: const Key('roommate-home-join-house'),
                          onPressed: () => context.push(HomiHouseRoutes.join),
                          child: const Text('Join with code'),
                        ),
                      ),
                    ],
                  ),
                ],
              )
            : InkWell(
                onTap: () => context.push(HomiHouseRoutes.mine),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                h.name,
                                style: const TextStyle(
                                  fontFamily: 'PlusJakartaSans',
                                  fontSize: 17,
                                  fontWeight: FontWeight.w800,
                                  color: HomiziColors.ink,
                                ),
                              ),
                              Text(
                                '${h.layoutLabel} · ${h.bedsOpen} of ${h.bedsTotal} beds open',
                                style: const TextStyle(
                                  color: HomiziColors.muted,
                                ),
                              ),
                            ],
                          ),
                        ),
                        if (h.joinCode != null)
                          Text(
                            h.joinCode!,
                            style: const TextStyle(
                              fontWeight: FontWeight.w800,
                              letterSpacing: 2,
                              color: HomiziColors.ink,
                            ),
                          ),
                        const Icon(Icons.chevron_right),
                      ],
                    ),
                    HomiHousePlan(house: h, compact: true),
                  ],
                ),
              ),
      ),
    );
  }
}

class _OpenHouseCard extends StatelessWidget {
  const _OpenHouseCard({required this.house});

  final HomiHouse house;

  @override
  Widget build(BuildContext context) {
    final faces = house.occupants.take(4).toList();
    return Material(
      color: HomiziColors.clear,
      child: InkWell(
        key: Key('roommate-home-house-${house.id}'),
        borderRadius: BorderRadius.circular(22),
        onTap: () => context.push(HomiHouseRoutes.view(house.id)),
        child: Ink(
          decoration: kitCardDecoration(),
          padding: const EdgeInsets.all(12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              HomiHousePlan(house: house, compact: true),
              const SizedBox(height: 4),
              Text(
                house.name,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontFamily: 'PlusJakartaSans',
                  fontWeight: FontWeight.w800,
                  fontSize: 15,
                  color: HomiziColors.ink,
                ),
              ),
              Text(
                [
                  house.layoutLabel,
                  if (house.locality != null) house.locality!,
                  if (house.rentPerBedInr != null)
                    '${formatInr(house.rentPerBedInr!)}/bed',
                ].join(' · '),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  color: HomiziColors.muted,
                  fontSize: 12.5,
                ),
              ),
              const Spacer(),
              Row(
                children: [
                  SizedBox(
                    width: 22.0 * faces.length + 8,
                    height: 30,
                    child: Stack(
                      children: [
                        for (var i = 0; i < faces.length; i++)
                          Positioned(
                            left: 22.0 * i,
                            child: Container(
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                border: Border.all(
                                  color: HomiziColors.white,
                                  width: 2,
                                ),
                              ),
                              child: PersonPhoto(
                                name: faces[i].name,
                                photoRef: faces[i].avatarPath,
                                diameter: 26,
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                  const Spacer(),
                  DecoratedBox(
                    decoration: BoxDecoration(
                      color: HomiziColors.accentWash,
                      borderRadius: BorderRadius.circular(999),
                    ),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 5,
                      ),
                      child: Text(
                        '${house.bedsOpen} open bed${house.bedsOpen == 1 ? '' : 's'}',
                        style: const TextStyle(
                          fontWeight: FontWeight.w800,
                          fontSize: 12,
                          color: HomiziColors.ink,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _PersonCard extends StatelessWidget {
  const _PersonCard({required this.person, this.score});

  final FinderPerson person;
  final int? score;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: HomiziColors.clear,
      child: InkWell(
        key: Key('roommate-home-person-${person.id}'),
        borderRadius: BorderRadius.circular(20),
        onTap: () => context.push('/roommate/person/${person.id}'),
        child: Ink(
          decoration: kitCardDecoration(radius: 20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              ClipRRect(
                borderRadius: const BorderRadius.vertical(
                  top: Radius.circular(20),
                ),
                child: SizedBox(height: 140, child: _CardPhoto(person: person)),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(10, 8, 10, 8),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      person.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontWeight: FontWeight.w800,
                        color: HomiziColors.ink,
                      ),
                    ),
                    Text(
                      score == null ? 'New here' : '$score% match',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        color: score == null
                            ? HomiziColors.muted
                            : HomiziColors.primary,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// The person's photo filling the top of the card, sharp at the screen's
/// pixel density; their initials when they have no photo.
class _CardPhoto extends StatelessWidget {
  const _CardPhoto({required this.person});

  final FinderPerson person;

  @override
  Widget build(BuildContext context) {
    final url = displayAvatarRef(person.seeker.photoRef);
    if (url == null || !url.startsWith('http')) {
      return ColoredBox(
        color: HomiziColors.accentWash,
        child: Center(
          child: PersonPhoto(
            name: person.name,
            photoRef: person.seeker.photoRef,
            diameter: 96,
          ),
        ),
      );
    }
    final width = (150 * MediaQuery.devicePixelRatioOf(context)).round();
    return Image.network(
      url,
      fit: BoxFit.cover,
      alignment: Alignment.topCenter,
      cacheWidth: width,
      gaplessPlayback: true,
      errorBuilder: (_, _, _) => ColoredBox(
        color: HomiziColors.accentWash,
        child: Center(child: PersonPhoto(name: person.name, diameter: 96)),
      ),
    );
  }
}

class _Head extends StatelessWidget {
  const _Head({required this.title, this.subtitle, this.onSeeAll});

  final String title;
  final String? subtitle;
  final VoidCallback? onSeeAll;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: const TextStyle(
                  fontFamily: 'PlusJakartaSans',
                  fontSize: 18,
                  fontWeight: FontWeight.w800,
                  color: HomiziColors.ink,
                ),
              ),
              if (subtitle != null)
                Text(
                  subtitle!,
                  style: const TextStyle(
                    fontSize: 12.5,
                    color: HomiziColors.muted,
                  ),
                ),
            ],
          ),
        ),
        if (onSeeAll != null)
          TextButton(onPressed: onSeeAll, child: const Text('See all')),
      ],
    );
  }
}

class _Note extends StatelessWidget {
  const _Note({required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: kitCardDecoration(radius: 18),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Text(
          text,
          style: const TextStyle(color: HomiziColors.muted, height: 1.35),
        ),
      ),
    );
  }
}

/// Opens [house] from anywhere.
void openHomiHouse(BuildContext context, HomiHouse house) =>
    unawaited(context.push(HomiHouseRoutes.view(house.id)));
