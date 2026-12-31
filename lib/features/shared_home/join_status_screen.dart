import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:homizi/core/format/inr.dart';
import 'package:homizi/core/l10n/translate.dart';
import 'package:homizi/core/routing/route_paths.dart';
import 'package:homizi/core/theme/homizi_colors.dart';
import 'package:homizi/core/widgets/homizi_back.dart';
import 'package:homizi/core/widgets/listing_widgets.dart';
import 'package:homizi/features/chat/open_profile_chat.dart';
import 'package:homizi/features/discovery/discovery_controller.dart';
import 'package:homizi/features/shared_home/domain/occupancy.dart';
import 'package:homizi/features/shared_home/shared_home_paths.dart';
import 'package:homizi/features/shared_home/shared_home_providers.dart';
import 'package:homizi/features/shared_home/shared_home_widgets.dart';
import 'package:homizi/ui/design/hz.dart';
import 'package:homizi/ui/design/hz_audit_flatmate.dart';
import 'package:homizi/ui/design/hz_batch7.dart';
import 'package:homizi/ui/design/hz_social.dart';

/// Rent split prefilled with the housemates and the home.
String rentSplitPathFor(SharedHome? home, JoinRequest request) {
  final names = <String>[
    for (final mate in home?.occupancy.housemates ?? const <Housemate>[])
      mate.firstName,
  ];
  if (names.isEmpty) {
    names.add(request.hostName.split(' ').first);
  }
  final query = <String, String>{'with': names.join(',')};
  if (home != null) {
    final occ = home.occupancy;
    final places = occ.type == HostOccupancy.double
        ? occ.totalCapacity
        : occ.totalRooms;
    query['bhk'] = home.bhkLabel == '1 RK / Studio'
        ? '1 RK'
        : '${occ.totalRooms.clamp(1, 4)} BHK';
    query['place'] = home.place;
    query['rent'] = '${home.placeInr * places}';
  }
  return Uri(path: RoutePaths.rentSplit, queryParameters: query).toString();
}

/// Where a join request stands: sent, accepted ("You & Rohit S. are a
/// match!"), your shared home, and moved in.
class JoinStatusScreen extends ConsumerStatefulWidget {
  const JoinStatusScreen({required this.requestId, super.key});

  final String requestId;

  @override
  ConsumerState<JoinStatusScreen> createState() => _JoinStatusScreenState();
}

class _JoinStatusScreenState extends ConsumerState<JoinStatusScreen> {
  var _showHome = false;
  var _busy = false;
  String? _note;

  void _back() {
    if (_showHome) {
      setState(() => _showHome = false);
      return;
    }
    HomiziBackButton.leave(context);
  }

