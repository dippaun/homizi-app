import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:homizi/core/brand/homizi_mark.dart';
import 'package:homizi/core/format/inr.dart';
import 'package:homizi/core/l10n/translate.dart';
import 'package:homizi/core/media/avatar_ref.dart';
import 'package:homizi/core/routing/route_paths.dart';
import 'package:homizi/core/widgets/current_user_avatar.dart';
import 'package:homizi/core/widgets/listing_widgets.dart';
import 'package:homizi/core/widgets/water_score.dart';
import 'package:homizi/features/fit/fit_providers.dart';
import 'package:homizi/features/home/home_kit.dart';
import 'package:homizi/features/homi_house/homi_house_models.dart';
import 'package:homizi/features/homi_house/homi_house_repository.dart';
import 'package:homizi/features/homi_house/homi_house_routes.dart';
import 'package:homizi/features/homi_house/homi_invites_card.dart';
import 'package:homizi/features/roommates/finder/finder_controller.dart';
import 'package:homizi/features/roommates/finder/finder_models.dart';
import 'package:homizi/features/roommates/same_city.dart';
import 'package:homizi/features/session/session_controller.dart';
import 'package:homizi/ui/design/hz.dart';
import 'package:homizi/ui/design/hz_social.dart';

const _red = Color(0xFFB3330F);

/// Home for a person who looks for a flatmate only, drawn as the canvas
/// Landing: their HOMI house (or the empty "No HOMI house yet" page),
/// invites, open houses in their city and roommates for them. No flats.
class RoommateHome extends ConsumerStatefulWidget {
  const RoommateHome({super.key, this.onNotifications});

  final VoidCallback? onNotifications;

  @override
  ConsumerState<RoommateHome> createState() => _RoommateHomeState();
}

