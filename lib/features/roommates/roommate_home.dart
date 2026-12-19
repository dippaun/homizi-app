import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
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
        const Text(
          'Build your HOMI house',
          key: Key('roommate-home-title'),
          style: TextStyle(
            fontFamily: 'PlusJakartaSans',
            fontSize: 28,
            height: 1.15,
            fontWeight: FontWeight.w800,
            color: HomiziColors.ink,
          ),
        ),
        const SizedBox(height: 6),
        const Text(
          'Team up with flatmates first, then find the home together.',
          style: TextStyle(color: HomiziColors.muted, fontSize: 14),
        ),
        const SizedBox(height: 18),
        _MyHouseCard(house: mine.asData?.value),
        const SizedBox(height: 16),
        const HomiInvitesCard(padding: EdgeInsets.only(bottom: 8)),
        const SizedBox(height: 16),
        _Head(
          title: 'HOMI houses looking for you',
          subtitle: city.isEmpty ? 'Open beds' : 'Open beds in $city',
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

class _MyHouseCard extends StatelessWidget {
  const _MyHouseCard({required this.house});

  final HomiHouse? house;

  static const _label = TextStyle(
    fontWeight: FontWeight.w700,
    fontSize: 10.5,
    letterSpacing: 0.9,
    color: Color(0xFFFFB79C),
  );

  @override
  Widget build(BuildContext context) {
    final h = house;
    return Container(
      key: const Key('roommate-home-my-house'),
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: HomiziColors.ink,
        borderRadius: BorderRadius.circular(24),
        boxShadow: const [
          BoxShadow(
            color: HomiziColors.shadowStrong,
            blurRadius: 24,
            offset: Offset(0, 10),
          ),
        ],
      ),
      child: DecoratedBox(
        decoration: const BoxDecoration(
          gradient: RadialGradient(
            center: Alignment.topRight,
            radius: 1.1,
            colors: [Color(0x6BF75620), Color(0x00F75620)],
            stops: [0, 0.6],
          ),
        ),
        child: Padding(
          padding: const EdgeInsets.all(18),
          child: h == null ? _empty(context) : _house(context, h),
        ),
      ),
    );
  }

  Widget _empty(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const Text('YOUR VIRTUAL HOMI HOUSE', style: _label),
        const SizedBox(height: 8),
        const Text(
          'Start your HOMI house',
          style: TextStyle(
            fontFamily: 'PlusJakartaSans',
            fontSize: 21,
            fontWeight: FontWeight.w800,
            height: 1.2,
            color: HomiziColors.white,
          ),
        ),
        const SizedBox(height: 4),
        const Text(
          'Make your flat\'s plan and share a code. Each face sits on their bed, so a new flatmate sees exactly where they would stay.',
          style: TextStyle(
            color: Color(0xC7FFFFFF),
            fontSize: 13,
            height: 1.35,
          ),
        ),
        const SizedBox(height: 16),
        Row(
          children: const [
            _Seat(label: 'You', open: true),
            SizedBox(width: 10),
            _Seat(label: 'Open room', open: true),
            SizedBox(width: 10),
            _Seat(label: 'Open room', open: true),
          ],
        ),
        const SizedBox(height: 18),
        Row(
          children: [
            Expanded(
              child: _PanelButton(
                key: const Key('roommate-home-create-house'),
                label: 'Create house',
                icon: Icons.add_home_outlined,
                filled: true,
                onTap: () => context.push(HomiHouseRoutes.create),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: _PanelButton(
                key: const Key('roommate-home-join-house'),
                label: 'Join with code',
                icon: Icons.vpn_key_outlined,
                onTap: () => context.push(HomiHouseRoutes.join),
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _house(BuildContext context, HomiHouse h) {
    final faces = h.occupants.take(4).toList();
    final open = math.min(h.bedsOpen, 4 - faces.length);
    final filled = h.bedsTotal - h.bedsOpen;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            const Expanded(
              child: Text('YOUR VIRTUAL HOMI HOUSE', style: _label),
            ),
            DecoratedBox(
              decoration: BoxDecoration(
                color: const Color(0x24FFFFFF),
                borderRadius: BorderRadius.circular(999),
              ),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                child: Text(
                  '$filled of ${h.bedsTotal} filled',
                  style: const TextStyle(
                    fontWeight: FontWeight.w700,
                    fontSize: 11.5,
                    color: HomiziColors.white,
                  ),
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        Text(
          h.name,
          style: const TextStyle(
            fontFamily: 'PlusJakartaSans',
            fontSize: 21,
            fontWeight: FontWeight.w800,
            height: 1.2,
            color: HomiziColors.white,
          ),
        ),
        const SizedBox(height: 2),
        Text(
          [
            h.layoutLabel,
            if (h.locality != null) h.locality!,
            if (h.rentPerBedInr != null) '${formatInr(h.rentPerBedInr!)} each',
          ].join(' · '),
          style: const TextStyle(color: Color(0xC7FFFFFF), fontSize: 13),
        ),
        const SizedBox(height: 16),
        Wrap(
          spacing: 10,
          runSpacing: 10,
          children: [
            for (final f in faces)
              _Seat(label: f.firstName, name: f.name, photo: f.avatarPath),
            for (var i = 0; i < open; i++)
              const _Seat(label: 'Open room', open: true),
          ],
        ),
        const SizedBox(height: 18),
        Row(
          children: [
            Expanded(
              child: _PanelButton(
                key: const Key('roommate-home-invite'),
                label: 'Invite',
                icon: Icons.person_add_alt_1_outlined,
                filled: true,
                onTap: () {
                  final code = h.joinCode;
                  if (code == null) {
                    context.push(HomiHouseRoutes.mine);
                    return;
                  }
                  unawaited(Clipboard.setData(ClipboardData(text: code)));
                  ScaffoldMessenger.maybeOf(context)?.showSnackBar(
                    SnackBar(
                      content: Text(
                        'Code $code copied. Share it with your flatmates.',
                      ),
                    ),
                  );
                },
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: _PanelButton(
                key: const Key('roommate-home-open-house'),
                label: 'Open house',
                icon: Icons.home_outlined,
                onTap: () => context.push(HomiHouseRoutes.mine),
              ),
            ),
          ],
        ),
      ],
    );
  }
}

/// A face on a bed in the HOMI house panel, or a dashed open room.
class _Seat extends StatelessWidget {
  const _Seat({required this.label, this.name, this.photo, this.open = false});

  final String label;
  final String? name;
  final String? photo;
  final bool open;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 64,
      child: Column(
        children: [
          if (open)
            CustomPaint(
              painter: _DashedCircle(),
              child: const SizedBox(
                width: 52,
                height: 52,
                child: Icon(Icons.add, color: HomiziColors.white, size: 20),
              ),
            )
          else
            Container(
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                border: Border.all(color: HomiziColors.white, width: 2),
              ),
              child: PersonPhoto(
                name: name ?? label,
                photoRef: photo,
                diameter: 48,
              ),
            ),
          const SizedBox(height: 4),
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: HomiziColors.white,
            ),
          ),
        ],
      ),
    );
  }
}

class _DashedCircle extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = const Color(0x8CFFFFFF)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2;
    final r = size.shortestSide / 2 - 1;
    final c = size.center(Offset.zero);
    const dashes = 18;
    for (var i = 0; i < dashes; i++) {
      final a = i * 2 * math.pi / dashes;
      canvas.drawArc(
        Rect.fromCircle(center: c, radius: r),
        a,
        math.pi / dashes,
        false,
        paint,
      );
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

class _PanelButton extends StatelessWidget {
  const _PanelButton({
    required this.label,
    required this.icon,
    required this.onTap,
    this.filled = false,
    super.key,
  });

  final String label;
  final IconData icon;
  final VoidCallback onTap;
  final bool filled;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: filled ? HomiziColors.primary : const Color(0x1FFFFFFF),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: filled
            ? BorderSide.none
            : const BorderSide(color: Color(0x4DFFFFFF), width: 1.5),
      ),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(14),
        child: SizedBox(
          height: 46,
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(icon, size: 17, color: HomiziColors.white),
              const SizedBox(width: 6),
              Flexible(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontFamily: 'PlusJakartaSans',
                    fontWeight: FontWeight.w700,
                    fontSize: 14.5,
                    color: HomiziColors.white,
                  ),
                ),
              ),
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
