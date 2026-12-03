import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:homizi/core/format/inr.dart';
import 'package:homizi/core/l10n/translate.dart';
import 'package:homizi/core/routing/route_paths.dart';
import 'package:homizi/core/theme/homizi_colors.dart';
import 'package:homizi/features/broker/broker_page.dart';
import 'package:homizi/features/chat/open_profile_chat.dart';
import 'package:homizi/features/requirements/domain/requirement_draft.dart';
import 'package:homizi/features/roles/seeker_match.dart';
import 'package:homizi/features/roles/seeker_providers.dart';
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
    return HandoffScaffold(
      scaffoldKey: const Key('broker-briefs-screen'),
      bar: HandoffBar(
        title: 'Tenant briefs',
        subtitle: 'In your areas',
        onBack: () => handoffLeave(context),
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              padding: const EdgeInsets.fromLTRB(16, 14, 16, 24),
              children: [
                if (areas.isNotEmpty)
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: [
                      for (final area in areas)
                        HandoffPill(label: area, tone: HandoffTone.caution),
                    ],
                  ),
                const SizedBox(height: 8),
                Text(
                  homiziText(
                    context,
                    page?.basis ??
                        'Briefs from people who opted in. Phone numbers stay hidden.',
                  ),
                  style: handoffLabel,
                ),
                const SizedBox(height: 12),
                if (_error != null)
                  Text(
                    homiziText(context, _error!),
                    key: const Key('broker-briefs-error'),
                  ),
                if (page == null || page.seekers.isEmpty)
                  Text(
                    homiziText(
                      context,
                      'No discoverable briefs match your listings yet.',
                    ),
                    key: const Key('broker-briefs-empty'),
                  ),
                for (final seeker
                    in page?.seekers ?? const <SeekerMatch>[]) ...[
                  const SizedBox(height: 12),
                  _BriefCard(
                    seeker: seeker,
                    onOpen: () => context.push(
                      RoutePaths.brokerBrief(seeker.requirementId),
                    ),
                    onSend: () => context.go(RoutePaths.listings),
                    onMessage: () => unawaited(
                      openProfileChat(
                        context,
                        ref,
                        otherUserId: seeker.requirementId,
                        name: seeker.displayName,
                        listingTitle: 'Requirement brief',
                      ),
                    ),
                  ),
                ],
                const SizedBox(height: 12),
                const HandoffBanner(
                  text: 'Tenant numbers stay hidden until they reply to you.',
                  tone: HandoffTone.roommate,
                  icon: Icons.lock_outline,
                ),
                const SizedBox(height: 12),
                HandoffSecondaryCta(
                  buttonKey: const Key('broker-briefs-listings'),
                  label: 'Manage listings',
                  onPressed: () => context.go(RoutePaths.listings),
                ),
              ],
            ),
    );
  }
}

class _BriefCard extends StatelessWidget {
  const _BriefCard({
    required this.seeker,
    required this.onOpen,
    required this.onSend,
    required this.onMessage,
  });

  final SeekerMatch seeker;
  final VoidCallback onOpen;
  final VoidCallback onSend;
  final VoidCallback onMessage;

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
    return HandoffSection(
      sectionKey: Key('broker-brief-card-${seeker.requirementId}'),
      onTap: onOpen,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              const IconTile(
                icon: Icons.person_outline,
                meaning: IconTileMeaning.people,
                label: 'Brief',
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      seeker.displayName,
                      style: handoffBody.copyWith(fontWeight: FontWeight.w700),
                    ),
                    if (where.isNotEmpty) Text(where, style: handoffLabel),
                  ],
                ),
              ),
              if (seeker.matchPercent > 0)
                HandoffPill(
                  label: '${seeker.matchPercent}% Fit',
                  tone: HandoffTone.caution,
                ),
            ],
          ),
          if (budget.isNotEmpty) ...[
            const SizedBox(height: 8),
            HandoffPill(label: budget),
          ],
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: HandoffSecondaryCta(
                  label: 'Send a home',
                  onPressed: onSend,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: HandoffCta(label: 'Message', onPressed: onMessage),
              ),
            ],
          ),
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
        backgroundColor: HomiziColors.soft,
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
        HandoffCta(
          buttonKey: const Key('broker-brief-chat'),
          label: 'Message',
          onPressed: () => unawaited(
            openProfileChat(
              context,
              ref,
              otherUserId: seeker.requirementId,
              name: seeker.displayName,
              listingTitle: 'Requirement brief',
            ),
          ),
        ),
        const SizedBox(height: 8),
        HandoffSecondaryCta(
          buttonKey: const Key('broker-brief-visit'),
          label: 'Schedule a visit',
          onPressed: () => context.push(
            Uri(
              path: RoutePaths.brokerVisits,
              queryParameters: {'seeker': seeker.displayName},
            ).toString(),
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
            '${formatInr(seeker.budgetMinInr)} – ${formatInr(seeker.budgetMaxInr)} · ${seeker.matchPercent}% match',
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
