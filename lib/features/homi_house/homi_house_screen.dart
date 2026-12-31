import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:homizi/core/format/inr.dart';
import 'package:homizi/core/routing/route_paths.dart';
import 'package:homizi/core/theme/homizi_colors.dart';
import 'package:homizi/core/widgets/homizi_back.dart';
import 'package:homizi/core/widgets/listing_widgets.dart';
import 'package:homizi/features/homi_house/homi_house_extras.dart';
import 'package:homizi/features/homi_house/homi_house_models.dart';
import 'package:homizi/features/homi_house/homi_house_plan.dart';
import 'package:homizi/features/homi_house/homi_house_repository.dart';
import 'package:homizi/features/homi_house/homi_house_routes.dart';
import 'package:homizi/features/session/session_controller.dart';
import 'package:homizi/ui/design/hz.dart';
import 'package:homizi/ui/design/hz_audit_flatmate.dart';
import 'package:homizi/ui/design/hz_batch7.dart';
import 'package:homizi/ui/design/hz_social.dart';
import 'package:homizi/ui/kit/homizi_sheet.dart';
import 'package:homizi/ui/kit/homizi_skeleton.dart';

/// One Homi House: the plan with a pin on every bed, the code for members,
/// and bed changes for the person who made it. With no [houseId] it shows
/// the signed-in person's own house, or the create / join page.
class HomiHouseScreen extends ConsumerStatefulWidget {
  const HomiHouseScreen({this.houseId, super.key});

  final String? houseId;

  @override
  ConsumerState<HomiHouseScreen> createState() => _HomiHouseScreenState();
}

class _HomiHouseScreenState extends ConsumerState<HomiHouseScreen> {
  HomiHouse? _fresh;
  var _editing = false;
  var _busy = false;

  AsyncValue<HomiHouse?> get _house => widget.houseId == null
      ? ref.watch(myHomiHouseProvider)
      : ref.watch(homiHouseProvider(widget.houseId!));

