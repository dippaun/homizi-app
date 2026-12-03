import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:homizi/core/config/app_config.dart';
import 'package:homizi/core/config/app_config_provider.dart';
import 'package:homizi/features/account/account_gateway.dart';
import 'package:homizi/features/account/demo_account_gateway.dart';
import 'package:homizi/features/account/supabase_account_gateway.dart';
import 'package:homizi/features/auth/otp/captcha_token.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// Login can drop the hosted project and use the on-device demo session.
class ForceDemoMode extends Notifier<bool> {
  @override
  bool build() => false;

  void setEnabled(bool value) => state = value;
}

final forceDemoModeProvider = NotifierProvider<ForceDemoMode, bool>(
  ForceDemoMode.new,
);

/// One on-device account for this process. [DemoAccountGateway.bindUser]
/// clears it when the signed-in person changes. A new instance on every read
/// would keep the previous photo in device storage and lose the reset.
final demoAccountGatewayProvider = Provider<DemoAccountGateway>(
  (ref) => DemoAccountGateway(),
);

final accountGatewayProvider = Provider<AccountGateway>((ref) {
  final config = ref.watch(appConfigProvider);
  final forceDemo = ref.watch(forceDemoModeProvider);
  final captcha = ref.watch(captchaTokenProvider);
  if (!config.connectsToSupabase || forceDemo) {
    return ref.watch(demoAccountGatewayProvider);
  }
  return SupabaseAccountGateway(
    Supabase.instance.client,
    allowDevPassword: config.allowsDevOtp,
    captchaToken: captcha,
    logAuthCodes: config.environment != AppEnvironment.prod,
    isStagingTestPhone: (phone) => config.phoneTestCode(phone) != null,
  );
});
