import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:homizi/core/config/app_config_provider.dart';
import 'package:homizi/features/account/account_providers.dart';
import 'package:homizi/features/profile/demo_profile_hub_gateway.dart';
import 'package:homizi/features/profile/domain/profile_activity.dart';
import 'package:homizi/features/profile/profile_hub_gateway.dart';
import 'package:homizi/features/profile/supabase_profile_hub_gateway.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

final profileHubGatewayProvider = Provider<ProfileHubGateway>((ref) {
  final config = ref.watch(appConfigProvider);
  final forceDemo = ref.watch(forceDemoModeProvider);
  final local = DemoProfileHubGateway();
  if (!config.connectsToSupabase || forceDemo) {
    return local;
  }
  final remote = SupabaseProfileHubGateway(Supabase.instance.client);
  if (!config.demoSkipLogin) {
    return remote;
  }
  return _ProfileFallback(remote);
});

class _ProfileFallback implements ProfileHubGateway {
  _ProfileFallback(this._remote);

  final ProfileHubGateway _remote;

  @override
  Future<ProfileActivity> loadActivity() async {
    try {
      return await _remote.loadActivity();
    } catch (_) {
      // A live account with no rows is empty. Demo counts stay off this path.
      return ProfileActivity.empty;
    }
  }
}
