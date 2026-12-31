import 'dart:async';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:homizi/core/l10n/translate.dart';
import 'package:homizi/core/media/photo_source.dart';
import 'package:homizi/core/routing/route_paths.dart';
import 'package:homizi/core/widgets/current_user_avatar.dart';
import 'package:homizi/core/widgets/homizi_back.dart';
import 'package:homizi/core/widgets/listing_widgets.dart';
import 'package:homizi/core/widgets/saved_summary.dart';
import 'package:homizi/core/widgets/water_score.dart';
import 'package:homizi/features/chat/open_profile_chat.dart';
import 'package:homizi/features/fit/fit_providers.dart';
import 'package:homizi/features/fit/fit_reason.dart';
import 'package:homizi/features/fit/fit_result.dart';
import 'package:homizi/features/roommates/finder/finder_catalog.dart';
import 'package:homizi/features/roommates/finder/finder_controller.dart';
import 'package:homizi/features/roommates/finder/finder_models.dart';
import 'package:homizi/features/shell/min_touch.dart';
import 'package:homizi/ui/design/hz.dart';
import 'package:homizi/ui/design/hz_batch6.dart';
import 'package:homizi/ui/design/hz_social.dart';
import 'package:homizi/ui/kit/handoff_layout.dart';
import 'package:homizi/ui/kit/handoff_widgets.dart';

/// The person from the live finder list first (real accounts), then the
/// sample catalog for the on-device demo.
FinderPerson? _personFor(WidgetRef ref, String id) {
  final snapshot = ref.watch(finderProvider);
  for (final person in snapshot.people) {
    if (person.id == id) {
      return person;
    }
  }
  if (snapshot.people.isEmpty) {
    unawaited(Future.microtask(ref.read(finderProvider.notifier).ensureLoaded));
  }
  return finderPersonById(id);
}

class RoommateMatchScreen extends ConsumerWidget {
  const RoommateMatchScreen({
    required this.personId,
    this.mutual = true,
    super.key,
  });

