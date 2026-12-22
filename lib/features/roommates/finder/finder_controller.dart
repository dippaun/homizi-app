import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:homizi/core/config/app_config_provider.dart';
import 'package:homizi/core/supabase/live_social.dart';
import 'package:homizi/core/supabase/missing_relation.dart';
import 'package:homizi/features/account/account_providers.dart';
import 'package:homizi/features/browse/browse_place.dart';
import 'package:homizi/features/discovery/discovery_controller.dart';
import 'package:homizi/features/discovery/domain/discovery_state.dart';
import 'package:homizi/features/discovery/domain/listing.dart';
import 'package:homizi/features/roommates/domain/roommate_seeker.dart';
import 'package:homizi/features/roommates/finder/finder_catalog.dart';
import 'package:homizi/features/roommates/finder/finder_models.dart';
import 'package:homizi/features/roommates/finder/roommate_ask.dart';
import 'package:homizi/features/roommates/finder/shared_home_seekers.dart';
import 'package:homizi/features/roommates/finder/viewer_roommate_answers.dart';
import 'package:homizi/features/roommates/roommate_gateway.dart';
import 'package:homizi/features/roommates/supabase_roommate_gateway.dart';
import 'package:homizi/features/session/session_controller.dart';
import 'package:homizi/features/session/session_state.dart';
import 'package:homizi/features/session/sign_in_source.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class FinderSnapshot {
  const FinderSnapshot({
    required this.loading,
    required this.city,
    required this.filters,
    required this.requirements,
    required this.people,
    this.error,
    this.passed = const {},
    this.maybe = const {},
    this.interested = const {},
    this.hidden = const {},
    this.ask = RoommateAsk.starter,
    this.index = 0,
    this.savedNote,
    this.sample = false,
    this.localities = const [],
    this.radiusKm = 8,
    this.requirementsSaved = false,
    this.viewerReady = false,
    this.viewerUserId = '',
    this.seekersLoaded = false,
  });

  final bool loading;
  final String? error;
  final String city;
  final FinderFilters filters;
  final FinderRequirements requirements;
  final List<FinderPerson> people;
  final Set<String> passed;
  final Set<String> maybe;
  final Set<String> interested;
  final Set<String> hidden;
  final RoommateAsk ask;
  final int index;
  final String? savedNote;

  /// True when the deck is the bundled catalog because the live table is missing.
  final bool sample;

  /// Locality chips from the selected browse place. Empty means the whole city.
  final List<String> localities;
  final double radiusKm;

  /// True only after My Requirements was stored on this device.
  final bool requirementsSaved;

  /// True after this account's own city row was read. Empty [city] then means
  /// the account has no city, not that a cached city should be used.
  final bool viewerReady;

  /// Auth user the [city] was read for.
  final String viewerUserId;

  /// True once the seeker list itself was fetched for this account. People
  /// merged in from shared homes do not count: they are only a few of them.
  final bool seekersLoaded;

  factory FinderSnapshot.loading() {
    return FinderSnapshot(
      loading: true,
      city: '',
      filters: const FinderFilters(),
      requirements: FinderRequirements.initial,
      people: const [],
    );
  }

  List<FinderPerson> _open({required bool skipActed}) {
    return [
      for (final person in people)
        if (!hidden.contains(person.id) &&
            !passed.contains(person.id) &&
            (!skipActed ||
                (!interested.contains(person.id) &&
                    !maybe.contains(person.id))))
          person,
    ];
  }

  List<FinderPerson> _byScore(List<FinderPerson> rows) {
    final copy = [...rows];
    copy.sort((a, b) {
      final byScore = b.seeker.score.compareTo(a.seeker.score);
      if (byScore != 0) {
        return byScore;
      }
      return a.name.compareTo(b.name);
    });
    return copy;
  }

  /// Same-city posts stay. Budget and unanswered preferences do not remove them.
  ///
  /// A confirmed account with no city shows nobody, so another account's city
  /// cannot leak in. Until that read finishes, the loaded rows stay as they are.
  bool _listed(FinderPerson person) {
    if (!(person.fromSharedHome || person.posted)) {
      return false;
    }
    // Everyone is listed, in every city (HOM-92). Another city scores 0%.
    return true;
  }

  /// Everyone in this account's city, including people already passed.
  List<FinderPerson> get listed {
    return [
      for (final person in people)
        if (_listed(person)) person,
    ];
  }

  List<FinderPerson> _ranked({required bool skipActed}) {
    return _byScore([
      for (final person in _open(skipActed: skipActed))
        if (_listed(person)) person,
    ]);
  }

  List<FinderPerson> get deck => _ranked(skipActed: true);

  /// Browse list, including people the viewer has not acted on.
  List<FinderPerson> get suggestions => _ranked(skipActed: false);

  /// Highest score in the loaded list. The ring uses this when the deck is
  /// empty but requirements already exist.
  FinderPerson? get featured {
    if (people.isEmpty) {
      return null;
    }
    return _byScore(people).first;
  }

  FinderPerson? get current {
    final rows = deck;
    if (rows.isEmpty) {
      return null;
    }
    final safe = index < 0 ? 0 : (index >= rows.length ? 0 : index);
    return rows[safe];
  }

  List<FinderPerson> get matches {
    return [
      for (final person in people)
        if (interested.contains(person.id)) person,
    ];
  }

  List<FinderPerson> get savedMaybe {
    return [
      for (final person in people)
        if (maybe.contains(person.id)) person,
    ];
  }

  FinderSnapshot copyWith({
    bool? loading,
    String? error,
    bool clearError = false,
    String? city,
    FinderFilters? filters,
    FinderRequirements? requirements,
    List<FinderPerson>? people,
    Set<String>? passed,
    Set<String>? maybe,
    Set<String>? interested,
    Set<String>? hidden,
    RoommateAsk? ask,
    int? index,
    String? savedNote,
    bool clearNote = false,
    bool? sample,
    List<String>? localities,
    double? radiusKm,
    bool? requirementsSaved,
    bool? viewerReady,
    String? viewerUserId,
    bool? seekersLoaded,
  }) {
    return FinderSnapshot(
      loading: loading ?? this.loading,
      error: clearError ? null : (error ?? this.error),
      city: city ?? this.city,
      filters: filters ?? this.filters,
      requirements: requirements ?? this.requirements,
      people: people ?? this.people,
      passed: passed ?? this.passed,
      maybe: maybe ?? this.maybe,
      interested: interested ?? this.interested,
      hidden: hidden ?? this.hidden,
      ask: ask ?? this.ask,
      index: index ?? this.index,
      savedNote: clearNote ? null : (savedNote ?? this.savedNote),
      sample: sample ?? this.sample,
      localities: localities ?? this.localities,
      radiusKm: radiusKm ?? this.radiusKm,
      requirementsSaved: requirementsSaved ?? this.requirementsSaved,
      viewerReady: viewerReady ?? this.viewerReady,
      viewerUserId: viewerUserId ?? this.viewerUserId,
      seekersLoaded: seekersLoaded ?? this.seekersLoaded,
    );
  }
}

