import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:homizi/core/config/app_config_provider.dart';
import 'package:homizi/core/ids/uuid_id.dart';
import 'package:homizi/core/l10n/translate.dart';
import 'package:homizi/core/routing/route_paths.dart';
import 'package:homizi/core/theme/homizi_colors.dart';
import 'package:homizi/core/widgets/glass_surface.dart';
import 'package:homizi/features/account/account_providers.dart';
import 'package:homizi/features/session/sign_in_source.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// One incomplete home of the signed-in owner, from my_quality().
class ListingGap {
  const ListingGap({
    required this.id,
    required this.title,
    required this.photos,
    required this.missing,
  });

  final String id;
  final String title;
  final int photos;
  final List<String> missing;
}

/// What keeps the signed-in person and their homes out of other people's
/// decks. The server decides; the app only shows it.
class QualityReport {
  const QualityReport({this.profile = const [], this.listings = const []});

  final List<String> profile;
  final List<ListingGap> listings;
}

List<String> _keys(Object? raw) => [
  if (raw is List)
    for (final item in raw)
      if (item is String && item.isNotEmpty) item,
];

QualityReport qualityFromRpc(Object? raw) {
  if (raw is! Map) {
    return const QualityReport();
  }
  final listings = <ListingGap>[];
  final rows = raw['listings'];
  if (rows is List) {
    for (final row in rows) {
      if (row is! Map) {
        continue;
      }
      final id = row['id'];
      final missing = _keys(row['missing']);
      if (id is! String || !isUuid(id) || missing.isEmpty) {
        continue;
      }
      final title = row['title'];
      final photos = row['photos'];
      listings.add(
        ListingGap(
          id: id,
          title: title is String ? title.trim() : '',
          photos: photos is num ? photos.toInt() : 0,
          missing: missing,
        ),
      );
    }
  }
  return QualityReport(profile: _keys(raw['profile']), listings: listings);
}

/// Words for one missing profile item.
({IconData icon, String text}) profileGapText(String key) => switch (key) {
  'name' => (icon: Icons.badge_outlined, text: 'Add your name'),
  'photo' => (icon: Icons.add_a_photo_outlined, text: 'Add a profile photo'),
  'prompt' => (
    icon: Icons.chat_bubble_outline,
    text: 'Answer one profile prompt',
  ),
  _ => (icon: Icons.info_outline, text: 'Finish your profile'),
};

/// Words for one missing home item.
({IconData icon, String text}) listingGapText(String key, int photos) =>
    switch (key) {
      'name' => (icon: Icons.title, text: 'Give the home a name'),
      'photos' => (
        icon: Icons.photo_library_outlined,
        text: photos >= 2
            ? 'Add 1 more photo (3 needed)'
            : 'Add ${3 - photos} more photos (3 needed)',
      ),
      'city' => (icon: Icons.location_city_outlined, text: 'Pick the city'),
      'locality' => (
        icon: Icons.place_outlined,
        text: 'Pick a locality from the list',
      ),
      _ => (icon: Icons.info_outline, text: 'Finish the listing'),
    };

abstract interface class QualityClient {
  Future<QualityReport> mine();
}

class EmptyQualityClient implements QualityClient {
  const EmptyQualityClient();

  @override
  Future<QualityReport> mine() async => const QualityReport();
}

class SupabaseQualityClient implements QualityClient {
  const SupabaseQualityClient(this._client);

  final SupabaseClient _client;

  @override
  Future<QualityReport> mine() async {
    try {
      return qualityFromRpc(await _client.rpc<dynamic>('my_quality'));
    } on Object {
      // A database without my_quality shows nothing missing.
      return const QualityReport();
    }
  }
}

final qualityClientProvider = Provider<QualityClient>((ref) {
  final config = ref.watch(appConfigProvider);
  final forceDemo = ref.watch(forceDemoModeProvider);
  final signedIn = ref.watch(signedInProvider);
  if (!config.connectsToSupabase || forceDemo || !signedIn) {
    return const EmptyQualityClient();
  }
  return SupabaseQualityClient(Supabase.instance.client);
});

final myQualityProvider = FutureProvider.autoDispose<QualityReport>((ref) {
  return ref.watch(qualityClientProvider).mine();
});

