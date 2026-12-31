import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:homizi/core/l10n/translate.dart';
import 'package:homizi/core/routing/route_paths.dart';
import 'package:homizi/core/widgets/listing_widgets.dart';
import 'package:homizi/core/widgets/state_views.dart';
import 'package:homizi/features/fit/fit_providers.dart';
import 'package:homizi/features/fit/fit_result.dart';
import 'package:homizi/features/fit/why_this_match_sheet.dart';
import 'package:homizi/features/homi_house/homi_house_routes.dart';
import 'package:homizi/features/roommates/domain/roommate_seeker.dart';
import 'package:homizi/features/roommates/roommate_gateway.dart';
import 'package:homizi/features/roommates/roommate_providers.dart';
import 'package:homizi/features/shell/min_touch.dart';
import 'package:homizi/ui/design/hz.dart';
import 'package:homizi/ui/design/hz_audit_tenant.dart';
import 'package:homizi/ui/design/hz_social.dart';
import 'package:homizi/ui/kit/handoff_layout.dart';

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

  /// The flatmate_fit sheet: the same score and reasons as the deck card,
  /// the profile and the chat. Nothing is scored on the device.
  Future<void> _score(RoommateSeeker seeker) async {
    FitResult? fit;
    try {
      fit = await ref.read(flatmateFitProvider(seeker.id).future);
    } on Object {
      fit = null;
    }
    if (!mounted) {
      return;
    }
    if (fit == null || !fit.hasScore) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            homiziText(context, 'No HOMIZI fit for this person yet.'),
          ),
        ),
      );
      return;
    }
    await showWhyThisMatch(context, fit);
  }

  @override
  Widget build(BuildContext context) {
    return MinTouchScope(
      child: Scaffold(
        key: const Key('flatmate-mutual-screen'),
        backgroundColor: Colors.white,
        body: SafeArea(
          bottom: false,
          child: Column(
            children: [
              HzTitleBar(
                plain: 'Mutual',
                italic: 'interest',
                subtitle: 'You both said yes',
                onBack: () => handoffLeave(context),
              ),
              Expanded(child: _body()),
            ],
          ),
        ),
      ),
    );
  }

  Widget _body() {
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
    if (_rows.isEmpty) {
      return SingleChildScrollView(
        padding: const EdgeInsets.only(bottom: 110),
        child: HzEmptyPage(
          art: 'splash_flatmates',
          badge: 'Mutual interest',
          title: 'No mutual interest',
          italic: 'yet',
          body:
              'When you and someone else are both interested, they show up here. Contact stays hidden.',
          steps: const [
            ('role_flatmate', 'Say yes', 'Tap Interested on people you like'),
            ('scene_chat', 'They say yes', 'You both show up here'),
            ('scene_verified', 'Chat safely', 'Contact stays hidden'),
          ],
          cta: 'See roommates',
          onCta: () => context.go(RoutePaths.roommates),
        ),
      );
    }
    final first = _first(_rows.first.name);
    return ListView(
      key: const Key('flatmate-mutual-list'),
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 110),
      children: [
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(20),
            gradient: const LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [Color(0xFFFFF1EB), Colors.white],
              stops: [0, 0.8],
            ),
            border: Border.all(color: const Color(0xFFF5DDD0)),
          ),
          child: Row(
            children: [
              const HzArt('scene_verified', size: 60),
              const SizedBox(width: 12),
              Expanded(
                child: Text.rich(
                  TextSpan(
                    children: [
                      TextSpan(
                        text: homiziText(
                          context,
                          _rows.length == 1
                              ? '$first liked you back. '
                              : '$first and ${_rows.length - 1} more liked you back. ',
                        ),
                        style: const TextStyle(fontWeight: FontWeight.w700),
                      ),
                      TextSpan(
                        text: homiziText(
                          context,
                          'Contact stays hidden until you both share.',
                        ),
                      ),
                    ],
                  ),
                  style: const TextStyle(fontSize: 13.5, color: Hz.ink),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        DecoratedBox(
          decoration: Hz.card(),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 4),
            child: Column(
              children: [
                for (var i = 0; i < _rows.length; i++)
                  _MutualRow(
                    seeker: _rows[i],
                    divider: i != _rows.length - 1,
                    onTap: () => unawaited(_score(_rows[i])),
                    onSayHi: () =>
                        context.push(RoutePaths.flatmatePerson(_rows[i].id)),
                  ),
              ],
            ),
          ),
        ),
        const Padding(
          padding: EdgeInsets.fromLTRB(0, 22, 0, 10),
          child: Text(
            'Moving in together?',
            style: TextStyle(
              fontFamily: 'PlusJakartaSans',
              fontSize: 18,
              fontWeight: FontWeight.w800,
              color: Hz.ink,
            ),
          ),
        ),
        _PromptCard(
          cardKey: const Key('mutual-split-rent'),
          art: 'fee_fixed',
          title: 'Split the rent',
          line: 'Fairly by room and bathroom',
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
        const SizedBox(height: 12),
        _PromptCard(
          cardKey: const Key('mutual-homi-house'),
          art: 'glass_flatmates',
          title: 'Start a HOMI house',
          line: 'Pick who sleeps where and share one code',
          onTap: () => context.push(HomiHouseRoutes.create),
        ),
      ],
    );
  }
}