  void _say(String text) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(text)));
  }

  Future<void> _run(Future<HomiHouse?> Function() call, {String? done}) async {
    if (_busy) {
      return;
    }
    setState(() => _busy = true);
    try {
      final house = await call();
      if (!mounted) {
        return;
      }
      setState(() => _fresh = house ?? _fresh);
      ref.invalidate(myHomiHouseProvider);
      if (done != null) {
        _say(done);
      }
    } on HomiHouseFailure catch (error) {
      _say(error.message);
    } finally {
      if (mounted) {
        setState(() => _busy = false);
      }
    }
  }

  Future<void> _onBed(HomiHouse house, HomiBed bed) async {
    final me = ref.read(sessionProvider).userId;
    final member = house.isMember(me) || house.joinCode != null;
    final owner = house.isOwner(me);
    final who = bed.occupant;
    final repo = ref.read(homiHouseRepositoryProvider);
    final action = await showHomiziSheet<String>(
      context: context,
      builder: (sheet) => _BedSheet(
        house: house,
        bed: bed,
        mine: who != null && who.userId == me,
        canTake: member && who == null && house.bedOf(me) == null,
        canRemove: owner && _editing && who == null,
        canInvite: member && who == null,
        invite: who == null ? house.inviteFor(bed.id) : null,
      ),
    );
    if (!mounted || action == null) {
      return;
    }
    switch (action) {
      case 'profile':
        if (who != null) {
          unawaited(context.push('/roommate/person/${who.userId}'));
        }
      case 'take':
        await _run(() => repo.takeBed(bed.id), done: 'This is your bed now.');
      case 'leave_bed':
        await _run(() => repo.leaveBed(house.id), done: 'You left the bed.');
      case 'remove':
        await _run(() => repo.removeBed(bed.id), done: 'Bed removed.');
      case 'ask':
        unawaited(context.push('/roommate/person/${house.ownerUserId}'));
      case 'invite':
        final person = await showHomiziSheet<HomiPerson>(
          context: context,
          isScrollControlled: true,
          builder: (_) => const HomiInviteSearchSheet(),
        );
        if (person != null && mounted) {
          await _run(
            () => repo.invite(bed.id, person.userId),
            done:
                'Invite sent to ${person.name}. Their face shows here once they accept.',
          );
        }
      case 'cancel_invite':
        final invite = house.inviteFor(bed.id);
        if (invite != null) {
          await _run(
            () => repo.cancelInvite(invite.id),
            done: 'Invite taken back.',
          );
        }
    }
  }

  Future<void> _leave(HomiHouse house, bool owner) async {
    final yes = await showDialog<bool>(
      context: context,
      builder: (dialog) => AlertDialog(
        title: Text(
          owner ? 'Delete this Homi House?' : 'Leave this Homi House?',
        ),
        content: Text(
          owner
              ? 'You made this house. Leaving deletes it for everyone in it.'
              : 'Your bed opens up for someone new.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialog).pop(false),
            child: const Text('Stay'),
          ),
          TextButton(
            key: const Key('homi-leave-confirm'),
            onPressed: () => Navigator.of(dialog).pop(true),
            child: Text(owner ? 'Delete' : 'Leave'),
          ),
        ],
      ),
    );
    if (yes != true || !mounted) {
      return;
    }
    try {
      await ref.read(homiHouseRepositoryProvider).leave(house.id);
      ref.invalidate(myHomiHouseProvider);
      if (mounted) {
        context.go(HomiHouseRoutes.left);
      }
    } on HomiHouseFailure catch (error) {
      _say(error.message);
    }
  }

  @override
  Widget build(BuildContext context) {
    final async = _house;
    final house = _fresh ?? async.asData?.value;
    return Scaffold(
      key: const Key('homi-house-screen'),
      backgroundColor: Colors.white,
      body: SafeArea(
        bottom: false,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            FmTitleBar(
              plain: 'Homi',
              italic: 'House',
              onBack: () => HomiziBackButton.leave(context),
            ),
            Expanded(child: _content(async, house)),
          ],
        ),
      ),
    );
  }

  Widget _content(AsyncValue<HomiHouse?> async, HomiHouse? house) {
    return async.isLoading && house == null
        ? const StatsSkeleton()
        : async.hasError && house == null
        ? _Message(
            title: 'The house did not load',
            text: async.error is HomiHouseFailure
                ? (async.error! as HomiHouseFailure).message
                : 'Check your connection and try again.',
          )
        : house == null
        ? (widget.houseId == null
              ? const HomiHouseStart()
              : const _Message(
                  title: 'This house is not shown',
                  text: 'The person who made it may have hidden it.',
                ))
        : _body(house);
  }

  Widget _body(HomiHouse house) {
    final me = ref.watch(sessionProvider).userId;
    final owner = house.isOwner(me);
    final member = house.isMember(me) || house.joinCode != null;
    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 4, 20, 110),
      children: [
        Text(house.name, style: Hz.display.copyWith(fontSize: 24)),
        const SizedBox(height: 4),
        Text(
          [
            house.layoutLabel,
            if (house.locality != null) house.locality!,
            house.city,
          ].join(' · '),
          style: const TextStyle(color: Hz.muted),
        ),
        const SizedBox(height: 12),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            _Tag(
              icon: Icons.bed_outlined,
              text: house.bedsOpen == 0
                  ? 'All ${house.bedsTotal} beds taken'
                  : '${house.bedsOpen} of ${house.bedsTotal} beds open',
              strong: house.bedsOpen > 0,
            ),
            if (house.rentPerBedInr != null)
              _Tag(
                icon: Icons.currency_rupee,
                text: '${formatInr(house.rentPerBedInr!)} a bed',
              ),
            _Tag(
              icon: Icons.groups_outlined,
              text: '${house.occupants.length} living here',
            ),
          ],
        ),
        const SizedBox(height: 8),
        DecoratedBox(
          decoration: Hz.card(),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(8, 16, 8, 8),
            child: Column(
              children: [
                HomiHousePlan(
                  key: const Key('homi-house-plan'),
                  house: house,
                  editing: _editing,
                  highlightUserId: me,
                  onBed: (bed) => unawaited(_onBed(house, bed)),
                  onAddBed: (room) => unawaited(
                    _run(
                      () =>
                          ref.read(homiHouseRepositoryProvider).addBed(room.id),
                      done: 'Bed added to ${room.label}.',
                    ),
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  member
                      ? 'Tap a face to see who sleeps there. Tap an open bed to take it.'
                      : 'Faces are the people living here. Orange pins are open beds.',
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    fontSize: 12,
                    color: HomiziColors.muted,
                  ),
                ),
                const SizedBox(height: 6),
              ],
            ),
          ),
        ),
        if (owner) ...[
          const SizedBox(height: 10),
          HzOutlineButton(
            buttonKey: const Key('homi-edit-beds'),
            icon: _editing ? Icons.check_rounded : Icons.bed_outlined,
            label: _editing ? 'Done' : 'Add or remove beds',
            onPressed: () => setState(() => _editing = !_editing),
          ),
        ],
        if (house.joinCode != null) ...[
          const SizedBox(height: 16),
          _CodeCard(code: house.joinCode!),
        ],
        const SizedBox(height: 16),
        _People(house: house, me: me),
        HomiRentRulesCard(
          house: house,
          owner: owner,
          onSave: (day, remind, rules) => _run(
            () => ref
                .read(homiHouseRepositoryProvider)
                .setDetails(
                  house.id,
                  rentDueDay: day,
                  remind: remind,
                  rules: rules,
                ),
            done: 'Rent and rules saved.',
          ),
        ),
        if (member && house.joinCode != null)
          HomiHouseChatCard(houseId: house.id, me: me),
        if (owner) ...[
          const SizedBox(height: 12),
          DecoratedBox(
            decoration: Hz.card(),
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Row(
                children: [
                  const HzArt('glass_flatmates'),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'Show to people looking for a room',
                          style: TextStyle(
                            fontSize: 14.5,
                            fontWeight: FontWeight.w700,
                            color: Hz.ink,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          house.listed
                              ? 'People in your city who fit your flatmate preferences see the plan, the faces and the open beds. Never the code.'
                              : 'Hidden for now. Turn on to show your open beds to people in your city. They never see the code.',
                          style: const TextStyle(
                            fontSize: 12.5,
                            color: Hz.muted,
                            height: 1.4,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 10),
                  HzSwitch(
                    key: const Key('homi-listed'),
                    value: house.listed,
                    onChanged: _busy
                        ? null
                        : (on) => unawaited(
                            _run(
                              () => ref
                                  .read(homiHouseRepositoryProvider)
                                  .setListed(house.id, on),
                            ),
                          ),
                  ),
                ],
              ),
            ),
          ),
        ],
        if (!member && house.bedsOpen > 0) ...[
          const SizedBox(height: 16),
          HzCta(
            buttonKey: const Key('homi-ask'),
            label: 'Ask for an open bed',
            onPressed: () => unawaited(
              context.push('/roommate/person/${house.ownerUserId}'),
            ),
          ),
        ],
        if (member) ...[
          const SizedBox(height: 20),
          TextButton(
            key: const Key('homi-leave'),
            onPressed: () => unawaited(_leave(house, owner)),
            child: Text(
              owner ? 'Delete this Homi House' : 'Leave this Homi House',
              style: const TextStyle(color: HomiziColors.error),
            ),
          ),
        ],
      ],
    );
  }
}

