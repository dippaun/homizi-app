import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:homizi/core/config/app_config_provider.dart';
import 'package:homizi/core/ids/uuid_id.dart';
import 'package:homizi/features/account/account_providers.dart';
import 'package:homizi/features/fit/fit_providers.dart';
import 'package:homizi/features/session/sign_in_source.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// One row of the server's deck_rank(kind, ids). The app only orders by
/// [rankKey] and drops rows that are not [visible]. It never scores, and the
/// match % on a card still comes from flat_fit / flatmate_fit.
class DeckRank {
  const DeckRank({
    required this.id,
    required this.rankKey,
    required this.visible,
    this.active,
  });

  final String id;
  final int rankKey;
  final bool visible;
  final String? active;
}

Map<String, DeckRank> deckRanksFromRpc(Object? raw) {
  if (raw is! List) {
    return const {};
  }
  final out = <String, DeckRank>{};
  for (final item in raw) {
    if (item is! Map) {
      continue;
    }
    final id = item['id'];
    final key = item['rank_key'];
    if (id is! String || key is! num) {
      continue;
    }
    final active = item['active'];
    out[id] = DeckRank(
      id: id,
      rankKey: key.toInt(),
      visible: item['visible'] != false,
      active: active is String ? active : null,
    );
  }
  return out;
}

abstract interface class DeckRankClient {
  Future<Map<String, DeckRank>> rank(String kind, List<String> ids);

  Future<Map<String, String?>> activity(List<String> userIds);
}

class EmptyDeckRankClient implements DeckRankClient {
  const EmptyDeckRankClient();

  @override
  Future<Map<String, DeckRank>> rank(String kind, List<String> ids) async =>
      const {};

  @override
  Future<Map<String, String?>> activity(List<String> userIds) async => const {};
}

class SupabaseDeckRankClient implements DeckRankClient {
  const SupabaseDeckRankClient(this._client);

  final SupabaseClient _client;

  @override
  Future<Map<String, DeckRank>> rank(String kind, List<String> ids) async {
    if (ids.isEmpty) {
      return const {};
    }
    try {
      final raw = await _client.rpc<dynamic>(
        'deck_rank',
        params: {'p_kind': kind, 'p_ids': ids},
      );
      return deckRanksFromRpc(raw);
    } on Object {
      // A database without deck_rank keeps the engine-score order.
      return const {};
    }
  }

  @override
  Future<Map<String, String?>> activity(List<String> userIds) async {
    if (userIds.isEmpty) {
      return const {};
    }
    try {
      final raw = await _client.rpc<dynamic>(
        'activity_labels',
        params: {'p_user_ids': userIds},
      );
      final out = <String, String?>{};
      if (raw is List) {
        for (final item in raw) {
          if (item is Map && item['user_id'] is String) {
            final label = item['label'];
            out[item['user_id'] as String] = label is String ? label : null;
          }
        }
      }
      return out;
    } on Object {
      return const {};
    }
  }
}

final deckRankClientProvider = Provider<DeckRankClient>((ref) {
  final config = ref.watch(appConfigProvider);
  final forceDemo = ref.watch(forceDemoModeProvider);
  final signedIn = ref.watch(signedInProvider);
  if (!config.connectsToSupabase || forceDemo || !signedIn) {
    return const EmptyDeckRankClient();
  }
  return SupabaseDeckRankClient(Supabase.instance.client);
});

typedef DeckRankQuery = ({String kind, String ids});

/// [ids] is a sorted, comma-joined id list so equal decks share one call.
final deckRankProvider =
    FutureProvider.family<Map<String, DeckRank>, DeckRankQuery>((ref, query) {
      ref.watch(fitEpochProvider);
      final ids = query.ids.isEmpty ? const <String>[] : query.ids.split(',');
      return ref.watch(deckRankClientProvider).rank(query.kind, ids);
    });

DeckRankQuery deckRankQuery(String kind, Iterable<String> ids) {
  final list = {
    for (final id in ids)
      if (isUuid(id)) id,
  }.toList()..sort();
  return (kind: kind, ids: list.join(','));
}

Map<String, DeckRank>? _watchRanks(
  WidgetRef ref,
  String kind,
  Iterable<String> ids,
) {
  final query = deckRankQuery(kind, ids);
  if (query.ids.isEmpty) {
    return null;
  }
  final answered = ref.watch(deckRankProvider(query)).asData?.value;
  if (answered != null && answered.isNotEmpty) {
    _lastRanks[kind] = answered;
    return answered;
  }
  // A swipe changes the id list, which asks deck_rank again. Until it
  // answers, keep the last order for the cards still on the deck so the
  // deck does not reshuffle and then jump back.
  final last = _lastRanks[kind];
  if (last == null) {
    return null;
  }
  final wanted = query.ids.split(',').toSet();
  final kept = {
    for (final entry in last.entries)
      if (wanted.contains(entry.key)) entry.key: entry.value,
  };
  return kept.isEmpty ? null : kept;
}

