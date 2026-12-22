import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:homizi/core/config/app_config_provider.dart';
import 'package:homizi/features/account/account_providers.dart';
import 'package:homizi/features/pg_manage/pg_manage_gateway.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

final _localPgManageProvider = Provider<LocalPgManageGateway>(
  (ref) => LocalPgManageGateway(),
);

/// The PG tables on the hosted database, else rooms kept on this device.
final pgManageGatewayProvider = Provider<PgManageGateway>((ref) {
  final config = ref.watch(appConfigProvider);
  final forceDemo = ref.watch(forceDemoModeProvider);
  if (!config.connectsToSupabase || forceDemo) {
    return ref.watch(_localPgManageProvider);
  }
  return SupabasePgManageGateway(Supabase.instance.client);
});