/// Create or join, for a person with no house yet: the canvas start page.
class HomiHouseStart extends StatelessWidget {
  const HomiHouseStart({super.key});

  @override
  Widget build(BuildContext context) {
    return ListView(
      key: const Key('homi-house-start'),
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 110),
      children: [
        Container(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 16),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(24),
            border: Border.all(color: const Color(0xFFF5DDD0)),
            gradient: const LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [Color(0xFFFFF1EB), Colors.white],
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Center(child: FmArt('bhk_3', size: 200, height: 170)),
              const SizedBox(height: 8),
              const Text(
                'YOUR VIRTUAL HOMI HOUSE',
                style: TextStyle(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 0.9,
                  color: Hz.accent,
                ),
              ),
              const SizedBox(height: 4),
              Text.rich(
                TextSpan(
                  children: [
                    const TextSpan(text: 'Put your flat on HOMIZI '),
                    TextSpan(
                      text: 'as a living plan',
                      style: Hz.serif.copyWith(fontSize: 24),
                    ),
                  ],
                ),
                style: Hz.display.copyWith(fontSize: 23, height: 1.2),
              ),
              const SizedBox(height: 8),
              const Text(
                'Everyone who lives there gets a pin on their bed, so a new flatmate sees exactly where they would stay, and with whom.',
                style: TextStyle(color: Hz.muted, fontSize: 14, height: 1.45),
              ),
              const SizedBox(height: 14),
              const Row(
                children: [
                  Expanded(
                    child: _StartStep(
                      index: 1,
                      art: 'step_rules',
                      label: 'Draw the rooms',
                    ),
                  ),
                  SizedBox(width: 8),
                  Expanded(
                    child: _StartStep(
                      index: 2,
                      art: 'home_room',
                      label: 'Pin your beds',
                    ),
                  ),
                  SizedBox(width: 8),
                  Expanded(
                    child: _StartStep(
                      index: 3,
                      art: 'role_flatmate',
                      label: 'Share the code',
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 18),
        _StartChoice(
          choiceKey: const Key('homi-create'),
          art: 'home_flat',
          title: 'I have a flat: create my house',
          line: 'Make the plan and get a code for your flatmates',
          onTap: () => context.push(HomiHouseRoutes.create),
        ),
        const SizedBox(height: 12),
        _StartChoice(
          choiceKey: const Key('homi-join'),
          art: 'who_friends',
          title: 'I have a code: join a house',
          line: 'Ask a flatmate for the 6-letter house code',
          onTap: () => context.push(HomiHouseRoutes.join),
        ),
        const SizedBox(height: 14),
        Container(
          padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
          decoration: BoxDecoration(
            color: const Color(0xFFF5F1EC),
            borderRadius: BorderRadius.circular(16),
          ),
          child: const Row(
            children: [
              Icon(Icons.lock_outline_rounded, size: 15, color: Hz.muted),
              SizedBox(width: 10),
              Expanded(
                child: Text(
                  'People looking for a room see the plan, the faces and the open beds. Never the code.',
                  style: TextStyle(fontSize: 12.5, color: Hz.muted),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 18),
        FmCta(
          buttonKey: const Key('homi-find-flatmate'),
          sub: "I don't have a home",
          label: 'Find flatmate directly',
          onPressed: () => context.go(RoutePaths.roommate),
        ),
      ],
    );
  }
}

class _StartStep extends StatelessWidget {
  const _StartStep({
    required this.index,
    required this.art,
    required this.label,
  });

  final int index;
  final String art;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(6, 8, 6, 10),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: const Color(0xFFF0E6DE)),
      ),
      child: Column(
        children: [
          Stack(
            clipBehavior: Clip.none,
            children: [
              FmArt(art, size: 44, height: 36),
              Positioned(
                left: -14,
                top: -2,
                child: Container(
                  width: 18,
                  height: 18,
                  alignment: Alignment.center,
                  decoration: const BoxDecoration(
                    color: Color(0xFFFFE3D6),
                    shape: BoxShape.circle,
                  ),
                  child: Text(
                    '$index',
                    style: const TextStyle(
                      fontSize: 10.5,
                      fontWeight: FontWeight.w800,
                      color: Hz.accent,
                    ),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            label,
            textAlign: TextAlign.center,
            maxLines: 2,
            style: const TextStyle(
              fontSize: 11.5,
              fontWeight: FontWeight.w700,
              color: Hz.ink,
            ),
          ),
        ],
      ),
    );
  }
}

class _StartChoice extends StatelessWidget {
  const _StartChoice({
    required this.choiceKey,
    required this.art,
    required this.title,
    required this.line,
    required this.onTap,
  });

  final Key choiceKey;
  final String art;
  final String title;
  final String line;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: Hz.card(),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          key: choiceKey,
          borderRadius: BorderRadius.circular(20),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(12, 16, 12, 16),
            child: Row(
              children: [
                FmArt(art, size: 72, height: 64),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(title, style: Hz.display.copyWith(fontSize: 16)),
                      const SizedBox(height: 3),
                      Text(
                        line,
                        style: const TextStyle(
                          fontSize: 13,
                          color: Hz.muted,
                          height: 1.35,
                        ),
                      ),
                    ],
                  ),
                ),
                const Icon(Icons.chevron_right_rounded, color: Hz.muted),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _BedSheet extends StatelessWidget {
  const _BedSheet({
    required this.house,
    required this.bed,
    required this.mine,
    required this.canTake,
    required this.canRemove,
    this.canInvite = false,
    this.invite,
  });

  final HomiHouse house;
  final HomiBed bed;
  final bool mine;
  final bool canTake;
  final bool canRemove;
  final bool canInvite;
  final HomiInvite? invite;

  @override
  Widget build(BuildContext context) {
    final who = bed.occupant;
    final room = house.rooms.firstWhere(
      (r) => r.beds.any((b) => b.id == bed.id),
      orElse: () => house.rooms.first,
    );
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 20),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              if (who != null)
                PersonPhoto(
                  name: who.name,
                  photoRef: who.avatarPath,
                  diameter: 56,
                )
              else
                const CircleAvatar(
                  radius: 28,
                  backgroundColor: HomiziColors.accentWash,
                  child: Icon(Icons.bed_outlined, color: HomiziColors.primary),
                ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      who == null
                          ? (invite != null
                                ? '${invite!.name} is invited'
                                : 'Open bed')
                          : (mine ? 'Your bed' : who.name),
                      style: const TextStyle(
                        fontFamily: 'PlusJakartaSans',
                        fontSize: 18,
                        fontWeight: FontWeight.w800,
                        color: HomiziColors.ink,
                      ),
                    ),
                    Text(
                      '${room.label}, bed ${bed.position}',
                      style: const TextStyle(color: HomiziColors.muted),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          if (who != null && !mine)
            HzMainButton(
              buttonKey: const Key('homi-bed-profile'),
              label: 'View ${who.firstName}\'s profile',
              onPressed: () => Navigator.of(context).pop('profile'),
            ),
          if (mine)
            HzOutlineButton(
              buttonKey: const Key('homi-bed-leave'),
              label: 'Leave this bed',
              onPressed: () => Navigator.of(context).pop('leave_bed'),
            ),
          if (canInvite && invite == null) ...[
            HzMainButton(
              buttonKey: const Key('homi-bed-invite'),
              label: 'Add a roommate to this bed',
              onPressed: () => Navigator.of(context).pop('invite'),
            ),
            const SizedBox(height: 8),
          ],
          if (canInvite && invite != null) ...[
            HzOutlineButton(
              buttonKey: const Key('homi-bed-cancel-invite'),
              label: 'Take back ${invite!.firstName}\'s invite',
              onPressed: () => Navigator.of(context).pop('cancel_invite'),
            ),
            const SizedBox(height: 8),
          ],
          if (canTake)
            HzOutlineButton(
              buttonKey: const Key('homi-bed-take'),
              label: 'This is my bed',
              onPressed: () => Navigator.of(context).pop('take'),
            ),
          if (who == null && !canTake && !canRemove && !canInvite)
            HzMainButton(
              buttonKey: const Key('homi-bed-ask'),
              label: 'Ask for this bed',
              onPressed: () => Navigator.of(context).pop('ask'),
            ),
          if (canRemove) ...[
            const SizedBox(height: 8),
            HzOutlineButton(
              buttonKey: const Key('homi-bed-remove'),
              label: 'Remove this bed',
              onPressed: () => Navigator.of(context).pop('remove'),
            ),
          ],
        ],
      ),
    );
  }
}

class _CodeCard extends StatelessWidget {
  const _CodeCard({required this.code});

  final String code;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      key: const Key('homi-code-card'),
      decoration: Hz.card(),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'House code',
                    style: TextStyle(color: HomiziColors.muted, fontSize: 12),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    code,
                    key: const Key('homi-code'),
                    style: const TextStyle(
                      fontFamily: 'PlusJakartaSans',
                      fontSize: 26,
                      letterSpacing: 4,
                      fontWeight: FontWeight.w800,
                      color: HomiziColors.ink,
                    ),
                  ),
                  const Text(
                    'Share it only with people who live in this flat.',
                    style: TextStyle(color: HomiziColors.muted, fontSize: 12),
                  ),
                ],
              ),
            ),
            IconButton.filledTonal(
              key: const Key('homi-code-copy'),
              tooltip: 'Copy code',
              onPressed: () {
                unawaited(Clipboard.setData(ClipboardData(text: code)));
                ScaffoldMessenger.of(
                  context,
                ).showSnackBar(const SnackBar(content: Text('Code copied.')));
              },
              icon: const Icon(Icons.copy),
            ),
          ],
        ),
      ),
    );
  }
}

