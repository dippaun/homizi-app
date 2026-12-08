import 'package:supabase_flutter/supabase_flutter.dart';

/// True when [Supabase.initialize] has finished.
///
/// `Supabase.instance` asserts in debug builds when it is not initialised,
/// and its `client` throws in release builds. Demo mode, the on-device test
/// login and widget tests run without Supabase, so read the flag through
/// this guard instead of `Supabase.instance.isInitialized`.
bool supabaseReady() {
  try {
    return Supabase.instance.isInitialized;
  } on Object {
    return false;
  }
}

/// The live client, or null in demo mode and tests.
SupabaseClient? supabaseClientOrNull() =>
    supabaseReady() ? Supabase.instance.client : null;
