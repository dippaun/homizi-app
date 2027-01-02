import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:homizi/core/format/inr.dart';
import 'package:homizi/core/l10n/translate.dart';
import 'package:homizi/core/routing/route_paths.dart';
import 'package:homizi/core/widgets/water_score.dart';
import 'package:homizi/features/browse/browse_place.dart';
import 'package:homizi/features/chat/open_profile_chat.dart';
import 'package:homizi/features/fit/fit_providers.dart';
import 'package:homizi/features/likes/social_graph_controller.dart';
import 'package:homizi/features/likes/social_snapshot.dart';
import 'package:homizi/features/profile/domain/profile_activity.dart';
import 'package:homizi/features/profile/profile_hub_gateway.dart';
import 'package:homizi/features/profile/profile_hub_providers.dart';
import 'package:homizi/ui/design/hz.dart';
import 'package:homizi/ui/design/hz_everyone2.dart';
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
  var _top = 0;
  var _acting = false;

  Future<void> _act(IncomingInterest row, {required bool like}) async {
    if (_acting) {
      return;
    }
    setState(() => _acting = true);
    final notifier = ref.read(socialGraphProvider.notifier);
    final problem = like
        ? await notifier.likePerson(row.person.id)
        : await notifier.passPerson(row.person.id);
    if (!mounted) {
      return;
    }
    setState(() {
      _acting = false;
      if (problem == null) {
        _top++;
      }
    });
    if (problem != null) {
      showHomiziToast(
        context,
        homiziText(context, problem),
        kind: HomiziToastKind.error,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final graph = ref.watch(socialGraphProvider).asData?.value;
    final live = graph != null && graph.live;
    final liked = live
        ? graph.incomingInterests(ref.watch(feedCityProvider))
        : null;
    final activity = _activity;
    final requests = [
      for (final request in activity?.requests ?? const <ActivityRequest>[])
        if (request.city.trim().isNotEmpty) request,
    ];
    final tab = liked == null ? 1 : _tab;
    final nothing =
        !_loading &&
        _error == null &&
        requests.isEmpty &&
        (liked ?? const []).isEmpty;
    return Scaffold(
      key: const Key('profile-inquiries-screen'),
      backgroundColor: Colors.white,
      body: SafeArea(
        bottom: false,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            HzTitleBar(
              // The empty canvas has one plain title and no subtitle.
              plain: nothing ? 'Who asked about you' : 'Who asked',
              italic: nothing ? '' : 'about you',
              subtitle: nothing ? '' : 'People who noticed your profile',
              onBack: () => handoffLeave(context),
              trailing: live && !nothing ? const _LivePill() : null,
            ),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(20, 8, 20, 110),
                children: [
                  if (nothing)
                    ..._empty(
                      'No one has asked',
                      'yet',
                      'People who view or like your profile show up here. A full profile with photos gets seen more.',
                    )
                  else ...[
                    const SizedBox(height: 12),
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        if (liked != null)
                          Expanded(
                            child: _Count(
                              art: 'role_flatmate',
                              value: liked.length,
                              label: 'liked you',
                              accent: true,
                            ),
                          ),
                        if (liked != null)
                          Container(
                            width: 1,
                            height: 70,
                            margin: const EdgeInsets.only(top: 10),
                            color: const Color(0xFFF0E6DE),
                          ),
                        Expanded(
                          child: _Count(
                            art: 'visit_yes',
                            value: _loading ? null : requests.length,
                            label: 'requests',
                          ),
                        ),
                      ],
                    ),
                    if (liked != null) ...[
                      const SizedBox(height: 16),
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
      art: 'live_any',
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
    if (_top >= rows.length) {
      yield _CaughtUp(
        empty: rows.isEmpty,
        onAgain: rows.isEmpty ? null : () => setState(() => _top = 0),
      );
      return;
    }
    final row = rows[_top];
    final fit = watchFlatmateFit(ref, row.person.id)?.score;
    yield _PersonCard(
      key: Key('profile-inquiry-$_top'),
      row: row,
      fit: fit,
      onTap: () {
        final home = row.home;
        if (home != null) {
          context.push(RoutePaths.listing(home.id));
          return;
        }
        context.push(RoutePaths.roommatePerson(row.person.id));
      },
    );
    yield const SizedBox(height: 22);
    yield Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        _RoundAction(
          buttonKey: Key('profile-inquiry-pass-$_top'),
          label: 'Pass',
          icon: Icons.close_rounded,
          size: 56,
          onTap: _acting ? null : () => unawaited(_act(row, like: false)),
        ),
        const SizedBox(width: 18),
        _RoundAction(
          buttonKey: Key('profile-inquiry-like-$_top'),
          label: 'Like back',
          icon: Icons.favorite_rounded,
          size: 72,
          hot: true,
          onTap: _acting ? null : () => unawaited(_act(row, like: true)),
        ),
        const SizedBox(width: 18),
        _RoundAction(
          buttonKey: Key('profile-inquiry-message-$_top'),
          label: 'Message',
          icon: Icons.chat_bubble_outline_rounded,
          size: 56,
          onTap: () => unawaited(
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
      ],
    );
  }

  Iterable<Widget> _requestRows(List<ActivityRequest> requests) sync* {
    if (_loading) {
      yield const RowListSkeleton(count: 4, padding: EdgeInsets.zero);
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
      yield Padding(
        padding: const EdgeInsets.symmetric(vertical: 24),
        child: Text(
          homiziText(context, 'No requests waiting.'),
          textAlign: TextAlign.center,
          style: const TextStyle(fontSize: 13, color: Hz.muted),
        ),
      );
      return;
    }
    yield E2Card(
      children: [
        for (var index = 0; index < requests.length; index++)
          E2Row(
            rowKey: Key('profile-inquiry-$index'),
            art: 'visit_yes',
            title: requests[index].city.trim(),
            subtitle:
                '${formatInr(requests[index].budgetMinInr)} – ${formatInr(requests[index].budgetMaxInr)}',
          ),
      ],
    );
  }
}

String _ago(DateTime when) {
  final gap = DateTime.now().difference(when.toLocal());
  if (gap.inMinutes < 60) {
    return gap.inMinutes <= 1 ? 'just now' : '${gap.inMinutes}m ago';
  }
  if (gap.inHours < 24) {
    return '${gap.inHours}h ago';
  }
  if (gap.inDays == 1) {
    return 'yesterday';
  }
  return '${gap.inDays}d ago';
}

class _LivePill extends StatelessWidget {
  const _LivePill();

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 28,
      padding: const EdgeInsets.symmetric(horizontal: 10),
      decoration: BoxDecoration(
        color: const Color(0xFFEAF7EF),
        borderRadius: BorderRadius.circular(99),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 7,
            height: 7,
            decoration: const BoxDecoration(
              color: Color(0xFF1E9E55),
              shape: BoxShape.circle,
            ),
          ),
          const SizedBox(width: 6),
          Text(
            homiziText(context, 'Live'),
            style: const TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w800,
              color: Color(0xFF14632F),
            ),
          ),
        ],
      ),
    );
  }
}

