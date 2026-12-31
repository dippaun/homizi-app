import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:homizi/core/config/app_config_provider.dart';
import 'package:homizi/core/l10n/translate.dart';
import 'package:homizi/core/layout/homizi_frame.dart';
import 'package:homizi/core/routing/route_paths.dart';
import 'package:homizi/core/widgets/state_views.dart';
import 'package:homizi/features/account/account_providers.dart';
import 'package:homizi/features/discovery/discovery_controller.dart';
import 'package:homizi/features/homi_house/homi_house_routes.dart';
import 'package:homizi/features/notifications/domain/inbox_notice.dart';
import 'package:homizi/features/notifications/live_tenant_notices.dart';
import 'package:homizi/features/notifications/notification_gateway.dart';
import 'package:homizi/features/notifications/notification_providers.dart';
import 'package:homizi/features/profile_create/verification_gate.dart';
import 'package:homizi/ui/design/hz.dart';
import 'package:homizi/ui/design/hz_social.dart';
import 'package:homizi/ui/kit/kit.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class NotificationsScreen extends ConsumerStatefulWidget {
  const NotificationsScreen({super.key});

  @override
  ConsumerState<NotificationsScreen> createState() =>
      _NotificationsScreenState();
}

class _NotificationsScreenState extends ConsumerState<NotificationsScreen> {
  var _loading = true;
  var _ticket = 0;
  String? _error;
  InboxSnapshot _inbox = const InboxSnapshot(items: []);
  var _live = const <TenantLiveNotice>[];
  RealtimeChannel? _channel;

  @override
  void initState() {
    super.initState();
    unawaited(_load());
  }

  @override
  void dispose() {
    final channel = _channel;
    _channel = null;
    if (channel != null) {
      unawaited(Supabase.instance.client.removeChannel(channel));
    }
    super.dispose();
  }

  bool get _remoteSession {
    final config = ref.read(appConfigProvider);
    return config.connectsToSupabase && !ref.read(forceDemoModeProvider);
  }

  List<String> _demoMatchIds() {
    if (_remoteSession) {
      return const [];
    }
    return [
      for (final match in ref.read(discoveryProvider).matches) match.matchId,
    ];
  }

  Future<void> _load() async {
    final ticket = ++_ticket;
    try {
      final inbox = await ref
          .read(notificationGatewayProvider)
          .load(demoMatchIds: _demoMatchIds());
      if (!mounted || ticket != _ticket) {
        return;
      }
      final live = await loadTenantLiveNotices(ref);
      if (!mounted || ticket != _ticket) {
        return;
      }
      setState(() {
        _inbox = inbox;
        _live = live;
        _loading = false;
        _error = null;
      });
      _bind();
    } on InboxFailure catch (error) {
      if (!mounted || ticket != _ticket) {
        return;
      }
      setState(() {
        _loading = false;
        _error = error.message;
        _live = const [];
      });
    }
  }

  void _bind() {
    if (!_remoteSession) {
      return;
    }
    final user = Supabase.instance.client.auth.currentUser;
    if (user == null || _channel != null) {
      return;
    }
    final channel = Supabase.instance.client.channel('tenant-live:${user.id}');
    void refresh() {
      if (mounted) {
        unawaited(_load());
      }
    }

    channel
        .onPostgresChanges(
          event: PostgresChangeEvent.all,
          schema: 'public',
          table: 'properties',
          callback: (_) => refresh(),
        )
        .onPostgresChanges(
          event: PostgresChangeEvent.insert,
          schema: 'public',
          table: 'messages',
          callback: (_) => refresh(),
        )
        .onPostgresChanges(
          event: PostgresChangeEvent.insert,
          schema: 'public',
          table: 'interests',
          callback: (_) => refresh(),
        )
        .onPostgresChanges(
          event: PostgresChangeEvent.insert,
          schema: 'public',
          table: 'profiles',
          callback: (_) => refresh(),
        )
        .subscribe();
    _channel = channel;
  }

  /// Notices swiped away or marked read whose save is still on its way.
  final _leaving = <String>{};
  final _reading = <String>{};