class _People extends StatelessWidget {
  const _People({required this.house, required this.me});

  final HomiHouse house;
  final String? me;

  @override
  Widget build(BuildContext context) {
    final people = house.occupants;
    if (people.isEmpty) {
      return const SizedBox.shrink();
    }
    return DecoratedBox(
      decoration: Hz.card(),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(14, 14, 14, 6),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Living here',
              style: TextStyle(
                fontFamily: 'PlusJakartaSans',
                fontWeight: FontWeight.w800,
                color: HomiziColors.ink,
              ),
            ),
            for (final room in house.rooms)
              for (final bed in room.beds)
                if (bed.occupant != null)
                  ListTile(
                    key: Key('homi-person-${bed.occupant!.userId}'),
                    contentPadding: EdgeInsets.zero,
                    leading: PersonPhoto(
                      name: bed.occupant!.name,
                      photoRef: bed.occupant!.avatarPath,
                      diameter: 40,
                    ),
                    title: Text(
                      bed.occupant!.userId == me ? 'You' : bed.occupant!.name,
                    ),
                    subtitle: Text('${room.label}, bed ${bed.position}'),
                    trailing: bed.occupant!.userId == me
                        ? null
                        : const Icon(Icons.chevron_right),
                    onTap: bed.occupant!.userId == me
                        ? null
                        : () => context.push(
                            '/roommate/person/${bed.occupant!.userId}',
                          ),
                  ),
          ],
        ),
      ),
    );
  }
}

