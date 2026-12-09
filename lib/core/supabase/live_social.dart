import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// Tables a second signed-in person should see without refreshing.
const liveSocialTables = <String>[
  'properties',
  'interests',
  'matches',
  'messages',
];

/// Emits when one of [liveSocialTables] changes.
///
/// Uses the Supabase row stream, which listens on a realtime channel. A table
/// that is not in the publication yet, or a project that has not been migrated,
/// produces no events and does not surface an error to the screen.
Stream<void> openLiveSocialChanges(SupabaseClient client) {
  return liveTableChanges([
    for (final table in liveSocialTables)
      () => client.from(table).stream(primaryKey: ['id']),
  ]);
}

/// Merges row streams into one change signal, opened on first listen.
///
/// A row stream sends the current rows first. That is not a change, so it is
/// skipped; otherwise every screen that just loaded would reload once per
/// table (the Likes tab called list_roommate_seekers three times a visit).
Stream<void> liveTableChanges(List<Stream<Object?> Function()> tables) {
  final controller = StreamController<void>.broadcast();
  final subscriptions = <StreamSubscription<Object?>>[];

  controller.onListen = () {
    for (final open in tables) {
      try {
        final subscription = open()
            .skip(1)
            .listen(
              (_) {
                if (!controller.isClosed) {
                  controller.add(null);
                }
              },
              onError: (_) {},
              cancelOnError: false,
            );
        subscriptions.add(subscription);
      } on Object {
        // The stream is unavailable until the table is in the publication.
      }
    }
  };
  controller.onCancel = () async {
    for (final subscription in subscriptions) {
      await subscription.cancel();
    }
    subscriptions.clear();
  };
  return controller.stream;
}

/// Refetches feeds when the app returns to the foreground.
class ResumeRefresh extends WidgetsBindingObserver {
  ResumeRefresh(this.onResume);

  final void Function() onResume;

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      onResume();
    }
  }
}
