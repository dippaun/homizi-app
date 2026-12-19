import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:homizi/core/ids/uuid_id.dart';
import 'package:homizi/core/l10n/translate.dart';
import 'package:homizi/core/routing/route_paths.dart';
import 'package:homizi/core/theme/homizi_colors.dart';
import 'package:homizi/core/widgets/glass_surface.dart';
import 'package:homizi/core/widgets/listing_widgets.dart';
import 'package:homizi/features/chat/chat_repository.dart';
import 'package:homizi/features/chat/domain/chat_format.dart';
import 'package:homizi/features/chat/domain/chat_rules.dart';
import 'package:homizi/features/chat/domain/thread_state.dart';
import 'package:homizi/features/chat/open_profile_chat.dart';
import 'package:homizi/features/chat/opened_direct_chats.dart';
import 'package:homizi/features/chat/thread_gateway.dart';
import 'package:homizi/features/chat/thread_providers.dart';
import 'package:homizi/features/discovery/poster_badge.dart';
import 'package:homizi/features/fit/fit_providers.dart';
import 'package:homizi/features/listings/domain/poster_kind.dart';
import 'package:homizi/features/post_property/pg_owner_mode.dart';
import 'package:homizi/features/roles/flatmate_mode.dart';
import 'package:homizi/features/roles/role_provider.dart';
import 'package:homizi/features/shell/min_touch.dart';
import 'package:homizi/ui/kit/handoff_layout.dart';
import 'package:homizi/ui/kit/handoff_widgets.dart';
import 'package:homizi/ui/kit/homizi_animation.dart';
import 'package:homizi/ui/kit/homizi_skeleton.dart';

/// Conversations for the signed-in person, or the on-device demo when there
/// is no session. Opening a row uses the same thread as match chat.
class ChatInboxScreen extends ConsumerStatefulWidget {
  const ChatInboxScreen({this.embedded = false, super.key});

  /// Hides the app bar when the inbox sits inside the tenant Likes tab.
  final bool embedded;

  @override
  ConsumerState<ChatInboxScreen> createState() => _ChatInboxScreenState();
}

class _ChatInboxScreenState extends ConsumerState<ChatInboxScreen> {
  final _search = TextEditingController();
  var _loading = true;
  String? _error;
  List<ConversationPreview> _rows = const [];
  StreamSubscription<void>? _live;
  StreamSubscription<void>? _direct;

  @override
  void initState() {
    super.initState();
    _search.addListener(() {
      if (mounted) {
        setState(() {});
      }
    });
    unawaited(_load());
  }

  @override
  void dispose() {
    unawaited(_live?.cancel());
    unawaited(_direct?.cancel());
    _search.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    try {
      final rows = await _rowsForInbox();
      if (!mounted) {
        return;
      }
      setState(() {
        _rows = rows;
        _loading = false;
        _error = null;
      });
      _bind();
    } on ThreadFailure catch (error) {
      if (!mounted) {
        return;
      }
      setState(() {
        _loading = false;
        _error = error.message;
      });
    } on ChatFailure catch (error) {
      if (!mounted) {
        return;
      }
      setState(() {
        _loading = false;
        _error = error.message;
      });
    }
  }

  bool get _hostDesk {
    final role = ref.read(currentRoleProvider);
    return pgOwnerActive(ref.read(pgOwnerModeProvider)) ||
        role == HomiziRole.host ||
        role == HomiziRole.broker;
  }

  Future<List<ConversationPreview>> _rowsForInbox() async {
    final gateway = ref.read(threadGatewayProvider);
    final repo = ref.read(chatRepositoryProvider);
    if (_hostDesk) {
      if (repo == null) {
        return _withOpened(const []);
      }
      return _withOpened(await repo.listConversations());
    }
    if (repo == null) {
      return _withOpened(await gateway.listConversations());
    }
    return _withOpened(await repo.listConversations());
  }

  List<ConversationPreview> _withOpened(List<ConversationPreview> rows) {
    return [
      for (final row in mergeOpenedDirectChats(
        rows,
        ref.read(openedDirectChatsProvider),
      ))
        if (isUuid(row.matchId) ||
            (row.matchId.startsWith('direct:') &&
                isUuid(row.otherUserId ?? '')))
          row,
    ];
  }

