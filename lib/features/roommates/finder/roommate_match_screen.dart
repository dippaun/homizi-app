import 'dart:async';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:homizi/core/l10n/translate.dart';
import 'package:homizi/core/media/photo_source.dart';
import 'package:homizi/core/routing/route_paths.dart';
import 'package:homizi/core/theme/homizi_colors.dart';
import 'package:homizi/core/widgets/current_user_avatar.dart';
import 'package:homizi/core/widgets/homizi_back.dart';
import 'package:homizi/core/widgets/listing_widgets.dart';
import 'package:homizi/core/widgets/saved_summary.dart';
import 'package:homizi/features/chat/open_profile_chat.dart';
import 'package:homizi/features/roommates/finder/finder_catalog.dart';
import 'package:homizi/features/roommates/finder/finder_controller.dart';
import 'package:homizi/features/roommates/finder/finder_models.dart';
import 'package:homizi/features/shell/min_touch.dart';
import 'package:homizi/ui/kit/handoff_layout.dart';
import 'package:homizi/ui/kit/handoff_widgets.dart';

class RoommateMatchScreen extends StatelessWidget {
  const RoommateMatchScreen({
    required this.personId,
    this.mutual = true,
    super.key,
  });

  final String personId;
  final bool mutual;

  @override
  Widget build(BuildContext context) {
    final person = finderPersonById(personId);
    final name = person?.name ?? 'your roommate';
    final first = name.trim().split(' ').first;
    final photo = personPortrait(
      personId: person?.id ?? personId,
      photoRef: person?.seeker.photoRef,
      gallery: person?.gallery ?? const [],
    );
    return MinTouchScope(
      child: HandoffScaffold(
        scaffoldKey: Key(mutual ? 'roommate-match' : 'roommate-sent'),
        bar: HandoffBar(
          title: homiziText(context, mutual ? "It's a match" : 'Interest sent'),
          leading: const HomiziBackButton(),
        ),
        bottom: HandoffBottomBar(
          child: mutual && person != null
              ? Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Consumer(
                      builder: (context, ref, _) {
                        return HandoffCta(
                          buttonKey: const Key('roommate-open-chat'),
                          label: homiziText(context, 'Send $first a message'),
                          onPressed: () => unawaited(
                            openProfileChat(
                              context,
                              ref,
                              otherUserId: person.id,
                              name: person.name,
                              avatarUrl: person.seeker.photoRef,
                              listingTitle: 'Roommate',
                              profilePath: RoutePaths.roommatePerson(person.id),
                            ),
                          ),
                        );
                      },
                    ),
                    const SizedBox(height: 10),
                    HandoffSecondaryCta(
                      label: homiziText(context, 'Keep browsing'),
                      onPressed: () => context.go(RoutePaths.roommate),
                    ),
                  ],
                )
              : HandoffCta(
                  buttonKey: const Key('roommate-sent-done'),
                  label: homiziText(context, 'Back to roommates'),
                  onPressed: () => context.go(RoutePaths.roommate),
                ),
        ),
        body: RepaintBoundary(
          key: const Key('roommate-match-shot'),
          child: mutual
              ? _MutualBody(person: person, name: name, photo: photo)
              : _SentBody(name: name, photo: photo),
        ),
      ),
    );
  }
}

class _MutualBody extends ConsumerWidget {
  const _MutualBody({
    required this.person,
    required this.name,
    required this.photo,
  });