/// On Profile: what to add before others see you in their decks.
class ProfileQualityCard extends ConsumerWidget {
  const ProfileQualityCard({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final gaps = ref.watch(myQualityProvider).asData?.value.profile ?? const [];
    return _Reveal(
      child: gaps.isEmpty
          ? const SizedBox(width: double.infinity)
          : Padding(
              key: const Key('profile-quality'),
              padding: const EdgeInsets.only(top: 12),
              child: _GapCard(
                title: 'Finish your profile to show up in decks',
                body:
                    'Other people see you in roommate matches once these are done.',
                rows: [for (final key in gaps) profileGapText(key)],
              ),
            ),
    );
  }
}

/// On My Listings: incomplete homes stay out of tenants' feeds.
class ListingQualityCard extends ConsumerWidget {
  const ListingQualityCard({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final gaps =
        ref.watch(myQualityProvider).asData?.value.listings ?? const [];
    return _Reveal(
      child: gaps.isEmpty
          ? const SizedBox(width: double.infinity)
          : Padding(
              key: const Key('listing-quality'),
              padding: const EdgeInsets.only(bottom: 12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  for (final gap in gaps) ...[
                    _GapCard(
                      key: Key('listing-quality-${gap.id}'),
                      title: gap.title.isEmpty ? 'Your listing' : gap.title,
                      body: 'Not shown to tenants yet. Add:',
                      rows: [
                        for (final key in gap.missing)
                          listingGapText(key, gap.photos),
                      ],
                      action:
                          gap.missing.length == 1 &&
                              gap.missing.first == 'photos'
                          ? 'Add photos'
                          : 'Edit listing',
                      onAction: () => unawaited(
                        context.push(
                          gap.missing.length == 1 &&
                                  gap.missing.first == 'photos'
                              ? '${RoutePaths.listingEditor}?id=${gap.id}&photos=1'
                              : '${RoutePaths.listingEditor}?id=${gap.id}',
                        ),
                      ),
                    ),
                    const SizedBox(height: 10),
                  ],
                ],
              ),
            ),
    );
  }
}

class _Reveal extends StatelessWidget {
  const _Reveal({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return AnimatedSize(
      duration: const Duration(milliseconds: 260),
      curve: Curves.easeOutCubic,
      child: AnimatedSwitcher(
        duration: const Duration(milliseconds: 300),
        child: child,
      ),
    );
  }
}

class _GapCard extends StatelessWidget {
  const _GapCard({
    required this.title,
    required this.body,
    required this.rows,
    this.action,
    this.onAction,
    super.key,
  });

  final String title;
  final String body;
  final List<({IconData icon, String text})> rows;
  final String? action;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: kitCardDecoration().copyWith(
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [HomiziColors.cautionWash, HomiziColors.white],
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  width: 34,
                  height: 34,
                  decoration: const BoxDecoration(
                    shape: BoxShape.circle,
                    gradient: LinearGradient(
                      colors: [HomiziColors.logoOrange, HomiziColors.primary],
                    ),
                  ),
                  child: const Icon(
                    Icons.visibility_off_outlined,
                    size: 18,
                    color: HomiziColors.onPrimary,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    homiziText(context, title),
                    style: const TextStyle(
                      fontFamily: 'PlusJakartaSans',
                      fontSize: 15,
                      fontWeight: FontWeight.w800,
                      color: HomiziColors.ink,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 6),
            Text(
              homiziText(context, body),
              style: const TextStyle(fontSize: 12.5, color: HomiziColors.muted),
            ),
            const SizedBox(height: 10),
            for (final row in rows)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Row(
                  children: [
                    Container(
                      width: 30,
                      height: 30,
                      decoration: BoxDecoration(
                        color: HomiziColors.primaryTint,
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Icon(
                        row.icon,
                        size: 17,
                        color: HomiziColors.accent,
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        homiziText(context, row.text),
                        style: const TextStyle(
                          fontSize: 13.5,
                          fontWeight: FontWeight.w600,
                          color: HomiziColors.ink,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            if (action != null && onAction != null)
              Align(
                alignment: Alignment.centerLeft,
                child: TextButton.icon(
                  onPressed: onAction,
                  icon: const Icon(Icons.edit_outlined, size: 18),
                  label: Text(homiziText(context, action!)),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
