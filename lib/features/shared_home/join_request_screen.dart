import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:homizi/core/l10n/translate.dart';
import 'package:homizi/core/widgets/homizi_back.dart';
import 'package:homizi/features/shared_home/domain/occupancy.dart';
import 'package:homizi/features/shared_home/shared_home_paths.dart';
import 'package:homizi/features/shared_home/shared_home_providers.dart';
import 'package:homizi/features/shared_home/shared_home_widgets.dart';
import 'package:homizi/ui/design/hz.dart';
import 'package:homizi/ui/design/hz_social.dart';

/// "Choose your match" (individual or group), then "Send join request".
class JoinRequestScreen extends ConsumerStatefulWidget {
  const JoinRequestScreen({required this.homeId, super.key});

  final String homeId;

  @override
  ConsumerState<JoinRequestScreen> createState() => _JoinRequestScreenState();
}

class _JoinRequestScreenState extends ConsumerState<JoinRequestScreen> {
  var _choosing = true;
  JoinMode? _mode;
  var _group = 2;
  var _busy = false;
  String? _problem;
  final _name = TextEditingController();

  @override
  void initState() {
    super.initState();
    final need = ref.read(occupancyNeedProvider);
    _group = need.groupSize;
  }

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  void _back() {
    if (!_choosing) {
      setState(() {
        _choosing = true;
        _problem = null;
      });
      return;
    }
    HomiziBackButton.leave(context);
  }

  Future<void> _send(SharedHome home, OccupancyNeed need) async {
    final mode = _mode ?? JoinMode.individual;
    setState(() {
      _busy = true;
      _problem = null;
    });
    final result = await ref
        .read(joinRequestsProvider.notifier)
        .send(
          home: home,
          need: need,
          mode: mode,
          people: mode == JoinMode.group ? _group : 1,
          firstName: _name.text.trim(),
        );
    if (!mounted) {
      return;
    }
    final request = result.request;
    if (request == null) {
      setState(() {
        _busy = false;
        _problem =
            result.problem ?? 'The request did not go through. Try again.';
      });
      return;
    }
    context.pushReplacement(SharedHomePaths.request(request.id));
  }

