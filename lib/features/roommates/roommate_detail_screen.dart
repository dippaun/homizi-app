import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:homizi/core/l10n/translate.dart';
import 'package:homizi/core/routing/route_paths.dart';
import 'package:homizi/core/theme/homizi_colors.dart';
import 'package:homizi/core/widgets/homizi_back.dart';
import 'package:homizi/core/widgets/listing_widgets.dart';
import 'package:homizi/core/widgets/state_views.dart';
import 'package:homizi/features/demo/demo_success.dart';
import 'package:homizi/features/roommates/compatibility_sheet.dart';
import 'package:homizi/features/roommates/domain/roommate_seeker.dart';
import 'package:homizi/features/roommates/roommate_card.dart';
import 'package:homizi/features/roommates/roommate_gateway.dart';
import 'package:homizi/features/roommates/roommate_providers.dart';
import 'package:homizi/features/shell/min_touch.dart';
import 'package:homizi/features/trust/trust_badge_row.dart';
import 'package:homizi/ui/kit/handoff_layout.dart';

class RoommateDetailScreen extends ConsumerStatefulWidget {
  const RoommateDetailScreen({required this.seekerId, super.key});

  final String seekerId;

  @override
  ConsumerState<RoommateDetailScreen> createState() =>
      _RoommateDetailScreenState();
}

class _RoommateDetailScreenState extends ConsumerState<RoommateDetailScreen> {
  RoommateSeeker? _seeker;
  var _loading = true;
  String? _error;
  var _busy = false;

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
      final seeker = await ref
          .read(roommateGatewayProvider)
          .byId(widget.seekerId);
      if (!mounted) {
        return;
      }
      setState(() {
        _seeker = seeker;
        _loading = false;
        if (seeker == null) {
          _error = 'This person is not available.';
        }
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

  Future<void> _score() async {
    final seeker = _seeker;
    if (seeker == null) {
      return;
    }
    try {
      final score = await ref.read(roommateGatewayProvider).breakdown(seeker);
      if (!mounted) {
        return;
      }
      await showModalBottomSheet<void>(
        context: context,
        isScrollControlled: true,
        backgroundColor: HomiziColors.white,
        builder: (context) =>
            RoommateBreakdownSheet(seeker: seeker, score: score),
      );
    } on RoommateFailure catch (error) {
      _note(error.message);
    }
  }

  Future<void> _act({required bool pass}) async {
    final seeker = _seeker;
    if (seeker == null || _busy) {
      return;
    }
    setState(() => _busy = true);
    try {
      final gateway = ref.read(roommateGatewayProvider);
      final message = pass
          ? await gateway.pass(seeker)
          : await gateway.like(seeker);
      if (!mounted) {
        return;
      }
      if (!pass && demoModeOn(ref)) {
        setState(() => _busy = false);
        openDemoSuccess(
          context,
          title: 'Interest sent',
          detail: 'This flatmate can see your interest in the demo.',
        );
        return;
      }
      setState(() => _busy = false);
      _note(message);
    } on RoommateFailure catch (error) {
      if (!mounted) {
        return;
      }
      if (!pass && demoModeOn(ref)) {
        setState(() => _busy = false);
        openDemoSuccess(
          context,
          title: 'Interest sent',
          detail: 'This flatmate can see your interest in the demo.',
        );
        return;
      }
      setState(() => _busy = false);
      _note(error.message);
    }
  }

  void _note(String message) {
    final messenger = ScaffoldMessenger.of(context);
    messenger.removeCurrentSnackBar();
    messenger.showSnackBar(
      SnackBar(content: Text(homiziText(context, message))),
    );
  }

  @override
  Widget build(BuildContext context) {
    final seeker = _seeker;
    final ready = !_loading && _error == null && seeker != null;
    return MinTouchScope(
      child: HandoffScaffold(
        scaffoldKey: const Key('flatmate-person'),
        bar: ready
            ? null
            : HandoffBar(
                title: homiziText(context, seeker?.name ?? 'Roommate'),
                leading: const HomiziBackButton(),
              ),
        bottom: ready
            ? HandoffBottomBar(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    HandoffCta(
                      buttonKey: const Key('flatmate-interested'),
                      label: homiziText(context, 'Interested'),
                      busy: _busy,
                      onPressed: _busy
                          ? null
                          : () => unawaited(_act(pass: false)),
                    ),
                    const SizedBox(height: 8),
                    HandoffSecondaryCta(
                      buttonKey: const Key('flatmate-pass'),
                      label: homiziText(context, 'Pass'),
                      onPressed: _busy
                          ? null
                          : () => unawaited(_act(pass: true)),
                    ),
                  ],
                ),
              )
            : null,
        body: _body(seeker),
      ),
    );
  }

