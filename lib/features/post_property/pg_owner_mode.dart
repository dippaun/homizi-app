import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:homizi/core/storage/device_string_store.dart';
import 'package:homizi/core/supabase/supabase_ready.dart';
import 'package:homizi/features/session/session_controller.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// Per-person key: [readDeviceString] stores it under the signed-in user,
/// so another account in the same browser does not inherit the PG bar.
const pgOwnerModeKey = 'flutter.homizi.pg_owner';

/// The account's active `account_roles.role`, or null when it can't be read.
typedef ActiveRoleReader = Future<String?> Function(String userId);

Future<String?> readActiveAccountRole(String userId) async {
  if (!supabaseReady()) {
    return null;
  }
  final client = Supabase.instance.client;
  if (client.auth.currentUser?.id != userId) {
    return null;
  }
  try {
    final row = await client
        .from('account_roles')
        .select('role')
        .eq('user_id', userId)
        .eq('is_active_role', true)
        .maybeSingle();
    final role = row?['role']?.toString().trim() ?? '';
    return role.isEmpty ? null : role;
  } on Object {
    return null;
  }
}

final activeRoleReaderProvider = Provider<ActiveRoleReader>(
  (ref) => readActiveAccountRole,
);

/// The person opens the app as a PG owner. For a live account the active
/// `account_roles` row decides; the stored flag is only a fallback.
class PgOwnerMode extends AsyncNotifier<bool> {
  @override
  Future<bool> build() async {
    final userId = ref.watch(
      sessionProvider.select((session) => session.userId),
    );
    if (userId != null && userId.isNotEmpty) {
      final role = await ref.read(activeRoleReaderProvider)(userId);
      if (role != null) {
        final pg = role == 'pg_owner';
        unawaited(writeDeviceString(pgOwnerModeKey, pg ? '1' : '0'));
        return pg;
      }
    }
    final raw = await readDeviceString(pgOwnerModeKey);
    return raw == '1';
  }

  Future<void> enable() async {
    state = const AsyncData(true);
    await writeDeviceString(pgOwnerModeKey, '1');
  }

  /// Leaves PG owner mode, for a switch to another role.
  Future<void> disable() async {
    state = const AsyncData(false);
    await writeDeviceString(pgOwnerModeKey, '0');
  }

  /// Sign-out: the next person on this browser starts without the PG bar.
  /// A live account's own flag stays with that account.
  Future<void> clearForSignOut({required bool signedInAccount}) async {
    state = const AsyncData(false);
    if (!signedInAccount) {
      await writeDeviceString(pgOwnerModeKey, '0');
    }
  }
}

final pgOwnerModeProvider = AsyncNotifierProvider<PgOwnerMode, bool>(
  PgOwnerMode.new,
);

bool pgOwnerActive(AsyncValue<bool> mode) => mode.value == true;
