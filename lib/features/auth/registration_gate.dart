import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:homizi/core/backend/registration_repository.dart';
import 'package:homizi/core/routing/route_paths.dart';
import 'package:homizi/features/account/account_providers.dart';
import 'package:homizi/features/admin/admin_access.dart';
import 'package:homizi/features/session/session_controller.dart';
import 'package:homizi/features/session/session_state.dart';

/// Set after this account finishes the registration page, until the user changes.
class RegistrationBypass extends Notifier<bool> {
  @override
  bool build() => false;

  void markDone() => state = true;

  void reset() => state = false;
}

final registrationBypassProvider = NotifierProvider<RegistrationBypass, bool>(
  RegistrationBypass.new,
);

/// One explicit Home tap from the sign-in celebration.
///
/// The registration gate would otherwise send `/` back to role select.
/// Cleared once Home is on screen.
class RegistrationHomePass extends Notifier<bool> {
  @override
  bool build() => false;

  void allow() => state = true;

  void consume() => state = false;
}

final registrationHomePassProvider =
    NotifierProvider<RegistrationHomePass, bool>(RegistrationHomePass.new);

/// True when this Auth user still needs a name or a role.
///
/// Completeness is the saved row for [session.userId], which must be
/// `auth.uid()`. A blank `first_name` does not count when `public_name` is
/// already stored. A missing profile read does not trap an existing account
/// that already has both. A network failure does not either. Staff are
/// never sent through registration.
final registrationGateProvider = FutureProvider<bool>((ref) async {
  if (ref.watch(registrationBypassProvider)) {
    return false;
  }
  final session = ref.watch(sessionProvider);
  final uid = session.userId;
  if (uid == null || uid.isEmpty || !session.hasAccount) {
    return false;
  }
  // Staff run the app. They are never asked to register or pick a role.
  // Waiting here keeps the router on its current page until staff status is
  // known, so a reload or a deep link cannot land on the role page first.
  if (await ref.watch(adminAccessProvider.future)) {
    return false;
  }
  final account = await RegistrationRepository.accountForSession(uid);
  // The server already says whether this person has an active or submitted
  // role and a name. That outranks the device's own copy.
  if (accountIsRegistered(account)) {
    final savedWire = registrationRoleWire(account);
    if (savedWire != null && !isHomiziRoleWire(session.homiziWire)) {
      ref.read(sessionProvider.notifier).noteSavedRole(savedWire);
    }
    return false;
  }
  final savedWire = registrationRoleWire(account);
  if (savedWire != null && !isHomiziRoleWire(session.homiziWire)) {
    ref.read(sessionProvider.notifier).noteSavedRole(savedWire);
  }
  // The server answered and its `next` is not home: a role is still in
  // progress (or none is picked). A saved name and role row alone do not
  // finish registration. Only a missing answer falls back to local checks.
  final next = account?['next'];
  if (next is String && next.isNotEmpty) {
    return next != 'home';
  }
  var displayName = registrationPublicName(account);
  final roleWire = savedWire ?? session.homiziWire;
  if (displayName.length < 2) {
    try {
      final profile = await ref
          .read(accountGatewayProvider)
          .loadTenantProfile();
      final loaded = profile.displayName.trim();
      if (loaded.length >= 2) {
        displayName = loaded;
      }
    } on Object {
      // A saved name and role still count. A failed profile read must not
      // send that account through onboarding again.
    }
  }
  return !registrationIsComplete(displayName: displayName, roleWire: roleWire);
});

/// App role wire from a `get_my_account` payload.
String? registrationRoleWire(Object? account) {
  return homiziWireForRegistrationRole(storedRegistrationRole(account));
}

bool registrationIsComplete({
  required String displayName,
  required String? roleWire,
}) {
  return displayName.trim().length >= 2 && isHomiziRoleWire(roleWire);
}

/// Where the router should send someone who still needs registration.
///
/// A bypass, or a gate that is still loading, is not a reason to open the
/// role picker. The previous `true` stays on screen while the provider
/// reloads, and treating that stale value as current sent a finished
/// profile back to the role page.
String? forcedRegistrationPath({
  required bool bypass,
  required bool gateLoading,
  required bool? gateValue,
  required String path,
}) {
  if (bypass || gateLoading || gateValue != true) {
    return null;
  }
  if (path == RoutePaths.registerFinish ||
      path == RoutePaths.registerPlan ||
      path == RoutePaths.profileCreate ||
      path == RoutePaths.postRoom ||
      RoutePaths.publicLegal.contains(path)) {
    return null;
  }
  return RoutePaths.registerFinish;
}

/// True when the account row from the server shows a finished registration:
/// an active or submitted role and a public name. Anything unclear is false,
/// so the usual checks decide.
bool accountIsRegistered(Map<String, dynamic>? account) {
  if (account == null || account['next'] != 'home') {
    return false;
  }
  final identity = account['identity'];
  final name = identity is Map ? identity['public_name']?.toString() : null;
  return (name ?? '').trim().length >= 2;
}
