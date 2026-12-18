import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:homizi/app.dart';
import 'package:homizi/core/config/app_config.dart';
import 'package:homizi/core/config/app_config_provider.dart';
import 'package:homizi/core/observability/error_reporting.dart';
import 'package:homizi/core/routing/session_redirect.dart';
import 'package:homizi/core/widgets/homizi_error_boundary.dart';
import 'package:homizi/features/account/account_providers.dart';
import 'package:homizi/features/activity/activity_ping.dart';
import 'package:homizi/features/auth/auth_provider_settings.dart';
import 'package:homizi/features/auth/magic_link_session.dart';
import 'package:homizi/features/push/push_prompt.dart';
import 'package:homizi/features/push/push_providers.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

Future<void> main() async {
  final config = AppConfig.fromDefines();
  await startHomizi(config, () => runHomizi(config));
}

Future<void> runHomizi(AppConfig config) async {
  WidgetsFlutterBinding.ensureInitialized();
  ErrorWidget.builder = homiziErrorWidget;
  // Staging web keeps the accessibility tree on, so screen readers and the
  // end-to-end browser checks can find every button by its label.
  if (kIsWeb && config.environment == AppEnvironment.staging) {
    SemanticsBinding.instance.ensureSemantics();
  }
  final container = ProviderContainer(
    overrides: [appConfigProvider.overrideWithValue(config)],
  );
  final skipLogin = stagingWebSkipsLogin(config, isWeb: kIsWeb);
  if (skipLogin) {
    container.read(forceDemoModeProvider.notifier).setEnabled(true);
  }
  if (config.connectsToSupabase) {
    await Supabase.initialize(
      url: config.supabaseUrl,
      publishableKey: config.supabaseAnonKey,
      // Sign-in emails a 6-digit code and does not set a redirect. The web
      // app uses that code, or the staging test login, and does not open
      // in.homizi.app://. If a phone email also contains a link, PKCE puts
      // the grant in `?code=`. Android drops the URL fragment that implicit
      // flow uses. detectSessionInUri, also the default, lets
      // supabase_flutter exchange that code when the app opens
      // in.homizi.app://login-callback. A typed code uses verifyOTP and does
      // not need the verifier. Deep-link errors are logged and do not block
      // the code field.
    );
    listenForMagicLinkSession(container);
    unawaited(container.read(authProviderSettingsProvider.notifier).load());
  }
  // Splash is the search start. Demo sign-in runs when a path is chosen,
  // so the four branches stay on screen instead of skipping straight home.
  // Push never prompts on open: resume() only refreshes a token the member
  // already allowed. The prompt comes after the first like or match.
  final push = container.read(pushGatewayProvider);
  PushPrompt.install(push.start);
  unawaited(push.resume());
  if (config.connectsToSupabase) {
    final client = Supabase.instance.client;
    // Last active: at most one touch_activity() per 5 minutes.
    ActivityPing.install(() async {
      if (client.auth.currentUser != null) {
        await client.rpc<dynamic>('touch_activity');
      }
    });
    ActivityPing.ping();
    client.auth.onAuthStateChange.listen((state) {
      if (state.event == AuthChangeEvent.signedIn) {
        unawaited(push.resume());
        ActivityPing.forget();
        ActivityPing.ping();
      }
    });
  }
  runApp(
    UncontrolledProviderScope(container: container, child: const HomiziApp()),
  );
}