  /// The inbox as the person sees it: a swipe or a tap shows at once.
  List<InboxNotice> get _items {
    final now = DateTime.now();
    return [
      for (final notice in _inbox.items)
        if (!_leaving.contains(notice.id))
          if (notice.unread && _reading.contains(notice.id))
            notice.readNow(now)
          else
            notice,
    ];
  }

  /// Shows the change at once, then saves it. A failed save puts it back.
  Future<void> _apply(
    Future<InboxSnapshot> Function() action, {
    Set<String> leaving = const {},
    Set<String> reading = const {},
  }) async {
    setState(() {
      _leaving.addAll(leaving);
      _reading.addAll(reading);
    });
    try {
      final inbox = await action();
      if (!mounted) {
        return;
      }
      setState(() {
        _inbox = inbox;
        _error = null;
      });
    } on InboxFailure catch (error) {
      if (!mounted) {
        return;
      }
      setState(() => _error = error.message);
    } finally {
      if (mounted) {
        setState(() {
          _leaving.removeAll(leaving);
          _reading.removeAll(reading);
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final items = _items;
    final live = [
      for (final item in _live)
        if (!item.demo) item,
    ];
    final unread = items.any((item) => item.unread);
    final empty = live.isEmpty && items.isEmpty;
    final now = DateTime.now();
    bool isToday(DateTime time) {
      final local = time.toLocal();
      return local.year == now.year &&
          local.month == now.month &&
          local.day == now.day;
    }

    // Inbox notices and live notices in one list, newest first, as the
    // canvas: Today, then Earlier.
    final rows = <(DateTime, Widget)>[
      for (final notice in items)
        (
          notice.createdAt,
          Dismissible(
            key: ValueKey(notice.id),
            direction: DismissDirection.endToStart,
            onDismissed: (_) => unawaited(
              _apply(
                () => ref.read(notificationGatewayProvider).dismiss(notice.id),
                leaving: {notice.id},
              ),
            ),
            background: Container(
              alignment: Alignment.centerRight,
              color: Hz.dangerWash,
              padding: const EdgeInsets.only(right: 20),
              child: const Icon(Icons.delete_outline, color: Hz.danger),
            ),
            child: _NoticeTile(
              notice: notice,
              onMarkRead: () => unawaited(
                _apply(
                  () => ref
                      .read(notificationGatewayProvider)
                      .markRead(notice.id),
                  reading: {notice.id},
                ),
              ),
            ),
          ),
        ),
      for (final item in live)
        (
          item.createdAt,
          _LiveTile(notice: item),
        ),
    ]..sort((a, b) => b.$1.compareTo(a.$1));
    final today = [
      for (final row in rows)
        if (isToday(row.$1)) row.$2,
    ];
    final earlier = [
      for (final row in rows)
        if (!isToday(row.$1)) row.$2,
    ];
    final bottom = MediaQuery.paddingOf(context).bottom;
    return Scaffold(
      backgroundColor: Colors.white,
      body: SafeArea(
        bottom: false,
        child: HomiziFrame(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 10, 12, 6),
                child: Row(
                  children: [
                    HzBackButton(onPressed: () => handoffLeave(context)),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        homiziText(context, 'Notifications'),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: Hz.display.copyWith(fontSize: 20),
                      ),
                    ),
                    if (unread)
                      TextButton(
                        key: const Key('mark-all-read'),
                        style: TextButton.styleFrom(
                          foregroundColor: Hz.ink,
                          padding: const EdgeInsets.symmetric(horizontal: 8),
                        ),
                        onPressed: () => unawaited(
                          _apply(
                            () => ref
                                .read(notificationGatewayProvider)
                                .markAllRead(),
                            reading: {for (final item in items) item.id},
                          ),
                        ),
                        child: Text(
                          homiziText(context, 'Mark all read'),
                          style: const TextStyle(
                            fontSize: 13.5,
                            fontWeight: FontWeight.w700,
                            decoration: TextDecoration.underline,
                          ),
                        ),
                      ),
                  ],
                ),
              ),
              Expanded(
                child: HomiziRefreshIndicator(
                  onRefresh: _load,
                  child: ListView(
                    physics: const AlwaysScrollableScrollPhysics(),
                    padding: EdgeInsets.only(bottom: 110 + bottom),
                    children: [
                      if (_error != null) ...[
                        const SizedBox(height: 12),
                        Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 20),
                          child: ErrorState(
                            key: const Key('inbox-error'),
                            title: 'Inbox unavailable',
                            message: _error!,
                            onRetry: () => unawaited(_load()),
                          ),
                        ),
                      ],
                      if (_loading)
                        const RowListSkeleton(
                          padding: EdgeInsets.fromLTRB(20, 8, 20, 0),
                        )
                      else if (empty && _error == null)
                        Padding(
                          key: const Key('inbox-empty'),
                          padding: const EdgeInsets.fromLTRB(20, 8, 20, 0),
                          child: HzEmptyPage(
                            art: 'step_rules',
                            badge: "You're all caught up",
                            title: 'No alerts',
                            italic: 'yet',
                            body:
                                'Replies, visit updates, price drops and new matches show up here.',
                            steps: const [
                              ('scene_chat', 'Replies', 'From owners'),
                              ('visit_common', 'Visits', 'Confirmations'),
                              ('glass_2bhk', 'New homes', 'That fit you'),
                            ],
                            cta: 'Back to Home',
                            onCta: () => context.go(RoutePaths.home),
                            footnote: 'Choose what you hear about in Settings',
                          ),
                        )
                      else
                        Column(
                          key: const Key('notification-list'),
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            if (today.isNotEmpty) ...[
                              const _Section('TODAY'),
                              ...today,
                            ],
                            if (earlier.isNotEmpty) ...[
                              const _Section('EARLIER'),
                              ...earlier,
                            ],
                          ],
                        ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// "2 min ago", "3 hours ago", "Yesterday", "Tue" or "12 Dec", as the canvas.
String noticeAgo(DateTime value, DateTime now) {
  final local = value.toLocal();
  final gap = now.difference(local);
  if (gap.inMinutes < 1) {
    return 'Just now';
  }
  if (gap.inMinutes < 60) {
    return '${gap.inMinutes} min ago';
  }
  final today = DateTime(now.year, now.month, now.day);
  final day = DateTime(local.year, local.month, local.day);
  final days = today.difference(day).inDays;
  if (days == 0) {
    final hours = gap.inHours;
    return hours == 1 ? '1 hour ago' : '$hours hours ago';
  }
  if (days == 1) {
    return 'Yesterday';
  }
  if (days < 7) {
    const names = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
    return names[local.weekday - 1];
  }
  const months = [
    'Jan',
    'Feb',
    'Mar',
    'Apr',
    'May',
    'Jun',
    'Jul',
    'Aug',
    'Sep',
    'Oct',
    'Nov',
    'Dec',
  ];
  return '${local.day} ${months[local.month - 1]}';
}

/// One canvas notification row: picture, the line, when, and an orange dot
/// while unread.
class _NoticeRow extends StatelessWidget {
  const _NoticeRow({
    required this.art,
    required this.lead,
    required this.rest,
    required this.when,
    required this.unread,
    required this.onTap,
    this.rowKey,
  });

  final String art;
  final String lead;
  final String rest;
  final DateTime when;
  final bool unread;
  final VoidCallback onTap;
  final Key? rowKey;

  @override
  Widget build(BuildContext context) {
    return Material(
      // Unread rows sit on a warm wash, edge to edge, like the canvas.
      color: unread ? Hz.wash : Colors.white,
      child: InkWell(
        key: rowKey,
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 12),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Image.asset(
                art,
                width: 48,
                height: 48,
                fit: BoxFit.contain,
                excludeFromSemantics: true,
                errorBuilder: (_, _, _) => const SizedBox(width: 48),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text.rich(
                      TextSpan(
                        children: [
                          TextSpan(
                            text: homiziText(context, lead),
                            style: const TextStyle(fontWeight: FontWeight.w700),
                          ),
                          if (rest.isNotEmpty)
                            TextSpan(text: ' ${homiziText(context, rest)}'),
                        ],
                      ),
                      style: const TextStyle(
                        fontSize: 14,
                        height: 1.4,
                        color: Hz.ink,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      homiziText(context, noticeAgo(when, DateTime.now())),
                      style: const TextStyle(fontSize: 12, color: Hz.muted),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Padding(
                padding: const EdgeInsets.only(top: 16),
                child: Container(
                  width: 8,
                  height: 8,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: unread ? Hz.orange : Colors.transparent,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Section extends StatelessWidget {
  const _Section(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 14, 20, 8),
      child: Text(homiziText(context, text), style: Hz.label),
    );
  }
}

class _LiveTile extends StatelessWidget {
  const _LiveTile({required this.notice});

  final TenantLiveNotice notice;

  @override
  Widget build(BuildContext context) {
    final art = switch (notice.title) {
      'New posting in your area' => 'assets/images/choice/bhk_2.webp',
      'New roommate in your area' =>
        'assets/images/choice/glass_flatmates.webp',
      'New message' => 'assets/images/choice/scene_chat.webp',
      _ => 'assets/images/choice/who_couple.webp',
    };
    return FadeUp(
      child: _NoticeRow(
        rowKey: Key('live-notice-${notice.id}'),
        art: art,
        lead: '${notice.title}:',
        rest: notice.detail,
        when: notice.createdAt,
        unread: true,
        onTap: () => context.go(switch (notice.title) {
          'New posting in your area' => RoutePaths.explore,
          'New roommate in your area' => RoutePaths.roommates,
          'New message' => RoutePaths.chats,
          _ => RoutePaths.home,
        }),
      ),
    );
  }
}

class _NoticeTile extends ConsumerWidget {
  const _NoticeTile({required this.notice, required this.onMarkRead});

  final InboxNotice notice;
  final VoidCallback onMarkRead;

  /// Opens what the notice is about, and marks it read.
  Future<void> _open(BuildContext context, WidgetRef ref) async {
    final matchId = notice.matchId;
    final propertyId = notice.propertyId;
    if (notice.unread) {
      onMarkRead();
    }
    if (notice.type == 'homi_invite') {
      context.go(RoutePaths.home);
    } else if (notice.type == 'homi_invite_accepted') {
      unawaited(context.push(HomiHouseRoutes.mine));
    } else if (notice.type == 'saved_search_match' ||
        notice.type == 'saved_search_digest') {
      unawaited(context.push(RoutePaths.savedSearches));
    } else if (matchId != null) {
      await guardVerifiedAction(
        context,
        ref,
        action: () async {
          if (!context.mounted) {
            return;
          }
          await context.push(RoutePaths.chat(matchId));
        },
      );
    } else if (propertyId != null) {
      unawaited(context.push(RoutePaths.listing(propertyId)));
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return FadeUp(
      delay: const Duration(milliseconds: 60),
      child: _NoticeRow(
        rowKey: Key('notice-row-${notice.id}'),
        art: _noticeArt(notice.type),
        lead: noticeSentence(notice.type),
        rest: '',
        when: notice.createdAt,
        unread: notice.unread,
        onTap: () => unawaited(_open(context, ref)),
      ),
    );
  }
}

/// HOMIZI picture for each kind of notice. No boxes behind pictures.
String _noticeArt(String type) {
  const base = 'assets/images/choice/';
  if (type.startsWith('visit')) {
    return '${base}visit_yes.webp';
  }
  if (type.startsWith('homi_invite')) {
    return '${base}home_flatmate.webp';
  }
  if (type.startsWith('saved_search')) {
    return '${base}step_areas.webp';
  }
  return switch (type) {
    'match' || 'like' || 'match_reminder' => '${base}glass_flatmates.webp',
    'message' => '${base}scene_chat.webp',
    'listing_interest' || 'lead_reminder' => '${base}role_owner.webp',
    'listing_expired' => '${base}bhk_2.webp',
    'deposit_reminder' => '${base}paid_tenant.webp',
    'photo_request' => '${base}step_photo.webp',
    _ => '${base}scene_verified.webp',
  };
}
