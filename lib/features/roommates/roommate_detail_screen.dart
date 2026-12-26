import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:homizi/core/l10n/translate.dart';
import 'package:homizi/core/theme/homizi_colors.dart';
import 'package:homizi/core/widgets/homizi_back.dart';
import 'package:homizi/core/widgets/state_views.dart';
import 'package:homizi/features/browse/browse_place.dart';
import 'package:homizi/features/demo/demo_success.dart';
import 'package:homizi/features/likes/social_graph_controller.dart';
import 'package:homizi/features/profile/profile_deep_page.dart';
import 'package:homizi/features/roommates/domain/roommate_seeker.dart';
import 'package:homizi/features/roommates/roommate_gateway.dart';
import 'package:homizi/features/roommates/roommate_providers.dart';
import 'package:homizi/features/shell/min_touch.dart';
import 'package:homizi/ui/kit/handoff_layout.dart';
import 'package:homizi/ui/kit/homizi_skeleton.dart';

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
                child: Row(
                  children: [
                    SizedBox(
                      width: 56,
                      height: 54,
                      child: OutlinedButton(
                        key: const Key('flatmate-pass'),
                        style: OutlinedButton.styleFrom(
                          padding: EdgeInsets.zero,
                          foregroundColor: HomiziColors.ink,
                          side: const BorderSide(
                            color: HomiziColors.line,
                            width: 1.5,
                          ),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(16),
                          ),
                        ),
                        onPressed: _busy
                            ? null
                            : () => unawaited(_act(pass: true)),
                        child: Semantics(
                          label: homiziText(context, 'Pass'),
                          child: const Icon(Icons.close, size: 22),
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: HandoffCta(
                        buttonKey: const Key('flatmate-interested'),
                        icon: Icons.favorite_border,
                        label: homiziText(
                          context,
                          'Like ${_firstName(seeker.name)}',
                        ),
                        busy: _busy,
                        onPressed: _busy
                            ? null
                            : () => unawaited(_act(pass: false)),
                      ),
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
      return const ProfileSkeleton();
    }
    if (_error != null || seeker == null) {
      return ErrorState(
        title: 'Profile unavailable',
        message: _error ?? 'This person is not available.',
        onRetry: _load,
      );
    }
    final city = ref.watch(feedCityProvider).trim();
    if (city.isEmpty || !samePlaceCity(city, seeker.traits.city)) {
      return const Center(
        child: Padding(
          padding: EdgeInsets.all(24),
          child: Text(
            'This profile is outside your city.',
            textAlign: TextAlign.center,
          ),
        ),
      );
    }
    final min = seeker.traits.budgetMinInr;
    final max = seeker.traits.budgetMaxInr;
    final graph = ref.watch(socialGraphProvider).asData?.value;
    return ProfileDeepPage(
      own: false,
      matched:
          graph != null && graph.live && graph.matchedWith(seeker.id, city),
      name: seeker.name,
      occupation: seeker.profession,
      city: seeker.traits.city,
      photoRef: seeker.photoRef,
      subjectUserId: seeker.id,
      life: _howTheyLive(seeker),
      quote: seeker.bio,
      moving: seeker.traits.moveIn == null ? '' : seeker.moveInLabel,
      budgetLabel: min == null && max == null ? '' : seeker.budgetLabel,
      areas: seeker.traits.localities.join(', '),
      idVerified: seeker.trust.anyIdentity,
    );
  }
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

String _firstName(String name) {
  final trimmed = name.trim();
  if (trimmed.isEmpty) {
    return 'them';
  }
  return trimmed.split(RegExp(r'\s+')).first;
}