/// `.pc`: the person who liked you, big photo first.
class _PersonCard extends StatelessWidget {
  const _PersonCard({
    required this.row,
    required this.fit,
    required this.onTap,
    super.key,
  });

  final IncomingInterest row;
  final int? fit;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final photo = row.person.photoRef?.trim() ?? '';
    final line = [
      if (row.home != null) row.home!.title,
      if (row.person.city.trim().isNotEmpty) row.person.city.trim(),
    ].join(' · ');
    return GestureDetector(
      onTap: onTap,
      child: Container(
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(26),
          border: Border.all(color: const Color(0xFFEFE4DA)),
          boxShadow: const [
            BoxShadow(
              color: Color(0x1F172033),
              blurRadius: 36,
              offset: Offset(0, 18),
            ),
          ],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SizedBox(
              height: 250,
              child: Stack(
                clipBehavior: Clip.none,
                fit: StackFit.expand,
                children: [
                  ClipRRect(
                    borderRadius: const BorderRadius.vertical(
                      top: Radius.circular(25),
                    ),
                    child: ColoredBox(
                      color: const Color(0xFFF6EEE6),
                      child: photo.startsWith('http')
                          ? Image.network(
                              photo,
                              fit: BoxFit.cover,
                              errorBuilder: (_, _, _) =>
                                  const SizedBox.shrink(),
                            )
                          : photo.startsWith('assets/')
                          ? Image.asset(photo, fit: BoxFit.cover)
                          : const Center(
                              child: HzArt('role_flatmate', size: 120),
                            ),
                    ),
                  ),
                  Positioned(
                    left: 12,
                    top: 12,
                    child: Container(
                      height: 26,
                      padding: const EdgeInsets.symmetric(horizontal: 10),
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: const Color(0xF2FFFFFF),
                        borderRadius: BorderRadius.circular(99),
                      ),
                      child: Text(
                        homiziText(
                          context,
                          'Liked you ${_ago(row.like.createdAt)}',
                        ),
                        style: const TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                          color: Hz.ink,
                        ),
                      ),
                    ),
                  ),
                  if (fit != null)
                    Positioned(
                      right: 12,
                      bottom: -24,
                      child: HomiziWaterScore(percent: fit, size: 58),
                    ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    row.person.name,
                    style: Hz.display.copyWith(fontSize: 20),
                  ),
                  if (line.isNotEmpty)
                    Text(
                      homiziText(context, line),
                      style: const TextStyle(fontSize: 12.5, color: Hz.muted),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _RoundAction extends StatelessWidget {
  const _RoundAction({
    required this.buttonKey,
    required this.label,
    required this.icon,
    required this.size,
    required this.onTap,
    this.hot = false,
  });

  final Key buttonKey;
  final String label;
  final IconData icon;
  final double size;
  final VoidCallback? onTap;
  final bool hot;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: homiziText(context, label),
      child: GestureDetector(
        key: buttonKey,
        onTap: onTap,
        child: Container(
          width: size,
          height: size,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: hot ? null : Colors.white,
            gradient: hot
                ? const LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [Hz.orange, Hz.accent],
                  )
                : null,
            border: hot ? null : Border.all(color: const Color(0xFFEFE4DA)),
            boxShadow: [
              BoxShadow(
                color: hot ? const Color(0x59D63E12) : const Color(0x1A172033),
                blurRadius: hot ? 24 : 16,
                offset: Offset(0, hot ? 12 : 6),
              ),
            ],
          ),
          child: Icon(
            icon,
            size: hot ? 30 : 24,
            color: hot ? Colors.white : const Color(0xFF9AA1AE),
          ),
        ),
      ),
    );
  }
}

class _CaughtUp extends StatelessWidget {
  const _CaughtUp({required this.empty, required this.onAgain});

