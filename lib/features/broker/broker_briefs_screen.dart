import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:homizi/core/format/inr.dart';
import 'package:homizi/core/l10n/translate.dart';
import 'package:homizi/core/routing/route_paths.dart';
import 'package:homizi/features/broker/broker_page.dart';
import 'package:homizi/features/chat/open_profile_chat.dart';
import 'package:homizi/features/requirements/domain/requirement_draft.dart';
import 'package:homizi/features/roles/seeker_match.dart';
import 'package:homizi/features/roles/seeker_providers.dart';
import 'package:homizi/ui/design/hz.dart';
import 'package:homizi/ui/design/hz_owner.dart';
import 'package:homizi/ui/design/hz_social.dart';
import 'package:homizi/ui/kit/kit.dart';

class BrokerBriefsScreen extends ConsumerStatefulWidget {
  const BrokerBriefsScreen({super.key});

  @override
  ConsumerState<BrokerBriefsScreen> createState() => _BrokerBriefsScreenState();
}

class _BrokerBriefsScreenState extends ConsumerState<BrokerBriefsScreen> {
  SeekerMatchPage? _page;
  String? _error;
  var _loading = true;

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
      final page = await ref.read(seekerMatchGatewayProvider).load();
      if (!mounted) {
        return;
      }
      setState(() {
        _page = page;
        _loading = false;
      });
    } catch (error) {
      if (!mounted) {
        return;
      }
      setState(() {
        _error = 'The seeker list could not be loaded.';
        _loading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final page = _page;
    final areas = <String>{
      for (final seeker in page?.seekers ?? const <SeekerMatch>[])
        ...seeker.localities.where((item) => item.trim().isNotEmpty),
    };
    return Scaffold(
      key: const Key('broker-briefs-screen'),
      backgroundColor: Colors.white,
      body: SafeArea(
        bottom: false,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            HzTitleBar(
              plain: 'Tenant',
              italic: 'briefs',
              subtitle: 'In your areas',
              onBack: () => handoffLeave(context),
            ),
            Expanded(
              child: _loading
                  ? const Center(child: CircularProgressIndicator())
                  : ListView(
                      padding: const EdgeInsets.fromLTRB(20, 8, 20, 110),
                      children: [
                        if (areas.isNotEmpty) ...[
                          Wrap(
                            spacing: 6,
                            runSpacing: 6,
                            children: [
                              for (final area in areas)
                                HzFitPill(label: area, art: 'step_areas'),
                            ],
                          ),
                          const SizedBox(height: 10),
                        ],
                        Text(
                          homiziText(
                            context,
                            page?.basis ??
                                'Briefs from people who opted in. Phone numbers stay hidden.',
                          ),
                          style: const TextStyle(
                            fontSize: 12.5,
                            color: Hz.muted,
                            height: 1.4,
                          ),
                        ),
                        const SizedBox(height: 12),
                        if (_error != null)
                          HzEmptyLine(
                            _error!,
                            key: const Key('broker-briefs-error'),
                            art: 'live_any',
                            title: 'Briefs did not load',
                          )
                        else if (page == null || page.seekers.isEmpty)
                          HzEmptyPage(
                            key: const Key('broker-briefs-empty'),
                            art: 'live_any',
                            badge: 'Seekers searching now',
                            title: 'No briefs',
                            italic: 'yet',
                            body:
                                'No discoverable briefs match your listings yet. Add homes in more areas to see more seekers.',
                            steps: const [
                              ('step_areas', 'Pick areas', 'Where you work'),
                              ('home_flat', 'Add listings', 'Homes you manage'),
                              ('live_any', 'Get briefs', 'Matched seekers'),
                            ],
                            cta: 'Manage listings',
                            onCta: () => context.go(RoutePaths.brokerListings),
                          ),
                        for (final seeker
                            in page?.seekers ?? const <SeekerMatch>[])
                          _BriefCard(
                            seeker: seeker,
                            onOpen: () => context.push(
                              RoutePaths.brokerBrief(seeker.requirementId),
                            ),
                            onMessage: seeker.userId.isEmpty
                                ? null
                                : () => unawaited(
                                    openProfileChat(
                                      context,
                                      ref,
                                      otherUserId: seeker.userId,
                                      name: seeker.displayName,
                                      listingTitle: 'Requirement brief',
                                    ),
                                  ),
                          ),
                        const SizedBox(height: 4),
                        const HzNote(
                          'Tenant numbers stay hidden until they reply to you.',
                        ),
                        const SizedBox(height: 12),
                        HzCardButton(
                          buttonKey: const Key('broker-briefs-listings'),
                          label: 'Manage listings',
                          onPressed: () =>
                              context.go(RoutePaths.brokerListings),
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

class _BriefCard extends StatelessWidget {
  const _BriefCard({
    required this.seeker,
    required this.onOpen,
    required this.onMessage,
  });

  final SeekerMatch seeker;
  final VoidCallback onOpen;

  /// Null when the seeker's account is unknown: no Message button.
  final VoidCallback? onMessage;

  @override
  Widget build(BuildContext context) {
    final where = [
      if (seeker.roomType.trim().isNotEmpty) seeker.roomType.trim(),
      ...seeker.localities.where((item) => item.trim().isNotEmpty),
      if (seeker.city.trim().isNotEmpty) seeker.city.trim(),
    ].join(' · ');
    final budget = seeker.budgetMinInr > 0 || seeker.budgetMaxInr > 0
        ? '${formatInr(seeker.budgetMinInr)}–${formatInr(seeker.budgetMaxInr)}'
        : '';
    return BrokerTapCard(
      cardKey: Key('broker-brief-card-${seeker.requirementId}'),
      onTap: onOpen,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              HzRing(photo: '', name: seeker.displayName, size: 50),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      seeker.displayName,
                      style: Hz.display.copyWith(
                        fontSize: 16,
                        letterSpacing: 0,
                      ),
                    ),
                    if (where.isNotEmpty)
                      Text(
                        where,
                        style: const TextStyle(
                          fontSize: 12.5,
                          color: Hz.muted,
                        ),
                      ),
                  ],
                ),
              ),
              // The database score, the same one the chat header shows. No
              // pill until the database has a real score for this seeker.
              if (seeker.matchPercent case final percent?)
                HzFitPill(
                  key: Key('broker-brief-fit-${seeker.requirementId}'),
                  label: '$percent% Fit',
                  strong: true,
                ),
            ],
          ),
          if (budget.isNotEmpty) ...[
            const SizedBox(height: 10),
            Align(
              alignment: Alignment.centerLeft,
              child: HzFitPill(label: budget, art: 'fee_fixed'),
            ),
          ],
          if (onMessage != null) ...[
            const SizedBox(height: 12),
            Align(
              alignment: Alignment.centerRight,
              child: HzCardButton(
                label: 'Send a home',
                primary: true,
                onPressed: onMessage,
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class BrokerBriefScreen extends ConsumerStatefulWidget {
  const BrokerBriefScreen({required this.requirementId, super.key});

  final String requirementId;

  @override
  ConsumerState<BrokerBriefScreen> createState() => _BrokerBriefScreenState();
}

class _BrokerBriefScreenState extends ConsumerState<BrokerBriefScreen> {
  SeekerMatch? _seeker;
  var _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    unawaited(_load());
  }

  Future<void> _load() async {
    try {
      final page = await ref.read(seekerMatchGatewayProvider).load();
      SeekerMatch? match;
      for (final seeker in page.seekers) {
        if (seeker.requirementId == widget.requirementId) {
          match = seeker;
          break;
        }
      }
      if (!mounted) {
        return;
      }
      setState(() {
        _seeker = match;
        _loading = false;
        if (match == null) {
          _error = 'This brief is not available.';
        }
      });
    } catch (error) {
      if (!mounted) {
        return;
      }
      setState(() {
        _loading = false;
        _error = 'The seeker list could not be loaded.';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final seeker = _seeker;
    if (_loading) {
      return const Scaffold(
        key: Key('broker-brief-screen'),
        backgroundColor: Colors.white,
        body: Center(child: CircularProgressIndicator()),
      );
    }
    if (seeker == null) {
      return BrokerPage(
        screenKey: const Key('broker-brief-screen'),
        title: 'Requirement brief',
        children: [
          Text(homiziText(context, _error ?? 'This brief is not available.')),
          const SizedBox(height: 16),
          FilledButton(
            key: const Key('broker-brief-home'),
            onPressed: () => context.go(RoutePaths.home),
            child: Text(homiziText(context, 'Broker home')),
          ),
        ],
      );
    }
    return BrokerPage(
      screenKey: const Key('broker-brief-screen'),
      title: 'Requirement brief',
      children: [
        _BriefSummary(seeker: seeker),
        if (seeker.aboutMe.isNotEmpty) ...[
          const SizedBox(height: 12),
          Text(homiziText(context, seeker.aboutMe)),
        ],
        const SizedBox(height: 20),
        // Visits are asked for and agreed in the chat.
        if (seeker.userId.isNotEmpty)
          HzCta(
            buttonKey: const Key('broker-brief-chat'),
            label: 'Message',
            onPressed: () => unawaited(
              openProfileChat(
                context,
                ref,
                otherUserId: seeker.userId,
                name: seeker.displayName,
                listingTitle: 'Requirement brief',
              ),
            ),
          ),
      ],
    );
  }
}

class _BriefSummary extends StatelessWidget {
  const _BriefSummary({required this.seeker});

  final SeekerMatch seeker;

  @override
  Widget build(BuildContext context) {
    final kind = seeker.seekerKind == 'roommate' ? 'Flatmate' : 'Tenant';
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          homiziText(context, seeker.displayName),
          style: Theme.of(context).textTheme.titleMedium,
        ),
        const SizedBox(height: 6),
        Text(
          homiziText(
            context,
            '$kind · ${seeker.city} · ${seeker.localities.join(', ')}',
          ),
        ),
        const SizedBox(height: 4),
        Text(
          homiziText(
            context,
            [
              '${formatInr(seeker.budgetMinInr)} – ${formatInr(seeker.budgetMaxInr)}',
              if (seeker.matchPercent case final percent?) '$percent% match',
            ].join(' · '),
          ),
        ),
        if (seeker.roomType.trim().isNotEmpty) ...[
          const SizedBox(height: 4),
          Text(
            homiziText(
              context,
              joinRequirementLabels(
                seeker.roomType.split(','),
                requirementRoomTypeLabel,
              ),
            ),
          ),
        ],
      ],
    );
  }
}