class _Tag extends StatelessWidget {
  const _Tag({required this.icon, required this.text, this.strong = false});

  final IconData icon;
  final String text;
  final bool strong;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        color: strong ? HomiziColors.accentWash : HomiziColors.white,
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: HomiziColors.hairline),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              icon,
              size: 15,
              color: strong ? HomiziColors.primary : HomiziColors.ink,
            ),
            const SizedBox(width: 5),
            Text(
              text,
              style: const TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.w700,
                color: HomiziColors.ink,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Message extends StatelessWidget {
  const _Message({required this.title, required this.text});

  final String title;
  final String text;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              title,
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontFamily: 'PlusJakartaSans',
                fontSize: 20,
                fontWeight: FontWeight.w800,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              text,
              textAlign: TextAlign.center,
              style: const TextStyle(color: HomiziColors.muted),
            ),
          ],
        ),
      ),
    );
  }
}

/// Above the invite search: who it finds.
const homiInviteSearchHint =
    'Search people you or a flatmate matched, liked or chatted with. They get an invite and show on this bed once they accept. Anyone else can join with the house code.';

/// When the invite search finds nobody.
const homiInviteSearchEmpty =
    'Nobody by that name among people you or a flatmate matched, liked or chatted with. Share the house code so anyone else can join.';

