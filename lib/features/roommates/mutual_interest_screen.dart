import 'dart:async';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:homizi/core/l10n/translate.dart';
import 'package:homizi/core/routing/route_paths.dart';
import 'package:homizi/core/theme/homizi_colors.dart';
import 'package:homizi/core/widgets/current_user_avatar.dart';
import 'package:homizi/core/widgets/homizi_back.dart';
import 'package:homizi/core/widgets/listing_widgets.dart';
import 'package:homizi/core/widgets/state_views.dart';
import 'package:homizi/features/roommates/compatibility_sheet.dart';
import 'package:homizi/features/roommates/domain/roommate_seeker.dart';
import 'package:homizi/features/roommates/domain/roommate_traits.dart';
import 'package:homizi/features/roommates/roommate_gateway.dart';
import 'package:homizi/features/roommates/roommate_providers.dart';
import 'package:homizi/features/shell/min_touch.dart';
import 'package:homizi/ui/kit/handoff_layout.dart';
import 'package:homizi/ui/kit/handoff_widgets.dart';
import 'package:homizi/ui/kit/homizi_animation.dart';
import 'package:homizi/ui/kit/homizi_sheet.dart';

class MutualInterestScreen extends ConsumerStatefulWidget {
  const MutualInterestScreen({super.key});

  @override
  ConsumerState<MutualInterestScreen> createState() =>
      _MutualInterestScreenState();
}

class _MutualInterestScreenState extends ConsumerState<MutualInterestScreen> {
  var _rows = const <RoommateSeeker>[];
  var _loading = true;
  String? _error;
  var _index = 0;

