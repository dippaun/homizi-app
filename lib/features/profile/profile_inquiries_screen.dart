import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:homizi/core/format/inr.dart';
import 'package:homizi/core/l10n/translate.dart';
import 'package:homizi/core/routing/route_paths.dart';
import 'package:homizi/features/browse/browse_place.dart';
import 'package:homizi/features/chat/open_profile_chat.dart';
import 'package:homizi/features/likes/social_graph_controller.dart';
import 'package:homizi/features/likes/social_snapshot.dart';
import 'package:homizi/features/profile/domain/profile_activity.dart';
import 'package:homizi/features/profile/profile_hub_gateway.dart';
import 'package:homizi/features/profile/profile_hub_providers.dart';
import 'package:homizi/ui/design/hz.dart';
import 'package:homizi/ui/design/hz_social.dart';
import 'package:homizi/ui/kit/kit.dart';

/// Inquiries counted on the profile stats row.
///
/// The list is the same request rows [ProfileActivity] already loads. There
/// is no separate inquiries screen elsewhere.
class ProfileInquiriesScreen extends ConsumerStatefulWidget {
  const ProfileInquiriesScreen({super.key});

  @override
  ConsumerState<ProfileInquiriesScreen> createState() =>
      _ProfileInquiriesScreenState();
}

class _ProfileInquiriesScreenState
    extends ConsumerState<ProfileInquiriesScreen> {
  ProfileActivity? _activity;
  String? _error;
  var _loading = true;

  @override
  void initState() {
    super.initState();
    unawaited(_load());
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final activity = await ref.read(profileHubGatewayProvider).loadActivity();
      if (!mounted) {
        return;
      }
      setState(() {
        _activity = activity;
        _loading = false;
      });
    } on ProfileHubFailure catch (error) {
      if (!mounted) {
        return;
      }
      setState(() {
        _error = error.message;
        _loading = false;
      });
    } on Object {
      if (!mounted) {
        return;
      }
      setState(() {
        _error = 'Inquiries did not load.';
        _loading = false;
      });
    }
  }

  var _tab = 0;

  @override
  Widget build(BuildContext context) {
    final graph = ref.watch(socialGraphProvider).asData?.value;
    final liked = graph != null && graph.live
        ? graph.incomingInterests(ref.watch(feedCityProvider))
        : null;
    final activity = _activity;
    final requests = [
      for (final request in activity?.requests ?? const <ActivityRequest>[])
        if (request.city.trim().isNotEmpty) request,
    ];
    final tab = liked == null ? 1 : _tab;
    return Scaffold(
      key: const Key('profile-inquiries-screen'),
      backgroundColor: Colors.white,
      body: SafeArea(
        bottom: false,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            HzTitleBar(
              plain: 'Who asked',
              italic: 'about you',
              subtitle: 'People who noticed your profile',
              onBack: () => handoffLeave(context),
            ),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(20, 8, 20, 110),
                children: [
                  Row(
                    children: [
                      if (liked != null)
                        Expanded(
                          child: _Count(
                            art: 'glass_room',
                            value: liked.length,
                            label: 'liked you',
                          ),
                        ),
                      Expanded(
                        child: _Count(
                          art: 'visit_common',
                          value: _loading ? null : requests.length,
                          label: 'requests',
                        ),
                      ),
                    ],
                  ),
                  if (liked != null) ...[
                    const SizedBox(height: 14),
                    HzSegments(
                      keyPrefix: 'profile-inquiries-tab',
                      labels: const ['Liked you', 'Requests'],
                      selected: tab,
                      onSelected: (index) => setState(() => _tab = index),
                    ),
                  ],
                  const SizedBox(height: 14),
                  if (tab == 0)
                    ..._likedRows(context, liked!)
                  else
                    ..._requestRows(requests),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Iterable<Widget> _empty(String title, String italic, String body) sync* {
    yield HzEmptyPage(
      art: 'scene_verified',
      badge: 'Views show here',
      title: title,
      italic: italic,
      body: body,
      steps: const [
        ('step_photo', 'Add photos', 'Your best ones'),
        ('step_rules', 'Your habits', 'Better matches'),
        ('scene_verified', 'Get verified', 'More trust'),
      ],
      cta: 'Finish my profile',
      footnote: 'Only verified people can see your profile',
      onCta: () => context.push(RoutePaths.profile),
    );
  }

  Iterable<Widget> _likedRows(
    BuildContext context,
    List<IncomingInterest> rows,
  ) sync* {
    if (rows.isEmpty) {
      yield* _empty(
        'No one has asked',
        'yet',
        'People who view or like your profile show up here. A full profile with photos gets seen more.',
      );
      return;
    }
    for (var index = 0; index < rows.length; index++) {
      final row = rows[index];
      yield HzPersonRow(
        rowKey: Key('profile-inquiry-$index'),
        photo: row.person.photoRef ?? '',
        title: row.person.name,
        subtitle: row.home == null ? 'Liked your profile' : row.home!.title,
        trailing: HzIconButton(
          buttonKey: Key('profile-inquiry-message-$index'),
          label: 'Message',
          icon: Icons.chat_bubble_outline,
          onPressed: () => unawaited(
            openProfileChat(
              context,
              ref,
              otherUserId: row.person.id,
              name: row.person.name,
              avatarUrl: row.person.photoRef,
              listingId: row.home?.id,
              listingTitle: row.home?.title,
              profilePath: RoutePaths.roommatePerson(row.person.id),
            ),
          ),
        ),
        onTap: () {
          final home = row.home;
          if (home != null) {
            context.push(RoutePaths.listing(home.id));
            return;
          }
          context.push(RoutePaths.roommatePerson(row.person.id));
        },
      );
    }
  }

  Iterable<Widget> _requestRows(List<ActivityRequest> requests) sync* {
    if (_loading) {
      yield const Padding(
        padding: EdgeInsets.all(32),
        child: Center(child: CircularProgressIndicator()),
      );
      return;
    }
    if (_error != null) {
      yield HzEmptyLine(
        _error!,
        art: 'scene_chat',
        title: 'Inquiries did not load',
      );
      yield const SizedBox(height: 12);
      yield HzCta(label: 'Try again', onPressed: () => unawaited(_load()));
      return;
    }
    if (requests.isEmpty) {
      yield* _empty(
        'No inquiries',
        'yet',
        'When someone asks about a home, or you send a request, it shows up here.',
      );
      return;
    }
    yield HzCardList(
      children: [
        for (var index = 0; index < requests.length; index++)
          HzRow(
            rowKey: Key('profile-inquiry-$index'),
            art: 'visit_common',
            title: requests[index].city.trim(),
            subtitle:
                '${formatInr(requests[index].budgetMinInr)} – ${formatInr(requests[index].budgetMaxInr)}',
          ),
      ],
    );
  }
}

class _Count extends StatelessWidget {
  const _Count({required this.art, required this.value, required this.label});

  final String art;
  final int? value;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        HzArt(art, size: 48),
        const SizedBox(height: 4),
        if (value != null)
          Text('$value', style: Hz.serif.copyWith(fontSize: 24, color: Hz.ink)),
        Text(
          homiziText(context, label),
          style: const TextStyle(
            fontSize: 12.5,
            fontWeight: FontWeight.w600,
            color: Hz.muted,
          ),
        ),
      ],
    );
  }
}
