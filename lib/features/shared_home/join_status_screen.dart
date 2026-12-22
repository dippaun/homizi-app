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
              HzTitleBar(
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
                        padding: const EdgeInsets.fromLTRB(20, 10, 20, 110),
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
    return [
      HzBox(
        child: Row(
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(12),
              child: SizedBox(
                width: 72,
                height: 60,
                child: ListingPhoto(
                  asset: home == null || home.listing.photoAssets.isEmpty
                      ? null
                      : home.listing.photoAssets.first,
                ),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    request.homeTitle.isEmpty
                        ? request.homeTag
                        : request.homeTitle,
                    style: Hz.display.copyWith(fontSize: 15.5),
                  ),
                  Text(
                    homiziText(context, 'Sent ${_sentWhen(request.sentAt)}'),
                    style: const TextStyle(fontSize: 12.5, color: Hz.muted),
                  ),
                ],
              ),
            ),
            const HzStatusPill(label: 'Waiting', tone: 2),
          ],
        ),
      ),
      const SizedBox(height: 12),
      HzBox(
        child: Column(
          children: [
            HzStepLine(
              done: true,
              index: 1,
              title: 'Request sent',
              detail: '$host was notified',
            ),
            HzStepLine(
              current: true,
              index: 2,
              title: 'Waiting for $host',
              detail: 'We will show the reply here',
            ),
            const HzStepLine(
              index: 3,
              title: 'Visit and move in',
              detail: 'Chat opens when they agree',
            ),
          ],
        ),
      ),
      const SizedBox(height: 12),
      HzNote("We'll notify you the moment $host replies."),
      const SizedBox(height: 14),
      Text(
        homiziText(context, 'Join request sent'),
        key: const Key('join-sent'),
        textAlign: TextAlign.center,
        style: Hz.display.copyWith(fontSize: 22),
      ),
      const SizedBox(height: 8),
      Text(
        '${homiziText(context, 'Your request to join')} ${request.hostName} ${homiziText(context, 'at')} ${request.place} ${homiziText(context, 'is waiting for a reply.')}',
        textAlign: TextAlign.center,
      ),
      const SizedBox(height: 16),
      _summary(request),
      const SizedBox(height: 10),
      Text(
        homiziText(
          context,
          request.sample
              ? 'This is a sample home. Nothing was sent to a real person.'
              : request.savedToAccount
              ? 'Saved to your HOMIZI account. The host also sees your interest under Interested seekers.'
              : 'The host sees your interest under Interested seekers. The join details are saved on this device.',
        ),
        key: const Key('join-saved-where'),
        textAlign: TextAlign.center,
        style: const TextStyle(fontSize: 12.5, color: Hz.muted),
      ),
      const SizedBox(height: 18),
      if (request.sample)
        HzMainButton(
          buttonKey: const Key('join-sample-reply'),
          label: 'See ${request.hostName.split(' ').first}\'s sample reply',
          busy: _busy,
          onPressed: () => _run(() async {
            await notifier.sampleReply(request.id);
          }),
        )
      else
        HzMainButton(
          buttonKey: const Key('join-check'),
          label: 'Check for a reply',
          busy: _busy,
          onPressed: () => _run(() async {
            await ref.read(discoveryProvider.notifier).refresh();
            final next = await notifier.refresh(request.id, home: home);
            if (mounted && next?.status == JoinStatus.pending) {
              setState(
                () => _note =
                    'No reply yet. We will show it here when the host answers.',
              );
            }
          }),
        ),
      _noteText(),
      const SizedBox(height: 10),
      HzOutlineButton(
        buttonKey: const Key('join-withdraw'),
        label: 'Withdraw request',
        onPressed: _busy
            ? null
            : () => _run(() async {
                await notifier.withdraw(request.id);
              }),
      ),
      HzLinkButton(
        buttonKey: const Key('join-more-homes'),
        label: 'See more shared homes',
        onPressed: () => context.pushReplacement(SharedHomePaths.results()),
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
              HzInfo(
                label: 'Vacant rooms',
                value: home.occupancy.vacantLine,
              ),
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
          HzInfo(
            label: 'Home',
            value: request.homeTag,
          ),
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
