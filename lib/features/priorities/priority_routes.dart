import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:homizi/core/l10n/translate.dart';
import 'package:homizi/core/media/avatar_ref.dart';
import 'package:homizi/core/media/photo_source.dart';
import 'package:homizi/core/routing/route_paths.dart';
import 'package:homizi/core/widgets/current_user_avatar.dart';
import 'package:homizi/features/priorities/priorities_screen.dart';
import 'package:homizi/features/priorities/priority_canvas.dart';
import 'package:homizi/features/priorities/priority_preferences.dart';
import 'package:homizi/features/roommates/finder/finder_controller.dart';
import 'package:homizi/features/roommates/finder/roommate_ask.dart';
import 'package:homizi/features/roommates/roomie/priority_match.dart';
import 'package:homizi/features/roommates/roomie/roomie_store.dart';
import 'package:homizi/ui/design/hz.dart';
import 'package:homizi/ui/design/hz_final_priorities.dart';
import 'package:homizi/ui/design/hz_signup.dart';

List<RouteBase> priorityRoutes() {
  return [
    GoRoute(
      path: RoutePaths.priorities,
      builder: (context, state) => PrioritiesScreen(
        side: state.uri.queryParameters['side'],
        focus: state.uri.queryParameters['focus'],
        editing: state.uri.queryParameters['edit'] == '1',
      ),
    ),
    GoRoute(
      path: RoutePaths.prioritiesSaved,
      builder: (context, state) => PrioritiesSavedScreen(
        host: state.uri.queryParameters['side'] == 'host',
      ),
    ),
  ];
}

/// One saved rule as a disc: its picture, rank, must-have ring and words.
typedef _SavedRule = ({
  String key,
  String art,
  String label,
  bool must,
  bool answered,
  String? focus,
});

/// The confirmation after Save (canvas PrioritiesSaved.dc.html): the
/// person's real saved ranking around their photo, then each rule as a
/// disc with its rank and an orange ring for a must-have.
class PrioritiesSavedScreen extends ConsumerWidget {
  const PrioritiesSavedScreen({
    this.host = false,
    this.roommate = false,
    super.key,
  });

  final bool host;