  void _bind() {
    unawaited(_live?.cancel());
    unawaited(_direct?.cancel());
    _live = ref
        .read(threadGatewayProvider)
        .watchInbox()
        .listen((_) => unawaited(_load()), onError: (_) {});
    final repo = ref.read(chatRepositoryProvider);
    if (repo != null) {
      _direct = repo.watchInbox().listen(
        (_) => unawaited(_load()),
        onError: (_) {},
      );
    }
  }

  var _filter = 0;

  List<ConversationPreview> get _visible {
    final query = _search.text.trim().toLowerCase();
    return [
      for (final row in _rows)
        if (query.isEmpty ||
            row.name.toLowerCase().contains(query) ||
            row.lastMessage.toLowerCase().contains(query) ||
            (row.listingTitle?.toLowerCase().contains(query) ?? false))
          row,
    ];
  }

  @override
  Widget build(BuildContext context) {
    ref.listen(openedDirectChatsProvider, (previous, next) {
      if (previous != next) {
        unawaited(_load());
      }
    });
    final now = DateTime.now();
    final visible = _visible;
    return MinTouchScope(
      child: HandoffScaffold(
        scaffoldKey: const Key('chat-inbox-screen'),
        body: AnimatedSwitcher(
          duration: const Duration(milliseconds: 260),
          switchInCurve: const Cubic(0.2, 0.8, 0.2, 1),
          child: _loading
              ? const RowListSkeleton(key: ValueKey('chat-loading'))
              : Column(
                  key: const ValueKey('chat-ready'),
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if (!widget.embedded) _header(context),
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
                      child: _SearchPill(controller: _search),
                    ),
                    if (_error != null)
                      Padding(
                        padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
                        child: LiveNotice(
                          message: homiziText(context, _error!),
                        ),
                      ),
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 14, 16, 0),
                      child: Align(
                        alignment: Alignment.centerLeft,
                        child: _FilterChips(
                          labels: _hostInbox
                              ? const ['All', 'Unread', 'Read']
                              : const ['All', 'Flatmates', 'Owners'],
                          selected: _filter,
                          counts: _counts(visible),
                          onSelected: (value) =>
                              setState(() => _filter = value),
                        ),
                      ),
                    ),
                    Expanded(
                      child: AnimatedSwitcher(
                        duration: const Duration(milliseconds: 220),
                        switchInCurve: const Cubic(0.2, 0.8, 0.2, 1),
                        transitionBuilder: (child, animation) => FadeTransition(
                          opacity: animation,
                          child: SlideTransition(
                            position: Tween(
                              begin: const Offset(0, 0.02),
                              end: Offset.zero,
                            ).animate(animation),
                            child: child,
                          ),
                        ),
                        child: KeyedSubtree(
                          key: ValueKey('chat-filter-view-$_filter'),
                          child: _sections(context, visible, now),
                        ),
                      ),
                    ),
                  ],
                ),
        ),
      ),
    );
  }

  Widget _header(BuildContext context) {
    final top = MediaQuery.paddingOf(context).top;
    return Padding(
      padding: EdgeInsets.fromLTRB(20, top + 14, 12, 4),
      child: Row(
        children: [
          Expanded(
            child: Text(
              homiziText(context, 'Chats'),
              style: handoffTitle.copyWith(
                fontSize: 32,
                fontWeight: FontWeight.w800,
                letterSpacing: -1.1,
              ),
            ),
          ),
          Semantics(
            button: true,
            label: homiziText(context, 'Notifications'),
            child: PressScale(
              child: Material(
                color: HomiziColors.field,
                shape: const CircleBorder(),
                child: InkWell(
                  key: const Key('chat-inbox-bell'),
                  customBorder: const CircleBorder(),
                  onTap: () => context.push(RoutePaths.notifications),
                  child: const SizedBox(
                    width: 44,
                    height: 44,
                    child: Icon(
                      Icons.notifications_none_rounded,
                      size: 21,
                      color: HomiziColors.ink,
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  /// Owners, PG owners and brokers talk to tenants about their listings.
  /// Their inbox sorts by unread, not by flatmate vs owner.
  bool get _hostInbox {
    final role = ref.watch(currentRoleProvider);
    return role == HomiziRole.host ||
        role == HomiziRole.broker ||
        pgOwnerActive(ref.watch(pgOwnerModeProvider));
  }

  List<int> _counts(List<ConversationPreview> visible) {
    if (_hostInbox) {
      final unread = visible.where((row) => row.unread > 0).length;
      return [visible.length, unread, visible.length - unread];
    }
    final mates = visible.where(_roommateChat).length;
    return [visible.length, mates, visible.length - mates];
  }

  Widget _sections(
    BuildContext context,
    List<ConversationPreview> visible,
    DateTime now,
  ) {
    final searching = _search.text.trim().isNotEmpty;
    final roommates = [
      for (final row in visible)
        if (_roommateChat(row)) row,
    ];
    final flats = [
      for (final row in visible)
        if (!_roommateChat(row)) row,
    ];
    // UI kit (E3): one white card of rows, filtered by the chips above.
    final host = _hostInbox;
    final rows = host
        ? switch (_filter) {
            1 => [
              for (final row in visible)
                if (row.unread > 0) row,
            ],
            2 => [
              for (final row in visible)
                if (row.unread == 0) row,
            ],
            _ => visible,
          }
        : switch (_filter) {
            1 => roommates,
            2 => flats,
            _ => [...roommates, ...flats],
          };
    final empty = host
        ? 'Tenants who message you about a listing show up here.'
        : switch (_filter) {
            1 => 'Message someone from their profile to start one.',
            2 => 'Message an owner, broker or PG from their listing.',
            _ =>
              'Message an owner from a listing, or a flatmate from their profile.',
          };
    // Matches with no message yet wait in a ring row at the top, like
    // stories.
    final waiting = [
      for (final row in rows)
        if (row.lastMessage.startsWith('No messages yet')) row,
    ];
    return ListView(
      key: const Key('chat-inbox-list'),
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
      children: [
        if (rows.isEmpty)
          FadeUp(
            child: _EmptyChats(
              filter: _filter,
              host: host,
              // A flatmate-only search never looks for flats.
              flatmateOnly: ref.watch(flatmateModeProvider),
              searching: searching,
              message: searching ? 'No chats match this search.' : empty,
            ),
          )
        else ...[
          if (!host && !searching && _filter == 0 && waiting.isNotEmpty)
            FadeUp(child: _waitingRow(context, waiting)),
          FadeUp(
            child: Column(
              children: [for (final row in rows) _thread(context, row, now)],
            ),
          ),
        ],
        Padding(
          padding: const EdgeInsets.fromLTRB(4, 18, 4, 0),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Padding(
                padding: EdgeInsets.only(top: 1),
                child: Icon(
                  Icons.lock_outline_rounded,
                  size: 15,
                  color: HomiziColors.muted,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  homiziText(
                    context,
                    'Phone numbers are hidden in chat until you both choose to share.',
                  ),
                  style: const TextStyle(
                    color: HomiziColors.muted,
                    fontSize: 12.5,
                    height: 1.4,
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  void _open(ConversationPreview row, String name, String? title) {
    final other = row.otherUserId;
    final direct = row.matchId.startsWith('direct:');
    if (other != null && other.isNotEmpty && (isUuid(other) || direct)) {
      unawaited(
        openProfileChat(
          context,
          ref,
          otherUserId: other,
          name: name,
          avatarUrl: row.avatarUrl,
          listingId: row.listingId,
          listingTitle: title,
        ),
      );
      return;
    }
    context.push(
      RoutePaths.inboxChat(
        row.matchId,
        name: name,
        title: title,
        otherUserId: row.otherUserId,
        avatar: row.avatarUrl,
      ),
    );
  }

  Widget _waitingRow(BuildContext context, List<ConversationPreview> waiting) {
    return Padding(
      key: const Key('chat-waiting-matches'),
      padding: const EdgeInsets.fromLTRB(4, 4, 4, 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            homiziText(context, 'MATCHES WAITING FOR YOU'),
            style: const TextStyle(
              fontWeight: FontWeight.w700,
              fontSize: 11.5,
              letterSpacing: 0.9,
              color: HomiziColors.muted,
            ),
          ),
          const SizedBox(height: 12),
          SizedBox(
            height: 92,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              clipBehavior: Clip.none,
              itemCount: waiting.length,
              separatorBuilder: (_, _) => const SizedBox(width: 14),
              itemBuilder: (context, i) {
                final row = waiting[i];
                final name = containsContactText(row.name) ? 'Match' : row.name;
                final first = name.trim().split(RegExp(r'\s+')).first;
                return GestureDetector(
                  key: Key('chat-waiting-${row.matchId}'),
                  onTap: () => _open(row, name, row.listingTitle),
                  child: SizedBox(
                    width: 64,
                    child: Column(
                      children: [
                        Container(
                          padding: const EdgeInsets.all(2.5),
                          decoration: const BoxDecoration(
                            shape: BoxShape.circle,
                            gradient: LinearGradient(
                              colors: [
                                HomiziColors.brandOrange,
                                HomiziColors.logoOrange,
                                HomiziColors.brandRedOrange,
                              ],
                            ),
                          ),
                          child: Container(
                            padding: const EdgeInsets.all(2.5),
                            decoration: const BoxDecoration(
                              shape: BoxShape.circle,
                              color: HomiziColors.soft,
                            ),
                            child: HostAvatar(
                              name: name,
                              photoRef: row.avatarUrl,
                              radius: 27,
                            ),
                          ),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          homiziText(context, first),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontWeight: FontWeight.w600,
                            fontSize: 12,
                            color: HomiziColors.ink,
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
          ),
          const Divider(height: 18, color: HomiziColors.line),
        ],
      ),
    );
  }

  Widget _thread(BuildContext context, ConversationPreview row, DateTime now) {
    final name = containsContactText(row.name) ? 'Match' : row.name;
    final title =
        row.listingTitle != null && !containsContactText(row.listingTitle!)
        ? row.listingTitle!
        : null;
    return PressScale(child: _threadBody(context, row, now, name, title));
  }

  Widget _threadBody(
    BuildContext context,
    ConversationPreview row,
    DateTime now,
    String name,
    String? title,
  ) {
    final mate = _roommateChat(row);
    final score = mate && row.otherUserId != null
        ? watchFlatmateFit(ref, row.otherUserId!)
        : null;
    final tag =
        title ??
        (mate
            ? (score != null && score.hasScore && (score.score ?? 0) > 0
                  ? 'Flatmate · ${score.percentLabel} match'
                  : 'Flatmate')
            : null);
    return Material(
      color: HomiziColors.clear,
      borderRadius: BorderRadius.circular(18),
      child: InkWell(
        borderRadius: BorderRadius.circular(18),
        key: Key('chat-thread-${row.matchId}'),
        onTap: () {
          _open(row, name, title);
        },
        child: Padding(
          padding: const EdgeInsets.fromLTRB(4, 12, 4, 12),
          child: Row(
            children: [
              Stack(
                clipBehavior: Clip.none,
                children: [
                  HostAvatar(name: name, photoRef: row.avatarUrl, radius: 26),
                  if (!mate && (row.listingId ?? '').isNotEmpty)
                    Positioned(
                      right: -4,
                      bottom: -4,
                      child: Container(
                        key: Key('chat-home-badge-${row.matchId}'),
                        width: 24,
                        height: 24,
                        decoration: BoxDecoration(
                          color: HomiziColors.logoOrange,
                          borderRadius: BorderRadius.circular(7),
                          border: Border.all(
                            color: HomiziColors.soft,
                            width: 2,
                          ),
                        ),
                        child: const Icon(
                          Icons.home_rounded,
                          size: 13,
                          color: HomiziColors.white,
                        ),
                      ),
                    ),
                ],
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Flexible(
                          child: Text(
                            homiziText(context, name),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: handoffBody.copyWith(
                              fontWeight: row.unread > 0
                                  ? FontWeight.w800
                                  : FontWeight.w700,
                              fontSize: 15.5,
                            ),
                          ),
                        ),
                        if (row.posterKind != null &&
                            !_badgeRepeatsName(row.posterKind!, name)) ...[
                          const SizedBox(width: 6),
                          PosterKindBadge(kind: row.posterKind!),
                        ],
                      ],
                    ),
                    if (tag != null)
                      Text(
                        homiziText(context, tag),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontWeight: FontWeight.w600,
                          fontSize: 12,
                          color: HomiziColors.brandRedOrange,
                        ),
                      ),
                    Text(
                      homiziText(context, row.lastMessage),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: handoffLabel.copyWith(
                        color: row.unread > 0
                            ? HomiziColors.ink
                            : HomiziColors.muted,
                        fontWeight: row.unread > 0
                            ? FontWeight.w600
                            : FontWeight.w400,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text(
                    formatChatListTime(row.lastAt, now),
                    style: handoffLabel.copyWith(
                      fontSize: 11.5,
                      color: row.unread > 0
                          ? HomiziColors.primary
                          : HomiziColors.muted,
                      fontWeight: row.unread > 0
                          ? FontWeight.w700
                          : FontWeight.w500,
                    ),
                  ),
                  if (row.unread > 0) ...[
                    const SizedBox(height: 6),
                    _UnreadBadge(
                      count: row.unread,
                      badgeKey: Key('chat-unread-${row.matchId}'),
                    ),
                  ],
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// A person saved as "Owner" would read "Owner Owner" with the badge beside
/// the name. The badge is left out when it only repeats the name.
bool _badgeRepeatsName(String kind, String name) {
  final wire = isPosterKind(kind) ? kind : posterKindFromHostLabel(kind);
  return posterKindLabel(wire).trim().toLowerCase() ==
      name.trim().toLowerCase();
}

bool _roommateChat(ConversationPreview row) {
  final kind = (row.posterKind ?? '').trim().toLowerCase();
  if (kind == 'room_sharer' || kind == 'roommate' || kind == 'flatmate') {
    return true;
  }
  if (kind == 'owner' || kind == 'pg' || kind == 'broker' || kind == 'host') {
    return false;
  }
  return (row.listingId ?? '').trim().isEmpty;
}

class _UnreadBadge extends StatelessWidget {
  const _UnreadBadge({required this.count, required this.badgeKey});

  final int count;
  final Key badgeKey;

  @override
  Widget build(BuildContext context) {
    final label = count > 9 ? '9+' : '$count';
    return DecoratedBox(
      key: badgeKey,
      decoration: BoxDecoration(
        color: HomiziColors.primary,
        borderRadius: BorderRadius.circular(10),
      ),
      child: ConstrainedBox(
        constraints: const BoxConstraints(minWidth: 20, minHeight: 20),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 6),
          child: Center(
            widthFactor: 1,
            child: Text(
              label,
              style: const TextStyle(
                color: HomiziColors.onPrimary,
                fontSize: 11,
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _FilterChips extends StatelessWidget {
  const _FilterChips({
    required this.labels,
    required this.selected,
    required this.counts,
    required this.onSelected,
  });

  final List<String> labels;
  final int selected;
  final List<int> counts;
  final ValueChanged<int> onSelected;

  @override
  Widget build(BuildContext context) {
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        for (var i = 0; i < labels.length; i++)
          PressScale(
            child: GestureDetector(
              key: Key('chat-filter-$i'),
              behavior: HitTestBehavior.opaque,
              onTap: () => onSelected(i),
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 200),
                curve: const Cubic(0.2, 0.8, 0.2, 1),
                height: 38,
                padding: const EdgeInsets.symmetric(horizontal: 15),
                decoration: BoxDecoration(
                  color: i == selected
                      ? HomiziColors.primary
                      : HomiziColors.white,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(
                    color: i == selected
                        ? HomiziColors.primary
                        : const Color(0x1A172033),
                  ),
                  boxShadow: i == selected
                      ? const [
                          BoxShadow(
                            color: Color(0x73D63E12),
                            blurRadius: 14,
                            offset: Offset(0, 6),
                            spreadRadius: -4,
                          ),
                        ]
                      : const [],
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      homiziText(context, labels[i]),
                      style: TextStyle(
                        fontSize: 13.5,
                        fontWeight: FontWeight.w600,
                        color: i == selected
                            ? HomiziColors.onPrimary
                            : HomiziColors.ink,
                      ),
                    ),
                    if (i < counts.length && counts[i] > 0) ...[
                      const SizedBox(width: 6),
                      Text(
                        '${counts[i]}',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          color: i == selected
                              ? HomiziColors.onPrimary
                              : HomiziColors.muted,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ),
      ],
    );
  }
}

/// Grey rounded search field from the E3 design, without a white band.
class _SearchPill extends StatelessWidget {
  const _SearchPill({required this.controller});

  final TextEditingController controller;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 48,
      child: TextField(
        key: const Key('chat-inbox-search'),
        controller: controller,
        style: handoffBody,
        textInputAction: TextInputAction.search,
        decoration: InputDecoration(
          isDense: true,
          filled: true,
          fillColor: HomiziColors.field,
          hintText: homiziText(context, 'Search chats'),
          hintStyle: handoffLabel.copyWith(fontSize: 14),
          prefixIcon: const Icon(
            Icons.search_rounded,
            size: 19,
            color: HomiziColors.muted,
          ),
          suffixIcon: controller.text.isEmpty
              ? null
              : IconButton(
                  tooltip: homiziText(context, 'Clear'),
                  icon: const Icon(Icons.close_rounded, size: 18),
                  onPressed: controller.clear,
                ),
          contentPadding: const EdgeInsets.symmetric(vertical: 14),
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(24),
            borderSide: BorderSide.none,
          ),
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(24),
            borderSide: BorderSide.none,
          ),
          focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(24),
            borderSide: const BorderSide(color: HomiziColors.primary),
          ),
        ),
      ),
    );
  }
}

/// Empty inbox: a centred card with the chat animation and a way forward.
class _EmptyChats extends StatelessWidget {
  const _EmptyChats({
    required this.filter,
    required this.host,
    required this.searching,
    required this.message,
    this.flatmateOnly = false,
  });

  final int filter;
  final bool host;
  final bool flatmateOnly;
  final bool searching;
  final String message;

  @override
  Widget build(BuildContext context) {
    final title = searching
        ? 'Nothing found'
        : host
        ? (filter == 1 ? 'Nothing unread' : 'No tenant chats yet')
        : switch (filter) {
            1 => 'No flatmate chats yet',
            2 => 'No owner chats yet',
            _ => 'No chats yet',
          };
    return DecoratedBox(
      decoration: kitCardDecoration(),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 18, 20, 22),
        child: Column(
          children: [
            if (!searching)
              const HomiziAnimation(
                HomiziAnim.emptyChats,
                repeat: true,
                width: 150,
                height: 150,
              ),
            Text(
              homiziText(context, title),
              textAlign: TextAlign.center,
              style: handoffSectionTitle.copyWith(fontSize: 19),
            ),
            const SizedBox(height: 6),
            Text(
              homiziText(context, message),
              textAlign: TextAlign.center,
              style: handoffLabel.copyWith(fontSize: 13.5, height: 1.5),
            ),
            if (!searching && host) ...[
              const SizedBox(height: 18),
              PrimaryButton(
                key: const Key('chat-empty-listings'),
                label: homiziText(context, 'Open my listings'),
                onPressed: () => context.go(RoutePaths.ownerDashboard),
              ),
            ],
            if (!searching && !host) ...[
              const SizedBox(height: 18),
              Row(
                children: [
                  if (filter != 1 && !flatmateOnly)
                    Expanded(
                      child: PrimaryButton(
                        key: const Key('chat-empty-homes'),
                        label: homiziText(context, 'Find homes'),
                        onPressed: () => context.go(RoutePaths.explore),
                      ),
                    ),
                  if (filter == 0 && !flatmateOnly) const SizedBox(width: 10),
                  if (filter != 2)
                    Expanded(
                      child: SecondaryButton(
                        key: const Key('chat-empty-flatmates'),
                        label: homiziText(context, 'Find flatmates'),
                        onPressed: () => context.go(RoutePaths.roommate),
                      ),
                    ),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }
}