class _RoommateHomeState extends ConsumerState<RoommateHome> {
  @override
  void initState() {
    super.initState();
    // The Home opens first, before the Roommate tab: fetch this account's
    // city and the people in it once, so the sections below fill in.
    Future.microtask(() {
      if (mounted) {
        unawaited(ref.read(finderProvider.notifier).ensureLoaded());
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final onNotifications = widget.onNotifications;
    final finder = ref.watch(finderProvider);
    final city = finder.city.trim();
    final house = ref.watch(myHomiHouseProvider).asData?.value;
    final me = ref.watch(sessionProvider.select((s) => s.userId));
    final open = ref.watch(openHomiHousesProvider(city)).asData?.value ?? [];
    // Real people only: sample rows never reach the Home. Same city only
    // (Deep, 19 Dec 2026). The % on each row is the server's flatmate fit.
    final flatmates = finder.sample || city.isEmpty
        ? const <FinderPerson>[]
        : [
            for (final person in finder.suggestions)
              if (person.id != me &&
                  showFlatmateInCity(city, person.traits.city))
                person,
          ].take(3).toList();
    return ListView(
      key: const Key('roommate-home'),
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 120),
      children: [
        if (house != null) ...[
          _TopBar(onNotifications: onNotifications),
          const SizedBox(height: 20),
          Text(
            homiziText(context, kitGreeting(DateTime.now())),
            style: const TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w600,
              color: Color(0xFF7A8396),
            ),
          ),
          const SizedBox(height: 4),
          Text.rich(
            TextSpan(
              children: [
                const TextSpan(text: 'Build your '),
                TextSpan(
                  text: 'HOMI',
                  style: Hz.serif.copyWith(fontSize: 33, height: 1),
                ),
                const TextSpan(text: ' house'),
              ],
            ),
            key: const Key('roommate-home-title'),
            style: Hz.display.copyWith(
              fontSize: 30,
              height: 1.1,
              letterSpacing: -0.75,
            ),
          ),
          const SizedBox(height: 8),
          const Text(
            'Team up with flatmates first, then find the home together.',
            style: TextStyle(color: Hz.muted, fontSize: 14.5, height: 1.45),
          ),
          const SizedBox(height: 20),
          _HouseCard(house: house, me: me),
          const SizedBox(height: 14),
          const HomiInvitesCard(),
        ] else ...[
          Row(
            children: [
              Expanded(
                child: Text(
                  'Build your HOMI house',
                  key: const Key('roommate-home-title'),
                  style: Hz.display.copyWith(fontSize: 21, height: 1.2),
                ),
              ),
              if (onNotifications != null) _Bell(onPressed: onNotifications),
            ],
          ),
          const SizedBox(height: 18),
          const HomiInvitesCard(padding: EdgeInsets.only(bottom: 4)),
          HzEmptyPage(
            art: 'hero_flatmates_roof',
            badge: 'Team up, then find a home',
            title: 'No HOMI house',
            italic: 'yet',
            body:
                'Start a house with friends, or join one with a code. '
                'Invites from other flatmates show up here too.',
            steps: const [
              ('glass_flatmates', 'Start a house', 'Pick the size'),
              ('scene_chat', 'Invite people', 'Share a code'),
              ('step_rules', 'Join a house', 'With a code'),
            ],
            cta: 'Start a HOMI house',
            ctaKey: const Key('roommate-home-create-house'),
            onCta: () => unawaited(context.push(HomiHouseRoutes.create)),
            footnote: 'Rent is split fairly once everyone joins',
          ),
          if (flatmates.isNotEmpty) _Flatmates(people: flatmates, city: city),
        ],
        if (house != null) ...[
          _Head(
            title: 'Houses looking for you',
            onSeeAll: () => unawaited(context.push(RoutePaths.flatmateRooms)),
          ),
          if (open.isEmpty)
            HzNote(
              city.isEmpty
                  ? 'No HOMI houses with an open bed yet. Roommates who list '
                        'their flat show up here.'
                  : 'No HOMI houses with an open bed in $city yet. Roommates '
                        'who list their flat show up here.',
              art: 'home_flatmate',
            )
          else
            Column(
              key: const Key('roommate-home-open-beds'),
              children: [
                for (var i = 0; i < open.length; i++)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: _HouseRow(
                      house: open[i],
                      art: i.isEven ? 'home_flatmate' : _layoutArt(open[i]),
                    ),
                  ),
              ],
            ),
          _Flatmates(people: flatmates, city: city),
          const SizedBox(height: 4),
          _StartNewHouse(
            onTap: () => unawaited(context.push(HomiHouseRoutes.create)),
          ),
        ],
      ],
    );
  }
}

/// The flat picture for a house's size: bhk_1 to bhk_4.
String _layoutArt(HomiHouse h) {
  final n = int.tryParse(RegExp(r'\d').stringMatch(h.layout) ?? '');
  if (n == null || n < 1) {
    return 'bhk_3';
  }
  return 'bhk_${math.min(n, 4)}';
}

/// Logo, HOMIZI, the bell and your photo.
class _TopBar extends ConsumerWidget {
  const _TopBar({this.onNotifications});

  final VoidCallback? onNotifications;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final session = ref.watch(sessionProvider);
    final name = currentUserName(ref, session.contact);
    final portrait = ref.watch(currentUserPhotoProvider).asData?.value;
    return Row(
      children: [
        const HomiziLogo(size: 30),
        const SizedBox(width: 10),
        const Text(
          'HOMIZI',
          style: TextStyle(
            fontFamily: 'PlusJakartaSans',
            fontWeight: FontWeight.w800,
            fontSize: 16,
            letterSpacing: 2.9,
            color: Hz.ink,
          ),
        ),
        const Spacer(),
        if (onNotifications != null) _Bell(onPressed: onNotifications!),
        const SizedBox(width: 6),
        Semantics(
          button: true,
          label: homiziText(context, 'Your profile'),
          child: GestureDetector(
            onTap: () => context.go(RoutePaths.profile),
            child: PersonPhoto(
              name: name,
              bytes: portrait?.bytes,
              photoRef: displayAvatarRef(portrait?.url),
              diameter: 40,
            ),
          ),
        ),
      ],
    );
  }
}

