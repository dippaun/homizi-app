import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:homizi/core/config/app_config_provider.dart';
import 'package:homizi/core/format/inr.dart';
import 'package:homizi/core/ids/uuid_id.dart';
import 'package:homizi/core/supabase/missing_relation.dart';
import 'package:homizi/core/theme/homizi_colors.dart';
import 'package:homizi/core/widgets/homizi_home_bar.dart';
import 'package:homizi/core/widgets/state_views.dart';
import 'package:homizi/features/account/account_providers.dart';
import 'package:homizi/features/activity/activity_chip.dart';
import 'package:homizi/features/chat/open_profile_chat.dart';
import 'package:homizi/features/discovery/domain/discovery_parse.dart';
import 'package:homizi/features/discovery/domain/listing.dart';
import 'package:homizi/features/fit/fit_providers.dart';
import 'package:homizi/features/fit/fit_reason.dart';
import 'package:homizi/features/fit/fit_result.dart';
import 'package:homizi/features/fit/host_fit_rpc.dart';
import 'package:homizi/features/fit/match_badge.dart';
import 'package:homizi/features/fit/why_this_match_sheet.dart';
import 'package:homizi/features/likes/social_graph_controller.dart';
import 'package:homizi/features/matching/match_engine.dart';
import 'package:homizi/features/owner/owner_providers.dart';
import 'package:homizi/features/push/push_prompt.dart';
import 'package:homizi/features/ranking/deck_rank.dart';
import 'package:homizi/features/roommates/domain/roommate_seeker.dart';
import 'package:homizi/features/roommates/domain/roommate_traits.dart';
import 'package:homizi/features/roommates/finder/finder_models.dart';
import 'package:homizi/features/roommates/finder/roommate_deck_card.dart';
import 'package:homizi/features/seekers/host_seeker_score.dart';
import 'package:homizi/features/session/session_controller.dart';
import 'package:homizi/ui/kit/homizi_animation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// Host Matches. Live seekers only, scored both ways against a published home.
class HostMatchDeck extends ConsumerStatefulWidget {
  const HostMatchDeck({super.key});

  @override
  ConsumerState<HostMatchDeck> createState() => _HostMatchDeckState();
}