  @override
  Widget build(BuildContext context) {
    final home = ref.watch(sharedHomesProvider).byId(widget.homeId);
    final need = ref.watch(occupancyNeedProvider);
    return PopScope(
      canPop: _choosing,
      onPopInvokedWithResult: (didPop, result) {
        if (!didPop) {
          _back();
        }
      },
      child: Scaffold(
        key: const Key('join-screen'),
        backgroundColor: Colors.white,
        body: SafeArea(
          bottom: false,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              HzTitleBar(
                plain: _choosing ? 'Choose your' : 'Ask to',
                italic: _choosing ? 'match' : 'join',
                subtitle: home == null
                    ? ''
                    : '${home.occupancy.vacantLine} · ${home.occupancy.livingLine} ${homiziText(context, 'living')}',
                onBack: _back,
              ),
              Expanded(
                child: home == null
                    ? SingleChildScrollView(
                        padding: const EdgeInsets.fromLTRB(20, 8, 20, 110),
                        child: HzEmptyPage(
                          art: 'glass_room',
                          badge: 'Rooms in your city',
                          title: 'This home is not',
                          italic: 'available',
                          body: 'It may have been rented or taken down.',
                          steps: const [],
                          cta: 'See other homes',
                          onCta: () => context.pushReplacement(
                            SharedHomePaths.results(),
                          ),
                        ),
                      )
                    : (_choosing ? _choose(home, need) : _confirm(home, need)),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _choose(SharedHome home, OccupancyNeed need) {
    final alone = canJoinAlone(home);
    final maxGroup = maxGroupSize(home);
    final groupOk = maxGroup >= 2;
    final group = _group.clamp(2, groupOk ? maxGroup : 2);
    final selected =
        _mode ??
        (need.mode == JoinMode.group && groupOk
            ? JoinMode.group
            : (alone ? JoinMode.individual : null));
    return ListView(
      key: const Key('join-choose-list'),
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 110),
      children: [
        Text(
          '${home.tag} · ${home.place}',
          style: Hz.display.copyWith(fontSize: 16),
        ),
        const SizedBox(height: 14),
        _Option(
          optionKey: const Key('join-individual'),
          art: 'home_room',
          title: 'Join as an individual',
          body: home.occupancy.type == HostOccupancy.double
              ? 'Take 1 place and join the shared home.'
              : 'Take 1 vacant room and join the shared home.',
          selected: selected == JoinMode.individual,
          enabled: alone,
          onTap: () => setState(() => _mode = JoinMode.individual),
        ),
        const SizedBox(height: 12),
        _Option(
          optionKey: const Key('join-group'),
          art: 'share_double',
          title: groupOk
              ? 'Join as a group ($group people)'
              : 'Join as a group',
          body: groupOk
              ? (group == 2
                    ? 'You and your friend can take ${home.occupancy.type == HostOccupancy.double
                          ? 'two places'
                          : (home.occupancy.vacantRooms ?? 0) == 2
                          ? 'both vacant rooms'
                          : 'two vacant rooms'} together.'
                    : 'You and ${group - 1} friends can move in together.')
              : 'Only one place is free in this home.',
          selected: selected == JoinMode.group,
          enabled: groupOk,
          onTap: () => setState(() => _mode = JoinMode.group),
          trailing: groupOk && selected == JoinMode.group && maxGroup > 2
              ? Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    IconButton(
                      key: const Key('join-group-minus'),
                      tooltip: homiziText(context, 'Fewer people'),
                      onPressed: group > 2
                          ? () => setState(() => _group = group - 1)
                          : null,
                      icon: const Icon(Icons.remove_circle_outline),
                    ),
                    Text('$group', key: const Key('join-group-size')),
                    IconButton(
                      key: const Key('join-group-plus'),
                      tooltip: homiziText(context, 'More people'),
                      onPressed: group < maxGroup
                          ? () => setState(() => _group = group + 1)
                          : null,
                      icon: const Icon(Icons.add_circle_outline),
                    ),
                  ],
                )
              : null,
        ),
        const SizedBox(height: 20),
        HzCta(
          buttonKey: const Key('join-continue'),
          label: 'Request to join',
          onPressed: () {
            if (selected == null) {
              return;
            }
            setState(() {
              _mode = selected;
              _group = group;
              _choosing = false;
            });
          },
        ),
      ],
    );
  }

  Widget _confirm(SharedHome home, OccupancyNeed need) {
    final share = home.shareFor(need.occupancy);
    final checks = joinChecks(home, need);
    final mate = home.housemate;
    final host = home.hostName;
    final mode = _mode ?? JoinMode.individual;
    final vacant = home.occupancy.vacantRooms;
    final roomsLine = vacant == null
        ? home.tag
        : '${home.bhkLabel} – $vacant ${vacant == 1 ? 'room' : 'rooms'} vacant';
    return ListView(
      key: const Key('join-confirm-list'),
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 110),
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Column(
              children: [
                const ShAvatar(initial: 'You', size: 64, you: true),
                const SizedBox(height: 6),
                Text(
                  mode == JoinMode.group
                      ? '${homiziText(context, 'You')} +${_group - 1}'
                      : homiziText(context, 'You'),
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
                Text('(${shortInr(share)})'),
              ],
            ),
            const Padding(
              padding: EdgeInsets.symmetric(horizontal: 16),
              child: Icon(Icons.arrow_forward_rounded, color: Hz.orange),
            ),
            Column(
              children: [
                ShAvatar(initial: mate?.initial ?? 'H', size: 64),
                const SizedBox(height: 6),
                Text(host, style: const TextStyle(fontWeight: FontWeight.w700)),
                Text(
                  homiziText(
                    context,
                    mate == null ? '(Host)' : '(Existing tenant)',
                  ),
                ),
              ],
            ),
          ],
        ),
        const SizedBox(height: 16),
        Text(
          '${homiziText(context, 'Send a request to')} $host ${homiziText(context, 'to join the home')} ($roomsLine)?',
          key: const Key('join-question'),
          textAlign: TextAlign.center,
          style: Hz.display.copyWith(fontSize: 16, height: 1.35),
        ),
        const SizedBox(height: 16),
        DecoratedBox(
          decoration: Hz.card(),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 10),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(homiziText(context, 'HOW YOU FIT'), style: Hz.label),
                const SizedBox(height: 6),
                Column(
                  key: const Key('join-checks'),
                  children: [
                    for (final check in checks) ShCheckRow(check: check),
                  ],
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 18),
        Text(
          homiziText(context, 'Your first name (shown to the host)'),
          style: const TextStyle(
            fontSize: 13.5,
            fontWeight: FontWeight.w700,
            color: Hz.ink,
          ),
        ),
        const SizedBox(height: 8),
        TextField(
          key: const Key('join-first-name'),
          controller: _name,
          textCapitalization: TextCapitalization.words,
          maxLength: 30,
          decoration: InputDecoration(
            counterText: '',
            filled: true,
            fillColor: Colors.white,
            contentPadding: const EdgeInsets.symmetric(
              horizontal: 14,
              vertical: 15,
            ),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(14),
              borderSide: const BorderSide(color: Hz.line),
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(14),
              borderSide: const BorderSide(color: Hz.accent, width: 1.5),
            ),
          ),
        ),
        const SizedBox(height: 6),
        Text(
          homiziText(
            context,
            'No phone number or email is shared. You chat in HOMIZI.',
          ),
          style: const TextStyle(fontSize: 12.5, color: Hz.ink),
        ),
        if (home.sample) ...[
          const SizedBox(height: 8),
          Text(
            homiziText(
              context,
              'This is a sample home, so nothing is sent to a real person.',
            ),
            key: const Key('join-sample-note'),
            style: const TextStyle(color: Hz.muted),
          ),
        ],
        if (_problem != null) ...[
          const SizedBox(height: 8),
          Text(
            homiziText(context, _problem!),
            key: const Key('join-problem'),
            style: const TextStyle(color: Hz.danger),
          ),
        ],
        const SizedBox(height: 16),
        HzCta(
          buttonKey: const Key('join-send'),
          label: _busy ? 'Sending…' : 'Send join request',
          onPressed: () {
            if (!_busy) {
              unawaited(_send(home, need));
            }
          },
        ),
      ],
    );
  }
}