class _Bell extends StatelessWidget {
  const _Bell({required this.onPressed});

  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return IconButton(
      key: const Key('home-notifications'),
      tooltip: homiziText(context, 'Notifications'),
      onPressed: onPressed,
      icon: const Icon(Icons.notifications_none_rounded, color: Hz.ink),
    );
  }
}

/// `.hh`: your HOMI house, a tile per bed, how full it is, Invite and Open.
class _HouseCard extends StatelessWidget {
  const _HouseCard({required this.house, required this.me});

  final HomiHouse house;
  final String? me;

  @override
  Widget build(BuildContext context) {
    final h = house;
    final total = h.bedsTotal;
    final filled = total - h.bedsOpen;
    final bedrooms = h.rooms.where((r) => r.takesBeds).length;
    final unit = bedrooms == total ? 'rooms' : 'beds';
    final meta = <(String, String)>[
      if (h.rentPerBedInr != null)
        ('fee_fixed', '${formatInr(h.rentPerBedInr!)} each'),
      (
        'home_flat',
        [
          h.layoutLabel,
          h.locality ?? h.city,
        ].where((s) => s.isNotEmpty).join(' · '),
      ),
    ];
    return Container(
      key: const Key('roommate-home-my-house'),
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(26),
        border: Border.all(color: const Color(0xFFF3E4D9)),
        gradient: const LinearGradient(
          begin: Alignment(-0.35, -1),
          end: Alignment(0.35, 1),
          colors: [Color(0xFFFFF6EF), Colors.white],
          stops: [0, 0.6],
        ),
        boxShadow: const [
          BoxShadow(
            color: Color(0x14D63E12),
            blurRadius: 40,
            offset: Offset(0, 18),
          ),
        ],
      ),
      child: Stack(
        children: [
          Positioned(
            right: -18,
            top: -8,
            child: HzArt(_layoutArt(h), size: 150),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(18, 18, 18, 16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Text(
                  'YOUR HOMI HOUSE',
                  style: TextStyle(
                    fontSize: 10.5,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 1.26,
                    color: _red,
                  ),
                ),
                const SizedBox(height: 6),
                if (total > 0)
                  Text.rich(
                    TextSpan(
                      children: [
                        TextSpan(
                          text: '$filled',
                          style: Hz.display.copyWith(fontSize: 15),
                        ),
                        TextSpan(text: '/$total $unit filled'),
                      ],
                    ),
                    style: const TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w600,
                      color: Hz.muted,
                    ),
                  ),
                const SizedBox(height: 10),
                Padding(
                  padding: const EdgeInsets.only(right: 120),
                  child: Text(
                    h.name,
                    style: Hz.display.copyWith(fontSize: 22, height: 1.15),
                  ),
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 14,
                  runSpacing: 4,
                  children: [
                    for (final m in meta)
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          HzArt(m.$1, size: 22),
                          const SizedBox(width: 5),
                          Text(
                            m.$2,
                            style: const TextStyle(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w600,
                              color: Color(0xFF4A5262),
                            ),
                          ),
                        ],
                      ),
                  ],
                ),
                if (h.beds.isNotEmpty) ...[
                  const SizedBox(height: 18),
                  _Beds(house: h, me: me),
                  const SizedBox(height: 14),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(5),
                    child: SizedBox(
                      height: 5,
                      child: Stack(
                        children: [
                          const Positioned.fill(
                            child: ColoredBox(color: Color(0xFFF3E9E2)),
                          ),
                          FractionallySizedBox(
                            widthFactor: total == 0 ? 0 : filled / total,
                            heightFactor: 1,
                            child: const DecoratedBox(
                              decoration: BoxDecoration(
                                gradient: LinearGradient(
                                  colors: [Hz.orange, Hz.accent],
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
                const SizedBox(height: 14),
                Row(
                  children: [
                    Expanded(
                      flex: 13,
                      child: _CardButton(
                        key: const Key('roommate-home-invite'),
                        label: 'Invite a friend',
                        filled: true,
                        onTap: () {
                          final code = h.joinCode;
                          if (code == null) {
                            unawaited(context.push(HomiHouseRoutes.mine));
                            return;
                          }
                          unawaited(
                            Clipboard.setData(ClipboardData(text: code)),
                          );
                          ScaffoldMessenger.maybeOf(context)?.showSnackBar(
                            SnackBar(
                              content: Text(
                                'Code $code copied. Share it with your '
                                'flatmates.',
                              ),
                            ),
                          );
                        },
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      flex: 10,
                      child: _CardButton(
                        key: const Key('roommate-home-open-house'),
                        label: 'Open house',
                        onTap: () =>
                            unawaited(context.push(HomiHouseRoutes.mine)),
                      ),
                    ),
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

/// `.hh-rooms`: three tiles a row, one per bed. A taken bed shows the
/// face on it; an open one asks for a flatmate.
class _Beds extends StatelessWidget {
  const _Beds({required this.house, required this.me});

  final HomiHouse house;
  final String? me;

  @override
  Widget build(BuildContext context) {
    final tiles = <Widget>[];
    for (final room in house.rooms) {
      for (var i = 0; i < room.beds.length; i++) {
        final who = room.beds[i].occupant;
        final place = room.beds.length > 1
            ? '${room.label} · bed ${i + 1}'
            : room.label;
        tiles.add(
          who == null
              ? _BedTile(
                  title: 'Open room',
                  line: 'Find a flatmate',
                  onTap: () => context.go(RoutePaths.roommate),
                )
              : _BedTile(
                  title: who.userId == me ? 'You' : who.firstName,
                  line: place,
                  person: who,
                ),
        );
      }
    }
    return LayoutBuilder(
      builder: (context, box) {
        final w = (box.maxWidth - 16) / 3;
        return Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [for (final t in tiles) SizedBox(width: w, child: t)],
        );
      },
    );
  }
}

class _BedTile extends StatelessWidget {
  const _BedTile({
    required this.title,
    required this.line,
    this.person,
    this.onTap,
  });

  final String title;
  final String line;
  final HomiOccupant? person;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final open = person == null;
    const room = SizedBox(
      height: 62,
      child: Align(
        alignment: Alignment.bottomCenter,
        child: HzArt('home_room', size: 58),
      ),
    );
    return GestureDetector(
      onTap: onTap,
      behavior: HitTestBehavior.opaque,
      child: Container(
        padding: const EdgeInsets.only(bottom: 10),
        decoration: BoxDecoration(
          color: open ? const Color(0xFFFFFBF8) : Colors.white,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(
            color: open ? const Color(0xFFF2B79F) : const Color(0xFFF0E6DE),
          ),
        ),
        child: Column(
          children: [
            if (open)
              const Opacity(
                opacity: 0.35,
                child: ColorFiltered(
                  colorFilter: ColorFilter.matrix([
                    0.2126, 0.7152, 0.0722, 0, 0, //
                    0.2126, 0.7152, 0.0722, 0, 0, //
                    0.2126, 0.7152, 0.0722, 0, 0, //
                    0, 0, 0, 1, 0,
                  ]),
                  child: room,
                ),
              )
            else
              room,
            Transform.translate(
              offset: const Offset(0, -16),
              child: Container(
                width: 38,
                height: 38,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  border: Border.all(color: Colors.white, width: 3),
                  gradient: open
                      ? const LinearGradient(
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                          colors: [
                            Color(0xFFE04A1A),
                            Hz.accent,
                            Color(0xFFA82F0C),
                          ],
                        )
                      : null,
                  boxShadow: const [
                    BoxShadow(
                      color: Color(0x26172033),
                      blurRadius: 10,
                      offset: Offset(0, 4),
                    ),
                  ],
                ),
                child: open
                    ? const Icon(
                        Icons.add_rounded,
                        color: Colors.white,
                        size: 18,
                      )
                    : PersonPhoto(
                        name: person!.name,
                        photoRef: person!.avatarPath,
                        diameter: 32,
                      ),
              ),
            ),
            Transform.translate(
              offset: const Offset(0, -11),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 4),
                child: Column(
                  children: [
                    Text(
                      title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontFamily: 'PlusJakartaSans',
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                        color: open ? _red : Hz.ink,
                      ),
                    ),
                    Text(
                      line,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 11,
                        color: Color(0xFF7A8396),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _CardButton extends StatelessWidget {
  const _CardButton({
    required this.label,
    required this.onTap,
    this.filled = false,
    super.key,
  });

  final String label;
  final VoidCallback onTap;
  final bool filled;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: filled ? Hz.accent : Colors.white,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: filled
            ? BorderSide.none
            : const BorderSide(color: Color(0xFFE2D6CC), width: 1.5),
      ),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(14),
        child: SizedBox(
          height: 46,
          child: Center(
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontFamily: 'PlusJakartaSans',
                fontWeight: FontWeight.w700,
                fontSize: 14.5,
                color: filled ? Colors.white : Hz.ink,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// `.hc`: an open house nearby, its faces and how many beds are open.
class _HouseRow extends StatelessWidget {
  const _HouseRow({required this.house, required this.art});

  final HomiHouse house;
  final String art;

  @override
  Widget build(BuildContext context) {
    final faces = house.occupants.take(3).toList();
    final empty = math.min(house.bedsOpen, 3 - faces.length);
    final n = house.bedsOpen;
    return Material(
      color: Colors.white,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(20),
        side: const BorderSide(color: Color(0xFFEFE8E2)),
      ),
      child: InkWell(
        key: Key('roommate-home-house-${house.id}'),
        borderRadius: BorderRadius.circular(20),
        onTap: () => unawaited(context.push(HomiHouseRoutes.view(house.id))),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(8, 10, 12, 10),
          child: Row(
            children: [
              SizedBox(
                width: 76,
                height: 64,
                child: Center(child: HzArt(art, size: 64)),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      house.name,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontFamily: 'PlusJakartaSans',
                        fontWeight: FontWeight.w700,
                        fontSize: 14.5,
                        color: Hz.ink,
                      ),
                    ),
                    Text(
                      [
                        house.layoutLabel,
                        if (house.locality != null) house.locality!,
                        if (house.rentPerBedInr != null)
                          '${formatInr(house.rentPerBedInr!)} each',
                      ].join(' · '),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontSize: 12, color: Hz.muted),
                    ),
                    if (faces.isNotEmpty || empty > 0) ...[
                      const SizedBox(height: 6),
                      SizedBox(
                        height: 24,
                        child: Stack(
                          children: [
                            for (var i = 0; i < faces.length + empty; i++)
                              Positioned(
                                left: 18.0 * i,
                                child: i < faces.length
                                    ? Container(
                                        decoration: BoxDecoration(
                                          shape: BoxShape.circle,
                                          border: Border.all(
                                            color: Colors.white,
                                            width: 2,
                                          ),
                                        ),
                                        child: PersonPhoto(
                                          name: faces[i].name,
                                          photoRef: faces[i].avatarPath,
                                          diameter: 20,
                                        ),
                                      )
                                    : Container(
                                        width: 24,
                                        height: 24,
                                        decoration: BoxDecoration(
                                          shape: BoxShape.circle,
                                          color: const Color(0xFFFFFBF8),
                                          border: Border.all(
                                            color: const Color(0xFFD8C9BE),
                                            width: 1.5,
                                          ),
                                        ),
                                      ),
                              ),
                          ],
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Text(
                '$n bed${n == 1 ? '' : 's'} open',
                style: const TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                  color: _red,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// "Flatmates for you": the top people in the viewer's city, each with the
/// server's flatmate fit in the water circle. An empty city says so.
class _Flatmates extends StatelessWidget {
  const _Flatmates({required this.people, required this.city});

  final List<FinderPerson> people;
  final String city;

  @override
  Widget build(BuildContext context) {
    return Column(
      key: const Key('roommate-home-flatmates'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _Head(
          title: 'Flatmates for you',
          onSeeAll: () => context.go(RoutePaths.roommate),
        ),
        if (people.isEmpty)
          HzNote(
            city.isEmpty
                ? 'No flatmates to show yet. Add your city to see people '
                      'who live like you.'
                : 'No flatmates in $city yet. New people show up here as '
                      'they join.',
            art: 'glass_flatmates',
          )
        else
          for (final person in people)
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: _FlatmateRow(person: person),
            ),
      ],
    );
  }
}

/// `.hc` for a person: photo or initials, name, work and area, and the
/// fit % in the water circle.
class _FlatmateRow extends ConsumerWidget {
  const _FlatmateRow({required this.person});

  final FinderPerson person;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final fit = watchFlatmateFit(ref, person.id);
    final line = [
      if (person.seeker.profession.trim().isNotEmpty)
        person.seeker.profession.trim(),
      if (person.traits.city.trim().isNotEmpty) person.traits.city.trim(),
    ].join(' · ');
    return Material(
      color: Colors.white,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(20),
        side: const BorderSide(color: Color(0xFFEFE8E2)),
      ),
      child: InkWell(
        key: Key('roommate-home-flatmate-${person.id}'),
        borderRadius: BorderRadius.circular(20),
        onTap: () =>
            unawaited(context.push(RoutePaths.roommatePerson(person.id))),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
          child: Row(
            children: [
              PersonPhoto(
                name: person.name,
                photoRef: person.seeker.photoRef,
                diameter: 48,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      person.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontFamily: 'PlusJakartaSans',
                        fontWeight: FontWeight.w700,
                        fontSize: 14.5,
                        color: Hz.ink,
                      ),
                    ),
                    if (line.isNotEmpty)
                      Text(
                        line,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontSize: 12, color: Hz.muted),
                      ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              HomiziWaterScore(
                key: Key('roommate-home-fit-${person.id}'),
                percent: fit != null && fit.hasScore ? fit.score : null,
                size: 52,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Head extends StatelessWidget {
  const _Head({required this.title, this.onSeeAll});

  final String title;
  final VoidCallback? onSeeAll;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: 26, bottom: 10),
      child: Row(
        children: [
          Expanded(
            child: Text(
              title,
              style: Hz.display.copyWith(fontSize: 19, letterSpacing: -0.3),
            ),
          ),
          if (onSeeAll != null)
            GestureDetector(
              onTap: onSeeAll,
              child: const Text(
                'See all',
                style: TextStyle(
                  fontSize: 13.5,
                  fontWeight: FontWeight.w700,
                  color: Hz.accent,
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// Opens [house] from anywhere.
void openHomiHouse(BuildContext context, HomiHouse house) =>
    unawaited(context.push(HomiHouseRoutes.view(house.id)));

/// The canvas dashed row under the houses: start a new HOMI house.
class _StartNewHouse extends StatelessWidget {
  const _StartNewHouse({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.white,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(18),
        side: const BorderSide(color: Color(0xFFE2DCD6)),
      ),
      child: InkWell(
        key: const Key('roommate-home-start-new'),
        borderRadius: BorderRadius.circular(18),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(12, 12, 14, 12),
          child: Row(
            children: [
              const HzArt('home_flatmate', size: 62),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      homiziText(context, 'Start a new HOMI house'),
                      style: Hz.display.copyWith(
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      homiziText(
                        context,
                        'Pick a city area and invite friends',
                      ),
                      style: const TextStyle(fontSize: 12.5, color: Hz.muted),
                    ),
                  ],
                ),
              ),
              Container(
                width: 34,
                height: 34,
                decoration: BoxDecoration(
                  color: Hz.ink,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: const Icon(Icons.add, color: Colors.white, size: 20),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
