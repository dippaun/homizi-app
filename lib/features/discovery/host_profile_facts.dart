import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:homizi/core/config/app_config_provider.dart';
import 'package:homizi/core/ids/uuid_id.dart';
import 'package:homizi/features/account/account_providers.dart';
import 'package:homizi/features/discovery/discovery_controller.dart';
import 'package:homizi/features/discovery/host_public_profile.dart';
import 'package:homizi/features/session/sign_in_source.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

bool _readsDatabase(Ref ref, String hostUserId) =>
    isUuid(hostUserId) &&
    ref.watch(appConfigProvider).connectsToSupabase &&
    !ref.watch(forceDemoModeProvider) &&
    ref.watch(signedInProvider);

/// How many live homes a host has. Null while unknown, so the card hides the
/// count instead of showing a stand-in. Signed in on the real database it is
/// the database's own count (the same rows the feed may read). Demo mode counts
/// the loaded demo feed.
final hostListingCountProvider = FutureProvider.family<int?, String>((
  ref,
  hostUserId,
) async {
  if (!_readsDatabase(ref, hostUserId)) {
    final loaded = ref.watch(discoveryProvider).listings;
    final count = loaded.where((item) => item.hostUserId == hostUserId).length;
    // Demo mode only: the home being shown is itself one of the host's.
    return count == 0 ? 1 : count;
  }
  try {
    final rows = await Supabase.instance.client
        .from('properties')
        .select('id')
        .eq('host_user_id', hostUserId)
        .eq('status', 'published')
        .limit(500);
    return rows.length;
  } on Object {
    return null;
  }
});

/// A host's public profile fields from `member_profile` (about, languages,
/// lifestyle) and their measured reply time. Null for a demo or when the
/// database cannot be read, so the page hides what it does not have.
final hostProfileFactsProvider =
    FutureProvider.family<HostProfileFacts?, String>((ref, hostUserId) async {
      if (!_readsDatabase(ref, hostUserId)) {
        return null;
      }
      final client = Supabase.instance.client;
      try {
        final rows = await client
            .from('member_profile')
            .select('about, languages, lifestyle')
            .eq('user_id', hostUserId)
            .limit(1);
        final row = rows.isEmpty ? const <String, dynamic>{} : rows.first;
        int? minutes;
        try {
          final raw = await client.rpc<dynamic>(
            'reply_about_minutes',
            params: {'p_user': hostUserId},
          );
          minutes = raw is num ? raw.round() : null;
        } on Object {
          minutes = null;
        }
        return hostFactsFromRow(row, replyMinutes: minutes);
      } on Object {
        return null;
      }
    });

/// Turns a `member_profile` row into the facts the page shows. Only answers
/// the person gave: nothing is filled in.
HostProfileFacts hostFactsFromRow(
  Map<String, dynamic> row, {
  int? replyMinutes,
}) {
  final life = row['lifestyle'] is Map
      ? Map<String, dynamic>.from(row['lifestyle'] as Map)
      : const <String, dynamic>{};
  final languages = row['languages'];
  final lifestyle = <String>[
    if (life['sleep'] == 'early_riser') 'early_riser',
    if (life['sleep'] == 'night_owl') 'night_owl',
    if (life['wfh'] == 'always') 'wfh',
  ];
  return HostProfileFacts(
    bio: '${row['about'] ?? ''}'.trim(),
    languages: languages is List
        ? [
            for (final item in languages)
              if ('$item'.trim().isNotEmpty) '$item'.trim(),
          ]
        : const [],
    lifestyle: lifestyle,
    smoking: switch (life['smoking']) {
      'no' => 'No',
      'occasional' => 'Occasional',
      'yes' || 'regularly' => 'Yes',
      _ => null,
    },
    food: switch (life['food']) {
      'veg' => 'Veg',
      'non_veg' => 'Non-Veg',
      'eggetarian' => 'Both',
      _ => null,
    },
    replyMinutes: replyMinutes,
  );
}
