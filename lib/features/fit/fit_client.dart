import 'dart:async';

import 'package:homizi/features/fit/fit_result.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// The only match calls: `flat_fit`, `flatmate_fit`, and learned weights.
abstract interface class FitClient {
  Future<Map<String, FitResult>> flatFit(List<String> listingIds);

  Future<Map<String, FitResult>> flatmateFit(List<String> userIds);

  Future<List<LearnedWeight>> learnedWeights();

  Future<void> resetLearnedWeights();
}

class EmptyFitClient implements FitClient {
  const EmptyFitClient();

  @override
  Future<Map<String, FitResult>> flatFit(List<String> listingIds) async {
    return const {};
  }

  @override
  Future<Map<String, FitResult>> flatmateFit(List<String> userIds) async {
    return const {};
  }

  @override
  Future<List<LearnedWeight>> learnedWeights() async => const [];

  @override
  Future<void> resetLearnedWeights() async {}
}

class SupabaseFitClient implements FitClient {
  const SupabaseFitClient(this._client);

  final SupabaseClient _client;

  @override
  Future<Map<String, FitResult>> flatFit(List<String> listingIds) {
    return _map(
      'flat_fit',
      'p_listing_ids',
      listingIds,
      kind: 'listing',
    );
  }

  @override
  Future<Map<String, FitResult>> flatmateFit(List<String> userIds) {
    return _map(
      'flatmate_fit',
      'p_user_ids',
      userIds,
      kind: 'flatmate',
    );
  }

  @override
  Future<List<LearnedWeight>> learnedWeights() async {
    final raw = await _client.rpc<dynamic>('my_learned_weights');
    return learnedWeightsFromRpc(raw);
  }

  @override
  Future<void> resetLearnedWeights() async {
    await _client.rpc<dynamic>('reset_learned_weights');
  }

  Future<Map<String, FitResult>> _map(
    String fn,
    String param,
    List<String> ids, {
    required String kind,
  }) async {
    if (ids.isEmpty) {
      return const {};
    }
    final raw = await _client.rpc<dynamic>(fn, params: {param: ids});
    final rows = fitResultsFromRpc(raw, kind: kind);
    unawaited(_storeSnapshots(kind, ids));
    return {for (final row in rows) row.id: row};
  }

  /// Keeps the engine's row. A project that has not applied the snapshot
  /// function yet is left alone. This does not score.
  Future<void> _storeSnapshots(String kind, List<String> ids) async {
    try {
      await _client.rpc<dynamic>(
        'refresh_fit_snapshots',
        params: {
          'p_side': kind == 'flatmate' ? 'flatmate' : 'tenant',
          'p_ids': ids,
        },
      );
    } catch (_) {}
  }
}

/// Collects ids requested in the same turn into one RPC.
class FitBatcher {
  FitBatcher(this._client);

  final FitClient _client;
  final Map<String, FitResult?> _listings = {};
  final Map<String, FitResult?> _mates = {};
  final Map<String, Completer<FitResult?>> _listingWait = {};
  final Map<String, Completer<FitResult?>> _mateWait = {};
  var _listingFlushing = false;
  var _mateFlushing = false;

  Future<FitResult?> listing(String id) {
    return _one(
      id,
      done: _listings,
      waiting: _listingWait,
      flushing: () => _listingFlushing,
      mark: (value) => _listingFlushing = value,
      load: _client.flatFit,
    );
  }

  Future<FitResult?> flatmate(String id) {
    return _one(
      id,
      done: _mates,
      waiting: _mateWait,
      flushing: () => _mateFlushing,
      mark: (value) => _mateFlushing = value,
      load: _client.flatmateFit,
    );
  }

  Future<FitResult?> _one(
    String id, {
    required Map<String, FitResult?> done,
    required Map<String, Completer<FitResult?>> waiting,
    required bool Function() flushing,
    required void Function(bool value) mark,
    required Future<Map<String, FitResult>> Function(List<String> ids) load,
  }) {
    if (done.containsKey(id)) {
      return Future.value(done[id]);
    }
    final existing = waiting[id];
    if (existing != null) {
      return existing.future;
    }
    final completer = Completer<FitResult?>();
    waiting[id] = completer;
    if (!flushing()) {
      mark(true);
      unawaited(
        _flush(
          done: done,
          waiting: waiting,
          mark: mark,
          load: load,
        ),
      );
    }
    return completer.future;
  }

  Future<void> _flush({
    required Map<String, FitResult?> done,
    required Map<String, Completer<FitResult?>> waiting,
    required void Function(bool value) mark,
    required Future<Map<String, FitResult>> Function(List<String> ids) load,
  }) async {
    await Future<void>.delayed(Duration.zero);
    while (waiting.isNotEmpty) {
      final pending = Map<String, Completer<FitResult?>>.of(waiting);
      waiting.clear();
      Map<String, FitResult> rows = const {};
      try {
        rows = await load(pending.keys.toList());
      } on Object {
        rows = const {};
      }
      for (final entry in pending.entries) {
        final value = rows[entry.key];
        done[entry.key] = value;
        if (!entry.value.isCompleted) {
          entry.value.complete(value);
        }
      }
    }
    mark(false);
    if (waiting.isNotEmpty) {
      mark(true);
      await _flush(done: done, waiting: waiting, mark: mark, load: load);
    }
  }
}
