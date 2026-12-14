import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:homizi/core/config/app_config_provider.dart';
import 'package:homizi/features/priorities/priority_preferences.dart';
import 'package:homizi/features/priorities/priority_profile.dart';
import 'package:homizi/features/roommates/roomie/priority_match.dart';
import 'package:homizi/features/roommates/roomie/roomie_catalog.dart';
import 'package:homizi/features/roommates/roomie/roomie_logic.dart';
import 'package:homizi/features/roommates/roomie/roomie_models.dart';
import 'package:homizi/features/session/session_controller.dart';

/// Demo mode treats the viewer as verified and premium.
/// Otherwise lifestyle details stay behind verification.
final roomieViewerProvider = Provider<RoomieViewer>((ref) {
  final demo = ref.watch(appConfigProvider).demoSkipLogin;
  return RoomieViewer(isVerified: demo, isPremium: demo);
});

class RoomieViewer {
  const RoomieViewer({required this.isVerified, required this.isPremium});

  final bool isVerified;

  /// Premium plan. True for the staging demo.
  final bool isPremium;

  bool get canSeeLifestyle =>
      canSeeRoomieLifestyle(isVerified: isVerified, isPremium: isPremium);
}

final roomieProvider = NotifierProvider<RoomieController, RoomieState>(
  RoomieController.new,
);

final searchPrioritiesProvider =
    NotifierProvider<SearchPrioritiesController, SearchPriorities>(
      SearchPrioritiesController.new,
    );

class SearchPrioritiesController extends Notifier<SearchPriorities> {
  var _touched = false;

  /// Bumped on every build and account change. A read that started before
  /// is ignored, so an older blank answer never wins.
  var _generation = 0;

  @override
  SearchPriorities build() {
    // Ranks and lifestyle answers have to outlive the screen that saved them.
    ref.keepAlive();
    // A rebuild (the session reset after a page reload invalidates this
    // provider) starts clean. Keeping the old flag made the new read stop
    // early, so the saved list showed as "Not ranked yet".
    _touched = false;
    _generation++;
    // After a page reload the signed-in session comes back a moment later.
    // Read the saved rows again once it does, so they are never asked twice.
    ref.listen(sessionProvider.select((session) => session.userId), (
      previous,
      next,
    ) {
      if (previous == next) {
        return;
      }
      _touched = false;
      _generation++;
      super.state = const SearchPriorities();
      unawaited(_restore());
    });
    // Saved Priorities decide the match % everywhere, after a reload too.
    Future<void>.microtask(_restore);
    return const SearchPriorities();
  }

  Future<void> _restore() async {
    final generation = _generation;
    SearchPriorities? saved;
    try {
      saved = await ref.read(priorityRepositoryProvider).readTenant();
    } on Object {
      return;
    }
    if (!ref.mounted || generation != _generation || saved == null) {
      // No saved row: the list stays empty until the person adds one.
      return;
    }
    var answers = const PriorityAnswers();
    try {
      answers = await ref.read(priorityProfileProvider.future);
    } on Object {
      // The saved rows still come back without the profile values.
    }
    if (!ref.mounted || generation != _generation) {
      return;
    }
    adoptSaved(saved, answers: answers);
  }

  /// Uses a list read from the database unless one is already in use.
  void adoptSaved(SearchPriorities saved, {PriorityAnswers? answers}) {
    if (_touched || state.saved) {
      return;
    }
    final merged = answers == null
        ? saved
        : prioritiesWithProfile(saved, answers);
    state = merged.copyWith(saved: true);
  }

  @override
  set state(SearchPriorities value) {
    _touched = _touched || value.saved;
    super.state = value;
  }

  void applyBrief(RoomieBrief brief) {
    state = state.applyBrief(brief);
  }

  void setRank(PriorityCriterion criterion, int rank) {
    state = state.withRank(criterion, rank);
  }

  void reorder(int oldIndex, int newIndex) {
    state = state.reordered(oldIndex, newIndex);
  }

  void replace(SearchPriorities next) {
    state = next;
  }

  void save() {
    state = state.copyWith(saved: true);
  }
}

class RoomieState {
  const RoomieState({
    this.brief,
    this.passed = const {},
    this.interested = const {},
    this.threads = const {},
    this.shortlists = const {},
  });

  final RoomieBrief? brief;
  final Set<String> passed;
  final Set<String> interested;
  final Map<String, List<RoomieMessage>> threads;
  final Map<String, List<String>> shortlists;

  RoomieState copyWith({
    RoomieBrief? brief,
    Set<String>? passed,
    Set<String>? interested,
    Map<String, List<RoomieMessage>>? threads,
    Map<String, List<String>>? shortlists,
  }) {
    return RoomieState(
      brief: brief ?? this.brief,
      passed: passed ?? this.passed,
      interested: interested ?? this.interested,
      threads: threads ?? this.threads,
      shortlists: shortlists ?? this.shortlists,
    );
  }
}

class RoomieController extends Notifier<RoomieState> {
  @override
  RoomieState build() {
    // The lifestyle form reads this after Back. A disposed provider would
    // show the defaults again.
    ref.keepAlive();
    return const RoomieState();
  }

  void save(RoomieBrief brief) {
    state = state.copyWith(brief: brief);
  }

  void pass(String id) {
    state = state.copyWith(passed: {...state.passed, id});
  }

  /// Returns true when the person was already interested.
  bool interest(String id) {
    state = state.copyWith(interested: {...state.interested, id});
    return personById(id).likesYou;
  }

  List<RoomieMessage> messagesFor(RoomiePerson person) {
    return state.threads[person.id] ?? seedThread(person);
  }

  void send(RoomiePerson person, String text) {
    final trimmed = text.trim();
    if (trimmed.isEmpty) {
      return;
    }
    final next = [
      ...messagesFor(person),
      RoomieMessage(fromMe: true, text: trimmed),
    ];
    state = state.copyWith(threads: {...state.threads, person.id: next});
  }

  List<String> shortlistFor(RoomiePerson person) {
    return shortlistIds(
      saved: state.shortlists,
      viewer: state.brief,
      person: person,
    );
  }

  void addToShortlist(RoomiePerson person, String flatId) {
    final current = [...shortlistFor(person)];
    if (current.contains(flatId)) {
      return;
    }
    current.add(flatId);
    state = state.copyWith(
      shortlists: {...state.shortlists, person.id: current},
    );
  }
}