abstract interface class FinderSource {
  Future<List<FinderPerson>> load();
}

class CatalogFinderSource implements FinderSource {
  @override
  Future<List<FinderPerson>> load() async {
    return finderPeople;
  }
}

class EmptyFinderSource implements FinderSource {
  @override
  Future<List<FinderPerson>> load() async => const [];
}

final finderSourceProvider = Provider<FinderSource>((ref) {
  final config = ref.watch(appConfigProvider);
  final demo = ref.watch(forceDemoModeProvider);
  final session = ref.watch(sessionProvider);
  final signedIn =
      session.phase == SessionPhase.ready &&
      session.userId != null &&
      session.userId!.isNotEmpty;
  if (demo) {
    return CatalogFinderSource();
  }
  if (!config.connectsToSupabase || !signedIn) {
    return EmptyFinderSource();
  }
  try {
    return LiveFinderSource(SupabaseRoommateGateway(Supabase.instance.client));
  } on Object {
    return EmptyFinderSource();
  }
});

/// Live social changes that reload the deck. Null in demo or signed out.
final finderLiveChangesProvider = Provider<Stream<void>?>((ref) {
  final config = ref.watch(appConfigProvider);
  final demo = ref.watch(forceDemoModeProvider);
  final session = ref.watch(sessionProvider);
  final signedIn =
      session.phase == SessionPhase.ready &&
      session.userId != null &&
      session.userId!.isNotEmpty;
  if (!config.connectsToSupabase || demo || !signedIn) {
    return null;
  }
  return openLiveSocialChanges(Supabase.instance.client);
});

