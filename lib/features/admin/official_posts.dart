import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:homizi/core/brand/homizi_mark.dart';
import 'package:homizi/core/config/app_config_provider.dart';
import 'package:homizi/core/theme/homizi_colors.dart';
import 'package:homizi/features/account/account_providers.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// What an official post is about. Shown as a small label on the card.
enum OfficialPostKind {
  announcement('announcement', 'Announcement'),
  listing('listing', 'Home'),
  roommate('roommate', 'Roommate');

  const OfficialPostKind(this.wire, this.label);

  final String wire;
  final String label;

  static OfficialPostKind fromWire(String? wire) {
    for (final kind in values) {
      if (kind.wire == wire) {
        return kind;
      }
    }
    return OfficialPostKind.announcement;
  }
}

/// A post written by HOMIZI staff. Everyone sees it, in every city and role.
class OfficialPost {
  const OfficialPost({
    required this.id,
    required this.kind,
    required this.title,
    this.body = '',
    this.city,
    this.pinned = true,
    this.createdAt,
  });

  factory OfficialPost.fromRow(Map<String, dynamic> row) {
    final city = row['city']?.toString().trim();
    return OfficialPost(
      id: row['id']?.toString() ?? '',
      kind: OfficialPostKind.fromWire(row['kind']?.toString()),
      title: row['title']?.toString().trim() ?? '',
      body: row['body']?.toString().trim() ?? '',
      city: city == null || city.isEmpty ? null : city,
      pinned: row['pinned'] != false,
      createdAt: DateTime.tryParse(row['created_at']?.toString() ?? ''),
    );
  }

  final String id;
  final OfficialPostKind kind;
  final String title;
  final String body;

  /// A label only. Null means every city.
  final String? city;
  final bool pinned;
  final DateTime? createdAt;
}

/// The database update that adds official posts has not been applied yet.
class OfficialPostsUnavailable implements Exception {
  const OfficialPostsUnavailable();

  @override
  String toString() =>
      'Official posts turn on once the HOMIZI posts database update is applied.';
}

abstract class OfficialPostsGateway {
  /// Active posts, pinned first and newest first. Empty when unavailable.
  Future<List<OfficialPost>> list();

  Future<OfficialPost> create({
    required OfficialPostKind kind,
    required String title,
    required String body,
    String? city,
    bool pinned = true,
  });
}

String? officialPostError({required String title, required String body}) {
  final trimmed = title.trim();
  if (trimmed.length < 3) {
    return 'Add a title of at least 3 characters.';
  }
  if (trimmed.length > 120) {
    return 'Keep the title under 120 characters.';
  }
  if (body.trim().length > 1000) {
    return 'Keep the message under 1000 characters.';
  }
  return null;
}

List<OfficialPost> sortOfficialPosts(Iterable<OfficialPost> posts) {
  final list = posts.where((post) => post.title.isNotEmpty).toList();
  list.sort((a, b) {
    if (a.pinned != b.pinned) {
      return a.pinned ? -1 : 1;
    }
    final at = a.createdAt ?? DateTime.fromMillisecondsSinceEpoch(0);
    final bt = b.createdAt ?? DateTime.fromMillisecondsSinceEpoch(0);
    return bt.compareTo(at);
  });
  return list;
}

class DemoOfficialPostsGateway implements OfficialPostsGateway {
  DemoOfficialPostsGateway([List<OfficialPost>? seed]) : _posts = [...?seed];

  final List<OfficialPost> _posts;

  @override
  Future<List<OfficialPost>> list() async => sortOfficialPosts(_posts);

  @override
  Future<OfficialPost> create({
    required OfficialPostKind kind,
    required String title,
    required String body,
    String? city,
    bool pinned = true,
  }) async {
    final error = officialPostError(title: title, body: body);
    if (error != null) {
      throw ArgumentError(error);
    }
    final post = OfficialPost(
      id: 'demo-${_posts.length + 1}',
      kind: kind,
      title: title.trim(),
      body: body.trim(),
      city: city?.trim().isEmpty ?? true ? null : city!.trim(),
      pinned: pinned,
      createdAt: DateTime.now(),
    );
    _posts.add(post);
    return post;
  }
}

class SupabaseOfficialPostsGateway implements OfficialPostsGateway {
  SupabaseOfficialPostsGateway(this._client);

  final SupabaseClient _client;

  static bool _missing(Object error) {
    if (error is PostgrestException) {
      final code = error.code ?? '';
      return code == '42P01' ||
          code == 'PGRST205' ||
          code == 'PGRST202' ||
          error.message.contains('homizi_posts');
    }
    return false;
  }

