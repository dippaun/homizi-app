import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:homizi/core/l10n/translate.dart';
import 'package:homizi/core/routing/account_prompt.dart';
import 'package:homizi/core/routing/route_paths.dart';
import 'package:homizi/core/widgets/homizi_back.dart';
import 'package:homizi/features/roles/role_provider.dart';
import 'package:homizi/features/session/session_controller.dart';
import 'package:homizi/features/session/sign_in_source.dart';
import 'package:homizi/ui/design/hz_social.dart';
import 'package:homizi/ui/kit/homizi_toast.dart';

/// Shown when Filters is opened by anyone who is not a tenant: the canvas
/// empty page with the one step that makes it theirs.
class SearchTenantPrompt extends ConsumerWidget {
  const SearchTenantPrompt({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final signedIn = ref.watch(signedInProvider);
    return Scaffold(
      key: const Key('search-tenant-prompt'),
      backgroundColor: Colors.white,
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.only(bottom: 32),
          children: [
            HzTitleBar(
              plain: 'Search',
              italic: 'homes',
              onBack: () => HomiziBackButton.leave(context),
            ),
            const SizedBox(height: 12),
            const HzEmptyLine(
              'Pick the Tenant role to set what you need. HOMIZI then keeps '
              'that search and opens your matches next time.',
              art: 'role_home',
              title: 'Home search is for tenants',
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 24),
              child: HzCta(
                buttonKey: const Key('search-pick-tenant'),
                label: signedIn
                    ? 'Continue as a tenant'
                    : 'Sign in as a tenant',
                onPressed: () =>
                    unawaited(_pick(context, ref, signedIn: signedIn)),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _pick(
    BuildContext context,
    WidgetRef ref, {
    required bool signedIn,
  }) async {
    if (!signedIn) {
      unawaited(context.push(signInReturn(RoutePaths.filters)));
      return;
    }
    final error = await ref
        .read(sessionProvider.notifier)
        .selectPrimaryRole(homiziRoleWire(HomiziRole.tenant));
    if (!context.mounted) {
      return;
    }
    if (error != null) {
      showHomiziToast(
        context,
        homiziText(context, error),
        kind: HomiziToastKind.error,
      );
      return;
    }
    context.go(RoutePaths.filters);
  }
}
