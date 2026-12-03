import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:homizi/core/config/app_config_provider.dart';
import 'package:homizi/features/session/session_controller.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// True when this account is staff or admin. Regular members never see admin.
final adminAccessProvider = FutureProvider<bool>((ref) async {
  final config = ref.watch(appConfigProvider);
  final userId = ref.watch(sessionProvider).userId;
  if (!config.connectsToSupabase || userId == null || userId.isEmpty) {
    return false;
  }
  final client = Supabase.instance.client;
  try {
    final staff = await client.rpc<dynamic>('is_staff');
    if (staff == true) {
      return true;
    }
  } on Object {
    // Fall through to the role row.
  }
  try {
    final rows = await client
        .from('account_roles')
        .select('role, status')
        .eq('user_id', userId);
    for (final raw in rows) {
      final role = raw['role']?.toString() ?? '';
      final status = raw['status']?.toString() ?? '';
      if ((role == 'admin' || role == 'staff') &&
          (status == 'active' || status == 'submitted')) {
        return true;
      }
    }
  } on Object {
    return false;
  }
  try {
    final row = await client
        .from('staff_roles')
        .select('user_id')
        .eq('user_id', userId)
        .maybeSingle();
    return row != null;
  } on Object {
    return false;
  }
});
