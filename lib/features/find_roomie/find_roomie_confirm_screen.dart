import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:homizi/core/format/inr.dart';
import 'package:homizi/core/l10n/translate.dart';
import 'package:homizi/core/routing/route_paths.dart';
import 'package:homizi/core/theme/homizi_colors.dart';
import 'package:homizi/core/widgets/homizi_back.dart';
import 'package:homizi/core/widgets/state_views.dart';
import 'package:homizi/features/chat/open_profile_chat.dart';
import 'package:homizi/features/discovery/discovery_controller.dart';
import 'package:homizi/features/discovery/domain/listing.dart';
import 'package:homizi/features/find_roomie/find_roomie_models.dart';
import 'package:homizi/features/find_roomie/find_roomie_paths.dart';
import 'package:homizi/features/find_roomie/find_roomie_providers.dart';
import 'package:homizi/features/find_roomie/find_roomie_widgets.dart';
import 'package:homizi/features/shared_home/shared_home_paths.dart';
import 'package:homizi/ui/kit/handoff_layout.dart';
import 'package:homizi/ui/kit/homizi_animation.dart';

class FindRoomieConfirmScreen extends ConsumerWidget {
  const FindRoomieConfirmScreen({
    required this.personId,
    required this.homeId,
    super.key,
  });

  final String personId;
  final String homeId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(findRoomieProvider);
    final person = state.person(personId);
    final home = _listing(ref, homeId);
    final joint = state.jointFor(personId, homeId);
    return RepaintBoundary(
      key: const Key('find-roomie-shot-confirm'),
      child: HandoffScaffold(
        bar: HandoffBar(
          title: homiziText(context, 'Confirm together'),
          leading: const HomiziBackButton(),
        ),
        body:
            person == null ||
                home == null ||
                joint == null ||
                !joint.bothConfirmed
            ? (state.loading
                  ? const LoadingState(message: 'Saving your confirmation…')
                  : const EmptyState(
                      title: 'Confirm the home first',
                      message: 'Both of you confirm, then this screen opens.',
                    ))
            : _Body(personId: personId, home: home),
      ),
    );
  }
}

class _Body extends ConsumerWidget {
  const _Body({required this.personId, required this.home});

  final String personId;
  final Listing home;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(findRoomieProvider);
    final person = state.person(personId)!;
    final viewer = state.deck.viewerFirstName;
    final roomie = findRoomieFirstName(person.name);
    final text = Theme.of(context).textTheme;
    return ListView(
      key: const Key('find-roomie-confirmed'),
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 32),
      children: [
        HandoffSection(
          child: Column(
            children: [
              _ConfirmStep(
                done: true,
                index: 1,
                title: 'You picked this home',
                detail: 'Sent to $roomie',
              ),
              _ConfirmStep(
                done: true,
                index: 2,
                title: '$roomie confirms',
                detail: '$roomie confirmed this home',
              ),
              const _ConfirmStep(
                done: false,
                current: true,
                index: 3,
                title: 'Ask together',
                detail: 'One message from both of you',
              ),
              const _ConfirmStep(
                done: false,
                index: 4,
                title: 'Visit together',
                detail: 'Choose a time that suits you both',
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        HandoffSection(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                home.title,
                style: handoffBody.copyWith(fontWeight: FontWeight.w700),
              ),
              Text('${home.locality}, ${home.city}', style: handoffLabel),
              Text('${formatInr(home.rentInr)} / month', style: handoffLabel),
            ],
          ),
        ),
        const SizedBox(height: 16),
        Text(
          homiziText(context, '$viewer and $roomie are sharing a home'),
          textAlign: TextAlign.center,
          style: text.headlineSmall?.copyWith(
            color: HomiziColors.ink,
            fontWeight: FontWeight.w800,
          ),
        ),
        const SizedBox(height: 8),
        Text(
          homiziText(
            context,
            'Both of you confirmed. The next steps stay inside Homizi.',
          ),
          textAlign: TextAlign.center,
          style: text.bodyMedium?.copyWith(color: HomiziColors.inkSoft),
        ),
        const SizedBox(height: 16),
        if (state.sample) const Center(child: FindRoomieSampleChip()),
        const SizedBox(height: 16),
        Text(
          home.title,
          style: text.titleMedium?.copyWith(fontWeight: FontWeight.w800),
        ),
        const SizedBox(height: 4),
        Text('${home.locality}, ${home.city}'),
        const SizedBox(height: 4),
        Text('${formatInr(home.rentInr)} / month'),
        const SizedBox(height: 12),
        const Row(
          children: [
            HomiziAnimation(
              HomiziAnim.successTick,
              width: 40,
              height: 40,
              fallback: Icon(Icons.verified, color: HomiziColors.success),
            ),
            SizedBox(width: 8),
            Expanded(child: Text('Both confirmed')),
          ],
        ),
        const SizedBox(height: 20),
        FindRoomieButton(
          buttonKey: const Key('find-roomie-confirm-chat'),
          label: 'Chat in Homizi',
          icon: Icons.chat_bubble_outline,
          onPressed: () {
            unawaited(
              openProfileChat(
                context,
                ref,
                otherUserId: person.id,
                name: roomie,
                avatarUrl: person.photoRef,
                listingId: home.id,
                listingTitle: home.title,
                profilePath: RoutePaths.roomiePerson(person.id),
              ),
            );
          },
        ),
        const SizedBox(height: 10),
        OutlinedButton(
          key: const Key('find-roomie-confirm-home'),
          onPressed: () => context.push(SharedHomePaths.home(home.id)),
          style: OutlinedButton.styleFrom(
            foregroundColor: HomiziColors.ink,
            minimumSize: const Size.fromHeight(48),
            side: const BorderSide(color: HomiziColors.logoOrange, width: 1.5),
          ),
          child: Text(homiziText(context, 'Open the shared home')),
        ),
        TextButton(
          key: const Key('find-roomie-confirm-split'),
          onPressed: () =>
              context.push(FindRoomiePaths.splitWith(viewer, person.name)),
          child: Text(
            homiziText(context, 'Split the rent'),
            style: const TextStyle(color: HomiziColors.ink),
          ),
        ),
      ],
    );
  }
}

class _ConfirmStep extends StatelessWidget {
  const _ConfirmStep({
    required this.done,
    required this.index,
    required this.title,
    required this.detail,
    this.current = false,
  });

  final bool done;
  final bool current;
  final int index;
  final String title;
  final String detail;

  @override
  Widget build(BuildContext context) {
    final mark = done
        ? const CircleAvatar(
            radius: 14,
            backgroundColor: HomiziColors.success,
            child: Icon(Icons.check, color: HomiziColors.white, size: 16),
          )
        : Container(
            width: 28,
            height: 28,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              border: Border.all(
                color: current ? HomiziColors.accent : const Color(0xFFC9C5BE),
                width: 2.5,
              ),
            ),
            child: Text(
              '$index',
              style: TextStyle(
                fontWeight: FontWeight.w700,
                color: current ? HomiziColors.accent : const Color(0xFFC9C5BE),
              ),
            ),
          );
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          mark,
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  homiziText(context, title),
                  style: handoffBody.copyWith(fontWeight: FontWeight.w700),
                ),
                Text(homiziText(context, detail), style: handoffLabel),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

Listing? _listing(WidgetRef ref, String id) {
  for (final listing in ref.watch(discoveryProvider).listings) {
    if (listing.id == id) {
      return listing;
    }
  }
  return null;
}