  Future<void> _run(Future<void> Function() action) async {
    setState(() {
      _busy = true;
      _note = null;
    });
    await action();
    if (mounted) {
      setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final requests = ref.watch(joinRequestsProvider);
    JoinRequest? request;
    for (final row in requests) {
      if (row.id == widget.requestId) {
        request = row;
      }
    }
    final home = request == null
        ? null
        : ref.watch(sharedHomesProvider).byId(request.homeId);
    final title = switch (request?.status) {
      JoinStatus.accepted =>
        _showHome ? 'Your shared home' : 'Request accepted!',
      JoinStatus.movedIn => 'Welcome home',
      JoinStatus.declined => 'Request declined',
      JoinStatus.withdrawn => 'Request withdrawn',
      _ => 'Your request',
    };
    return PopScope(
      canPop: !_showHome,
      onPopInvokedWithResult: (didPop, result) {
        if (!didPop) {
          _back();
        }
      },
      child: Scaffold(
        key: const Key('join-status-screen'),
        backgroundColor: Colors.white,
        body: SafeArea(
          bottom: false,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (request?.status == JoinStatus.pending)
                FmTitleBar(
                  plain: 'Your request',
                  italic: '',
                  subtitle:
                      '${homiziText(context, 'Sent ${_sentWhen(request!.sentAt)}')} · ${request!.place}',
                  onBack: _back,
                )
              else
                FmTitleBar(
                  plain: _head(title).$1,
                  italic: _head(title).$2,
                  subtitle: home == null ? '' : home.place,
                  onBack: _back,
                ),
              Expanded(
                child: request == null
                    ? SingleChildScrollView(
                        padding: const EdgeInsets.fromLTRB(20, 8, 20, 110),
                        child: HzEmptyPage(
                          art: 'glass_room',
                          badge: 'Rooms in your city',
                          title: 'Request not',
                          italic: 'found',
                          body: 'It may have been sent from another device.',
                          steps: const [],
                          cta: 'See shared homes',
                          onCta: () => context.pushReplacement(
                            SharedHomePaths.results(),
                          ),
                        ),
                      )
                    : ListView(
                        key: const Key('join-status-list'),
                        padding: EdgeInsets.fromLTRB(
                          20,
                          14,
                          20,
                          request.status == JoinStatus.pending ? 24 : 110,
                        ),
                        children: switch (request.status) {
                          JoinStatus.pending => _sent(request, home),
                          JoinStatus.accepted =>
                            _showHome
                                ? _yourHome(request, home)
                                : _accepted(request, home),
                          JoinStatus.movedIn => _movedIn(request, home),
                          JoinStatus.declined ||
                          JoinStatus.withdrawn => _closed(request),
                        },
                      ),
              ),
              if (request?.status == JoinStatus.pending)
                SafeArea(
                  top: false,
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(20, 10, 20, 16),
                    child: Row(
                      children: [
                        Expanded(
                          child: FmSecondary(
                            buttonKey: const Key('join-withdraw'),
                            label: 'Withdraw',
                            onPressed: _busy
                                ? null
                                : () => _run(() async {
                                    await ref
                                        .read(joinRequestsProvider.notifier)
                                        .withdraw(request!.id);
                                  }),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: FmCta(
                            buttonKey: const Key('join-more-homes'),
                            label: 'See more homes',
                            onPressed: () => context.pushReplacement(
                              SharedHomePaths.results(),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  /// "Your request" → ("Your", "request"): the last word goes italic.
  (String, String) _head(String title) {
    final cut = title.lastIndexOf(' ');
    if (cut < 0) {
      return ('', title);
    }
    return (title.substring(0, cut), title.substring(cut + 1));
  }

  Widget _noteText() => _note == null
      ? const SizedBox.shrink()
      : Padding(
          padding: const EdgeInsets.only(top: 10),
          child: Text(
            homiziText(context, _note!),
            key: const Key('join-status-note'),
            textAlign: TextAlign.center,
          ),
        );

  List<Widget> _sent(JoinRequest request, SharedHome? home) {
    final notifier = ref.read(joinRequestsProvider.notifier);
    final host = request.hostName.trim().isEmpty
        ? 'the host'
        : request.hostName.split(' ').first;
    final area = request.place.split(',').first.trim();
    return [
      Container(
        padding: const EdgeInsets.fromLTRB(8, 12, 14, 12),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: const Color(0xFFEEE8E2)),
        ),
        child: Row(
          children: [
            const FmArt('glass_3bhk', size: 76, height: 64),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    request.homeTitle.isEmpty
                        ? request.homeTag
                        : request.homeTitle,
                    style: Hz.display.copyWith(
                      fontSize: 15.5,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  Text(
                    [
                      if (area.isNotEmpty) area,
                      '${homiziText(context, 'your share')} ${formatInr(request.shareInr)} ${homiziText(context, 'a month')}',
                    ].join(' · '),
                    style: const TextStyle(fontSize: 12.5, color: Hz.muted),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
      const SizedBox(height: 14),
      Container(
        padding: const EdgeInsets.fromLTRB(16, 18, 16, 16),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(22),
          border: Border.all(color: const Color(0xFFEEE8E2)),
        ),
        child: Column(
          children: [
            Text(
              homiziText(context, 'STEP 2 OF 4'),
              style: Hz.label.copyWith(color: const Color(0xFFB3330F)),
            ),
            const SizedBox(height: 8),
            const FmArt('role_flatmate', size: 150, height: 118),
            const SizedBox(height: 4),
            Text(
              homiziText(context, 'Waiting for $host'),
              key: const Key('join-sent'),
              textAlign: TextAlign.center,
              style: Hz.display.copyWith(fontSize: 19),
            ),
            const SizedBox(height: 4),
            Text(
              homiziText(
                context,
                "Your request is with $host. We'll show the reply here the moment $host answers.",
              ),
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 13, color: Hz.muted),
            ),
            const SizedBox(height: 14),
            const _StepBar(done: 1),
            const SizedBox(height: 14),
            SizedBox(
              width: double.infinity,
              child: _SoftButton(
                buttonKey: const Key('join-check'),
                label: _busy ? 'Checking…' : 'Check for a reply',
                onTap: _busy
                    ? null
                    : () => _run(() async {
                        await ref.read(discoveryProvider.notifier).refresh();
                        final next = await notifier.refresh(
                          request.id,
                          home: home,
                        );
                        if (mounted && next?.status == JoinStatus.pending) {
                          setState(
                            () => _note =
                                'No reply yet. We will show it here when the host answers.',
                          );
                        }
                      }),
              ),
            ),
            _noteText(),
          ],
        ),
      ),
      Padding(
        padding: const EdgeInsets.fromLTRB(2, 20, 2, 6),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.baseline,
          textBaseline: TextBaseline.alphabetic,
          children: [
            Expanded(
              child: Text(
                homiziText(context, 'All steps'),
                style: Hz.display.copyWith(fontSize: 15),
              ),
            ),
            Text(
              homiziText(context, 'Tap a step for details'),
              style: const TextStyle(fontSize: 12, color: Color(0xFF7A8396)),
            ),
          ],
        ),
      ),
      _AllSteps(host: host),
      const SizedBox(height: 12),
      Text(
        homiziText(
          context,
          '$host sees your request under Interested seekers.',
        ),
        key: const Key('join-saved-where'),
        textAlign: TextAlign.center,
        style: const TextStyle(fontSize: 12.5, color: Hz.muted),
      ),
    ];
  }

  List<Widget> _accepted(JoinRequest request, SharedHome? home) {
    final first = request.hostName.split(' ').first;
    final match = home == null
        ? null
        : matchWithHost(ref.watch(discoveryProvider), home);
    return [
      Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          const ShAvatar(initial: 'You', size: 64, you: true),
          const Padding(
            padding: EdgeInsets.symmetric(horizontal: 10),
            child: CircleAvatar(
              radius: 18,
              backgroundColor: HomiziColors.success,
              child: Icon(Icons.check, color: HomiziColors.onSuccess),
            ),
          ),
          ShAvatar(initial: first.isEmpty ? 'H' : first[0], size: 64),
        ],
      ),
      const SizedBox(height: 14),
      Text(
        '${homiziText(context, 'You')} & ${request.hostName} ${homiziText(context, 'are a match!')}',
        key: const Key('join-accepted'),
        textAlign: TextAlign.center,
        style: Hz.display.copyWith(fontSize: 22),
      ),
      const SizedBox(height: 8),
      Text(
        '$first ${homiziText(context, 'has accepted your request. You can now move forward, chat, and confirm your move-in.')}',
        textAlign: TextAlign.center,
      ),
      if (request.sample) ...[
        const SizedBox(height: 8),
        Text(
          homiziText(context, 'Sample reply: this home is seed data.'),
          key: const Key('join-sample-accepted'),
          textAlign: TextAlign.center,
          style: const TextStyle(color: Hz.muted),
        ),
      ],
      const SizedBox(height: 18),
      if (match != null)
        HzMainButton(
          buttonKey: const Key('join-chat'),
          label: 'Chat with $first',
          onPressed: () => unawaited(
            openProfileChat(
              context,
              ref,
              otherUserId: match.otherUserId,
              name: match.otherDisplayName,
              listingId: home?.listing.id,
              listingTitle: home?.listing.title,
            ),
          ),
        )
      else if (!request.sample)
        HzMainButton(
          buttonKey: const Key('join-chat'),
          label: 'Open my matches',
          onPressed: () => context.go(RoutePaths.matches),
        )
      else
        Text(
          homiziText(
            context,
            'Chat opens for real homes once the host accepts. Sample homes have no chat.',
          ),
          key: const Key('join-chat-note'),
          textAlign: TextAlign.center,
          style: const TextStyle(fontSize: 12.5, color: Hz.muted),
        ),
      const SizedBox(height: 10),
      HzOutlineButton(
        buttonKey: const Key('join-discuss'),
        label: 'Discuss & finalize: split the rent',
        onPressed: () => context.push(rentSplitPathFor(home, request)),
      ),
      const SizedBox(height: 10),
      HzMainButton(
        buttonKey: const Key('join-continue-home'),
        label: 'Continue to your shared home',
        onPressed: () => setState(() => _showHome = true),
      ),
    ];
  }

  List<Widget> _yourHome(JoinRequest request, SharedHome? home) {
    final notifier = ref.read(joinRequestsProvider.notifier);
    final moveIn = request.moveIn;
    return [
      if (home != null) ...[
        SizedBox(
          height: 170,
          child: ClipRRect(
            borderRadius: BorderRadius.circular(14),
            child: ListingPhoto(
              asset: home.listing.photoAssets.isEmpty
                  ? null
                  : home.listing.photoAssets.first,
            ),
          ),
        ),
        const SizedBox(height: 10),
      ],
      Align(
        alignment: Alignment.centerLeft,
        child: ShTag(label: request.homeTag),
      ),
      const SizedBox(height: 12),
      HzBox(
        title: 'Home summary',
        child: Column(
          key: const Key('join-home-summary'),
          children: [
            if (home != null) ...[
              HzInfo(
                label: 'Currently living',
                value: home.occupancy.housemates.isEmpty
                    ? home.occupancy.livingLine
                    : '${home.occupancy.livingLine} (${home.occupancy.housemates.first.displayName})',
              ),
              HzInfo(label: 'Vacant rooms', value: home.occupancy.vacantLine),
              HzInfo(
                label: 'Total capacity',
                value: home.occupancy.capacityLine,
              ),
            ],
            HzInfo(
              label: 'Your share',
              value: '${formatInr(request.shareInr)} / month',
            ),
            HzInfo(
              label: 'Move-in from',
              value: moveIn == null ? 'Agree a date' : formatMoveIn(moveIn),
            ),
          ],
        ),
      ),
      const SizedBox(height: 10),
      HzLinkButton(
        buttonKey: const Key('join-split'),
        label: 'Split rent with your housemates',
        onPressed: () => context.push(rentSplitPathFor(home, request)),
      ),
      const SizedBox(height: 10),
      HzMainButton(
        buttonKey: const Key('join-move-in'),
        label: 'Confirm & move in',
        onPressed: _busy
            ? null
            : () => _run(() async {
                await notifier.moveIn(request.id);
                if (mounted) {
                  setState(() => _showHome = false);
                }
              }),
      ),
    ];
  }

  List<Widget> _movedIn(JoinRequest request, SharedHome? home) {
    return [
      const HzBadgeArt(art: 'glass_3bhk'),
      const SizedBox(height: 14),
      Text(
        homiziText(context, 'You are moving in!'),
        key: const Key('join-moved-in'),
        textAlign: TextAlign.center,
        style: Hz.display.copyWith(fontSize: 22),
      ),
      const SizedBox(height: 8),
      Text(
        '${request.homeTag} · ${request.place}',
        textAlign: TextAlign.center,
      ),
      const SizedBox(height: 16),
      _summary(request),
      if (request.sample) ...[
        const SizedBox(height: 8),
        Text(
          homiziText(context, 'Sample home: nothing was booked.'),
          textAlign: TextAlign.center,
          style: const TextStyle(color: Hz.muted),
        ),
      ],
      const SizedBox(height: 18),
      HzMainButton(
        buttonKey: const Key('join-done'),
        label: 'Done',
        onPressed: () => context.go(RoutePaths.home),
      ),
      const SizedBox(height: 10),
      HzOutlineButton(
        buttonKey: const Key('join-checklist'),
        label: 'Open the move-in checklist',
        onPressed: () => context.push(RoutePaths.moveInChecklist),
      ),
      HzLinkButton(
        buttonKey: const Key('join-split-after'),
        label: 'Split the rent',
        onPressed: () => context.push(rentSplitPathFor(home, request)),
      ),
    ];
  }

  List<Widget> _closed(JoinRequest request) {
    return [
      const HzBadgeArt(
        art: 'glass_room',
        icon: Icons.remove_rounded,
        color: Hz.muted,
      ),
      const SizedBox(height: 14),
      Text(
        homiziText(
          context,
          request.status == JoinStatus.declined
              ? 'The host chose someone else this time.'
              : 'You withdrew this request.',
        ),
        key: const Key('join-closed'),
        textAlign: TextAlign.center,
        style: Hz.display.copyWith(fontSize: 17),
      ),
      const SizedBox(height: 18),
      HzMainButton(
        buttonKey: const Key('join-other-homes'),
        label: 'See other shared homes',
        onPressed: () => context.pushReplacement(SharedHomePaths.results()),
      ),
    ];
  }

  Widget _summary(JoinRequest request) {
    return HzBox(
      child: Column(
        children: [
          HzInfo(label: 'Home', value: request.homeTag),
          HzInfo(
            label: 'Joining as',
            value: request.mode == JoinMode.group
                ? 'A group of ${request.people}'
                : 'An individual',
          ),
          HzInfo(
            label: 'Your share',
            value: '${formatInr(request.shareInr)} / month',
          ),
        ],
      ),
    );
  }
}

String _sentWhen(DateTime sent) {
  final local = sent.toLocal();
  final hour = local.hour.toString().padLeft(2, '0');
  final minute = local.minute.toString().padLeft(2, '0');
  return '${local.day}/${local.month} $hour:$minute';
}

/// Four bars: green for done steps, orange for the step you are on.
class _StepBar extends StatelessWidget {
  const _StepBar({required this.done});

  final int done;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        for (var i = 0; i < 4; i++) ...[
          if (i > 0) const SizedBox(width: 6),
          Expanded(
            child: Container(
              height: 6,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(6),
                color: i < done
                    ? const Color(0xFF1E9E55)
                    : i == done
                    ? Hz.orange
                    : const Color(0xFFEEE9E4),
              ),
            ),
          ),
        ],
      ],
    );
  }
}

/// `.nud`: the 44px peach button inside the step card.
class _SoftButton extends StatelessWidget {
  const _SoftButton({
    required this.buttonKey,
    required this.label,
    required this.onTap,
  });

  final Key buttonKey;
  final String label;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      child: GestureDetector(
        key: buttonKey,
        onTap: onTap,
        child: Container(
          height: 44,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: const Color(0xFFFFF1EB),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: const Color(0xFFF2B79F), width: 1.5),
          ),
          child: Text(
            homiziText(context, label),
            style: const TextStyle(
              fontSize: 13.5,
              fontWeight: FontWeight.w700,
              color: Color(0xFFB3330F),
            ),
          ),
        ),
      ),
    );
  }
}

/// "All steps": four rows; tap one to read what happens there.
class _AllSteps extends StatefulWidget {
  const _AllSteps({required this.host});

  final String host;

  @override
  State<_AllSteps> createState() => _AllStepsState();
}

class _AllStepsState extends State<_AllSteps> {
  var _open = 1;

  @override
  Widget build(BuildContext context) {
    final host = widget.host;
    final steps = [
      (
        'Request sent',
        '$host was notified',
        '$host got your profile, your Fit with the home and your name. Nothing else is shared.',
        'scene_verified',
      ),
      (
        'Waiting for $host',
        'We will show the reply here',
        'You see the reply here the moment $host answers.',
        'role_flatmate',
      ),
      (
        'Chat opens',
        'Contact stays hidden till then',
        'Talk in HOMIZI chat. Phone numbers stay hidden until you both choose to share.',
        'scene_chat',
      ),
      (
        'Visit and move in',
        'Split the rent fairly by room',
        'Book a visit together, then split the rent by room size with the Split tool.',
        'visit_yes',
      ),
    ];
    return Container(
      key: const Key('join-all-steps'),
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: const Color(0xFFEEE8E2)),
      ),
      child: Column(
        children: [
          for (var i = 0; i < steps.length; i++) ...[
            if (i > 0) const Divider(height: 1, color: Color(0xFFF3EFEB)),
            InkWell(
              key: Key('join-step-$i'),
              borderRadius: BorderRadius.circular(14),
              onTap: () => setState(() => _open = _open == i ? -1 : i),
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 8,
                  vertical: 12,
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(
                      width: 28,
                      height: 28,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: i == 0
                            ? const Color(0xFF1E9E55)
                            : i == 1
                            ? Hz.orange
                            : Colors.white,
                        border: Border.all(
                          color: i == 0
                              ? const Color(0xFF1E9E55)
                              : i == 1
                              ? Hz.orange
                              : const Color(0xFFD8D1CA),
                          width: 2,
                        ),
                      ),
                      child: i == 0
                          ? const Icon(
                              Icons.check_rounded,
                              size: 16,
                              color: Colors.white,
                            )
                          : Text(
                              '${i + 1}',
                              style: Hz.display.copyWith(
                                fontSize: 12,
                                color: i == 1
                                    ? Colors.white
                                    : const Color(0xFF7A8396),
                              ),
                            ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            homiziText(context, steps[i].$1),
                            style: TextStyle(
                              fontSize: 14.5,
                              fontWeight: FontWeight.w700,
                              color: i > 1 ? const Color(0xFF7A8396) : Hz.ink,
                            ),
                          ),
                          Text(
                            homiziText(context, steps[i].$2),
                            style: const TextStyle(
                              fontSize: 12.5,
                              color: Hz.muted,
                            ),
                          ),
                          if (_open == i) ...[
                            const SizedBox(height: 6),
                            Text(
                              homiziText(context, steps[i].$3),
                              style: const TextStyle(
                                fontSize: 12.5,
                                height: 1.5,
                                color: Color(0xFF4A5262),
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                    if (i < 2) ...[
                      const SizedBox(width: 8),
                      FmArt(steps[i].$4, size: 44, height: 38),
                    ],
                  ],
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}
