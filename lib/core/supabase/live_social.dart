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
/// Listens on one realtime channel for row changes only. The older row stream
/// first downloaded every visible row of all four tables (every published
/// home, every message) just to learn that nothing had changed yet, and did
/// it once per screen that listened. Every listener now shares one channel
/// and nothing is downloaded until a row changes. A table that is not in the
/// publication yet produces no events and no error on screen.
Stream<void> openLiveSocialChanges(SupabaseClient client) {
  final shared = _sharedLive[client];
  if (shared != null) {
    return shared;
  }
  final stream = _liveChannelChanges(client);
  _sharedLive[client] = stream;
  return stream;
}

final Expando<Stream<void>> _sharedLive = Expando('liveSocial');
var _liveChannelSerial = 0;

Stream<void> _liveChannelChanges(SupabaseClient client) {
  final controller = StreamController<void>.broadcast();
  RealtimeChannel? channel;
  controller.onListen = () {
    try {
      final opened = client.channel(
        'homizi-live-social-${_liveChannelSerial++}',
      );
      for (final table in liveSocialTables) {
        opened.onPostgresChanges(
          event: PostgresChangeEvent.all,
          schema: 'public',
          table: table,
          callback: (_) {
            if (!controller.isClosed) {
              controller.add(null);
            }
          },
        );
      }
      opened.subscribe();
      channel = opened;
    } on Object {
      // Realtime is unavailable; screens still load on open and on resume.
    }
  };
  controller.onCancel = () async {
    final open = channel;
    channel = null;
    if (open != null) {
      try {
        await client.removeChannel(open);
      } on Object {
        // Already closed.
      }
    }
  };
  return controller.stream;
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