/// Search HOMIZI people by name and pick one to invite for a bed.
class HomiInviteSearchSheet extends ConsumerStatefulWidget {
  const HomiInviteSearchSheet({super.key});

  @override
  ConsumerState<HomiInviteSearchSheet> createState() =>
      _HomiInviteSearchSheetState();
}

class _HomiInviteSearchSheetState extends ConsumerState<HomiInviteSearchSheet> {
  final _query = TextEditingController();
  Timer? _wait;
  var _results = <HomiPerson>[];
  var _busy = false;
  String? _error;

  @override
  void dispose() {
    _wait?.cancel();
    _query.dispose();
    super.dispose();
  }

  void _changed(String text) {
    _wait?.cancel();
    _wait = Timer(
      const Duration(milliseconds: 350),
      () => unawaited(_search(text)),
    );
  }

  Future<void> _search(String text) async {
    if (text.trim().length < 2) {
      setState(() {
        _results = [];
        _error = null;
      });
      return;
    }
    setState(() => _busy = true);
    try {
      final found = await ref
          .read(homiHouseRepositoryProvider)
          .searchPeople(text);
      if (mounted && _query.text == text) {
        setState(() {
          _results = found;
          _busy = false;
          _error = found.isEmpty ? homiInviteSearchEmpty : null;
        });
      }
    } on HomiHouseFailure catch (error) {
      if (mounted) {
        setState(() {
          _busy = false;
          _error = error.message;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.fromLTRB(
        20,
        8,
        20,
        16 + MediaQuery.viewInsetsOf(context).bottom,
      ),
      child: SizedBox(
        height: MediaQuery.sizeOf(context).height * 0.6,
        child: Column(
          key: const Key('homi-invite-sheet'),
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Text(
              'Add a roommate',
              style: TextStyle(
                fontFamily: 'PlusJakartaSans',
                fontSize: 20,
                fontWeight: FontWeight.w800,
                color: HomiziColors.ink,
              ),
            ),
            const Text(
              homiInviteSearchHint,
              key: Key('homi-invite-hint'),
              style: TextStyle(color: HomiziColors.muted, fontSize: 12.5),
            ),
            const SizedBox(height: 12),
            TextField(
              key: const Key('homi-invite-search'),
              controller: _query,
              autofocus: true,
              textCapitalization: TextCapitalization.words,
              onChanged: _changed,
              decoration: InputDecoration(
                hintText: 'Name on HOMIZI',
                prefixIcon: const Icon(Icons.search),
                suffixIcon: _busy
                    ? const Padding(
                        padding: EdgeInsets.all(12),
                        child: SizedBox(
                          width: 16,
                          height: 16,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        ),
                      )
                    : null,
              ),
            ),
            const SizedBox(height: 8),
            if (_error != null)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 8),
                child: Text(
                  _error!,
                  style: const TextStyle(color: HomiziColors.muted),
                ),
              ),
            Expanded(
              child: ListView(
                children: [
                  for (final person in _results)
                    ListTile(
                      key: Key('homi-invite-person-${person.userId}'),
                      contentPadding: EdgeInsets.zero,
                      leading: PersonPhoto(
                        name: person.name,
                        photoRef: person.avatarPath,
                        diameter: 42,
                      ),
                      title: Text(person.name),
                      subtitle: person.city == null ? null : Text(person.city!),
                      trailing: FilledButton(
                        onPressed: () => Navigator.of(context).pop(person),
                        child: const Text('Invite'),
                      ),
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
