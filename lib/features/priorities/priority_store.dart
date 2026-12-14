import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:homizi/features/matching/match_controller.dart';
import 'package:homizi/features/matching/priority_keys.dart';

enum PriorityPhase { loading, ready, empty, error }

class PriorityState {
  const PriorityState({
    required this.phase,
    required this.tenantOrder,
    required this.hostOrder,
    this.saved = false,
    this.synced = false,
    this.message = '',
  });

  /// Nothing is ranked until the person saves an order. A starting order is
  /// never shown as their choice.
  const PriorityState.ready()
    : phase = PriorityPhase.ready,
      tenantOrder = const [],
      hostOrder = const [],
      saved = false,
      synced = false,
      message = '';

  final PriorityPhase phase;
  final List<PriorityKey> tenantOrder;
  final List<PriorityKey> hostOrder;
  final bool saved;
  final bool synced;
  final String message;

  List<PriorityKey> orderFor({required bool host}) =>
      host ? hostOrder : tenantOrder;

  PriorityState copyWith({
    PriorityPhase? phase,
    List<PriorityKey>? tenantOrder,
    List<PriorityKey>? hostOrder,
    bool? saved,
    bool? synced,
    String? message,
  }) {
    return PriorityState(
      phase: phase ?? this.phase,
      tenantOrder: tenantOrder ?? this.tenantOrder,
      hostOrder: hostOrder ?? this.hostOrder,
      saved: saved ?? this.saved,
      synced: synced ?? this.synced,
      message: message ?? this.message,
    );
  }
}

class PriorityController extends Notifier<PriorityState> {
  @override
  PriorityState build() {
    ref.keepAlive();
    return const PriorityState.ready();
  }

  void reorder({
    required bool host,
    required int oldIndex,
    required int newIndex,
  }) {
    final current = state.orderFor(host: host);
    if (oldIndex < 0 || oldIndex >= current.length) {
      return;
    }
    final next = [...current];
    final moved = next.removeAt(oldIndex);
    var target = newIndex;
    if (target < 0) {
      target = 0;
    }
    if (target > next.length) {
      target = next.length;
    }
    next.insert(target, moved);
    state = host
        ? state.copyWith(hostOrder: next, phase: PriorityPhase.ready)
        : state.copyWith(tenantOrder: next, phase: PriorityPhase.ready);
  }

  /// Opens the editor with nothing ranked. No made-up order is filled in.
  void useStartingOrder({required bool host}) {
    state = host
        ? state.copyWith(
            hostOrder: const [],
            phase: PriorityPhase.ready,
            message: '',
          )
        : state.copyWith(
            tenantOrder: const [],
            phase: PriorityPhase.ready,
            message: '',
          );
  }

  void markLoading() {
    state = state.copyWith(phase: PriorityPhase.loading, message: '');
  }

  /// Publishes the order to the in-app lists. The database row is written
  /// only by [PriorityRepository] (priority_preferences + match_preferences),
  /// which also carries the real must-haves, so nothing here sends an empty
  /// must-have list or a starting order.
  Future<bool> save({required bool host}) async {
    final order = state.orderFor(host: host);
    if (order.isEmpty) {
      state = state.copyWith(
        phase: PriorityPhase.empty,
        message: 'There is nothing to rank yet.',
      );
      return false;
    }
    _publish(host: host, order: order);
    state = state.copyWith(
      phase: PriorityPhase.ready,
      saved: true,
      message: '',
    );
    return true;
  }

  /// Sets [order] and publishes it. The database write is done by
  /// [PriorityRepository.saveTenant] / [PriorityRepository.saveHost].
  Future<bool> saveOrder({
    required bool host,
    required List<PriorityKey> order,
  }) async {
    state = host
        ? state.copyWith(hostOrder: order, phase: PriorityPhase.ready)
        : state.copyWith(tenantOrder: order, phase: PriorityPhase.ready);
    _publish(host: host, order: order);
    state = state.copyWith(saved: true, message: '');
    return true;
  }

  void _publish({required bool host, required List<PriorityKey> order}) {
    if (host) {
      SavedRanks.host = order;
      return;
    }
    final factors = tenantFactorsIn(order);
    SavedRanks.tenant = factors;
    ref.read(matchControllerProvider.notifier).applyTenantSpec(factors);
  }
}

final priorityStateProvider =
    NotifierProvider<PriorityController, PriorityState>(PriorityController.new);