  @override
  void initState() {
    super.initState();
    unawaited(_load());
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final rows = await ref.read(roommateGatewayProvider).mutual();
      if (!mounted) {
        return;
      }
      setState(() {
        _rows = rows;
        _loading = false;
        _index = 0;
      });
    } on RoommateFailure catch (error) {
      if (!mounted) {
        return;
      }
      setState(() {
        _loading = false;
        _error = error.message;
      });
    }
  }

  Future<void> _score(RoommateSeeker seeker) async {
    try {
      final score = await ref.read(roommateGatewayProvider).breakdown(seeker);
      if (!mounted) {
        return;
      }
      await showHomiziSheet<void>(
        context: context,
        isScrollControlled: true,
        backgroundColor: HomiziColors.white,
        builder: (context) =>
            RoommateBreakdownSheet(seeker: seeker, score: score),
      );
    } on RoommateFailure catch (error) {
      if (!mounted) {
        return;
      }
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(homiziText(context, error.message))),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final ready = !_loading && _error == null && _rows.isNotEmpty;
    final seeker = ready ? _rows[_index.clamp(0, _rows.length - 1)] : null;
    return MinTouchScope(
      child: HandoffScaffold(
        scaffoldKey: const Key('flatmate-mutual-screen'),
        backgroundColor: ready ? HomiziColors.ink : HomiziColors.soft,
        bar: ready
            ? null
            : HandoffBar(
                title: homiziText(context, 'Mutual interest'),
                leading: const HomiziBackButton(),
              ),
        bottom: seeker == null
            ? null
            : HandoffBottomBar(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    HandoffCta(
                      label: homiziText(
                        context,
                        'Say hi to ${_first(seeker.name)}',
                      ),
                      onPressed: () =>
                          context.push(RoutePaths.flatmatePerson(seeker.id)),
                    ),
                    const SizedBox(height: 10),
                    HandoffSecondaryCta(
                      label: homiziText(context, 'Keep swiping'),
                      onPressed: () => context.go(RoutePaths.roommates),
                    ),
                  ],
                ),
              ),
        body: _body(seeker),
      ),
    );
  }

  Widget _body(RoommateSeeker? seeker) {
    if (_loading) {
      return const LoadingState(message: 'Checking mutual interest…');
    }
    if (_error != null) {
      return ErrorState(
        title: 'Interest did not load',
        message: _error!,
        onRetry: _load,
      );
    }
    if (seeker == null) {
      return EmptyState(
        title: 'No mutual interest yet',
        animation: HomiziAnim.emptyMatches,
        message:
            'When you and someone else are both interested, they show up here. Contact stays hidden.',
        actionLabel: 'See roommates',
        onAction: () => context.go(RoutePaths.roommates),
      );
    }
    final portrait = ref.watch(currentUserPhotoProvider).asData?.value;
    return Column(
      key: const Key('flatmate-mutual-list'),
      children: [
        Expanded(
          child: _Celebration(
            seeker: seeker,
            you: portrait,
            onScore: () => unawaited(_score(seeker)),
          ),
        ),
        Material(
          color: HomiziColors.ink,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
            child: Column(
              children: [
                _SplitRentPrompt(
                  onTap: () => context.push(
                    Uri(
                      path: RoutePaths.rentSplit,
                      queryParameters: {
                        'with': [
                          for (final row in _rows.take(5))
                            row.name.trim().split(' ').first,
                        ].join(','),
                      },
                    ).toString(),
                  ),
                ),
                if (_rows.length > 1) ...[
                  const SizedBox(height: 10),
                  SizedBox(
                    height: 36,
                    child: ListView.separated(
                      scrollDirection: Axis.horizontal,
                      itemCount: _rows.length,
                      separatorBuilder: (context, index) =>
                          const SizedBox(width: 8),
                      itemBuilder: (context, index) {
                        final row = _rows[index];
                        final selected = index == _index;
                        return HandoffPill(
                          label: _first(row.name),
                          tone: selected
                              ? HandoffTone.accent
                              : HandoffTone.neutral,
                          onTap: () => setState(() => _index = index),
                        );
                      },
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class _Celebration extends StatelessWidget {
  const _Celebration({
    required this.seeker,
    required this.you,
    required this.onScore,
  });

  final RoommateSeeker seeker;
  final CurrentUserPortrait? you;
  final VoidCallback onScore;

  @override
  Widget build(BuildContext context) {
    final chips = _lifeChips(seeker.traits);
    final first = _first(seeker.name);
    final fit = seeker.score > 0 ? '${seeker.score}% Homizi Fit.' : '';
    return Stack(
      fit: StackFit.expand,
      children: [
        const ColoredBox(color: HomiziColors.ink),
        SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(24, 12, 24, 8),
            child: Column(
              children: [
                Align(
                  alignment: Alignment.centerLeft,
                  child: IconButton(
                    tooltip: homiziText(context, 'Back'),
                    onPressed: () => handoffLeave(context),
                    icon: const Icon(Icons.close, color: HomiziColors.white),
                  ),
                ),
                const Spacer(),
                HandoffPop(
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      _Face(name: 'You', photoRef: you?.url, bytes: you?.bytes),
                      Transform.translate(
                        offset: const Offset(-20, 0),
                        child: _Face(
                          name: seeker.name,
                          photoRef: seeker.photoRef,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 16),
                Text(
                  homiziText(context, 'You both said yes!'),
                  textAlign: TextAlign.center,
                  style: handoffHeadline.copyWith(
                    color: HomiziColors.white,
                    fontSize: 30,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  homiziText(
                    context,
                    fit.isEmpty
                        ? '$first liked you back.'
                        : '$first liked you back. $fit',
                  ),
                  textAlign: TextAlign.center,
                  style: handoffBody.copyWith(
                    color: HomiziColors.white,
                    fontSize: 16,
                  ),
                ),
                TextButton(
                  onPressed: onScore,
                  child: Text(
                    homiziText(context, 'Compatibility'),
                    style: handoffLabel.copyWith(color: HomiziColors.white),
                  ),
                ),
                if (chips.isNotEmpty) ...[
                  const SizedBox(height: 12),
                  Wrap(
                    alignment: WrapAlignment.center,
                    spacing: 6,
                    runSpacing: 6,
                    children: [
                      for (final chip in chips)
                        HandoffPill(label: chip, tone: HandoffTone.success),
                    ],
                  ),
                ],
                const Spacer(),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class _Face extends StatelessWidget {
  const _Face({required this.name, this.photoRef, this.bytes});

  final String name;
  final String? photoRef;
  final Uint8List? bytes;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        border: Border.all(color: HomiziColors.white, width: 4),
      ),
      child: ClipOval(
        child: SizedBox(
          width: 96,
          height: 96,
          child: PersonPhoto(name: name, photoRef: photoRef, bytes: bytes),
        ),
      ),
    );
  }
}

/// Moving in with a mutual match? Open the rent split with their names.
class _SplitRentPrompt extends StatelessWidget {
  const _SplitRentPrompt({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: HomiziColors.white,
      borderRadius: BorderRadius.circular(16),
      child: InkWell(
        key: const Key('mutual-split-rent'),
        borderRadius: BorderRadius.circular(16),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Row(
            children: [
              const IconTile(
                icon: Icons.calculate_outlined,
                meaning: IconTileMeaning.money,
                label: 'Split the rent',
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      homiziText(context, 'Moving in together?'),
                      style: handoffBody.copyWith(fontWeight: FontWeight.w700),
                    ),
                    Text(
                      homiziText(
                        context,
                        'Split the rent fairly by room and bathroom.',
                      ),
                      style: handoffLabel,
                    ),
                  ],
                ),
              ),
              const Icon(Icons.chevron_right, color: HomiziColors.muted),
            ],
          ),
        ),
      ),
    );
  }
}

String _first(String name) {
  final trimmed = name.trim();
  if (trimmed.isEmpty) {
    return 'them';
  }
  return trimmed.split(' ').first;
}

List<String> _lifeChips(RoommateTraits traits) {
  final chips = <String>[];
  final food = _food(traits.food);
  if (food != null) {
    chips.add(food);
  }
  final smoke = _smoke(traits.smoking);
  if (smoke != null) {
    chips.add(smoke);
  }
  final sleep = _sleep(traits.sleep);
  if (sleep != null) {
    chips.add(sleep);
  }
  return chips;
}

String? _food(String? value) {
  return switch (value) {
    'veg' => 'Vegetarian',
    'eggetarian' => 'Eggetarian',
    'non_veg' => 'Non-vegetarian',
    _ => null,
  };
}

String? _smoke(String? value) {
  return switch (value) {
    'never' => 'Non-smoker',
    'sometimes' => 'Smokes sometimes',
    'regularly' => 'Smokes',
    _ => null,
  };
}

String? _sleep(String? value) {
  return switch (value) {
    'early' => 'Early riser',
    'night' => 'Night owl',
    'flexible' => 'Flexible sleep',
    _ => null,
  };
}
