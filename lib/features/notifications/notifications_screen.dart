import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:homizi/core/config/app_config_provider.dart';
import 'package:homizi/core/l10n/translate.dart';
import 'package:homizi/core/layout/homizi_frame.dart';
import 'package:homizi/core/routing/route_paths.dart';
import 'package:homizi/core/theme/homizi_colors.dart';
import 'package:homizi/core/widgets/state_views.dart';
import 'package:homizi/features/account/account_providers.dart';
import 'package:homizi/features/chat/domain/chat_format.dart';
import 'package:homizi/features/discovery/discovery_controller.dart';
import 'package:homizi/features/homi_house/homi_house_routes.dart';
import 'package:homizi/features/notifications/domain/inbox_notice.dart';
import 'package:homizi/features/notifications/domain/notice_category.dart';
import 'package:homizi/features/notifications/live_tenant_notices.dart';
import 'package:homizi/features/notifications/notice_done_screen.dart';
import 'package:homizi/features/notifications/notification_gateway.dart';
import 'package:homizi/features/notifications/notification_providers.dart';
import 'package:homizi/features/notifications/upkeep_actions.dart';
import 'package:homizi/features/owner/owner_dashboard_screen.dart';
import 'package:homizi/features/owner/owner_gateway.dart';
import 'package:homizi/features/owner/owner_providers.dart';
import 'package:homizi/features/profile_create/verification_gate.dart';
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
  var _filter = NoticeCategory.all;
  String? _error;
  InboxSnapshot _inbox = const InboxSnapshot(items: []);
  var _live = const <TenantLiveNotice>[];
  final _hiddenLive = <String>{};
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

  Future<void> _apply(Future<InboxSnapshot> Function() action) async {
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
    }
  }

  @override
  Widget build(BuildContext context) {
    final live = [
      for (final item in _live)
        if (!_hiddenLive.contains(item.id))
          if (_filter == NoticeCategory.all) item,
    ];
    final notices = [
      for (final notice in _inbox.items)
        if (_filter == NoticeCategory.all ||
            categoryForType(notice.type) == _filter)
          notice,
    ];
    final unread = _inbox.items.any((item) => item.unread);
    final empty = live.isEmpty && notices.isEmpty;
    final now = DateTime.now();
    bool isToday(DateTime time) {
      final local = time.toLocal();
      return local.year == now.year &&
          local.month == now.month &&
          local.day == now.day;
    }

    final today = [
      for (final notice in notices)
        if (isToday(notice.createdAt)) notice,
    ];
    final earlier = [
      for (final notice in notices)
        if (!isToday(notice.createdAt)) notice,
    ];
    return HandoffScaffold(
      bar: HandoffBar(
        title: homiziText(context, 'Notifications'),
        onBack: () => handoffLeave(context),
        trailing: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (unread)
              TextButton(
                key: const Key('mark-all-read'),
                onPressed: () => unawaited(
                  _apply(
                    () => ref.read(notificationGatewayProvider).markAllRead(),
                  ),
                ),
                child: Text(homiziText(context, 'Mark all read')),
              ),
            TextButton(
              onPressed: () => context.push(RoutePaths.settings),
              child: Text(homiziText(context, 'Settings')),
            ),
          ],
        ),
      ),
      body: ColoredBox(
        color: HomiziColors.soft,
        child: HomiziFrame(
          child: HomiziRefreshIndicator(
            onRefresh: _load,
            child: ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.all(16),
              children: [
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (final category in const [
                      NoticeCategory.all,
                      NoticeCategory.matches,
                      NoticeCategory.visits,
                      NoticeCategory.listings,
                    ])
                      HandoffPill(
                        label: category == NoticeCategory.listings
                            ? 'Homes'
                            : categoryLabel(category),
                        tone: _filter == category
                            ? HandoffTone.ink
                            : HandoffTone.neutral,
                        onTap: () => setState(() => _filter = category),
                      ),
                  ],
                ),
                const SizedBox(height: 12),
                Text(
                  homiziText(context, InboxCopy.safety),
                  key: const Key('inbox-safety'),
                ),
                if (_error != null) ...[
                  const SizedBox(height: 12),
                  ErrorState(
                    key: const Key('inbox-error'),
                    title: 'Inbox unavailable',
                    message: _error!,
                    onRetry: () => unawaited(_load()),
                  ),
                ],
                const SizedBox(height: 16),
                if (_loading)
                  const LoadingState(message: 'Loading notifications…')
                else if (empty && _error == null)
                  const EmptyState(
                    key: Key('inbox-empty'),
                    title: 'No notifications yet',
                    message: InboxCopy.empty,
                  )
                else
                  Column(
                    key: const Key('notification-list'),
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      // Real inbox notices come first, today's and earlier
                      // ones, so an invite or a visit update is never buried
                      // under the "For you" tiles, which come last.
                      if (today.isNotEmpty)
                        const Padding(
                          padding: EdgeInsets.only(bottom: 8),
                          child: Text('TODAY', style: handoffLabel),
                        ),
                      for (final notice in today)
                        Dismissible(
                          key: ValueKey(notice.id),
                          direction: DismissDirection.endToStart,
                          onDismissed: (_) => unawaited(
                            _apply(
                              () => ref
                                  .read(notificationGatewayProvider)
                                  .dismiss(notice.id),
                            ),
                          ),
                          background: Container(
                            alignment: Alignment.centerRight,
                            color: HomiziColors.mist,
                            padding: const EdgeInsets.only(right: 16),
                            child: const Icon(Icons.delete_outline),
                          ),
                          child: _NoticeTile(
                            notice: notice,
                            onMarkRead: () => unawaited(
                              _apply(
                                () => ref
                                    .read(notificationGatewayProvider)
                                    .markRead(notice.id),
                              ),
                            ),
                          ),
                        ),
                      if (earlier.isNotEmpty) ...[
                        const Padding(
                          padding: EdgeInsets.only(top: 8, bottom: 8),
                          child: Text('EARLIER', style: handoffLabel),
                        ),
                        for (final notice in earlier)
                          Dismissible(
                            key: ValueKey(notice.id),
                            direction: DismissDirection.endToStart,
                            onDismissed: (_) => unawaited(
                              _apply(
                                () => ref
                                    .read(notificationGatewayProvider)
                                    .dismiss(notice.id),
                              ),
                            ),
                            background: Container(
                              alignment: Alignment.centerRight,
                              color: HomiziColors.mist,
                              padding: const EdgeInsets.only(right: 16),
                              child: const Icon(Icons.delete_outline),
                            ),
                            child: _NoticeTile(
                              notice: notice,
                              onMarkRead: () => unawaited(
                                _apply(
                                  () => ref
                                      .read(notificationGatewayProvider)
                                      .markRead(notice.id),
                                ),
                              ),
                            ),
                          ),
                      ],
                      if (live.isNotEmpty) ...[
                        Padding(
                          padding: EdgeInsets.only(
                            top: today.isEmpty && earlier.isEmpty ? 0 : 8,
                            bottom: 8,
                          ),
                          child: const Text('FOR YOU', style: handoffLabel),
                        ),
                        for (final item in live)
                          _LiveTile(
                            notice: item,
                            onDismiss: () => setState(() {
                              _hiddenLive.add(item.id);
                            }),
                          ),
                      ],
                    ],
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _LiveTile extends StatelessWidget {
  const _LiveTile({required this.notice, required this.onDismiss});

  final TenantLiveNotice notice;
  final VoidCallback onDismiss;

  @override
  Widget build(BuildContext context) {
    final icon = switch (notice.title) {
      'New posting in your area' => Icons.home_outlined,
      'New roommate in your area' => Icons.groups_outlined,
      'New message' => Icons.chat_bubble_outline,
      _ => Icons.favorite_border,
    };
    return FadeUp(
      child: Card.filled(
        key: Key('live-notice-${notice.id}'),
        color: HomiziColors.glassStrong,
        margin: const EdgeInsets.only(bottom: 8),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(18),
          side: const BorderSide(color: HomiziColors.glassEdge),
        ),
        // UI kit (G4): one compact row: icon tile, title over the detail,
        // and a quiet Sample tag with Dismiss on the right.
        child: Padding(
          padding: const EdgeInsets.fromLTRB(14, 12, 6, 12),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              IconTile(
                icon: icon,
                meaning: iconMeaning(icon),
                label: notice.title,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      homiziText(context, notice.title),
                      style: const TextStyle(
                        fontFamily: 'PlusJakartaSans',
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                        color: HomiziColors.ink,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      homiziText(context, notice.detail),
                      style: const TextStyle(
                        fontSize: 13,
                        height: 1.35,
                        color: HomiziColors.muted,
                      ),
                    ),
                  ],
                ),
              ),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  if (notice.demo)
                    Padding(
                      padding: const EdgeInsets.only(right: 8, top: 2),
                      child: Text(
                        homiziText(context, 'Sample'),
                        style: const TextStyle(
                          color: HomiziColors.muted,
                          fontSize: 11.5,
                        ),
                      ),
                    ),
                  TextButton(
                    key: Key('dismiss-live-${notice.id}'),
                    onPressed: onDismiss,
                    style: TextButton.styleFrom(
                      minimumSize: const Size(44, 36),
                      padding: const EdgeInsets.symmetric(horizontal: 8),
                      foregroundColor: HomiziColors.primary,
                      textStyle: const TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    child: Text(homiziText(context, 'Dismiss')),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _NoticeTile extends ConsumerWidget {
  const _NoticeTile({required this.notice, required this.onMarkRead});

  final InboxNotice notice;
  final VoidCallback onMarkRead;

  /// Renew = the owner's existing +30 days action, then a confirmation.
  Future<void> _renew(
    BuildContext context,
    WidgetRef ref,
    String propertyId,
  ) async {
    final messenger = ScaffoldMessenger.of(context);
    try {
      await ref.read(ownerGatewayProvider).act(propertyId, 'renew');
      ref.invalidate(ownerListingsProvider);
      onMarkRead();
      if (!context.mounted) {
        return;
      }
      await NoticeDoneScreen.open(
        context,
        title: 'Your listing is live again',
        detail: 'It stays in the feed for 30 more days.',
        icon: Icons.home_work_rounded,
      );
    } on Object catch (error) {
      messenger.showSnackBar(
        SnackBar(
          content: Text(
            error is OwnerFailure
                ? error.message
                : 'The listing could not be renewed. Try again.',
          ),
        ),
      );
    }
  }

  /// Extend = +72 hours, once per match, then a confirmation.
  Future<void> _extend(
    BuildContext context,
    WidgetRef ref,
    String matchId,
  ) async {
    final messenger = ScaffoldMessenger.of(context);
    Object? raw;
    try {
      raw = await extendMatch(Supabase.instance.client, matchId);
    } on Object {
      raw = null;
    }
    if (!context.mounted) {
      return;
    }
    if (!extendMatchOk(raw)) {
      messenger.showSnackBar(SnackBar(content: Text(extendMatchMessage(raw))));
      return;
    }
    onMarkRead();
    await NoticeDoneScreen.open(
      context,
      title: 'Match extended by 3 days',
      detail: 'Say hello before it closes. A match can be extended once.',
      icon: Icons.timer_rounded,
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final matchId = notice.matchId;
    final propertyId = notice.propertyId;
    return FadeUp(
      delay: const Duration(milliseconds: 60),
      child: Container(
        margin: const EdgeInsets.only(bottom: 6),
        decoration: BoxDecoration(
          // Unread notices sit on a warm wash, like the design.
          color: notice.unread ? const Color(0xFFFFF8F4) : HomiziColors.clear,
          borderRadius: BorderRadius.circular(16),
        ),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(12, 12, 12, 4),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    width: 48,
                    height: 48,
                    decoration: BoxDecoration(
                      color: HomiziColors.accentWash,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Icon(
                      _noticeIcon(notice.type),
                      size: 22,
                      color: HomiziColors.logoOrange,
                      semanticLabel: noticeSentence(notice.type),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          homiziText(context, noticeSentence(notice.type)),
                          key: Key('notice-sentence-${notice.id}'),
                          style: TextStyle(
                            fontSize: 14,
                            height: 1.35,
                            color: HomiziColors.ink,
                            fontWeight: notice.unread
                                ? FontWeight.w700
                                : FontWeight.w500,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Row(
                          children: [
                            Text(
                              formatChatListTime(
                                notice.createdAt,
                                DateTime.now(),
                              ),
                              style: const TextStyle(
                                fontSize: 12,
                                color: HomiziColors.muted,
                              ),
                            ),
                            const Text(
                              ' · ',
                              style: TextStyle(
                                fontSize: 12,
                                color: HomiziColors.muted,
                              ),
                            ),
                            Text(
                              homiziText(
                                context,
                                notice.unread ? 'Unread' : 'Read',
                              ),
                              style: const TextStyle(
                                fontSize: 12,
                                color: HomiziColors.muted,
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  Padding(
                    padding: const EdgeInsets.only(top: 6),
                    child: Container(
                      width: 8,
                      height: 8,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: notice.unread
                            ? HomiziColors.logoOrange
                            : HomiziColors.clear,
                      ),
                    ),
                  ),
                ],
              ),
              Padding(
                padding: const EdgeInsets.only(left: 56),
                child: Wrap(
                  spacing: 8,
                  children: [
                    if (notice.unread)
                      TextButton(
                        key: Key('mark-read-${notice.id}'),
                        onPressed: onMarkRead,
                        child: Text(homiziText(context, 'Mark read')),
                      ),
                    if (matchId != null)
                      TextButton(
                        key: Key('open-chat-from-notice-${notice.id}'),
                        onPressed: () => unawaited(
                          guardVerifiedAction(
                            context,
                            ref,
                            action: () async {
                              if (!context.mounted) {
                                return;
                              }
                              await context.push(RoutePaths.chat(matchId));
                            },
                          ),
                        ),
                        child: Text(homiziText(context, 'Open chat')),
                      ),
                    if (propertyId != null)
                      TextButton(
                        key: Key('open-listing-from-notice-${notice.id}'),
                        onPressed: () =>
                            context.push(RoutePaths.listing(propertyId)),
                        child: Text(homiziText(context, 'View listing')),
                      ),
                    if (notice.type == 'listing_expired' && propertyId != null)
                      FilledButton.tonal(
                        key: Key('renew-from-notice-${notice.id}'),
                        onPressed: () =>
                            unawaited(_renew(context, ref, propertyId)),
                        child: Text(homiziText(context, 'Renew')),
                      ),
                    if (notice.type == 'match_reminder' && matchId != null)
                      FilledButton.tonal(
                        key: Key('extend-from-notice-${notice.id}'),
                        onPressed: () =>
                            unawaited(_extend(context, ref, matchId)),
                        child: Text(homiziText(context, 'Extend 3 days')),
                      ),
                    if (notice.type == 'homi_invite')
                      TextButton(
                        key: Key('open-homi-invite-from-notice-${notice.id}'),
                        style: TextButton.styleFrom(
                          minimumSize: const Size(48, 48),
                        ),
                        onPressed: () => context.go(RoutePaths.home),
                        child: Text(homiziText(context, 'See invite')),
                      ),
                    if (notice.type == 'homi_invite_accepted')
                      TextButton(
                        key: Key('open-homi-house-from-notice-${notice.id}'),
                        style: TextButton.styleFrom(
                          minimumSize: const Size(48, 48),
                        ),
                        onPressed: () => context.push(HomiHouseRoutes.mine),
                        child: Text(homiziText(context, 'See house')),
                      ),
                    if (notice.type == 'saved_search_match' ||
                        notice.type == 'saved_search_digest')
                      TextButton(
                        key: Key('open-saved-search-from-notice-${notice.id}'),
                        style: TextButton.styleFrom(
                          minimumSize: const Size(48, 48),
                        ),
                        onPressed: () => context.push(RoutePaths.savedSearches),
                        child: Text(homiziText(context, 'Saved searches')),
                      ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

IconData _noticeIcon(String type) {
  if (type.startsWith('visit')) {
    return Icons.event_available_rounded;
  }
  if (type.startsWith('homi_invite')) {
    return Icons.home_work_rounded;
  }
  if (type.startsWith('saved_search')) {
    return Icons.bolt_rounded;
  }
  return switch (type) {
    'match' || 'like' || 'match_reminder' => Icons.favorite_rounded,
    'message' => Icons.chat_bubble_rounded,
    'listing_interest' || 'lead_reminder' => Icons.person_search_rounded,
    'listing_expired' => Icons.home_rounded,
    'deposit_reminder' => Icons.currency_rupee_rounded,
    'photo_request' => Icons.photo_camera_rounded,
    _ => Icons.notifications_rounded,
  };
}
