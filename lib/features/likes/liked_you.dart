import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:homizi/core/l10n/translate.dart';
import 'package:homizi/core/theme/homizi_colors.dart';
import 'package:homizi/core/widgets/split_section.dart';
import 'package:homizi/features/browse/browse_place.dart';
import 'package:homizi/features/fit/host_fit_reasons.dart';
import 'package:homizi/features/likes/social_graph_controller.dart';
import 'package:homizi/features/likes/social_snapshot.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// One person who liked you and is still waiting for your answer.
class LikedYou {
  const LikedYou({
    required this.userId,
    required this.name,
    required this.avatarUrl,
    required this.city,
    required this.host,
    required this.likedAt,
    this.homeTitle = '',
  });

  factory LikedYou.fromRow(Map<String, dynamic> row) {
    final avatar = (row['avatar_path'] as String? ?? '').trim();
    return LikedYou(
      userId: row['user_id'] as String? ?? '',
      name: (row['name'] as String? ?? '').trim(),
      avatarUrl: avatar.startsWith('http') ? avatar : '',
      city: (row['city'] as String? ?? '').trim(),
      host: row['kind'] == 'host',
      likedAt: DateTime.tryParse(row['liked_at'] as String? ?? ''),
    );
  }

  final String userId;
  final String name;
  final String avatarUrl;
  final String city;

  /// An owner who liked your requirement, not a flatmate.
  final bool host;
  final DateTime? likedAt;

  /// The home of yours they liked. Empty for a flatmate or requirement like.
  final String homeTitle;
}

/// Everyone waiting on your answer: the people `list_liked_me` returns, plus
/// the people who liked one of your homes (an interest on your listing).
/// Anyone you already matched with or liked back is left out.
List<LikedYou> mergeLikedYou(
  List<LikedYou> fromServer,
  SocialSnapshot graph,
  String viewerCity,
) {
  final merged = [...fromServer];
  final seen = {for (final row in fromServer) row.userId};
  final iLiked = {
    for (final like in graph.likes)
      if (like.actorId == graph.selfId && like.targetType == 'user')
        like.targetId,
  };
  for (final interest in graph.incomingInterests(viewerCity)) {
    final person = interest.person;
    if (person.id.isEmpty ||
        person.id == graph.selfId ||
        seen.contains(person.id) ||
        iLiked.contains(person.id) ||
        graph.activeMatchIds.containsKey(person.id)) {
      continue;
    }
    seen.add(person.id);
    final photo = (person.photoRef ?? '').trim();
    merged.add(
      LikedYou(
        userId: person.id,
        name: person.name.trim(),
        avatarUrl: photo.startsWith('http') ? photo : '',
        city: person.city.trim(),
        host: false,
        likedAt: interest.like.createdAt,
        homeTitle: interest.home?.title.trim() ?? '',
      ),
    );
  }
  merged.sort((a, b) {
    final left = a.likedAt ?? DateTime.fromMillisecondsSinceEpoch(0);
    final right = b.likedAt ?? DateTime.fromMillisecondsSinceEpoch(0);
    return right.compareTo(left);
  });
  return merged;
}

/// The list the Liked you tab and its count show.
final likedYouAllProvider = Provider.autoDispose<AsyncValue<List<LikedYou>>>((
  ref,
) {
  final base = ref.watch(likedYouProvider);
  final graph = ref.watch(socialGraphProvider).asData?.value;
  final city = ref.watch(feedCityProvider);
  return base.whenData(
    (rows) => graph == null ? rows : mergeLikedYou(rows, graph, city),
  );
});

/// People who liked you (`list_liked_me`), newest first. Empty when signed
/// out or when the server has no list yet.
final likedYouProvider = FutureProvider.autoDispose<List<LikedYou>>((
  ref,
) async {
  ref.watch(socialGraphProvider);
  final SupabaseClient client;
  try {
    client = Supabase.instance.client;
  } on Object {
    return const [];
  }
  if (client.auth.currentUser == null) {
    return const [];
  }
  try {
    final rows = await client.rpc<List<dynamic>>('list_liked_me');
    return [
      for (final row in rows)
        if (row is Map<String, dynamic>) LikedYou.fromRow(row),
    ];
  } on Object {
    return const [];
  }
});

String likedAgo(DateTime? at, DateTime now) {
  if (at == null) {
    return '';
  }
  final minutes = now.difference(at).inMinutes;
  if (minutes < 60) {
    return '${minutes < 1 ? 1 : minutes}m ago';
  }
  if (minutes < 60 * 24) {
    return '${minutes ~/ 60}h ago';
  }
  return '${minutes ~/ (60 * 24)}d ago';
}