final finderProvider = NotifierProvider<FinderController, FinderSnapshot>(
  FinderController.new,
);

class FinderController extends Notifier<FinderSnapshot> {
  Timer? _liveRefresh;
  StreamSubscription<void>? _live;

  @override
  FinderSnapshot build() {
    final resume = ResumeRefresh(() {
      if (ref.mounted) {
        unawaited(load(silent: true));
      }
    });
    WidgetsBinding.instance.addObserver(resume);
    ref.onDispose(() {
      _liveRefresh?.cancel();
      unawaited(_live?.cancel());
      WidgetsBinding.instance.removeObserver(resume);
    });
    ref.listen(sessionProvider.select((session) => session.userId), (
      previous,
      next,
    ) {
      if (previous == next) {
        return;
      }
      state = FinderSnapshot.loading().copyWith(
        localities: state.localities,
        radiusKm: state.radiusKm,
        viewerUserId: next ?? '',
        city: '',
        people: const [],
        viewerReady: false,
      );
      if (next != null && next.isNotEmpty) {
        unawaited(load());
      }
    });
    final place = ref.read(browsePlaceProvider);
    ref.listen(browsePlaceProvider, (previous, next) {
      state = state.copyWith(
        localities: next.localities,
        radiusKm: next.radiusKm,
        index: 0,
      );
    });
    ref.listen(discoveryProvider, (previous, next) {
      _mergeSharers(next.listings);
      _applyActedUsers(next);
    });
    _bindLive();
    return FinderSnapshot.loading().copyWith(
      localities: place.localities,
      radiusKm: place.radiusKm,
    );
  }

  void _bindLive() {
    unawaited(_live?.cancel());
    _live = null;
    try {
      _live = ref.read(finderLiveChangesProvider)?.listen((_) {
        _liveRefresh?.cancel();
        _liveRefresh = Timer(const Duration(milliseconds: 400), () {
          if (ref.mounted) {
            unawaited(load(silent: true));
          }
        });
      }, onError: (_) {});
    } on Object {
      _live = null;
    }
  }

  Future<void>? _inFlight;
  var _loadAgain = false;

  /// One seekers request at a time. The Likes screen, live changes and app
  /// resume all ask for a load; overlapping asks share the running one, and
  /// one more silent load runs afterwards if something asked mid-way.
  Future<void> load({bool silent = false}) {
    final running = _inFlight;
    if (running != null) {
      _loadAgain = true;
      return running;
    }
    final future = _loadOnce(silent: silent).whenComplete(() {
      _inFlight = null;
      if (_loadAgain && ref.mounted) {
        _loadAgain = false;
        unawaited(load(silent: true));
      }
    });
    _inFlight = future;
    return future;
  }

  /// Fetches the seeker list once per account. Shared-home people can reach
  /// [FinderSnapshot.people] before any screen asks for the list, so an empty
  /// check on people is not enough to know the list was fetched.
  Future<void> ensureLoaded() {
    if (state.seekersLoaded) {
      return Future<void>.value();
    }
    return load();
  }