  final FinderPerson? person;
  final String name;
  final String photo;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final you = ref.watch(currentUserPhotoProvider).asData?.value;
    final snapshot = ref.watch(finderProvider);
    final score = person == null
        ? null
        : scoreFinderPerson(
            snapshot.requirements,
            person!,
            ask: snapshot.ask,
            saved: snapshot.requirementsSaved,
          );
    final reasons = score?.topReasons ?? const <String>[];
    final percent = score?.percent;
    return ListView(
      padding: const EdgeInsets.only(bottom: 16),
      children: [
        ColoredBox(
          color: HomiziColors.white,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 20, 16, 18),
            child: Column(
              children: [
                SizedBox(
                  height: 170,
                  width: 280,
                  child: Stack(
                    alignment: Alignment.topCenter,
                    children: [
                      Positioned(
                        left: 8,
                        top: 6,
                        child: FadeUp(
                          child: _Portrait(
                            name: 'You',
                            photo: you?.url,
                            bytes: you?.bytes,
                          ),
                        ),
                      ),
                      Positioned(
                        right: 8,
                        top: 6,
                        child: FadeUp(
                          delay: const Duration(milliseconds: 80),
                          child: _Portrait(name: name, photo: photo),
                        ),
                      ),
                      if (percent != null)
                        Positioned(
                          bottom: 0,
                          child: HandoffPop(child: _FitBadge(percent: percent)),
                        ),
                    ],
                  ),
                ),
                const SizedBox(height: 18),
                Text(
                  homiziText(context, 'You and $name both said yes'),
                  textAlign: TextAlign.center,
                  style: handoffHeadline,
                ),
                const SizedBox(height: 6),
                Text(
                  homiziText(
                    context,
                    reasons.isEmpty
                        ? 'A match appears when you both say yes.'
                        : 'You match because of the answers you each gave once.',
                  ),
                  textAlign: TextAlign.center,
                  style: handoffLabel,
                ),
              ],
            ),
          ),
        ),
        if (reasons.isNotEmpty)
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 12, 14, 0),
            child: HandoffRowGroup(
              children: [
                for (var i = 0; i < reasons.length; i++)
                  HandoffRow(
                    title: reasons[i],
                    leading: const Icon(
                      Icons.check_circle,
                      color: HomiziColors.success,
                    ),
                    trailing: const HandoffPill(
                      label: 'Same',
                      tone: HandoffTone.success,
                    ),
                    divider: i != reasons.length - 1,
                  ),
              ],
            ),
          ),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
          child: Row(
            children: [
              const Icon(
                Icons.lock_outline,
                size: 16,
                color: HomiziColors.roommate,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  homiziText(
                    context,
                    'Chat inside Homizi. Contact stays hidden until you both share.',
                  ),
                  style: handoffLabel.copyWith(
                    color: HomiziColors.roommate,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _SentBody extends StatelessWidget {
  const _SentBody({required this.name, required this.photo});

  final String name;
  final String photo;

  @override
  Widget build(BuildContext context) {
    return HandoffPage(
      children: [
        Center(
          child: PersonPhoto(name: name, photoRef: photo, diameter: 112),
        ),
        Text(
          homiziText(
            context,
            'Your interest is with $name. A match appears when they are interested too. Contact stays hidden.',
          ),
          textAlign: TextAlign.center,
          style: handoffBody,
        ),
      ],
    );
  }
}

class _Portrait extends StatelessWidget {
  const _Portrait({required this.name, this.photo, this.bytes});

  final String name;
  final String? photo;
  final Uint8List? bytes;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: HomiziColors.white, width: 4),
        boxShadow: const [
          BoxShadow(
            color: Color(0x33171A21),
            blurRadius: 20,
            offset: Offset(0, 8),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(14),
        child: SizedBox(
          width: 120,
          height: 150,
          child: PersonPhoto(name: name, photoRef: photo, bytes: bytes),
        ),
      ),
    );
  }
}

class _FitBadge extends StatelessWidget {
  const _FitBadge({required this.percent});

  final int percent;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 76,
      height: 76,
      child: Stack(
        alignment: Alignment.center,
        children: [
          HandoffRing(
            progress: percent / 100,
            size: 76,
            color: HomiziColors.accent,
          ),
          Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text('$percent%', style: handoffTitle.copyWith(fontSize: 18)),
              Text('FIT', style: handoffLabel.copyWith(fontSize: 9.5)),
            ],
          ),
        ],
      ),
    );
  }
}

class RoommateMaybeScreen extends StatelessWidget {
  const RoommateMaybeScreen({required this.personId, super.key});

  final String personId;

  @override
  Widget build(BuildContext context) {
    final person = finderPersonById(personId);
    final name = person?.name ?? 'This roommate';
    final photo = personPortrait(
      personId: person?.id ?? personId,
      photoRef: person?.seeker.photoRef,
      gallery: person?.gallery ?? const [],
    );
    return RepaintBoundary(
      key: const Key('roommate-maybe-shot'),
      child: MinTouchScope(
        child: HandoffScaffold(
          scaffoldKey: const Key('roommate-maybe'),
          bar: HandoffBar(
            title: homiziText(context, 'Saved as Maybe'),
            leading: const HomiziBackButton(),
          ),
          bottom: HandoffBottomBar(
            child: HandoffCta(
              buttonKey: const Key('roommate-maybe-done'),
              label: homiziText(context, 'Back to roommates'),
              onPressed: () => context.go(RoutePaths.roommate),
            ),
          ),
          body: HandoffPage(
            children: [
              Center(
                child: PersonPhoto(name: name, photoRef: photo, diameter: 112),
              ),
              Text(
                homiziText(
                  context,
                  '$name is saved as Maybe. This is not a match, and contact stays hidden.',
                ),
                textAlign: TextAlign.center,
                style: handoffBody,
              ),
            ],
          ),
        ),
      ),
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
                value: '₹${ask.budgetMin} – ₹${ask.budgetMax}',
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