/// The "Liked you" list: answer each person with Like back (a match). It is
/// the first block of the Likes > Liked tab ([embedded]); the top bar has only
/// Liked and Matches.
class LikedYouPane extends ConsumerStatefulWidget {
  const LikedYouPane({super.key, this.embedded = false});

  /// True inside the Liked list: a titled section that does not scroll on its
  /// own. False: a full-screen list.
  final bool embedded;

  @override
  ConsumerState<LikedYouPane> createState() => _LikedYouPaneState();
}

class _LikedYouPaneState extends ConsumerState<LikedYouPane> {
  final _answered = <String>{};

  Future<void> _likeBack(LikedYou person) async {
    final error = await ref
        .read(socialGraphProvider.notifier)
        .likePerson(person.userId);
    if (!mounted) {
      return;
    }
    if (error == null) {
      setState(() => _answered.add(person.userId));
      ref.invalidate(likedYouProvider);
    }
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          homiziText(
            context,
            error ?? "It's a match with ${person.name}. Say hello in Chats.",
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final people = ref.watch(likedYouAllProvider);
    final now = DateTime.now();
    return people.when(
      loading: () => widget.embedded
          ? const SizedBox.shrink()
          : const Center(child: CircularProgressIndicator()),
      error: (_, _) => const SizedBox.shrink(),
      data: (rows) {
        final open = [
          for (final row in rows)
            if (!_answered.contains(row.userId)) row,
        ];
        if (widget.embedded) {
          return SplitSection(
            sectionKey: const Key('likes-section-incoming'),
            icon: Icons.favorite_border,
            title: 'Liked you',
            count: open.length,
            tint: HomiziColors.accentWash,
            accent: HomiziColors.logoOrange,
            emptyLine: 'No one has liked you yet. Likes you get show up here.',
            children: [
              for (var i = 0; i < open.length; i++) ...[
                if (i > 0) const SizedBox(height: 10),
                _row(open[i], now),
              ],
            ],
          );
        }
        if (open.isEmpty) {
          return const _LikedYouEmpty();
        }
        return ListView.separated(
          key: const Key('liked-you-list'),
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 110),
          itemCount: open.length,
          separatorBuilder: (_, _) => const SizedBox(height: 10),
          itemBuilder: (context, index) => _row(open[index], now),
        );
      },
    );
  }

  Widget _row(LikedYou person, DateTime now) {
    final who = person.homeTitle.isNotEmpty
        ? 'Liked your home, ${person.homeTitle}'
        : person.host
        ? 'An owner liked your requirement'
        : 'Liked you as a flatmate';
    final place = person.city.isEmpty ? '' : ' · ${person.city}';
    return DecoratedBox(
      key: Key('liked-you-${person.userId}'),
      decoration: BoxDecoration(
        color: HomiziColors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: HomiziColors.hairline),
      ),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Row(
          children: [
            CircleAvatar(
              radius: 26,
              backgroundColor: HomiziColors.primary,
              foregroundImage: person.avatarUrl.isEmpty
                  ? null
                  : NetworkImage(person.avatarUrl),
              child: Text(
                person.name.isEmpty
                    ? '?'
                    : person.name.characters.first.toUpperCase(),
                style: const TextStyle(
                  color: HomiziColors.onPrimary,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    person.name.isEmpty
                        ? homiziText(context, 'Someone')
                        : person.name,
                    style: const TextStyle(
                      fontWeight: FontWeight.w800,
                      fontSize: 15.5,
                      color: HomiziColors.ink,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    '${homiziText(context, who)}$place · '
                    '${likedAgo(person.likedAt, now)}',
                    style: const TextStyle(
                      color: HomiziColors.muted,
                      fontSize: 12.5,
                    ),
                  ),
                  if (person.homeTitle.isNotEmpty) ...[
                    const SizedBox(height: 6),
                    HostFitReasonLines(
                      userId: person.userId,
                      showHomeCaption: true,
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(width: 8),
            FilledButton(
              key: Key('liked-you-back-${person.userId}'),
              onPressed: () => unawaited(_likeBack(person)),
              child: Text(homiziText(context, 'Like back')),
            ),
          ],
        ),
      ),
    );
  }
}

class _LikedYouEmpty extends StatelessWidget {
  const _LikedYouEmpty();

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(
              Icons.favorite_outline,
              size: 44,
              color: HomiziColors.primary,
            ),
            const SizedBox(height: 12),
            Text(
              homiziText(context, 'No new likes yet'),
              style: const TextStyle(
                fontWeight: FontWeight.w800,
                fontSize: 18,
                color: HomiziColors.ink,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              homiziText(
                context,
                'When a flatmate or an owner likes you, they show up here. '
                'Like them back to match and chat.',
              ),
              textAlign: TextAlign.center,
              style: const TextStyle(color: HomiziColors.muted, height: 1.5),
            ),
          ],
        ),
      ),
    );
  }
}