class _HostMatchDeckState extends ConsumerState<HostMatchDeck> {
  var _loading = true;
  String? _error;
  List<_HostRow> _fits = const [];
  final _gone = <String>{};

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
      final listings = await _listings();
      final seekers = await _seekers();
      final scored = await _hostFits([
        for (final seeker in seekers)
          if (isUuid(seeker.userId)) seeker.userId,
      ]);
      final local = <_HostRow>[];
      for (final seeker in seekers) {
        final fit = scored[seeker.userId];
        Listing? home;
        if (fit != null) {
          for (final listing in listings) {
            if (listing.id == fit.listingId) {
              home = listing;
              break;
            }
          }
          // One of the host's own homes that is not in the list above: only
          // the id and title the engine returned are known. No place is
          // guessed from the seeker.
          home ??= Listing(
            id: fit.listingId,
            hostUserId: ref.read(sessionProvider).userId ?? '',
            title: fit.listingTitle,
            city: '',
            locality: '',
            rentInr: 0,
            depositInr: 0,
            furnishing: '',
            propertyType: 'apartment',
            hostDisplayName: '',
            amenities: const [],
            summary: '',
          );
        }
        // No engine score means no home of this host to show: the card is
        // not built on a stand-in home from the public feed.
        if (home == null) {
          continue;
        }
        local.add(_HostRow(seeker: seeker, listing: home, fit: fit));
      }
      local.sort((a, b) {
        final left = a.score;
        final right = b.score;
        if (left == null && right == null) {
          return 0;
        }
        if (left == null) {
          return 1;
        }
        if (right == null) {
          return -1;
        }
        return right.compareTo(left);
      });
      // Server order (deck_rank): engine score plus recent activity. Seekers
      // not seen for 30 days are left out.
      final ranks = await ref.read(deckRankClientProvider).rank('seeker', [
        for (final row in local)
          if (isUuid(row.seeker.userId)) row.seeker.userId,
      ]);
      final ordered = applyDeckOrder(
        local,
        (row) => row.seeker.userId,
        {for (final row in ranks.values) row.id: row.rankKey},
        hidden: {
          for (final row in ranks.values)
            if (!row.visible) row.id,
        },
      );
      if (!mounted) {
        return;
      }
      setState(() {
        _fits = ordered;
        _loading = false;
      });
    } on Object {
      if (!mounted) {
        return;
      }
      setState(() {
        _loading = false;
        _error = 'Seekers did not load.';
      });
    }
  }

  /// The server's score for each seeker against the host's best home.
  /// It is the rules engine's flat_fit, run for the seeker. Nothing is
  /// scored on the device.
  Future<Map<String, _HostFit>> _hostFits(List<String> ids) async {
    if (ids.isEmpty) {
      return const {};
    }
    try {
      final rows = await seekerFitRows(Supabase.instance.client, ids);
      final out = <String, _HostFit>{};
      for (final row in rows) {
        final fit = _HostFit.fromRow(row);
        if (fit != null) {
          out[fit.userId] = fit;
        }
      }
      return out;
    } on Object catch (error) {
      if (isMissingRelation(error)) {
        return const {};
      }
      rethrow;
    }
  }

  Future<List<Listing>> _listings() async {
    // Only the host's own homes (list_my_listings), never the public feed.
    try {
      final owned = await ref.read(ownerGatewayProvider).myListings();
      return [
        for (final row in owned)
          if (row.status == 'published' || row.chip == 'live')
            Listing(
              id: row.id,
              hostUserId: ref.read(sessionProvider).userId ?? '',
              title: row.title,
              city: row.city,
              locality: row.locality,
              rentInr: row.rentInr,
              depositInr: 0,
              furnishing: '',
              propertyType: 'apartment',
              hostDisplayName: '',
              amenities: const [],
              summary: '',
            ),
      ];
    } on Object {
      return const [];
    }
  }

  Future<List<HostLiveSeeker>> _seekers() async {
    final config = ref.read(appConfigProvider);
    final self = ref.read(sessionProvider).userId;
    if (!config.connectsToSupabase ||
        ref.read(forceDemoModeProvider) ||
        self == null ||
        !isUuid(self)) {
      return const [];
    }
    final client = Supabase.instance.client;
    try {
      final raw = await client.rpc<dynamic>('host_live_seekers');
      return _parseRows(raw is List ? raw : const []);
    } on Object catch (error) {
      if (!isMissingRelation(error)) {
        rethrow;
      }
    }
    final rows = await client
        .from('tenant_brief')
        .select(
          'user_id, city, localities, budget_min_inr, budget_max_inr, looking_for, move_in_date',
        )
        .neq('user_id', self);
    final ids = <String>[
      for (final raw in rows)
        if (raw['user_id'] is String && isUuid(raw['user_id'] as String))
          raw['user_id'] as String,
    ];
    if (ids.isEmpty) {
      return const [];
    }
    final profiles = await client
        .from('member_profile')
        .select('user_id, public_name, occupation_type, avatar_path')
        .inFilter('user_id', ids);
    final byId = <String, Map<String, dynamic>>{
      for (final raw in profiles)
        if (raw['user_id'] is String)
          raw['user_id'] as String: Map<String, dynamic>.from(raw),
    };
    return [
      for (final raw in rows)
        if (byId['${raw['user_id']}'] != null)
          ?hostSeekerFromRow(
            requirement: Map<String, dynamic>.from(raw),
            profile: byId['${raw['user_id']}']!,
          ),
    ];
  }

  List<HostLiveSeeker> _parseRows(List<dynamic> rows) {
    return [
      for (final raw in rows)
        if (raw is Map)
          ?hostSeekerFromRow(
            requirement: Map<String, dynamic>.from(raw),
            profile: Map<String, dynamic>.from(raw),
          ),
    ];
  }

  /// Seekers this host already liked or matched with leave the deck, so a
  /// matched seeker never shows a Like button again.
  Set<String> _alreadyHandled() {
    final graph = ref.watch(socialGraphProvider).asData?.value;
    if (graph == null) {
      return const {};
    }
    return {
      for (final like in graph.likes)
        if (like.actorId == graph.selfId && like.targetType == 'user')
          like.targetId,
      ...graph.activeMatchIds.keys,
    };
  }

  _HostRow? _currentFor(Set<String> handled) {
    for (final fit in _fits) {
      final id = fit.seeker.userId;
      if (!_gone.contains(id) && !handled.contains(id)) {
        return fit;
      }
    }
    return null;
  }

  Future<void> _like(_HostRow fit) async {
    final id = fit.seeker.userId;
    if (isUuid(id)) {
      try {
        await Supabase.instance.client.rpc<dynamic>(
          'create_interest',
          params: interestParams(
            targetId: id,
            action: 'like',
            targetType: 'user',
          ),
        );
        PushPrompt.afterFirstLikeOrMatch();
        refreshFits(ref.read(fitEpochProvider.notifier));
      } on Object {
        // The card still moves on. Interest can be sent again from the profile.
      }
    }
    if (mounted) {
      unawaited(playHomiziAnimation(context, HomiziAnim.likeSent, size: 160));
    }
    setState(() => _gone.add(id));
  }

  @override
  Widget build(BuildContext context) {
    final current = _currentFor(_alreadyHandled());
    return Scaffold(
      key: const Key('host-match-deck'),
      backgroundColor: HomiziColors.white,
      appBar: const HomiziHomeBar(),
      body: _loading
          ? const LoadingState(message: 'Finding seekers…')
          : _error != null
          ? ErrorState(
              title: 'Seekers unavailable',
              message: _error!,
              onRetry: () => unawaited(_load()),
            )
          : current == null
          ? const EmptyState(
              key: Key('host-seekers-empty'),
              title: 'No seekers yet',
              message:
                  'When a tenant saves preferences that fit a home you published, they show up here.',
            )
          : Padding(
              padding: const EdgeInsets.fromLTRB(12, 8, 12, 12),
              child: RoommateDeckCard(
                person: _person(current),
                percent: current.score,
                matchBadge: current.fit == null
                    ? null
                    : MatchBadge(
                        fit: current.fit!.result,
                        compact: true,
                        badgeKey: Key('match-badge-${current.seeker.userId}'),
                        onTap: current.fit!.result.factors.isEmpty
                            ? null
                            : () => unawaited(
                                showWhyThisMatch(context, current.fit!.result),
                              ),
                      ),
                viewerCity: current.listing.city,
                activity: PersonActivityChip(userId: current.seeker.userId),
                reasons: hostReasonLines(
                  current.fit?.result.factors ?? const [],
                ).fits,
                onOpen: () => unawaited(
                  openProfileChat(
                    context,
                    ref,
                    otherUserId: current.seeker.userId,
                    name: current.seeker.name,
                    avatarUrl: current.seeker.photoRef,
                    listingId: current.listing.id,
                    listingTitle: current.listing.title,
                    place: current.listing.locality,
                    suggestGreeting: true,
                  ),
                ),
                onSkip: () => setState(() => _gone.add(current.seeker.userId)),
                onInterested: () => unawaited(_like(current)),
              ),
            ),
    );
  }
}

