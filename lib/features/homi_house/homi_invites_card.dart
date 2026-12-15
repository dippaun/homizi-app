import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:homizi/core/theme/homizi_colors.dart';
import 'package:homizi/core/widgets/glass_surface.dart';
import 'package:homizi/core/widgets/listing_widgets.dart';
import 'package:homizi/features/homi_house/homi_house_models.dart';
import 'package:homizi/features/homi_house/homi_house_plan.dart';
import 'package:homizi/features/homi_house/homi_house_repository.dart';
import 'package:homizi/features/homi_house/homi_house_routes.dart';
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
              child: DecoratedBox(
                key: Key('homi-invite-${invite.id}'),
                decoration: kitCardDecoration(),
                child: Padding(
                  padding: const EdgeInsets.all(14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Row(
                        children: [
                          PersonPhoto(
                            name: invite.fromName,
                            photoRef: invite.fromAvatarPath,
                            diameter: 44,
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Text.rich(
                              TextSpan(
                                children: [
                                  TextSpan(
                                    text: invite.fromName,
                                    style: const TextStyle(
                                      fontWeight: FontWeight.w800,
                                    ),
                                  ),
                                  const TextSpan(
                                    text: ' invited you to live at ',
                                  ),
                                  TextSpan(
                                    text: invite.house.name,
                                    style: const TextStyle(
                                      fontWeight: FontWeight.w800,
                                    ),
                                  ),
                                  if (invite.room != null)
                                    TextSpan(text: ', ${invite.room}'),
                                ],
                              ),
                              style: const TextStyle(
                                color: HomiziColors.ink,
                                height: 1.35,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      Row(
                        children: [
                          TextButton(
                            key: Key('homi-invite-see-${invite.id}'),
                            onPressed: () => _see(invite),
                            child: const Text('See house'),
                          ),
                          const Spacer(),
                          OutlinedButton(
                            key: Key('homi-invite-decline-${invite.id}'),
                            onPressed: _busy != null
                                ? null
                                : () => unawaited(_answer(invite, false)),
                            child: const Text('Decline'),
                          ),
                          const SizedBox(width: 8),
                          FilledButton(
                            key: Key('homi-invite-accept-${invite.id}'),
                            onPressed: _busy != null
                                ? null
                                : () => unawaited(_answer(invite, true)),
                            child: Text(
                              _busy == invite.id ? 'Joining…' : 'Accept',
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