  final String personId;
  final bool mutual;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final person = _personFor(ref, personId);
    final name = person?.name ?? 'your roommate';
    final first = name.trim().split(' ').first;
    final photo = personPortrait(
      personId: person?.id ?? personId,
      photoRef: person?.seeker.photoRef,
      gallery: person?.gallery ?? const [],
    );
    if (!mutual) {
      return _SavedMoment(
        screenKey: const Key('roommate-sent'),
        shotKey: const Key('roommate-match-shot'),
        person: person,
        name: name,
        photo: photo,
        kicker: 'Interest sent',
        plain: '$first has your',
        italic: 'interest',
        body:
            'Your interest is with $name. A match appears when they are interested too. Contact stays hidden.',
        cta: 'Back to roommates',
        ctaKey: const Key('roommate-sent-done'),
      );
    }
    return MinTouchScope(
      child: Scaffold(
        key: const Key('roommate-match'),
        backgroundColor: Colors.white,
        body: RepaintBoundary(
          key: const Key('roommate-match-shot'),
          child: Stack(
            children: [
              const Positioned.fill(child: HzMomentBackground()),
              SafeArea(
                child: _MatchBody(
                  person: person,
                  name: name,
                  first: first,
                  photo: photo,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _MatchBody extends ConsumerWidget {
  const _MatchBody({
    required this.person,
    required this.name,
    required this.first,
    required this.photo,
  });

  final FinderPerson? person;
  final String name;
  final String first;
  final String photo;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final you = ref.watch(currentUserPhotoProvider).asData?.value;
    // "Why you match" comes only from flatmate_fit: the factors where both
    // people's saved answers fully agree. Nothing is scored in the app.
    final fit = person == null ? null : watchFlatmateFit(ref, person!.id);
    final reasons = <(String, String)>[
      for (final factor in fit?.factors ?? const <FitFactor>[])
        if (factor.state == 'full')
          (
            friendlyReason(factor) ?? factor.label,
            hzFactorArt('${factor.key} ${factor.label}'),
          ),
    ];
    final age = person?.seeker.age ?? 0;
    final score = fit?.score;
    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 32),
      children: [
        Align(
          alignment: Alignment.centerRight,
          child: _CloseButton(onTap: () => HomiziBackButton.leave(context)),
        ),
        const SizedBox(height: 4),
        const HzKicker('New flatmate match'),
        const SizedBox(height: 8),
        const HzMomentTitle(plain: 'Vibe', italic: 'matched!'),
        const SizedBox(height: 8),
        Text(
          homiziText(
            context,
            person == null
                ? 'You both said yes to living together.'
                : 'You and $first both said yes to living together.',
          ),
          textAlign: TextAlign.center,
          style: const TextStyle(fontSize: 14.5, color: Hz.muted),
        ),
        const SizedBox(height: 22),
        SizedBox(
          height: 220,
          child: Stack(
            alignment: Alignment.center,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Transform.translate(
                    offset: const Offset(14, 0),
                    child: Transform.rotate(
                      angle: -0.122,
                      child: FadeUp(
                        child: _Figure(
                          name: 'You',
                          caption: homiziText(context, 'You'),
                          photo: you?.url,
                          bytes: you?.bytes,
                        ),
                      ),
                    ),
                  ),
                  Transform.translate(
                    offset: const Offset(-14, 0),
                    child: Transform.rotate(
                      angle: 0.122,
                      child: FadeUp(
                        delay: const Duration(milliseconds: 80),
                        child: _Figure(
                          name: name,
                          caption: age > 0 ? '$first, $age' : first,
                          photo: photo,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
              const HandoffPop(child: _Heart()),
            ],
          ),
        ),
        if (score != null) ...[
          const SizedBox(height: 18),
          Container(
            key: const Key('roommate-match-percent'),
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: const Color(0xFFF1E3D8)),
              boxShadow: const [
                BoxShadow(
                  color: Color(0x0F172033),
                  blurRadius: 22,
                  offset: Offset(0, 8),
                ),
              ],
            ),
            child: Row(
              children: [
                HomiziWaterScore(percent: score, size: 56, caption: 'fit'),
                const SizedBox(width: 14),
                Expanded(
                  child: reasons.isEmpty
                      ? Text(
                          homiziText(context, 'HOMIZI Fit from your answers'),
                          style: const TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                            color: Hz.ink,
                          ),
                        )
                      : Wrap(
                          spacing: 12,
                          runSpacing: 4,
                          children: [
                            for (final (label, art) in reasons)
                              Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  HzArt(art, size: 26),
                                  const SizedBox(width: 5),
                                  Flexible(
                                    child: Text(
                                      homiziText(context, label),
                                      style: const TextStyle(
                                        fontSize: 12.5,
                                        fontWeight: FontWeight.w600,
                                        color: Hz.ink,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                          ],
                        ),
                ),
              ],
            ),
          ),
        ],
        const SizedBox(height: 28),
        if (person != null) ...[
          HzCta(
            buttonKey: const Key('roommate-open-chat'),
            label: 'Send $first a message',
            onPressed: () => unawaited(
              openProfileChat(
                context,
                ref,
                otherUserId: person!.id,
                name: person!.name,
                avatarUrl: person!.seeker.photoRef,
                listingTitle: 'Roommate',
                profilePath: RoutePaths.roommatePerson(person!.id),
              ),
            ),
          ),
          const SizedBox(height: 10),
        ],
        HzSecondaryButton(
          label: 'Keep looking',
          onPressed: () => context.go(RoutePaths.roommate),
        ),
      ],
    );
  }
}

/// The round close button of the match moment (`.mx`).
class _CloseButton extends StatelessWidget {
  const _CloseButton({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: homiziText(context, 'Back'),
      child: GestureDetector(
        onTap: onTap,
        child: Container(
          width: 40,
          height: 40,
          decoration: BoxDecoration(
            color: Colors.white,
            shape: BoxShape.circle,
            border: Border.all(color: const Color(0xFFF0E3D9)),
          ),
          child: const Icon(Icons.close_rounded, size: 22, color: Hz.muted),
        ),
      ),
    );
  }
}

/// The orange heart between the two portraits (`.hrt`).
class _Heart extends StatelessWidget {
  const _Heart();

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 54,
      height: 54,
      decoration: const BoxDecoration(
        color: Hz.accent,
        shape: BoxShape.circle,
        boxShadow: [
          BoxShadow(color: Colors.white, spreadRadius: 6),
          BoxShadow(
            color: Color(0x59D63E12),
            blurRadius: 24,
            offset: Offset(0, 12),
            spreadRadius: 6,
          ),
        ],
      ),
      child: const Icon(Icons.favorite_rounded, color: Colors.white, size: 26),
    );
  }
}

/// A white photo card with a round portrait and a caption (`.ph`).
class _Figure extends StatelessWidget {
  const _Figure({
    required this.name,
    required this.caption,
    this.photo,
    this.bytes,
  });

  final String name;
  final String caption;
  final String? photo;
  final Uint8List? bytes;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 148,
      padding: const EdgeInsets.fromLTRB(8, 8, 8, 10),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(22),
        boxShadow: const [
          BoxShadow(
            color: Color(0x24172033),
            blurRadius: 36,
            offset: Offset(0, 18),
          ),
        ],
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          ClipOval(
            child: SizedBox(
              width: 132,
              height: 132,
              child: PersonPhoto(name: name, photoRef: photo, bytes: bytes),
            ),
          ),
          const SizedBox(height: 7),
          Text(
            caption,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: Hz.display.copyWith(
              fontSize: 13,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }
}

class RoommateMaybeScreen extends ConsumerWidget {
  const RoommateMaybeScreen({required this.personId, super.key});

  final String personId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final person = _personFor(ref, personId);
    final name = person?.name ?? 'This roommate';
    final first = name.trim().split(' ').first;
    final photo = personPortrait(
      personId: person?.id ?? personId,
      photoRef: person?.seeker.photoRef,
      gallery: person?.gallery ?? const [],
    );
    return _SavedMoment(
      screenKey: const Key('roommate-maybe'),
      shotKey: const Key('roommate-maybe-shot'),
      person: person,
      name: name,
      photo: photo,
      kicker: 'Saved for later',
      plain: '$first is a',
      italic: 'Maybe',
      body:
          'Not a match yet, so contact stays hidden. $first waits in your '
          'Maybe list until you decide.',
      liked: 'What you liked',
      cta: 'Keep browsing',
      ctaKey: const Key('roommate-maybe-done'),
      maybeList: [
        for (final other in ref.watch(finderProvider).savedMaybe)
          if (other.id != personId) other,
      ],
      secondary: 'Roommates',
    );
  }
}

/// The canvas "saved" moment: a tucked photo card on a clipboard, a title
/// with an italic word, the person's saved habits and one main button.
class _SavedMoment extends StatelessWidget {
  const _SavedMoment({
    required this.screenKey,
    required this.shotKey,
    required this.person,
    required this.name,
    required this.photo,
    required this.kicker,
    required this.plain,
    required this.italic,
    required this.body,
    required this.cta,
    required this.ctaKey,
    this.liked = 'Their habits',
    this.maybeList = const [],
    this.secondary,
  });

  final Key screenKey;
  final Key shotKey;
  final FinderPerson? person;
  final String name;
  final String photo;
  final String kicker;
  final String plain;
  final String italic;
  final String body;
  final String liked;
  final String cta;
  final Key ctaKey;

  /// Other people in the Maybe list, shown as small faces ("In your Maybe
  /// list"). Empty hides the row.
  final List<FinderPerson> maybeList;

  /// An outlined second button to the roommates home.
  final String? secondary;

  @override
  Widget build(BuildContext context) {
    final seeker = person?.seeker;
    final pills = seeker == null
        ? const <(String, String)>[]
        : hzTraitPills(seeker.traits);
    final age = seeker?.age ?? 0;
    final first = name.trim().split(' ').first;
    final line = [
      if ((seeker?.profession ?? '').trim().isNotEmpty)
        seeker!.profession.trim(),
      if ((seeker?.localityLabel ?? '').trim().isNotEmpty)
        seeker!.localityLabel.trim()
      else if ((seeker?.traits.city ?? '').trim().isNotEmpty)
        seeker!.traits.city.trim(),
    ].join(' · ');
    return RepaintBoundary(
      key: shotKey,
      child: MinTouchScope(
        child: Scaffold(
          key: screenKey,
          backgroundColor: Colors.white,
          body: Stack(
            children: [
              const Positioned.fill(child: HzMomentBackground()),
              SafeArea(
                child: ListView(
                  padding: const EdgeInsets.fromLTRB(20, 8, 20, 32),
                  children: [
                    Align(
                      alignment: Alignment.centerLeft,
                      child: Tooltip(
                        message: homiziText(context, 'Back'),
                        child: HzBackButton(
                          onPressed: () => HomiziBackButton.leave(context),
                        ),
                      ),
                    ),
                    SizedBox(
                      height: 250,
                      child: Stack(
                        alignment: Alignment.topCenter,
                        children: [
                          const Positioned(
                            top: 40,
                            child: HzArt('step_rules', size: 200),
                          ),
                          Positioned(
                            top: 30,
                            child: Transform.rotate(
                              angle: -0.105,
                              child: FadeUp(
                                child: _TuckedCard(
                                  name: name,
                                  caption: age > 0 ? '$first, $age' : first,
                                  line: line,
                                  photo: photo,
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 16),
                    HzKicker(kicker),
                    const SizedBox(height: 6),
                    HzMomentTitle(plain: plain, italic: italic, size: 27),
                    const SizedBox(height: 8),
                    Text(
                      homiziText(context, body),
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        fontSize: 14,
                        height: 1.5,
                        color: Hz.muted,
                      ),
                    ),
                    if (pills.isNotEmpty) ...[
                      const SizedBox(height: 22),
                      Text(
                        homiziText(context, liked).toUpperCase(),
                        style: const TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                          letterSpacing: 1.1,
                          color: Color(0xFF7A8396),
                        ),
                      ),
                      const SizedBox(height: 8),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: [
                          for (final (label, art) in pills)
                            HzArtPill(label: label, art: art),
                        ],
                      ),
                    ],
                    if (maybeList.isNotEmpty) ...[
                      const SizedBox(height: 18),
                      Row(
                        key: const Key('roommate-maybe-list'),
                        children: [
                          Expanded(
                            child: Text(
                              homiziText(context, 'In your Maybe list'),
                              style: const TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w600,
                                color: Hz.ink,
                              ),
                            ),
                          ),
                          for (final other in maybeList.take(2))
                            Padding(
                              padding: const EdgeInsets.only(left: 2),
                              child: ClipOval(
                                child: SizedBox(
                                  width: 26,
                                  height: 26,
                                  child: PersonPhoto(
                                    name: other.name,
                                    photoRef: other.seeker.photoRef,
                                  ),
                                ),
                              ),
                            ),
                          if (maybeList.length > 2)
                            Container(
                              width: 26,
                              height: 26,
                              margin: const EdgeInsets.only(left: 2),
                              alignment: Alignment.center,
                              decoration: const BoxDecoration(
                                color: Hz.wash,
                                shape: BoxShape.circle,
                              ),
                              child: Text(
                                '+${maybeList.length - 2}',
                                style: const TextStyle(
                                  fontSize: 10.5,
                                  fontWeight: FontWeight.w700,
                                  color: Hz.accent,
                                ),
                              ),
                            ),
                        ],
                      ),
                    ],
                    const SizedBox(height: 32),
                    HzCta(
                      buttonKey: ctaKey,
                      label: cta,
                      onPressed: () => context.go(RoutePaths.roommate),
                    ),
                    if (secondary != null) ...[
                      const SizedBox(height: 10),
                      HzSecondaryButton(
                        buttonKey: const Key('roommate-maybe-roommates'),
                        label: secondary!,
                        onPressed: () => context.go(RoutePaths.roommates),
                      ),
                    ],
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

/// The photo card tucked into the Maybe clipboard (`.card3`).
class _TuckedCard extends StatelessWidget {
  const _TuckedCard({
    required this.name,
    required this.caption,
    required this.line,
    required this.photo,
  });

  final String name;
  final String caption;
  final String line;
  final String photo;

  @override
  Widget build(BuildContext context) {
    return Stack(
      clipBehavior: Clip.none,
      children: [
        Container(
          width: 132,
          padding: const EdgeInsets.fromLTRB(8, 8, 8, 10),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(20),
            boxShadow: const [
              BoxShadow(
                color: Color(0x2E172033),
                blurRadius: 34,
                offset: Offset(0, 18),
              ),
            ],
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(14),
                child: SizedBox(
                  width: 116,
                  height: 128,
                  child: PersonPhoto(name: name, photoRef: photo),
                ),
              ),
              const SizedBox(height: 6),
              Text(
                caption,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: Hz.display.copyWith(fontSize: 13.5),
              ),
              if (line.isNotEmpty)
                Text(
                  line,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontSize: 11, color: Hz.muted),
                ),
            ],
          ),
        ),
        Positioned(
          right: 14,
          top: -4,
          child: Container(
            width: 28,
            height: 36,
            alignment: Alignment.bottomCenter,
            padding: const EdgeInsets.only(bottom: 6),
            decoration: const BoxDecoration(
              color: Hz.accent,
              borderRadius: BorderRadius.vertical(bottom: Radius.circular(6)),
              boxShadow: [
                BoxShadow(
                  color: Color(0x59D63E12),
                  blurRadius: 12,
                  offset: Offset(0, 6),
                ),
              ],
            ),
            child: const Icon(
              Icons.bookmark_rounded,
              color: Colors.white,
              size: 16,
            ),
          ),
        ),
      ],
    );
  }
}

class RoommateRequirementsSavedScreen extends ConsumerWidget {
  const RoommateRequirementsSavedScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final ask = ref.watch(finderProvider).ask;
    final city = ask.city.trim();
    final looking = ask.lookingFor.trim();
    return MinTouchScope(
      child: HandoffScaffold(
        scaffoldKey: const Key('roommate-requirements-saved'),
        bar: HandoffBar(
          title: homiziText(context, 'Preferences saved'),
          leading: const HomiziBackButton(),
        ),
        body: SavedSummaryCard(
          title: 'Preferences saved',
          fill: true,
          editLabel: 'Back to Roommate Finder',
          fields: [
            if (city.isNotEmpty)
              SavedField(
                label: 'City',
                icon: Icons.place_outlined,
                value: city,
              ),
            if (ask.budgetMax > 0)
              SavedField(
                label: 'Budget',
                icon: Icons.currency_rupee,
                value: ask.budgetMin > 0
                    ? '₹${ask.budgetMin} – ₹${ask.budgetMax}'
                    : 'Up to ₹${ask.budgetMax}',
              ),
            if (looking.isNotEmpty)
              SavedField(
                label: 'Looking for',
                icon: Icons.home_outlined,
                value: looking,
              ),
          ],
          onEdit: () => context.go(RoutePaths.roommate),
        ),
      ),
    );
  }
}