FinderPerson _person(_HostRow fit) {
  final seeker = fit.seeker;
  final photo = (seeker.photoRef ?? '').trim();
  return FinderPerson(
    seeker: RoommateSeeker(
      id: seeker.userId,
      name: seeker.name,
      age: 0,
      profession: seeker.occupation,
      photoRef: photo.isEmpty ? null : photo,
      traits: RoommateTraits(
        city: seeker.city,
        localities: [
          if (seeker.locality.trim().isNotEmpty) seeker.locality.trim(),
        ],
        budgetMinInr: seeker.preferences.budgetMinInr,
        budgetMaxInr: seeker.preferences.budgetMaxInr,
        moveIn: seeker.preferences.moveIn,
      ),
    ),
    group: seeker.occupation,
    field: seeker.occupation,
    drinking: '',
    lookingFor: '',
    education: '',
    hometown: '',
    about: '',
    gallery: [if (photo.isNotEmpty) photo],
  );
}

HostLiveSeeker? hostSeekerFromRow({
  required Map<String, dynamic> requirement,
  required Map<String, dynamic> profile,
}) {
  final id = (profile['user_id'] ?? requirement['user_id'])?.toString() ?? '';
  if (!isUuid(id)) {
    return null;
  }
  final city = _text(requirement['city']);
  final localities = _texts(requirement['localities']);
  final min = _money(requirement['budget_min_inr']);
  final max = _money(requirement['budget_max_inr']);
  final types = _texts(requirement['property_types']);
  final rooms = _texts(requirement['room_type']);
  final locality = localities.isEmpty ? '' : localities.first;
  final preferences = SeekerMatchInput(
    budgetMinInr: min,
    budgetMaxInr: max,
    city: city,
    localities: localities,
    propertyTypes: types,
    occupancy: rooms.contains('shared') || types.contains('shared_room')
        ? 'shared'
        : '',
    moveIn: DateTime.tryParse('${requirement['move_in_date']}'),
  );
  if (!preferences.isSpecified) {
    return null;
  }
  final budget = min == null && max == null
      ? 'Budget not set'
      : min != null && max != null
      ? '${formatInr(min)}–${formatInr(max)}'
      : max != null
      ? 'Up to ${formatInr(max)}'
      : 'From ${formatInr(min!)}';
  final midpoint = min != null && max != null
      ? ((min + max) / 2).round()
      : (max ?? min ?? 0);
  return HostLiveSeeker(
    userId: id,
    name: _text(profile['display_name']),
    occupation: _text(profile['occupation']),
    city: city,
    locality: locality,
    budgetLabel: budget,
    photoRef: _text(profile['avatar_path']),
    preferences: preferences,
    asSubject: MatchSubject(
      rentInr: midpoint,
      propertyType: types.isEmpty ? '' : types.first,
      bedrooms: 1,
      occupancyMax: rooms.contains('shared') ? 2 : 1,
      city: city,
      locality: locality,
    ),
  );
}

