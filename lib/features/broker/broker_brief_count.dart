import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:homizi/features/roles/seeker_providers.dart';

/// How many briefs the Tenant briefs list (/broker/briefs) shows. It loads
/// the SAME page as that list ([seekerMatchGatewayProvider]), so the desk's
/// "open" number always equals the list's length. Null on an error: then no
/// number is shown.
final brokerBriefCountProvider = FutureProvider.autoDispose<int?>((ref) async {
  try {
    final page = await ref.watch(seekerMatchGatewayProvider).load();
    return page.seekers.length;
  } catch (_) {
    return null;
  }
});
