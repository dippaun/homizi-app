import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:homizi/core/l10n/translate.dart';
import 'package:homizi/core/routing/route_paths.dart';
import 'package:homizi/core/widgets/homizi_back.dart';
import 'package:homizi/core/widgets/state_views.dart';
import 'package:homizi/features/browse/browse_place.dart';
import 'package:homizi/features/chat/request_visit_action.dart';
import 'package:homizi/features/likes/social_graph_controller.dart';
import 'package:homizi/features/likes/social_snapshot.dart';
import 'package:homizi/features/profile/domain/profile_activity.dart';
import 'package:homizi/features/profile/profile_hub_gateway.dart';
import 'package:homizi/features/profile/profile_hub_providers.dart';
import 'package:homizi/ui/kit/kit.dart';

class TenantVisitsScreen extends ConsumerStatefulWidget {
  const TenantVisitsScreen({super.key});

  @override
  ConsumerState<TenantVisitsScreen> createState() => _TenantVisitsScreenState();
}

class _TenantVisitsScreenState extends ConsumerState<TenantVisitsScreen> {
  ProfileActivity? _activity;
  String? _error;
  var _loading = true;
  var _tab = 0;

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
      final activity = await ref.read(profileHubGatewayProvider).loadActivity();
      if (!mounted) {
        return;
      }
      setState(() {
        _activity = activity;
        _loading = false;
      });
    } on ProfileHubFailure catch (error) {
      if (!mounted) {
        return;
      }
      setState(() {
        _error = error.message;
        _loading = false;
      });
    }
  }

  /// Homes you matched with, where the owner can be asked for a visit.
  List<SocialPair> _visitable() {
    final graph = ref.watch(socialGraphProvider).asData?.value;
    if (graph == null) {
      return const [];
    }
    return [
      for (final pair in graph.activeMatches(ref.watch(feedCityProvider)))
        if (pair.home != null && pair.home!.hostUserId == pair.otherUserId)
          pair,
    ];
  }

  Future<void> _ask(SocialPair pair) async {
    await requestVisitFromMatch(
      context,
      ref,
      matchId: pair.id,
      name: pair.name,
      title: pair.home?.title,
      otherUserId: pair.otherUserId,
      avatar: pair.photoRef,
    );
    if (mounted) {
      unawaited(_load());
    }
  }

  Widget _askCards(List<SocialPair> pairs) {
    return Column(
      key: const Key('tenant-visits-ask'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          homiziText(context, 'Ask for a visit'),
          style: handoffBody.copyWith(fontWeight: FontWeight.w800),
        ),
        const SizedBox(height: 8),
        for (final pair in pairs)
          HandoffSection(
            sectionKey: Key('tenant-visit-ask-${pair.otherUserId}'),
            child: Row(
              children: [
                const Icon(Icons.event_available_outlined),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        homiziText(context, pair.home!.title),
                        style: handoffBody.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      Text(
                        homiziText(
                          context,
                          pair.home!.place.isEmpty
                              ? 'Matched with ${pair.name}'
                              : '${pair.home!.place} · matched with ${pair.name}',
                        ),
                        style: handoffLabel,
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                FilledButton(
                  key: Key('tenant-visit-request-${pair.otherUserId}'),
                  onPressed: () => unawaited(_ask(pair)),
                  child: Text(homiziText(context, 'Request a visit')),
                ),
              ],
            ),
          ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final askable = _visitable();
    final visits = _activity?.visits ?? const <ActivityVisit>[];
    final upcoming = <int>[];
    final past = <int>[];
    for (var index = 0; index < visits.length; index++) {
      if (_isPast(visits[index])) {
        past.add(index);
      } else {
        upcoming.add(index);
      }
    }
    final shown = _tab == 0 ? upcoming : past;
    return HandoffScaffold(
      scaffoldKey: const Key('tenant-visits-screen'),
      bar: HandoffBar(
        title: homiziText(context, 'My visits'),
        leading: const HomiziBackButton(),
      ),
      body: _loading
          ? const LoadingState(message: 'Opening visits…')
          : _error != null
          ? ErrorState(
              key: const Key('tenant-visits-retry'),
              title: 'Visits unavailable',
              message: _error!,
              onRetry: () => unawaited(_load()),
            )
          : visits.isEmpty && askable.isNotEmpty
          ? HandoffPage(
              children: [
                Text(
                  homiziText(
                    context,
                    'No visits yet. Ask the owner of a home you matched with for a time.',
                  ),
                  style: handoffLabel.copyWith(fontSize: 14, height: 1.45),
                ),
                _askCards(askable),
                HandoffSecondaryCta(
                  buttonKey: const Key('tenant-visits-explore'),
                  label: homiziText(context, 'Explore homes'),
                  onPressed: () => context.go(RoutePaths.explore),
                ),
              ],
            )
          : visits.isEmpty
          ? EmptyState(
              key: const Key('tenant-visits-empty'),
              title: 'No visits yet',
              message: 'No visits yet. Match with a home, then ask for a time.',
              actionLabel: 'Explore homes',
              onAction: () => context.go(RoutePaths.explore),
            )
          : HandoffPage(
              children: [
                HandoffTabs(
                  labels: [
                    'Upcoming · ${upcoming.length}',
                    'Past · ${past.length}',
                  ],
                  index: _tab,
                  onChanged: (value) => setState(() => _tab = value),
                ),
                Text(
                  homiziText(
                    context,
                    'A visit is a time, not a street address. The building stays hidden until the visit is agreed.',
                  ),
                  style: handoffLabel.copyWith(fontSize: 14, height: 1.45),
                ),
                if (shown.isEmpty)
                  Text(
                    homiziText(
                      context,
                      _tab == 0 ? 'No upcoming visits.' : 'No past visits.',
                    ),
                    style: handoffLabel,
                  )
                else
                  for (final index in shown)
                    _VisitCard(visit: visits[index], index: index),
                if (askable.isNotEmpty) _askCards(askable),
                const HandoffBanner(
                  tone: HandoffTone.roommate,
                  icon: Icons.lock_outline,
                  text:
                      'The exact address appears here once the owner confirms.',
                ),
                HandoffCta(
                  buttonKey: const Key('tenant-visits-chats'),
                  label: homiziText(context, 'Open chats'),
                  onPressed: () => context.go(RoutePaths.matches),
                ),
                HandoffSecondaryCta(
                  buttonKey: const Key('tenant-visits-explore'),
                  label: homiziText(context, 'Explore homes'),
                  onPressed: () => context.go(RoutePaths.explore),
                ),
              ],
            ),
    );
  }
}

class _VisitCard extends StatelessWidget {
  const _VisitCard({required this.visit, required this.index});

  final ActivityVisit visit;
  final int index;

  @override
  Widget build(BuildContext context) {
    final agreed = visit.status == 'accepted' || visit.status == 'agreed';
    final title = (visit.listingTitle ?? '').trim().isEmpty
        ? _statusLabel(visit.status)
        : visit.listingTitle!;
    return HandoffSection(
      sectionKey: Key('tenant-visit-$index'),
      onTap: () => _openVisit(context, visit),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            homiziText(context, title),
            style: handoffBody.copyWith(fontWeight: FontWeight.w700),
          ),
          Text(_visitDay(visit.onIso), style: handoffLabel),
          const SizedBox(height: 6),
          HandoffPill(
            label: homiziText(context, _statusLabel(visit.status)),
            tone: agreed ? HandoffTone.success : HandoffTone.caution,
            icon: agreed ? Icons.verified_user_outlined : Icons.schedule,
          ),
        ],
      ),
    );
  }
}

