import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:homizi/core/theme/homizi_colors.dart';
import 'package:homizi/features/homi_house/homi_house_models.dart';
import 'package:homizi/features/homi_house/homi_house_plan.dart';
import 'package:homizi/features/homi_house/homi_house_repository.dart';
import 'package:homizi/features/homi_house/homi_house_routes.dart';
import 'package:homizi/ui/design/hz.dart';
import 'package:homizi/ui/kit/homizi_sheet.dart';

/// "Rohan invited you to Kothrud flat": one card per waiting Homi House
/// invite, with the plan, Accept and Decline. Shows nothing when there are
/// none.
class HomiInvitesCard extends ConsumerStatefulWidget {
  const HomiInvitesCard({super.key, this.padding = EdgeInsets.zero});

  final EdgeInsets padding;

  @override
  ConsumerState<HomiInvitesCard> createState() => _HomiInvitesCardState();
}

class _HomiInvitesCardState extends ConsumerState<HomiInvitesCard> {
  String? _busy;

  Future<void> _answer(HomiIncomingInvite invite, bool accept) async {
    setState(() => _busy = invite.id);
    try {
      await ref
          .read(homiHouseRepositoryProvider)
          .respond(invite.id, accept: accept);
      ref
        ..invalidate(myHomiInvitesProvider)
        ..invalidate(myHomiHouseProvider);
      if (!mounted) {
        return;
      }
      if (accept) {
        context.go('${HomiHouseRoutes.done}?joined=1');
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('You declined ${invite.house.name}.')),
        );
      }
    } on HomiHouseFailure catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(error.message)));
      }
    } finally {
      if (mounted) {
        setState(() => _busy = null);
      }
    }
  }

  void _see(HomiIncomingInvite invite) {
    unawaited(
      showHomiziSheet<void>(
        context: context,
        isScrollControlled: true,
        builder: (_) => Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                invite.house.name,
                style: const TextStyle(
                  fontFamily: 'PlusJakartaSans',
                  fontSize: 20,
                  fontWeight: FontWeight.w800,
                  color: HomiziColors.ink,
                ),
              ),
              Text(
                [
                  invite.house.layoutLabel,
                  if (invite.house.locality != null) invite.house.locality!,
                  invite.house.city,
                ].join(' · '),
                style: const TextStyle(color: HomiziColors.muted),
              ),
              const SizedBox(height: 8),
              HomiHousePlan(house: invite.house),
              if (invite.room != null)
                Text(
                  'Your bed would be in ${invite.room}.',
                  textAlign: TextAlign.center,
                  style: const TextStyle(color: HomiziColors.muted),
                ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final invites = ref.watch(myHomiInvitesProvider).asData?.value ?? [];
    if (invites.isEmpty) {
      return const SizedBox.shrink();
    }
    return Padding(
      padding: widget.padding,
      child: Column(
        children: [
          for (final invite in invites)
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: _invite(invite),
            ),
        ],
      ),
    );
  }
}

extension on _HomiInvitesCardState {
  /// `.inv`: who asked, the house, an arrow to see it, then the answer.
  Widget _invite(HomiIncomingInvite invite) {
    final h = invite.house;
    final open = h.bedsOpen;
    final line = [
      [h.layoutLabel, ?h.locality].join(' in '),
      if (open > 0) '$open bed${open == 1 ? '' : 's'} open',
    ].join(' · ');
    return Container(
      key: Key('homi-invite-${invite.id}'),
      padding: const EdgeInsets.fromLTRB(8, 10, 14, 12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: const Color(0xFFEFE8E2)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              const HzArt('who_friends', size: 60),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'NEW INVITE',
                      style: TextStyle(
                        fontSize: 10.5,
                        fontWeight: FontWeight.w700,
                        letterSpacing: 1.05,
                        color: Color(0xFFB3330F),
                      ),
                    ),
                    const SizedBox(height: 1),
                    Text(
                      '${invite.fromName} invited you to ${h.name}'
                      '${invite.room == null ? '' : ', ${invite.room}'}',
                      style: const TextStyle(
                        fontFamily: 'PlusJakartaSans',
                        fontSize: 14,
                        height: 1.3,
                        fontWeight: FontWeight.w700,
                        color: Hz.ink,
                      ),
                    ),
                    Text(
                      line,
                      style: const TextStyle(fontSize: 12, color: Hz.muted),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Semantics(
                button: true,
                label: 'See house',
                child: GestureDetector(
                  key: Key('homi-invite-see-${invite.id}'),
                  onTap: () => _see(invite),
                  child: Container(
                    width: 32,
                    height: 32,
                    decoration: const BoxDecoration(
                      color: Color(0xFFFFF1EB),
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(
                      Icons.arrow_forward_rounded,
                      size: 16,
                      color: Hz.accent,
                    ),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              const SizedBox(width: 6),
              Expanded(
                child: OutlinedButton(
                  key: Key('homi-invite-decline-${invite.id}'),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: Hz.ink,
                    side: const BorderSide(
                      color: Color(0xFFE2D6CC),
                      width: 1.5,
                    ),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  onPressed: _busy != null
                      ? null
                      : () => unawaited(_answer(invite, false)),
                  child: const Text('Decline'),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: FilledButton(
                  key: Key('homi-invite-accept-${invite.id}'),
                  style: FilledButton.styleFrom(
                    backgroundColor: Hz.accent,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  onPressed: _busy != null
                      ? null
                      : () => unawaited(_answer(invite, true)),
                  child: Text(_busy == invite.id ? 'Joining…' : 'Accept'),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