  final bool empty;
  final VoidCallback? onAgain;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(20, 28, 20, 28),
      decoration: BoxDecoration(
        color: const Color(0xFFFFFBF8),
        borderRadius: BorderRadius.circular(26),
        border: Border.all(color: const Color(0xFFE7D9CE), width: 1.5),
      ),
      child: Column(
        children: [
          const HzArt('role_flatmate', size: 150),
          const SizedBox(height: 6),
          Text(
            homiziText(context, 'All caught up'),
            style: Hz.display.copyWith(fontSize: 19),
          ),
          const SizedBox(height: 4),
          Text(
            homiziText(
              context,
              empty
                  ? 'No one has liked you yet.'
                  : 'You have seen everyone who liked you.',
            ),
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 13, color: Hz.muted),
          ),
          if (onAgain != null) ...[
            const SizedBox(height: 12),
            OutlinedButton(
              key: const Key('profile-inquiry-again'),
              onPressed: onAgain,
              child: Text(homiziText(context, 'See them again')),
            ),
          ],
        ],
      ),
    );
  }
}

class _Count extends StatelessWidget {
  const _Count({
    required this.art,
    required this.value,
    required this.label,
    this.accent = false,
  });

  final String art;
  final int? value;
  final String label;
  final bool accent;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        SizedBox(width: 48, height: 40, child: HzArt(art, size: 48)),
        const SizedBox(height: 8),
        if (value != null)
          Text(
            '$value',
            style: Hz.serif.copyWith(
              fontSize: 28,
              height: 1,
              color: accent ? Hz.accent : Hz.ink,
            ),
          ),
        const SizedBox(height: 4),
        Text(
          homiziText(context, label),
          style: const TextStyle(
            fontSize: 11.5,
            fontWeight: FontWeight.w600,
            color: Hz.muted,
          ),
        ),
      ],
    );
  }
}