/// Last deck_rank answer per kind, used while a new list is being ranked.
final Map<String, Map<String, DeckRank>> _lastRanks = {};

/// Order keys for homes: the server's deck_rank when it answered, else the
/// engine's own scores. Higher comes first. Only for sorting.
Map<String, int> watchListingOrder(WidgetRef ref, Iterable<String> ids) {
  final scores = watchListingScores(ref, ids);
  final ranks = _watchRanks(ref, 'listing', ids);
  if (ranks == null) {
    return scores;
  }
  return {for (final row in ranks.values) row.id: row.rankKey};
}

/// Order keys for people, as [watchListingOrder].
Map<String, int> watchFlatmateOrder(WidgetRef ref, Iterable<String> ids) {
  final scores = watchFlatmateScores(ref, ids);
  final ranks = _watchRanks(ref, 'flatmate', ids);
  if (ranks == null) {
    return scores;
  }
  return {for (final row in ranks.values) row.id: row.rankKey};
}

/// True once the server's people order for [ids] has answered (or failed),
/// so a deck is never shown in one order and then reshuffled.
bool watchFlatmateOrderSettled(WidgetRef ref, Iterable<String> ids) {
  final query = deckRankQuery('flatmate', ids);
  if (query.ids.isEmpty) {
    return true;
  }
  final state = ref.watch(deckRankProvider(query));
  return !state.isLoading || state.hasValue || state.hasError;
}

/// People the server hides from decks (not seen for 30 days).
Set<String> watchHiddenPeople(WidgetRef ref, Iterable<String> ids) {
  final ranks = _watchRanks(ref, 'flatmate', ids);
  if (ranks == null) {
    return const {};
  }
  return {
    for (final row in ranks.values)
      if (!row.visible) row.id,
  };
}

/// Orders [items] by [order] (higher first), keeping the incoming order for
/// ties and for items with no key. Drops ids in [hidden].
List<T> applyDeckOrder<T>(
  List<T> items,
  String Function(T item) idOf,
  Map<String, int> order, {
  Set<String> hidden = const {},
}) {
  final indexed = <(int, T)>[
    for (var i = 0; i < items.length; i++)
      if (!hidden.contains(idOf(items[i]))) (i, items[i]),
  ];
  if (order.isEmpty) {
    return [for (final row in indexed) row.$2];
  }
  indexed.sort((a, b) {
    final left = order[idOf(a.$2)];
    final right = order[idOf(b.$2)];
    if (left != null && right != null && left != right) {
      return right.compareTo(left);
    }
    if (left != null && right == null) {
      return -1;
    }
    if (left == null && right != null) {
      return 1;
    }
    return a.$1.compareTo(b.$1);
  });
  return [for (final row in indexed) row.$2];
}

/// Batches activity label requests made in the same frame into one call.
class ActivityBatcher {
  ActivityBatcher(this._client);

  final DeckRankClient _client;
  final Map<String, Completer<String?>> _waiting = {};
  var _scheduled = false;

  Future<String?> label(String userId) {
    if (!isUuid(userId)) {
      return Future<String?>.value();
    }
    final existing = _waiting[userId];
    if (existing != null) {
      return existing.future;
    }
    final completer = Completer<String?>();
    _waiting[userId] = completer;
    if (!_scheduled) {
      _scheduled = true;
      unawaited(_flush());
    }
    return completer.future;
  }

  Future<void> _flush() async {
    await Future<void>.microtask(() {});
    final pending = Map<String, Completer<String?>>.of(_waiting);
    _waiting.clear();
    _scheduled = false;
    Map<String, String?> rows = const {};
    try {
      rows = await _client.activity(pending.keys.toList());
    } on Object {
      rows = const {};
    }
    for (final entry in pending.entries) {
      if (!entry.value.isCompleted) {
        entry.value.complete(rows[entry.key]);
      }
    }
  }
}

final activityBatcherProvider = Provider<ActivityBatcher>((ref) {
  return ActivityBatcher(ref.watch(deckRankClientProvider));
});

final personActivityProvider = FutureProvider.family<String?, String>((
  ref,
  userId,
) {
  return ref.watch(activityBatcherProvider).label(userId);
});