bool _isPast(ActivityVisit visit) {
  if (visit.status == 'completed' ||
      visit.status == 'cancelled' ||
      visit.status == 'declined') {
    return true;
  }
  final parts = visit.onIso.split('-');
  if (parts.length != 3) {
    return false;
  }
  final year = int.tryParse(parts[0]);
  final month = int.tryParse(parts[1]);
  final day = int.tryParse(parts[2]);
  if (year == null || month == null || day == null) {
    return false;
  }
  final date = DateTime(year, month, day);
  final today = DateTime.now();
  final start = DateTime(today.year, today.month, today.day);
  return date.isBefore(start);
}

void _openVisit(BuildContext context, ActivityVisit visit) {
  final listingId = visit.listingId;
  if (listingId != null && listingId.isNotEmpty) {
    context.push(RoutePaths.listing(listingId));
    return;
  }
  final matchId = visit.matchId;
  if (matchId != null && matchId.isNotEmpty) {
    context.push(RoutePaths.chat(matchId, title: visit.listingTitle));
  }
}

String _statusLabel(String status) {
  return switch (status) {
    'requested' => 'Requested',
    'accepted' || 'agreed' => 'Agreed',
    'declined' => 'Declined',
    'cancelled' => 'Cancelled',
    'rescheduled' => 'Rescheduled',
    'completed' => 'Completed',
    _ => _titleCase(status),
  };
}

String _titleCase(String status) {
  final trimmed = status.trim();
  if (trimmed.isEmpty) {
    return trimmed;
  }
  return '${trimmed[0].toUpperCase()}${trimmed.substring(1).toLowerCase()}';
}

String _visitDay(String iso) {
  final parts = iso.split('-');
  if (parts.length != 3) {
    return iso;
  }
  const months = [
    'Jan',
    'Feb',
    'Mar',
    'Apr',
    'May',
    'Jun',
    'Jul',
    'Aug',
    'Sep',
    'Oct',
    'Nov',
    'Dec',
  ];
  final month = int.tryParse(parts[1]);
  final day = int.tryParse(parts[2]);
  if (month == null || day == null || month < 1 || month > 12) {
    return iso;
  }
  return '$day ${months[month - 1]} ${parts[0]}';
}
