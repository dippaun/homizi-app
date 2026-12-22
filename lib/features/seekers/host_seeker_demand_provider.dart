import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:homizi/core/config/app_config_provider.dart';
import 'package:homizi/core/ids/uuid_id.dart';
import 'package:homizi/features/account/account_providers.dart';
import 'package:homizi/features/seekers/host_seeker_cards.dart';
import 'package:homizi/features/session/session_controller.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// The caller's real seeker counts (`host_seeker_demand`). Null in demo mode,
/// signed out, or before the function is on the database: then no number is
/// shown.
final hostSeekerDemandProvider = FutureProvider.autoDispose<HostSeekerDemand?>((
  ref,
) async {
  final config = ref.watch(appConfigProvider);
  final self = ref.watch(sessionProvider).userId;
  if (!config.connectsToSupabase ||
      ref.watch(forceDemoModeProvider) ||
      self == null ||
      !isUuid(self)) {
    return null;
  }
  return loadHostSeekerDemand(Supabase.instance.client);
});
