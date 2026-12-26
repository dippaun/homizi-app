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
import 'package:homizi/features/discovery/discovery_controller.dart';
import 'package:homizi/features/likes/social_graph_controller.dart';
import 'package:homizi/features/likes/social_snapshot.dart';
import 'package:homizi/features/profile/domain/profile_activity.dart';
import 'package:homizi/features/profile/profile_hub_gateway.dart';
import 'package:homizi/features/profile/profile_hub_providers.dart';
import 'package:homizi/ui/design/hz.dart';
import 'package:homizi/ui/design/hz_social.dart';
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
        const HzSectionLabel('Ask for a visit'),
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
    // Soonest visit time first; visits without a saved time keep their order.
    int byTime(int a, int b) {
      final first = visits[a].at;
      final second = visits[b].at;
      if (first == null || second == null) {
        return first == null ? (second == null ? a - b : 1) : -1;
      }
      return first.compareTo(second);
    }

    upcoming.sort(byTime);
    final shown = _tab == 0 ? upcoming : past;
    final next = upcoming.isEmpty ? null : visits[upcoming.first];
    return Scaffold(
      key: const Key('tenant-visits-screen'),
      backgroundColor: Colors.white,
      body: SafeArea(
        bottom: false,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            HzTitleBar(
              plain: 'My',
              italic: 'visits',
              subtitle: next == null ? '' : 'Next one ${_visitWhen(next)}',
              onBack: () => HomiziBackButton.leave(context),
              trailing: visits.isEmpty
                  ? null
                  : HzIconButton(
                      icon: Icons.add_rounded,
                      label: 'Find a home to visit',
                      onPressed: () => context.go(RoutePaths.explore),
                    ),
            ),
            Expanded(
              child: _loading
                  ? const RowListSkeleton(
                      padding: EdgeInsets.fromLTRB(20, 8, 20, 0),
                    )
                  : _error != null
                  ? ErrorState(
                      key: const Key('tenant-visits-retry'),
                      title: 'Visits unavailable',
                      message: _error!,
                      onRetry: () => unawaited(_load()),
                    )
                  : visits.isEmpty
                  ? ListView(
                      padding: const EdgeInsets.fromLTRB(20, 10, 20, 110),
                      children: [
                        if (askable.isNotEmpty) ...[
                          _askCards(askable),
                          const SizedBox(height: 18),
                        ],
                        HzEmptyPage(
                          key: const Key('tenant-visits-empty'),
                          art: 'visit_yes',
                          badge: 'Visits you book show here',
                          title: 'No visits',
                          italic: 'booked yet',
                          body:
                              'Find a home you like and pick a time. The '
                              'owner confirms, and the visit shows up here '
                              'with directions.',
                          steps: const [
                            ('glass_2bhk', 'Find a home', 'Matched to you'),
                            ('step_rules', 'Pick a time', 'Owner confirms'),
                            (
                              'scene_verified',
                              'Visit safely',
                              'Verified owners',
                            ),
                          ],
                          cta: 'Find a home to visit',
                          ctaKey: const Key('tenant-visits-explore'),
                          onCta: () => context.go(RoutePaths.explore),
                          footnote: 'Free to visit · no brokerage',
                        ),
                      ],
                    )
                  : ListView(
                      padding: const EdgeInsets.fromLTRB(20, 8, 20, 110),
                      children: [
                        HzSegments(
                          labels: const ['Upcoming', 'Past'],
                          counts: [upcoming.length, past.length],
                          selected: _tab,
                          keyPrefix: 'tenant-visits-tab',
                          onSelected: (value) => setState(() => _tab = value),
                        ),
                        const SizedBox(height: 14),
                        if (shown.isEmpty)
                          HzEmptyLine(
                            _tab == 0
                                ? 'No upcoming visits.'
                                : 'No past visits.',
                            art: 'visit_yes',
                          )
                        else
                          for (var i = 0; i < shown.length; i++)
                            Padding(
                              padding: const EdgeInsets.only(bottom: 14),
                              child: _VisitCard(
                                visit: visits[shown[i]],
                                index: shown[i],
                                big: i == 0 && _tab == 0,
                              ),
                            ),
                        if (askable.isNotEmpty) ...[
                          const SizedBox(height: 4),
                          _askCards(askable),
                          const SizedBox(height: 14),
                        ],
                        const HzNote(
                          'A visit is a time, not a street address. The exact '
                          'address appears here once the owner confirms.',
                        ),
                        const SizedBox(height: 14),
                        HzCta(
                          buttonKey: const Key('tenant-visits-chats'),
                          label: 'Open chats',
                          onPressed: () => context.go(RoutePaths.matches),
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

class _VisitCard extends ConsumerWidget {
  const _VisitCard({
    required this.visit,
    required this.index,
    this.big = false,
  });

  final ActivityVisit visit;
  final int index;
  final bool big;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final agreed = visit.status == 'accepted' || visit.status == 'agreed';
    final done = visit.status == 'completed';
    final title = (visit.listingTitle ?? '').trim().isEmpty
        ? _statusLabel(visit.status)
        : visit.listingTitle!;
    final listingId = (visit.listingId ?? '').trim();
    final home = listingId.isEmpty
        ? null
        : ref.watch(discoveryProvider).byId(listingId);
    final photo = home == null || home.photoAssets.isEmpty
        ? ''
        : home.photoAssets.first;
    final (month, day) = _monthDay(visit.dayIso);
    final step = done
        ? 4
        : agreed
        ? 2
        : 1;
    final pill = Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
      decoration: BoxDecoration(
        color: agreed || done
            ? const Color(0xFFE6F4EC)
            : const Color(0xFFE8EEF9),
        borderRadius: BorderRadius.circular(99),
      ),
      child: Text(
        homiziText(context, agreed ? 'Confirmed' : _statusLabel(visit.status)),
        style: TextStyle(
          fontSize: 12,
          fontWeight: FontWeight.w700,
          color: agreed || done
              ? const Color(0xFF16794A)
              : const Color(0xFF2B4C8C),
        ),
      ),
    );
    Widget picture({required double width, required double height}) {
      final Widget child;
      if (photo.startsWith('http')) {
        child = Image.network(
          photo,
          frameBuilder: homiziPhotoFade,
          fit: BoxFit.cover,
          errorBuilder: (_, _, _) => const Center(child: HzArt('glass_2bhk')),
        );
      } else if (photo.startsWith('assets/')) {
        child = Image.asset(photo, fit: BoxFit.cover);
      } else {
        child = Center(child: HzArt('glass_2bhk', size: height * 0.8));
      }
      return SizedBox(
        width: width,
        height: height,
        child: ColoredBox(color: Hz.wash, child: child),
      );
    }

    if (!big) {
      return Material(
        key: Key('tenant-visit-$index'),
        color: Colors.white,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(18),
          side: const BorderSide(color: Color(0xFFF0EAE4)),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: () => _openVisit(context, visit),
          child: Padding(
            padding: const EdgeInsets.all(10),
            child: Row(
              children: [
                ClipRRect(
                  borderRadius: BorderRadius.circular(12),
                  child: picture(width: 72, height: 72),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        homiziText(context, title),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w800,
                          color: Hz.ink,
                        ),
                      ),
                      Text(
                        _visitWhen(visit),
                        style: const TextStyle(fontSize: 12.5, color: Hz.muted),
                      ),
                    ],
                  ),
                ),
                pill,
              ],
            ),
          ),
        ),
      );
    }
    return Container(
      key: Key('tenant-visit-$index'),
      decoration: Hz.card(),
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          GestureDetector(
            onTap: () => _openVisit(context, visit),
            child: Stack(
              children: [
                picture(width: double.infinity, height: 170),
                if (month.isNotEmpty)
                  Positioned(
                    right: 12,
                    top: 12,
                    child: Container(
                      width: 52,
                      padding: const EdgeInsets.symmetric(vertical: 6),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Column(
                        children: [
                          Text(
                            day,
                            style: Hz.display.copyWith(
                              fontSize: 20,
                              color: Hz.accent,
                              height: 1,
                            ),
                          ),
                          Text(
                            month.toUpperCase(),
                            style: const TextStyle(
                              fontSize: 10.5,
                              fontWeight: FontWeight.w800,
                              color: Hz.accent,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        homiziText(context, title),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: Hz.serifName.copyWith(fontSize: 20),
                      ),
                    ),
                    pill,
                  ],
                ),
                const SizedBox(height: 2),
                Text(
                  _visitWhen(visit),
                  style: const TextStyle(fontSize: 13, color: Hz.muted),
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    for (var i = 0; i < 4; i++) ...[
                      if (i > 0) const SizedBox(width: 4),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Container(
                              height: 4,
                              decoration: BoxDecoration(
                                color: i < step
                                    ? Hz.orange
                                    : const Color(0xFFEDE8E3),
                                borderRadius: BorderRadius.circular(99),
                              ),
                            ),
                            const SizedBox(height: 5),
                            Text(
                              homiziText(
                                context,
                                const [
                                  'Booked',
                                  'Confirmed',
                                  'Visit',
                                  'Decide',
                                ][i],
                              ),
                              style: TextStyle(
                                fontSize: 11.5,
                                fontWeight: i == step
                                    ? FontWeight.w800
                                    : FontWeight.w600,
                                color: i == step ? Hz.ink : Hz.muted,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ],
                ),
                const SizedBox(height: 14),
                Row(
                  children: [
                    Expanded(
                      child: _VisitAction(
                        art: 'step_areas',
                        label: 'See home',
                        onTap: listingId.isEmpty
                            ? null
                            : () => context.push(RoutePaths.listing(listingId)),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: _VisitAction(
                        art: 'scene_chat',
                        label: 'Chat',
                        onTap: (visit.matchId ?? '').isEmpty
                            ? null
                            : () => context.push(
                                RoutePaths.chat(
                                  visit.matchId!,
                                  title: visit.listingTitle,
                                ),
                              ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _VisitAction extends StatelessWidget {
  const _VisitAction({required this.art, required this.label, this.onTap});

  final String art;
  final String label;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.white,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: const BorderSide(color: Color(0xFFEDE7E1)),
      ),
      child: InkWell(
        customBorder: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
        ),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 10),
          child: Column(
            children: [
              HzArt(art, size: 34),
              const SizedBox(height: 4),
              Text(
                homiziText(context, label),
                style: const TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  color: Hz.ink,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

(String, String) _monthDay(String iso) {
  final parts = iso.split('-');
  if (parts.length != 3) {
    return ('', '');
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
    return ('', '');
  }
  return (months[month - 1], '$day');
}

bool _isPast(ActivityVisit visit) {
  if (visit.status == 'completed' ||
      visit.status == 'cancelled' ||
      visit.status == 'declined') {
    return true;
  }
  final when = visit.at;
  if (when != null) {
    return when.isBefore(DateTime.now());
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

/// "4 Jan 2027 · 11 AM" from the saved visit time, else the request day.
String _visitWhen(ActivityVisit visit) {
  final day = _visitDay(visit.dayIso);
  final at = visit.at;
  if (at == null) {
    return day;
  }
  final local = at.toLocal();
  final hour = local.hour % 12 == 0 ? 12 : local.hour % 12;
  final minutes = local.minute == 0
      ? ''
      : ':${local.minute.toString().padLeft(2, '0')}';
  return '$day · $hour$minutes ${local.hour < 12 ? 'AM' : 'PM'}';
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