  /// The flatmate priorities saved from the Roommate page.
  final bool roommate;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final sync = ref.watch(prioritySyncProvider);
    // Only a save that did not reach the account, or a demo session's
    // device copy, needs a line. A saved account needs none.
    final where = roommate
        ? null
        : switch (sync) {
            PrioritySync.failed =>
              'Not saved to your account yet. Go back and tap Save again.',
            PrioritySync.device =>
              'Priorities are saved on this device for this demo session.',
            _ => null,
          };
    final List<_SavedRule> rules;
    if (roommate) {
      final ask = ref.watch(finderProvider).ask;
      final want = ask.want ?? blankWant(ask);
      rules = [
        for (final id in want.active)
          (
            key: 'ask-${id.name}',
            art: roommateAskArt(want, id),
            label: roommateAskShort(want, id),
            must: want.isMust(id),
            answered:
                roommateAskValue(want, id) != 'Not answered' &&
                roommateAskValue(want, id) != 'Not set',
            focus: null,
          ),
      ];
    } else if (host) {
      final p = ref.watch(hostTenantPrioritiesProvider);
      rules = [
        for (final c in p.activeOrdered)
          (
            key: hostCriterionWire(c),
            art: hostArt(c),
            label: hostCriterionTitle(c),
            must: p.isMustHave(c),
            answered: true,
            focus: null,
          ),
      ];
    } else {
      final p = ref.watch(searchPrioritiesProvider);
      final amenities = ref.watch(mustAmenitiesProvider);
      rules = [
        if (p.saved)
          for (final c in p.activeOrdered)
            (
              key: criterionWire(c),
              art: tenantArt(p, c),
              label: tenantShortLabel(p, c),
              must: p.isMustHave(c),
              answered: priorityCriterionAnswered(p, c),
              focus: criterionWire(c),
            ),
        if (amenities.isNotEmpty)
          (
            key: priorityAmenitiesWire,
            art: amenityArt(amenities.first),
            label: amenities.length == 1
                ? '1 amenity'
                : '${amenities.length} amenities',
            must: true,
            answered: true,
            focus: null,
          ),
      ];
    }
    final must = rules.where((rule) => rule.must).length;
    void open(String? focus) => context.push(
      roommate
          ? RoutePaths.roommatePriorities
          : host
          ? '${RoutePaths.priorities}?side=host'
          : focus == null
          ? RoutePaths.priorities
          : '${RoutePaths.priorities}?focus=$focus',
    );
    return RepaintBoundary(
      key: const Key('priority-saved-shot'),
      child: Scaffold(
        backgroundColor: Colors.white,
        body: SafeArea(
          bottom: false,
          child: Stack(
            children: [
              Positioned.fill(
                child: ListView(
                  key: const Key('priority-summary'),
                  padding: EdgeInsets.fromLTRB(
                    0,
                    0,
                    0,
                    24 + MediaQuery.paddingOf(context).bottom,
                  ),
                  children: [
                    _Stage(rules: rules),
                    const SizedBox(height: 4),
                    Text(
                      homiziText(context, 'Your match rules').toUpperCase(),
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        fontFamily: 'Inter',
                        fontSize: 10.5,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 1.47,
                        color: Hz.accent,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text.rich(
                      TextSpan(
                        children: [
                          TextSpan(
                            text: '${homiziText(context, 'Priorities')} ',
                          ),
                          TextSpan(
                            text: homiziText(context, 'saved'),
                            style: Hz.serif.copyWith(fontSize: 30),
                          ),
                        ],
                      ),
                      textAlign: TextAlign.center,
                      style: Hz.display.copyWith(fontSize: 28, height: 1.15),
                    ),
                    if (rules.isNotEmpty)
                      Padding(
                        padding: const EdgeInsets.fromLTRB(50, 8, 50, 0),
                        child: Text(
                          homiziText(
                            context,
                            roommate
                                ? 'Every flatmate now shows a match % from your ${rules.length} priorities.'
                                : host
                                ? 'Every seeker now shows a match % from your ${rules.length} priorities.'
                                : 'Every home and flatmate now shows a match % from your ${rules.length} priorities.',
                          ),
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                            fontFamily: 'Inter',
                            fontSize: 14.5,
                            height: 1.5,
                            color: Hz.muted,
                          ),
                        ),
                      ),
                    if (rules.isNotEmpty)
                      Padding(
                        padding: const EdgeInsets.fromLTRB(20, 20, 20, 0),
                        child: Text(
                          homiziText(
                            context,
                            '$must ${must == 1 ? 'must-have' : 'must-haves'} · '
                            '${rules.length - must} flexible · '
                            'open a priority to change it or move it up',
                          ),
                          key: const Key('priority-saved-count'),
                          style: const TextStyle(
                            fontFamily: 'Inter',
                            fontSize: 12.5,
                            height: 1.4,
                            color: Hz.muted,
                          ),
                        ),
                      ),
                    if (rules.isNotEmpty) ...[
                      const SizedBox(height: 22),
                      _RuleGrid(rules: rules, onOpen: open),
                    ],
                    if (where != null)
                      Padding(
                        padding: const EdgeInsets.fromLTRB(20, 14, 20, 0),
                        child: Text(
                          homiziText(context, where),
                          key: const Key('priority-saved-where'),
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontFamily: 'Inter',
                            fontSize: 12.5,
                            color: sync == PrioritySync.failed
                                ? Hz.danger
                                : Hz.muted,
                          ),
                        ),
                      ),
                    const SizedBox(height: 22),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 20),
                      child: roommate
                          ? HzSignupButton(
                              buttonKey: const Key('priority-find-flatmates'),
                              label: 'Show my flatmates',
                              onPressed: () => context.go(RoutePaths.roommate),
                            )
                          : host
                          ? HzSignupButton(
                              buttonKey: const Key('priority-see-top-matches'),
                              label: 'See Top Match Profiles',
                              onPressed: () =>
                                  context.push(RoutePaths.hostTopMatches),
                            )
                          : HzSignupButton(
                              buttonKey: const Key('priority-find-matches'),
                              label: 'Show my matches',
                              onPressed: () => context.go(RoutePaths.explore),
                            ),
                    ),
                    const SizedBox(height: 12),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 20),
                      child: host
                          ? PriOutlineButton(
                              buttonKey: const Key('priority-saved-done'),
                              label: 'Done',
                              onPressed: () => context.go(RoutePaths.home),
                            )
                          : PriOutlineButton(
                              buttonKey: const Key('priority-edit-again'),
                              label: 'Change my answers',
                              onPressed: () {
                                final router = GoRouter.of(context);
                                if (router.canPop()) {
                                  router.pop();
                                } else {
                                  router.go(
                                    roommate
                                        ? RoutePaths.roommatePriorities
                                        : RoutePaths.priorities,
                                  );
                                }
                              },
                            ),
                    ),
                  ],
                ),
              ),
              Positioned(
                left: 20,
                top: 18,
                child: Tooltip(
                  message: homiziText(context, 'Back'),
                  child: HzBackButton(
                    // Back to the priorities screen (and so to wherever it
                    // was opened from), not straight to Home.
                    onPressed: () {
                      if (context.canPop()) {
                        context.pop();
                      } else {
                        context.go(RoutePaths.home);
                      }
                    },
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// `.ps-st`: the saved rules on an arc around the person's photo.
class _Stage extends StatelessWidget {
  const _Stage({required this.rules});

  final List<_SavedRule> rules;

  @override
  Widget build(BuildContext context) {
    const stageW = 300.0;
    const stageH = 206.0;
    const center = Offset(150, 150);
    const radius = 115.0;
    final shown = rules.take(9).toList();
    Offset spot(int i) {
      final n = shown.length;
      final a = n == 1 ? math.pi * 1.5 : math.pi + math.pi * i / (n - 1);
      return center + Offset(math.cos(a), math.sin(a)) * radius;
    }

    return SizedBox(
      height: 62 + stageH - 6,
      child: Stack(
        clipBehavior: Clip.none,
        alignment: Alignment.topCenter,
        children: [
          const Positioned(
            top: 30,
            child: PriGlow(width: 330, height: 290, color: Color(0xFFFFE6DA)),
          ),
          Positioned(
            top: 56,
            child: SizedBox(
              width: stageW,
              height: stageH,
              child: Stack(
                clipBehavior: Clip.none,
                children: [
                  if (shown.length > 1)
                    const Positioned.fill(
                      child: CustomPaint(
                        painter: PriArcPainter(center: center, radius: radius),
                      ),
                    ),
                  Positioned(
                    left: center.dx - 80,
                    top: 146 - 80,
                    child: const PriGlow(
                      width: 160,
                      height: 160,
                      color: Color(0x42F75620),
                    ),
                  ),
                  for (var i = 0; i < shown.length; i++)
                    Positioned(
                      left: spot(i).dx - 22,
                      top: spot(i).dy - 22,
                      child: PriDisc(
                        art: shown[i].art,
                        rank: i + 1,
                        must: shown[i].must,
                        size: 44,
                      ),
                    ),
                  const Positioned(left: 118, top: 96, child: _Me()),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// `.ps-ok`: the person's own photo with an orange ring and a tick. With
/// no photo it is the match-rules picture, never someone else's face.
class _Me extends ConsumerWidget {
  const _Me();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final portrait = ref.watch(currentUserPhotoProvider).asData?.value;
    final bytes = portrait?.bytes;
    final url = displayAvatarRef(portrait?.url)?.trim() ?? '';
    Widget? photo;
    if (bytes != null && bytes.isNotEmpty) {
      photo = Image.memory(bytes, fit: BoxFit.cover, gaplessPlayback: true);
    } else if (url.startsWith('data:')) {
      final raw = dataUrlBytes(url);
      if (raw != null) {
        photo = Image.memory(raw, fit: BoxFit.cover, gaplessPlayback: true);
      }
    } else if (url.startsWith('http')) {
      photo = Image.network(
        storageImageUrl(url),
        fit: BoxFit.cover,
        gaplessPlayback: true,
        errorBuilder: (_, _, _) => const _MeArt(),
      );
    } else if (url.startsWith('assets/')) {
      photo = Image.asset(
        url,
        fit: BoxFit.cover,
        errorBuilder: (_, _, _) => const _MeArt(),
      );
    }
    return SizedBox(
      width: 64,
      height: 64,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Container(
            width: 64,
            height: 64,
            decoration: BoxDecoration(
              color: Colors.white,
              shape: BoxShape.circle,
              border: Border.all(color: Colors.white, width: 3),
              boxShadow: const [
                BoxShadow(color: Hz.orange, spreadRadius: 3),
                BoxShadow(
                  color: Color(0x4DD63E12),
                  blurRadius: 16,
                  offset: Offset(0, 10),
                ),
              ],
            ),
            child: ClipOval(child: photo ?? const _MeArt()),
          ),
          Positioned(
            right: -8,
            bottom: -4,
            child: Container(
              width: 28,
              height: 28,
              decoration: BoxDecoration(
                color: Hz.orange,
                shape: BoxShape.circle,
                border: Border.all(color: Colors.white, width: 3),
                boxShadow: const [
                  BoxShadow(
                    color: Color(0x4DD63E12),
                    blurRadius: 8,
                    offset: Offset(0, 4),
                  ),
                ],
              ),
              child: const Icon(
                Icons.check_rounded,
                size: 15,
                color: Colors.white,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _MeArt extends StatelessWidget {
  const _MeArt();

  @override
  Widget build(BuildContext context) {
    return const ColoredBox(
      color: Hz.wash,
      child: Center(child: PriArt('step_rules', width: 46, height: 40)),
    );
  }
}

/// `.ps-g`: four discs a row, centred, with the must-have key under them.
class _RuleGrid extends StatelessWidget {
  const _RuleGrid({required this.rules, required this.onOpen});

  final List<_SavedRule> rules;
  final ValueChanged<String?> onOpen;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14),
          child: LayoutBuilder(
            builder: (context, constraints) {
              final cell = constraints.maxWidth / 4;
              return Wrap(
                alignment: WrapAlignment.center,
                runSpacing: 16,
                children: [
                  for (var i = 0; i < rules.length; i++)
                    SizedBox(
                      width: cell,
                      child: _SummaryRow(
                        rule: rules[i],
                        rank: i + 1,
                        onTap: () => onOpen(rules[i].focus),
                      ),
                    ),
                ],
              );
            },
          ),
        ),
        const SizedBox(height: 16),
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              width: 12,
              height: 12,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                border: Border.all(color: Hz.orange, width: 2),
                boxShadow: const [
                  BoxShadow(color: Color(0xFFFFE1D4), spreadRadius: 2),
                ],
              ),
            ),
            const SizedBox(width: 6),
            Text(
              homiziText(context, 'Orange ring = must-have'),
              style: const TextStyle(
                fontFamily: 'Inter',
                fontSize: 12,
                color: Hz.muted,
              ),
            ),
          ],
        ),
      ],
    );
  }
}

class _SummaryRow extends StatelessWidget {
  const _SummaryRow({
    required this.rule,
    required this.rank,
    required this.onTap,
  });

  final _SavedRule rule;
  final int rank;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: homiziText(
        context,
        '$rank. ${rule.label}. ${rule.must ? 'Must have' : 'Flexible'}',
      ),
      excludeSemantics: true,
      child: GestureDetector(
        key: Key('priority-summary-${rule.key}'),
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: Column(
          children: [
            PriDisc(art: rule.art, rank: rank, must: rule.must),
            const SizedBox(height: 7),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 2),
              child: Text(
                homiziText(context, rule.label),
                textAlign: TextAlign.center,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontFamily: 'Inter',
                  fontSize: 12,
                  height: 1.25,
                  fontWeight: FontWeight.w600,
                  color: rule.answered ? Hz.ink : Hz.accent,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
