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
import 'package:homizi/ui/kit/homizi_loader.dart';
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
    final me = ref.watch(sessionProvider).userId;
    final member =
        house != null && (house.isMember(me) || house.joinCode != null);
    final place = house == null
        ? ''
        : [
            if (house.locality != null) house.locality!,
            house.city,
          ].where((part) => part.trim().isNotEmpty).join(', ');
    final Widget title;
    if (house != null && _editing) {
      title = FmTitleBar(
        plain: 'Edit your',
        italic: 'HOMI',
        after: 'house',
        subtitle: 'Tap or hold a face to move or change a bed',
        onBack: () => setState(() => _editing = false),
      );
    } else if (house != null) {
      title = FmTitleBar(
        plain: member ? 'Our HOMI' : house.name,
        italic: member ? 'house' : '',
        subtitle: member ? (place.isEmpty ? '' : '· $place') : place,
        onBack: () => HomiziBackButton.leave(context),
        trailing: member && house.joinCode != null
            ? HzIconButton(
                buttonKey: const Key('homi-share'),
                icon: Icons.ios_share_rounded,
                label: 'Share the house',
                onPressed: () => unawaited(_shareCode(house.joinCode!)),
              )
            : null,
      );
    } else {
      title = FmTitleBar(
        plain: 'Homi',
        italic: 'House',
        onBack: () => HomiziBackButton.leave(context),
      );
    }
    return PopScope(
      canPop: !_editing,
      onPopInvokedWithResult: (didPop, result) {
        if (!didPop && _editing) {
          setState(() => _editing = false);
        }
      },
      child: Scaffold(
        key: const Key('homi-house-screen'),
        backgroundColor: Colors.white,
        body: SafeArea(
          bottom: false,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              title,
              Expanded(child: _content(async, house)),
              if (house != null) ?_bottom(house, member),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _shareCode(String code) async {
    await Clipboard.setData(ClipboardData(text: code));
    if (mounted) {
      _say('House code $code copied. Share it with the people you live with.');
    }
  }

  /// "Invite flatmate | House chat" for members, "Cancel | Save plan" while
  /// editing, and "Ask for an open bed" for everyone else.
  Widget? _bottom(HomiHouse house, bool member) {
    final Widget child;
    if (_editing) {
      child = Row(
        children: [
          Expanded(
            child: FmSecondary(
              buttonKey: const Key('homi-edit-cancel'),
              label: 'Cancel',
              onPressed: () => setState(() => _editing = false),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: FmCta(
              buttonKey: const Key('homi-edit-save'),
              label: 'Save plan',
              onPressed: () {
                setState(() => _editing = false);
                _say('Plan saved.');
              },
            ),
          ),
        ],
      );
    } else if (member) {
      child = Row(
        children: [
          Expanded(
            child: FmSecondary(
              buttonKey: const Key('homi-invite'),
              label: 'Invite flatmate',
              onPressed: house.joinCode == null
                  ? null
                  : () => unawaited(_shareCode(house.joinCode!)),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: FmCta(
              buttonKey: const Key('homi-chat'),
              label: 'House chat',
              onPressed: () =>
                  unawaited(context.push(HomiHouseRoutes.chat(house.id))),
            ),
          ),
        ],
      );
    } else if (house.bedsOpen > 0) {
      child = FmCta(
        buttonKey: const Key('homi-ask'),
        label: 'Ask for an open bed',
        onPressed: () =>
            unawaited(context.push('/roommate/person/${house.ownerUserId}')),
      );
    } else {
      return null;
    }
    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 10, 20, 16),
        child: child,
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
        : _editing
        ? _editBody(house)
        : _body(house);
  }

  /// Canvas OpenHouse: the plan card, who sleeps where and the bills.
  Widget _body(HomiHouse house) {
    final me = ref.watch(sessionProvider).userId;
    final owner = house.isOwner(me);
    final member = house.isMember(me) || house.joinCode != null;
    final bedrooms = house.rooms.where((r) => r.kind == 'bedroom').length;
    final baths = house.rooms.where((r) => r.kind == 'bathroom').length;
    final hasHall = house.rooms.any((r) => r.kind == 'hall');
    final hasKitchen = house.rooms.any((r) => r.kind == 'kitchen');
    final roomsLine = [
      if (bedrooms > 0) '$bedrooms ${bedrooms == 1 ? 'bedroom' : 'bedrooms'}',
      if (hasHall) 'hall',
      if (hasKitchen) 'kitchen',
      if (baths > 0) '$baths ${baths == 1 ? 'bath' : 'baths'}',
    ].join(' · ');
    final filled = house.bedsTotal - house.bedsOpen;
    final art = switch (house.layout) {
      '1rk' => 'bhk_1rk',
      '1bhk' => 'bhk_1',
      '2bhk' => 'bhk_2',
      '4bhk' => 'bhk_4',
      _ => 'bhk_3',
    };
    final beds = <(HomiRoom, HomiBed)>[
      for (final room in house.rooms)
        for (final bed in room.beds) (room, bed),
    ];
    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 14, 20, 24),
      children: [
        Container(
          key: const Key('homi-house-plan'),
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(22),
            border: Border.all(color: const Color(0xFFF1E3D8)),
            gradient: const LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [Color(0xFFFFF4EE), Colors.white],
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Align(
                alignment: Alignment.centerLeft,
                child: Container(
                  height: 26,
                  padding: const EdgeInsets.fromLTRB(6, 0, 10, 0),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(99),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Container(
                        width: 12,
                        height: 12,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: const Color(0xFF22A55B),
                          border: Border.all(
                            color: const Color(0xFFCDEBD8),
                            width: 2.5,
                          ),
                        ),
                      ),
                      const SizedBox(width: 6),
                      Text(
                        '$filled of ${house.bedsTotal} beds filled',
                        key: const Key('homi-filled'),
                        style: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          color: Hz.ink,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              Center(child: FmArt(art, size: 260, height: 190)),
              const Divider(height: 24, color: Color(0xFFF0E6DE)),
              Row(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Your ${house.layoutLabel}',
                          style: Hz.display.copyWith(fontSize: 16),
                        ),
                        if (roomsLine.isNotEmpty)
                          Text(
                            roomsLine,
                            style: const TextStyle(
                              fontSize: 12.5,
                              color: Hz.muted,
                            ),
                          ),
                      ],
                    ),
                  ),
                  if (house.rentPerBedInr != null)
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        Text(
                          formatInr(house.rentPerBedInr!),
                          style: Hz.display.copyWith(fontSize: 16),
                        ),
                        const Text(
                          'a bed, each month',
                          style: TextStyle(fontSize: 12, color: Hz.muted),
                        ),
                      ],
                    ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 20),
        Row(
          children: [
            Expanded(
              child: Text(
                'Who sleeps where',
                style: Hz.display.copyWith(fontSize: 17),
              ),
            ),
            if (owner)
              GestureDetector(
                key: const Key('homi-edit-beds'),
                onTap: () => setState(() => _editing = true),
                child: const Text(
                  'Edit plan',
                  style: TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w700,
                    color: Hz.accent,
                  ),
                ),
              ),
          ],
        ),
        const SizedBox(height: 10),
        GridView.count(
          key: const Key('homi-beds'),
          crossAxisCount: 3,
          shrinkWrap: true,
          padding: EdgeInsets.zero,
          physics: const NeverScrollableScrollPhysics(),
          mainAxisSpacing: 10,
          crossAxisSpacing: 10,
          childAspectRatio: 0.82,
          children: [
            for (final (room, bed) in beds)
              _BedCard(
                key: Key('homi-bed-${bed.id}'),
                room: room,
                bed: bed,
                me: me,
                onTap: () => unawaited(_onBed(house, bed)),
              ),
          ],
        ),
        if (member) ...[
          const SizedBox(height: 16),
          _SplitCard(
            onTap: () => unawaited(context.push(RoutePaths.rentSplit)),
          ),
          const SizedBox(height: 18),
          Center(
            child: TextButton(
              key: const Key('homi-leave'),
              onPressed: () => unawaited(_leave(house, owner)),
              child: Text(
                owner ? 'Delete this Homi House' : 'Leave this Homi House',
                style: const TextStyle(color: HomiziColors.error),
              ),
            ),
          ),
        ],
      ],
    );
  }

  /// Canvas HouseEdit: the plan with every bed, then rent and rules.
  Widget _editBody(HomiHouse house) {
    final me = ref.watch(sessionProvider).userId;
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 24),
      children: [
        Container(
          padding: const EdgeInsets.fromLTRB(8, 14, 8, 10),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(24),
            gradient: const LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [Color(0xFFFFF1EB), Color(0xFFF8E7DC)],
            ),
          ),
          child: Column(
            children: [
              HomiHousePlan(
                key: const Key('homi-edit-plan'),
                house: house,
                editing: true,
                highlightUserId: me,
                onBed: (bed) => unawaited(_onBed(house, bed)),
                onAddBed: (room) => unawaited(
                  _run(
                    () => ref.read(homiHouseRepositoryProvider).addBed(room.id),
                    done: 'Bed added to ${room.label}.',
                  ),
                ),
              ),
              const SizedBox(height: 8),
              Text(
                'Your ${house.layoutLabel}${house.locality == null ? '' : ' in ${house.locality}'}',
                style: Hz.display.copyWith(fontSize: 14.5),
              ),
            ],
          ),
        ),
        const SizedBox(height: 10),
        const Text(
          'Only bedrooms take beds. Flatmates see the open beds as orange pins.',
          textAlign: TextAlign.center,
          style: TextStyle(fontSize: 12.5, color: Hz.muted, height: 1.4),
        ),
        HomiRentRulesCard(
          house: house,
          owner: true,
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
        const SizedBox(height: 12),
        DecoratedBox(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: const Color(0xFFF1E3D8)),
            color: const Color(0xFFFFF8F4),
          ),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
            child: Row(
              children: [
                const Expanded(
                  child: Text(
                    'Show open beds to people looking for a room',
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w700,
                      color: Hz.ink,
                    ),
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
    );
  }
}