/// A choice card: radio, HOMIZI picture, title and line.
class _Option extends StatelessWidget {
  const _Option({
    required this.optionKey,
    required this.art,
    required this.title,
    required this.body,
    required this.selected,
    required this.enabled,
    required this.onTap,
    this.trailing,
  });

  final Key optionKey;
  final String art;
  final String title;
  final String body;
  final bool selected;
  final bool enabled;
  final VoidCallback onTap;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    return Opacity(
      opacity: enabled ? 1 : 0.5,
      child: Material(
        color: selected ? const Color(0xFFFFF6F1) : Colors.white,
        shape: RoundedRectangleBorder(
          side: BorderSide(
            color: selected ? Hz.accent : Hz.line,
            width: selected ? 1.5 : 1,
          ),
          borderRadius: BorderRadius.circular(18),
        ),
        child: InkWell(
          key: optionKey,
          borderRadius: BorderRadius.circular(18),
          onTap: enabled ? onTap : null,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(14, 14, 14, 14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      width: 22,
                      height: 22,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        border: Border.all(
                          color: selected ? Hz.accent : Hz.line,
                          width: 2,
                        ),
                      ),
                      padding: const EdgeInsets.all(3),
                      child: selected
                          ? const DecoratedBox(
                              decoration: BoxDecoration(
                                color: Hz.accent,
                                shape: BoxShape.circle,
                              ),
                            )
                          : null,
                    ),
                    const SizedBox(width: 12),
                    HzArt(art, size: 58),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            homiziText(context, title),
                            style: Hz.display.copyWith(fontSize: 15),
                          ),
                          const SizedBox(height: 3),
                          Text(
                            homiziText(context, body),
                            style: const TextStyle(
                              fontSize: 13,
                              color: Hz.muted,
                              height: 1.35,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                if (trailing != null) ...[
                  const SizedBox(height: 4),
                  Align(alignment: Alignment.centerRight, child: trailing),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}