  Widget _body(RoommateSeeker? seeker) {
    if (_loading) {
      return const LoadingState(message: 'Opening this profile…');
    }
    if (_error != null || seeker == null) {
      return ErrorState(
        title: 'Profile unavailable',
        message: _error ?? 'This person is not available.',
        onRetry: _load,
      );
    }
    final lives = _howTheyLive(seeker);
    final looking = _lookingFor(seeker);
    final role = [
      if (seeker.profession.trim().isNotEmpty) seeker.profession.trim(),
      if (seeker.localityLabel.trim().isNotEmpty) seeker.localityLabel.trim(),
    ].join(' · ');
    return ListView(
      padding: EdgeInsets.zero,
      children: [
        SizedBox(
          height: 360,
          child: Stack(
            fit: StackFit.expand,
            children: [
              PersonPhoto(name: seeker.name, photoRef: seeker.photoRef),
              const IgnorePointer(
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [Color(0x00171A21), Color(0xC7171A21)],
                      stops: [0.4, 1],
                    ),
                  ),
                ),
              ),
              Positioned(
                top: MediaQuery.paddingOf(context).top + 4,
                left: 4,
                child: const HomiziBackButton(),
              ),
              Positioned(
                left: 16,
                right: 16,
                bottom: 16,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      seeker.age > 0
                          ? '${seeker.name}, ${seeker.age}'
                          : seeker.name,
                      style: handoffHeadline.copyWith(
                        color: HomiziColors.white,
                        fontSize: 26,
                      ),
                    ),
                    if (role.isNotEmpty)
                      Text(
                        role,
                        style: handoffLabel.copyWith(color: HomiziColors.white),
                      ),
                    if (seeker.trust.anyIdentity) ...[
                      const SizedBox(height: 8),
                      const HandoffPill(
                        label: 'Verified',
                        tone: HandoffTone.success,
                        icon: Icons.verified_outlined,
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 24),
          child: Column(
            children: [
              if (seeker.score > 0)
                HandoffSection(
                  child: Row(
                    children: [
                      CompatibilityChip(
                        seekerId: seeker.id,
                        score: seeker.score,
                        onPressed: _score,
                      ),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              homiziText(context, 'Homizi Fit with you'),
                              style: handoffBody.copyWith(
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            Text(
                              homiziText(context, 'From the answers you share'),
                              style: handoffLabel,
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              if (seeker.trust.anyIdentity) ...[
                const SizedBox(height: 12),
                IdentityBadgeRow(badges: seeker.trust),
              ],
              if (lives.isNotEmpty) ...[
                const SizedBox(height: 12),
                HandoffSection(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        homiziText(context, 'How ${_first(seeker.name)} lives'),
                        style: handoffSectionTitle.copyWith(fontSize: 17),
                      ),
                      const SizedBox(height: 8),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: [
                          for (final line in lives)
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 10,
                              ),
                              decoration: BoxDecoration(
                                color: HomiziColors.soft,
                                borderRadius: BorderRadius.circular(12),
                              ),
                              child: Text(
                                line,
                                style: handoffBody.copyWith(
                                  fontWeight: FontWeight.w600,
                                  fontSize: 14,
                                ),
                              ),
                            ),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
              if (looking.isNotEmpty) ...[
                const SizedBox(height: 12),
                HandoffSection(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        homiziText(context, 'Looking for'),
                        style: handoffSectionTitle.copyWith(fontSize: 17),
                      ),
                      const SizedBox(height: 8),
                      Text(looking, style: handoffLabel.copyWith(fontSize: 14)),
                    ],
                  ),
                ),
              ],
              const SizedBox(height: 12),
              HandoffSecondaryCta(
                buttonKey: const Key('flatmate-compatibility'),
                label: homiziText(context, 'Compatibility'),
                onPressed: _score,
              ),
              const SizedBox(height: 8),
              HandoffSecondaryCta(
                buttonKey: const Key('flatmate-open-chats'),
                label: homiziText(context, 'Chats'),
                onPressed: () => context.go(RoutePaths.matches),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

String _first(String name) {
  final trimmed = name.trim();
  if (trimmed.isEmpty) {
    return 'they';
  }
  return trimmed.split(' ').first;
}

List<String> _howTheyLive(RoommateSeeker seeker) {
  final traits = seeker.traits;
  return [
    switch (traits.food) {
      'veg' => 'Vegetarian',
      'eggetarian' => 'Eggetarian',
      'non_veg' => 'Non-vegetarian',
      _ => '',
    },
    switch (traits.smoking) {
      'never' => 'Non-smoker',
      'sometimes' => 'Smokes sometimes',
      'regularly' => 'Smokes',
      _ => '',
    },
    switch (traits.sleep) {
      'early' => 'Early riser',
      'night' => 'Night owl',
      'flexible' => 'Flexible sleep',
      _ => '',
    },
    switch (traits.cleanliness) {
      5 || 4 => 'Very tidy',
      3 => 'Tidy',
      1 || 2 => 'Relaxed about tidying',
      _ => '',
    },
    if (traits.pets == 'none') 'No pets',
    if (traits.pets == 'has') 'Has pets',
    if (traits.pets == 'ok') 'Pets are ok',
  ].where((line) => line.isNotEmpty).toList();
}

String _lookingFor(RoommateSeeker seeker) {
  final thoughts = seeker.traits.thoughts.trim();
  final bio = seeker.bio.trim();
  final bits = <String>[
    if (thoughts.isNotEmpty) thoughts,
    if (bio.isNotEmpty && bio != thoughts) bio,
    if (seeker.localityLabel.trim().isNotEmpty) seeker.localityLabel,
    if (seeker.budgetLabel != 'Budget not set') seeker.budgetLabel,
    if (seeker.traits.moveIn != null) seeker.moveInLabel,
  ];
  return bits.join(' · ');
}