String _text(Object? value, {String fallback = ''}) {
  final text = value?.toString().trim() ?? '';
  return text.isEmpty || text == 'null' ? fallback : text;
}

List<String> _texts(Object? value) {
  if (value is List) {
    return [
      for (final item in value)
        if (item.toString().trim().isNotEmpty) item.toString().trim(),
    ];
  }
  final text = value?.toString().trim() ?? '';
  if (text.isEmpty || text == 'null') {
    return const [];
  }
  return [text];
}

class _HostRow {
  const _HostRow({required this.seeker, required this.listing, this.fit});

  final HostLiveSeeker seeker;
  final Listing listing;
  final _HostFit? fit;

  int? get score => fit?.result.score;
}

/// One row of `seeker_fit_for_host`: the engine's score and which home.
class _HostFit {
  const _HostFit({
    required this.userId,
    required this.listingId,
    required this.listingTitle,
    required this.result,
  });

  final String userId;
  final String listingId;
  final String listingTitle;
  final FitResult result;

  static _HostFit? fromRow(Map<String, dynamic> row) {
    final user = '${row['user_id'] ?? ''}';
    final listing = '${row['listing_id'] ?? ''}';
    if (!isUuid(user) || !isUuid(listing)) {
      return null;
    }
    final score = row['score'];
    return _HostFit(
      userId: user,
      listingId: listing,
      listingTitle: '${row['listing_title'] ?? ''}',
      result:
          fitResultFromRow(row, kind: 'seeker') ??
          FitResult(
            id: listing,
            kind: 'seeker',
            score: score is num ? score.round() : null,
            band: '${row['band'] ?? ''}',
            estimated: row['estimated'] == true,
            missesMust: row['misses_must'] == true,
            factors: const [],
          ),
    );
  }
}

int? _money(Object? value) {
  if (value is int) {
    return value;
  }
  if (value is num) {
    return value.round();
  }
  final parsed = int.tryParse('$value');
  return parsed;
}
