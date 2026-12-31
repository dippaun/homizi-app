import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:homizi/core/l10n/translate.dart';
import 'package:homizi/core/widgets/homizi_back.dart';
import 'package:homizi/features/shared_home/domain/occupancy.dart';
import 'package:homizi/features/shared_home/shared_home_paths.dart';
import 'package:homizi/features/shared_home/shared_home_providers.dart';
import 'package:homizi/ui/design/hz.dart';
import 'package:homizi/ui/design/hz_audit_flatmate.dart';
import 'package:homizi/ui/design/hz_social.dart';

/// "Ask to join": individual or group, how you fit, then the request.
class JoinRequestScreen extends ConsumerStatefulWidget {
  const JoinRequestScreen({required this.homeId, super.key});

  final String homeId;

  @override
  ConsumerState<JoinRequestScreen> createState() => _JoinRequestScreenState();
}

class _JoinRequestScreenState extends ConsumerState<JoinRequestScreen> {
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

  Future<void> _send(SharedHome home, OccupancyNeed need, JoinMode mode) async {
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
    final vacant = home?.occupancy.vacantRooms;
    final living = home?.occupancy.currentlyLiving;
    final subtitle = home == null
        ? ''
        : [
            if (vacant != null)
              '${home.bhkLabel} – $vacant vacant'
            else
              home.bhkLabel,
            if (living != null) '$living living',
          ].join(' · ');
    if (home == null) {
      return FmPage(
        scaffoldKey: const Key('join-screen'),
        title: FmTitleBar(
          plain: 'Ask to join',
          italic: '',
          onBack: () => HomiziBackButton.leave(context),
        ),
        body: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 110),
          child: HzEmptyPage(
            art: 'glass_room',
            badge: 'Rooms in your city',
            title: 'This home is not',
            italic: 'available',
            body: 'It may have been rented or taken down.',
            steps: const [],
            cta: 'See other homes',
            onCta: () => context.pushReplacement(SharedHomePaths.results()),
          ),
        ),
      );
    }
    final alone = canJoinAlone(home);
    final maxGroup = maxGroupSize(home);
    final groupOk = maxGroup >= 2;
    final group = _group.clamp(2, groupOk ? maxGroup : 2);
    final selected =
        _mode ??
        (need.mode == JoinMode.group && groupOk
            ? JoinMode.group
            : (alone ? JoinMode.individual : null));
    final checks = joinChecks(home, need);
    return FmPage(
      scaffoldKey: const Key('join-screen'),
      title: FmTitleBar(
        plain: 'Ask to join',
        italic: '',
        subtitle: subtitle,
        onBack: () => HomiziBackButton.leave(context),
      ),
      bottom: FmCta(
        buttonKey: const Key('join-send'),
        label: _busy ? 'Sending…' : 'Send join request',
        onPressed: selected == null || _busy
            ? null
            : () {
                _group = group;
                unawaited(_send(home, need, selected));
              },
      ),
      body: ListView(
        key: const Key('join-confirm-list'),
        padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
        children: [
          _Option(
            optionKey: const Key('join-individual'),
            art: 'share_single',
            title: 'Join as an individual',
            body: home.occupancy.type == HostOccupancy.double
                ? 'Take 1 place and join the shared home.'
                : 'Take 1 vacant room and join the shared home.',
            selected: selected == JoinMode.individual,
            enabled: alone,
            onTap: () => setState(() => _mode = JoinMode.individual),
          ),
          const SizedBox(height: 10),
          _Option(
            optionKey: const Key('join-group'),
            art: 'share_four',
            title: 'Join as a group',
            body: groupOk
                ? 'You and friends move in together.'
                : 'You and friends move in together. Only one place is free in this home.',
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
          if (checks.isNotEmpty) ...[
            const SizedBox(height: 16),
            DecoratedBox(
              decoration: Hz.card(),
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(homiziText(context, 'HOW YOU FIT'), style: Hz.label),
                    const SizedBox(height: 10),
                    GridView.count(
                      key: const Key('join-checks'),
                      crossAxisCount: 4,
                      shrinkWrap: true,
                      padding: EdgeInsets.zero,
                      physics: const NeverScrollableScrollPhysics(),
                      mainAxisSpacing: 8,
                      crossAxisSpacing: 8,
                      childAspectRatio: 0.66,
                      children: [
                        for (final check in checks) _FitTile(check: check),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ],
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
                borderSide: const BorderSide(color: Hz.line, width: 1.5),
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
          if (_problem != null) ...[
            const SizedBox(height: 8),
            Text(
              homiziText(context, _problem!),
              key: const Key('join-problem'),
              style: const TextStyle(color: Hz.danger),
            ),
          ],
        ],
      ),
    );
  }
}

/// One "HOW YOU FIT" tile: green when it fits, peach when it does not.
class _FitTile extends StatelessWidget {
  const _FitTile({required this.check});

  final JoinCheck check;

  @override
  Widget build(BuildContext context) {
    final label = check.label.toLowerCase();
    final art = label.startsWith('budget')
        ? 'db_bills'
        : label.startsWith('food')
        ? 'food_veg'
        : label.startsWith('free from')
        ? 'visit_yes'
        : label.contains('age')
        ? 'live_any'
        : 'work_hybrid';
    return Container(
      padding: const EdgeInsets.fromLTRB(4, 10, 4, 8),
      decoration: BoxDecoration(
        color: check.ok ? const Color(0xFFEEF8F1) : const Color(0xFFFFF1EB),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        children: [
          FmArt(art, size: 44, height: 40),
          const SizedBox(height: 6),
          Text(
            homiziText(context, check.label),
            textAlign: TextAlign.center,
            maxLines: 3,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 11.5,
              fontWeight: FontWeight.w700,
              height: 1.2,
              color: check.ok
                  ? const Color(0xFF1E6B3A)
                  : const Color(0xFFB3330F),
            ),
          ),
        ],
      ),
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
        color: Colors.white,
        shape: RoundedRectangleBorder(
          side: BorderSide(color: selected ? Hz.accent : Hz.line, width: 1.5),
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
                    FmArt(art, size: 58, height: 50),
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