/// One bed in "Who sleeps where": a face, or an orange + for an open bed.
class _BedCard extends StatelessWidget {
  const _BedCard({
    required this.room,
    required this.bed,
    required this.me,
    required this.onTap,
    super.key,
  });

  final HomiRoom room;
  final HomiBed bed;
  final String? me;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final who = bed.occupant;
    final mine = who != null && who.userId == me;
    final name = who == null
        ? 'Open bed'
        : mine
        ? 'You'
        : who.firstName;
    final parts = (who?.name ?? '').trim().split(RegExp(r'\s+'));
    final initials = parts
        .where((p) => p.isNotEmpty)
        .take(2)
        .map((p) => p[0].toUpperCase())
        .join();
    final label = room.beds.length > 1
        ? '${room.label} · Bed ${bed.position}'
        : room.label;
    return Semantics(
      button: true,
      label: '$name, $label',
      excludeSemantics: true,
      child: GestureDetector(
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.fromLTRB(6, 12, 6, 10),
          decoration: BoxDecoration(
            color: mine ? const Color(0xFFFFF6F1) : Colors.white,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(
              color: mine ? const Color(0xFFF2B79F) : const Color(0xFFEEE8E2),
            ),
          ),
          child: Column(
            children: [
              Container(
                width: 48,
                height: 48,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: who == null
                      ? Hz.accent
                      : mine
                      ? const Color(0xFFFFE3D6)
                      : const Color(0xFFE8EEF9),
                ),
                child: who == null
                    ? const Icon(Icons.add_rounded, color: Colors.white)
                    : Text(
                        mine ? 'You' : initials,
                        style: Hz.display.copyWith(
                          fontSize: 14,
                          color: mine
                              ? const Color(0xFFB3330F)
                              : const Color(0xFF24408E),
                        ),
                      ),
              ),
              const SizedBox(height: 8),
              Text(
                name,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: Hz.display.copyWith(
                  fontSize: 13.5,
                  fontWeight: FontWeight.w700,
                  color: who == null ? Hz.accent : Hz.ink,
                ),
              ),
              Text(
                label,
                maxLines: 2,
                textAlign: TextAlign.center,
                style: const TextStyle(fontSize: 11, color: Hz.muted),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// "Split rent and bills": opens the split tool.
class _SplitCard extends StatelessWidget {
  const _SplitCard({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      key: const Key('homi-split'),
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
        decoration: BoxDecoration(
          color: const Color(0xFFFFF8F4),
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: const Color(0xFFF1E3D8)),
        ),
        child: const Row(
          children: [
            FmArt('paid_both', size: 52, height: 44),
            SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Split rent and bills',
                    style: TextStyle(
                      fontSize: 14.5,
                      fontWeight: FontWeight.w700,
                      color: Hz.ink,
                    ),
                  ),
                  Text(
                    'By room size and bathroom, bills shared equally',
                    style: TextStyle(fontSize: 12.5, color: Hz.muted),
                  ),
                ],
              ),
            ),
            Icon(Icons.chevron_right_rounded, color: Hz.muted),
          ],
        ),
      ),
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
              FmArt(art, height: 36),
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
                          child: HomiziLoader(size: 20),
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