class _MutualRow extends ConsumerWidget {
  const _MutualRow({
    required this.seeker,
    required this.divider,
    required this.onTap,
    required this.onSayHi,
  });

  final RoommateSeeker seeker;
  final bool divider;
  final VoidCallback onTap;
  final VoidCallback onSayHi;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // Canvas: "94% HOMIZI Fit · Wadgaon Sheri", the area, else the city.
    final locality = seeker.localityLabel.split(',').first.trim();
    final city = locality.isNotEmpty ? locality : seeker.traits.city.trim();
    // flatmate_fit, the one score per pair shown everywhere.
    final fit = watchFlatmateFit(ref, seeker.id);
    final score = fit != null && fit.hasScore ? fit.score : null;
    final line = [
      if (score != null) '$score% HOMIZI Fit',
      if (city.isNotEmpty) city,
    ].join(' · ');
    return InkWell(
      key: Key('mutual-row-${seeker.id}'),
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        decoration: BoxDecoration(
          border: divider
              ? const Border(bottom: BorderSide(color: Color(0xFFF0EBE6)))
              : null,
        ),
        child: Row(
          children: [
            PersonPhoto(
              name: seeker.name,
              photoRef: seeker.photoRef,
              diameter: 48,
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    _first(seeker.name),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                      color: Hz.ink,
                    ),
                  ),
                  if (line.isNotEmpty)
                    Text(
                      homiziText(context, line),
                      style: const TextStyle(fontSize: 12.5, color: Hz.muted),
                    ),
                ],
              ),
            ),
            const SizedBox(width: 10),
            HzPeachPill(
              label: 'Say hi',
              pillKey: Key('mutual-say-hi-${seeker.id}'),
              onTap: onSayHi,
            ),
          ],
        ),
      ),
    );
  }
}

/// A canvas prompt card: art, a bold line, a muted line and a chevron.
class _PromptCard extends StatelessWidget {
  const _PromptCard({
    required this.cardKey,
    required this.art,
    required this.title,
    required this.line,
    required this.onTap,
  });

  final Key cardKey;
  final String art;
  final String title;
  final String line;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      key: cardKey,
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: Hz.card(),
        child: Row(
          children: [
            HzArt(art, size: 50),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    homiziText(context, title),
                    style: const TextStyle(
                      fontWeight: FontWeight.w700,
                      color: Hz.ink,
                    ),
                  ),
                  Text(
                    homiziText(context, line),
                    style: const TextStyle(fontSize: 12.5, color: Hz.muted),
                  ),
                ],
              ),
            ),
            const Icon(Icons.chevron_right_rounded, color: Hz.muted),
          ],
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
