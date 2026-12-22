import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:homizi/core/l10n/translate.dart';
import 'package:homizi/core/platform/page_reload.dart';
import 'package:homizi/core/routing/route_paths.dart';
import 'package:homizi/core/storage/device_string_store.dart';
import 'package:homizi/core/storage/storage_key.dart';
import 'package:homizi/core/theme/homizi_colors.dart';
import 'package:homizi/core/widgets/current_user_avatar.dart';
import 'package:homizi/features/account/demo_account_gateway.dart';
import 'package:homizi/features/auth/registration_gate.dart';
import 'package:homizi/features/discovery/discovery_controller.dart';
import 'package:homizi/features/priorities/priority_preferences.dart';
import 'package:homizi/features/priorities/priority_store.dart';
import 'package:homizi/features/profile_create/profile_create_draft.dart';
import 'package:homizi/features/profile_create/profile_create_store.dart';
import 'package:homizi/features/profile_create/profile_image_source.dart';
import 'package:homizi/features/roommates/finder/finder_controller.dart';
import 'package:homizi/features/roommates/roomie/roomie_store.dart';
import 'package:homizi/features/search_properties/search_store.dart';
import 'package:homizi/features/session/session_controller.dart';
import 'package:homizi/ui/kit/homizi_confirm_dialog.dart';

/// The only Log out control. Confirms, signs out of Supabase, drops the
/// on-device session and this account's saved preferences, then opens Home.
Future<void> confirmLogOut(BuildContext context, WidgetRef ref) async {
  final leave = await showDialog<bool>(
    context: context,
    builder: (context) => const HomiziConfirmDialog(
      key: Key('log-out-confirm'),
      icon: Icons.logout_rounded,
      art: 'scene_verified',
      title: 'Log out of HOMIZI?',
      italic: 'out',
      body:
          'Your likes, chats and saved homes stay safe. Settings saved on this device are cleared.',
      confirmLabel: 'Log out',
      cancelLabel: 'Stay signed in',
      confirmKey: Key('log-out-confirm-yes'),
    ),
  );
  if (leave != true || !context.mounted) {
    return;
  }
  final router = GoRouter.of(context);
  // Clear while the auth id is still bound, so `u:<uid>:` keys are the ones
  // removed. Sign-out then switches the device back to the guest namespace.
  await _clearLocalCache(ref);
  await ref.read(sessionProvider.notifier).signOut();
  if (!context.mounted) {
    return;
  }
  router.go(RoutePaths.home);
  // Drop every in-memory provider of the previous account.
  reloadAppAfterSignOut();
}

Future<void> _clearLocalCache(WidgetRef ref) async {
  try {
    await ref.read(propertySearchStoreProvider).clear();
  } on Object {
    // The device copy is removed by the key wipe below.
  }
  for (final key in userScopedBases) {
    await removeDeviceString(key);
  }
  ref.read(shownPropertySearchProvider.notifier).replace(null);
  ref.invalidate(savedPropertySearchProvider);
  ref.read(profileCreateStoreProvider).draft = const ProfileCreateDraft();
  await ref.read(profileCreateStoreProvider).startFresh();
  ref.read(profileMediaProvider.notifier).clear();
  ref.invalidate(currentUserPhotoProvider);
  await removeDeviceStringRaw(legacyDemoAvatarPrefsKey);
  ref.invalidate(searchPrioritiesProvider);
  ref.invalidate(hostTenantPrioritiesProvider);
  ref.invalidate(priorityStateProvider);
  ref.invalidate(finderProvider);
  ref.invalidate(discoveryProvider);
  ref.invalidate(ownPublicNameProvider);
  ref.invalidate(ownCityProvider);
  ref.invalidate(registrationGateProvider);
}

/// Red Log out row. This is the only place the action is shown.
class LogOutButton extends ConsumerWidget {
  const LogOutButton({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Padding(
      padding: const EdgeInsets.only(top: 28),
      child: Align(
        alignment: Alignment.centerLeft,
        child: TextButton.icon(
          key: const Key('profile-log-out'),
          onPressed: () => unawaited(confirmLogOut(context, ref)),
          icon: const Icon(Icons.logout, color: HomiziColors.error),
          label: Text(
            homiziText(context, 'Log out'),
            style: const TextStyle(
              color: HomiziColors.error,
              fontWeight: FontWeight.w800,
              fontSize: 16,
            ),
          ),
        ),
      ),
    );
  }
}