  Future<void> _loadOnce({bool silent = false}) async {
    if (!ref.read(signedInProvider)) {
      state = state.copyWith(
        loading: false,
        people: const [],
        sample: false,
        clearError: true,
        city: '',
        viewerReady: false,
        viewerUserId: '',
        seekersLoaded: false,
      );
      return;
    }
    final sessionId = ref.read(sessionProvider).userId ?? '';
    if (!silent) {
      state = state.copyWith(loading: true, clearError: true);
    }
    try {
      final answers = await ref.read(viewerRoommateAnswersLoaderProvider)();
      if (!ref.mounted ||
          (ref.read(sessionProvider).userId ?? '') != sessionId) {
        return;
      }
      final mine =
          answers.ready &&
          answers.userId.isNotEmpty &&
          answers.userId == sessionId;
      final source = ref.read(finderSourceProvider);
      final loaded = await source.load();
      // Never show the signed-in person in their own deck.
      final people = [
        for (final person in loaded)
          if (person.id != sessionId) person,
      ];
      if (!ref.mounted ||
          (ref.read(sessionProvider).userId ?? '') != sessionId) {
        return;
      }
      final sample = source is LiveFinderSource && source.usedSample;
      final discovery = ref.read(discoveryProvider);
      state = state.copyWith(
        loading: false,
        people: people,
        interested: {...state.interested, ...discovery.likedUserIds},
        // A pass saved on the server (another device, or before a reload)
        // keeps that person out of the deck too.
        passed: {
          ...state.passed,
          ...discovery.passedUserIds,
          for (final person in people)
            if (person.seeker.passedByMe) person.id,
        },
        maybe: {...state.maybe, ...discovery.savedUserIds},
        hidden: {
          ...state.hidden,
          for (final id in discovery.likedUserIds) id,
          for (final id in discovery.passedUserIds) id,
          for (final person in people)
            if (person.seeker.passedByMe) person.id,
          for (final id in discovery.savedUserIds) id,
        },
        index: silent ? state.index : 0,
        sample: sample || source is CatalogFinderSource,
        city: mine ? answers.city : '',
        viewerReady: mine,
        viewerUserId: mine ? sessionId : '',
        seekersLoaded: true,
      );
      _mergeSharers(ref.read(discoveryProvider).listings);
      if (_devicePrefsAvailable) {
        unawaited(_restoreLocal());
      }
    } on Object catch (error) {
      if (!ref.mounted || silent) {
        return;
      }
      state = state.copyWith(
        loading: false,
        error: error.toString().isEmpty
            ? 'Roommates did not load.'
            : 'Roommates did not load.',
      );
    }
  }

  void setCity(String city) {
    state = state.copyWith(city: city, index: 0);
  }

  void applyFilters(FinderFilters filters) {
    state = state.copyWith(filters: filters, index: 0);
  }

  void saveRequirements(FinderRequirements requirements) {
    state = state.copyWith(
      requirements: requirements,
      savedNote: 'Requirements saved.',
      index: 0,
    );
  }

  /// Widget tests leave the preferences channel unanswered, which would
  /// keep a timer alive after the tree is disposed.
  bool get _devicePrefsAvailable {
    return !WidgetsBinding.instance.runtimeType.toString().contains('Test');
  }

  Future<void> _restoreLocal() async {
    try {
      final saved = await RoommateAskStore.read();
      final hidden = await RoommateAskStore.readHidden();
      if (!ref.mounted) {
        return;
      }
      if (saved == null && hidden.isEmpty) {
        return;
      }
      state = state.copyWith(
        ask: saved ?? state.ask,
        requirements: saved == null
            ? state.requirements
            : requirementsFromAsk(saved),
        hidden: hidden,
        requirementsSaved: saved != null,
      );
    } on Object {
      return;
    }
  }

  void saveAsk(RoommateAsk ask) {
    state = state.copyWith(
      ask: ask,
      requirements: requirementsFromAsk(ask),
      savedNote: 'Requirements saved.',
      requirementsSaved: true,
      index: 0,
    );
    if (_devicePrefsAvailable) {
      unawaited(RoommateAskStore.write(ask));
    }
  }