  @override
  Future<List<OfficialPost>> list() async {
    try {
      final rows = await _client
          .from('homizi_posts')
          .select('id, kind, title, body, city, pinned, created_at')
          .eq('active', true)
          .order('pinned', ascending: false)
          .order('created_at', ascending: false)
          .limit(5);
      return sortOfficialPosts([
        for (final row in rows) OfficialPost.fromRow(row),
      ]);
    } on Object catch (error) {
      // Before the update is applied the table is missing; show nothing.
      debugPrint('homizi_posts unavailable: ${error.runtimeType}');
      return const [];
    }
  }

  @override
  Future<OfficialPost> create({
    required OfficialPostKind kind,
    required String title,
    required String body,
    String? city,
    bool pinned = true,
  }) async {
    final error = officialPostError(title: title, body: body);
    if (error != null) {
      throw ArgumentError(error);
    }
    final trimmedCity = city?.trim() ?? '';
    try {
      final row = await _client
          .from('homizi_posts')
          .insert({
            'kind': kind.wire,
            'title': title.trim(),
            'body': body.trim(),
            'city': trimmedCity.isEmpty ? null : trimmedCity,
            'pinned': pinned,
          })
          .select('id, kind, title, body, city, pinned, created_at')
          .single();
      return OfficialPost.fromRow(row);
    } on Object catch (error) {
      if (_missing(error)) {
        throw const OfficialPostsUnavailable();
      }
      rethrow;
    }
  }
}

final officialPostsGatewayProvider = Provider<OfficialPostsGateway>((ref) {
  final config = ref.watch(appConfigProvider);
  final forceDemo = ref.watch(forceDemoModeProvider);
  if (!config.connectsToSupabase || forceDemo) {
    return ref.watch(_demoOfficialPostsProvider);
  }
  return SupabaseOfficialPostsGateway(Supabase.instance.client);
});

/// Shared so a demo post written in admin shows on Home in the same run.
final _demoOfficialPostsProvider = Provider<DemoOfficialPostsGateway>(
  (ref) => DemoOfficialPostsGateway(),
);

final officialPostsProvider = FutureProvider<List<OfficialPost>>((ref) async {
  try {
    return await ref.watch(officialPostsGatewayProvider).list();
  } on Object {
    return const [];
  }
});

/// Official posts at the top of a feed. Takes no space when there are none.
class OfficialPostsStrip extends ConsumerWidget {
  const OfficialPostsStrip({
    super.key,
    this.padding = const EdgeInsets.fromLTRB(16, 8, 16, 4),
    this.max = 2,
  });

  final EdgeInsets padding;
  final int max;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final posts = ref.watch(officialPostsProvider).asData?.value ?? const [];
    if (posts.isEmpty) {
      return const SizedBox.shrink();
    }
    return Padding(
      key: const Key('official-posts'),
      padding: padding,
      child: Column(
        children: [
          for (final post in posts.take(max))
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: OfficialPostCard(post: post),
            ),
        ],
      ),
    );
  }
}

class OfficialPostCard extends StatelessWidget {
  const OfficialPostCard({required this.post, super.key});

  final OfficialPost post;

  @override
  Widget build(BuildContext context) {
    final meta = [
      post.kind.label,
      post.city ?? 'All cities',
      if (post.pinned) 'Pinned',
    ].join(' · ');
    return Semantics(
      container: true,
      label: 'Posted by HOMIZI. ${post.title}',
      child: Container(
        key: Key('official-post-${post.id}'),
        width: double.infinity,
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: HomiziColors.white,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: HomiziColors.logoOrange, width: 1.4),
          boxShadow: const [
            BoxShadow(
              color: HomiziColors.shadowSoft,
              blurRadius: 12,
              offset: Offset(0, 4),
            ),
          ],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const HomiziLogo(size: 26),
                const SizedBox(width: 8),
                Container(
                  key: const Key('official-post-badge'),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 3,
                  ),
                  decoration: BoxDecoration(
                    color: HomiziColors.logoOrange,
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: const Text(
                    'Posted by HOMIZI',
                    style: TextStyle(
                      color: HomiziColors.white,
                      fontSize: 11.5,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    meta,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: HomiziColors.muted,
                      fontSize: 12,
                    ),
                  ),
                ),
                if (post.pinned)
                  const Icon(
                    Icons.push_pin,
                    size: 16,
                    color: HomiziColors.logoOrange,
                  ),
              ],
            ),
            const SizedBox(height: 8),
            Text(
              post.title,
              style: const TextStyle(
                fontFamily: 'PlusJakartaSans',
                color: HomiziColors.ink,
                fontSize: 15.5,
                fontWeight: FontWeight.w800,
              ),
            ),
            if (post.body.isNotEmpty) ...[
              const SizedBox(height: 4),
              Text(
                post.body,
                maxLines: 4,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  color: HomiziColors.inkSoft,
                  fontSize: 13.5,
                  height: 1.35,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