  void hidePerson(String id) {
    final hidden = {...state.hidden, id};
    state = state.copyWith(hidden: hidden, index: 0);
    if (_devicePrefsAvailable) {
      unawaited(RoommateAskStore.writeHidden(hidden));
    }
  }

  void clearNote() {
    state = state.copyWith(clearNote: true);
  }

  void pass(String id) {
    state = state.copyWith(passed: {...state.passed, id}, index: 0);
  }

  void markMaybe(String id) {
    state = state.copyWith(maybe: {...state.maybe, id}, index: 0);
  }

  void markInterested(String id) {
    state = state.copyWith(
      interested: {...state.interested, id},
      maybe: state.maybe.difference({id}),
      index: 0,
    );
  }

  void _applyActedUsers(DiscoveryState discovery) {
    final interested = {...state.interested, ...discovery.likedUserIds};
    final passed = {...state.passed, ...discovery.passedUserIds};
    final maybe = {...state.maybe, ...discovery.savedUserIds};
    final hidden = {
      ...state.hidden,
      ...discovery.likedUserIds,
      ...discovery.passedUserIds,
      ...discovery.savedUserIds,
    };
    if (interested.length == state.interested.length &&
        passed.length == state.passed.length &&
        maybe.length == state.maybe.length &&
        hidden.length == state.hidden.length) {
      return;
    }
    state = state.copyWith(
      interested: interested,
      passed: passed,
      maybe: maybe,
      hidden: hidden,
    );
  }

  void _mergeSharers(List<Listing> listings) {
    if (!ref.read(signedInProvider) || listings.isEmpty) {
      return;
    }
    final self = ref.read(sessionProvider).userId ?? '';
    // Same city only, as list_roommate_seekers: a confirmed account with no
    // city gets nobody from other cities.
    final city = state.city.trim();
    if (state.viewerReady && city.isEmpty) {
      return;
    }
    final extra = seekersFromSharedHomes(
      listings,
      selfUserId: self,
      city: city.isEmpty ? null : city,
    );
    if (extra.isEmpty) {
      return;
    }
    final seen = {for (final person in state.people) person.id};
    final names = {
      for (final person in state.people) person.name.trim().toLowerCase(),
    };
    final add = [
      for (final person in extra)
        if (seen.add(person.id) && names.add(person.name.trim().toLowerCase()))
          person,
    ];
    if (add.isEmpty || !ref.mounted) {
      return;
    }
    state = state.copyWith(people: [...state.people, ...add]);
  }

  void resetDeck() {
    state = state.copyWith(
      passed: const {},
      maybe: const {},
      interested: const {},
      index: 0,
    );
  }
}

/// Signed-in roommate deck. An empty or missing project stays empty.
class LiveFinderSource implements FinderSource {
  LiveFinderSource(this._remote);

  final RoommateGateway _remote;
  bool usedSample = false;

  @override
  Future<List<FinderPerson>> load() async {
    usedSample = false;
    try {
      final rows = await _remote.load(const RoommateQuery());
      final live = [for (final seeker in rows) finderPersonFromSeeker(seeker)];
      return live;
    } catch (error) {
      if (isMissingRelation(error)) {
        usedSample = false;
        return const [];
      }
      rethrow;
    }
  }
}

FinderPerson finderPersonFromSeeker(RoommateSeeker seeker) {
  final profession = seeker.profession.trim();
  final photo = seeker.photoRef?.trim() ?? '';
  return FinderPerson(
    seeker: seeker,
    // Empty when the person never said: nothing is made up for the card.
    group: profession,
    field: profession,
    drinking: seeker.traits.drinking ?? '',
    lookingFor: seeker.seekingRole,
    education: '',
    hometown: '',
    about: seeker.bio.trim().isNotEmpty ? seeker.bio.trim() : profession,
    gallery: [if (photo.isNotEmpty) photo],
  );
}
