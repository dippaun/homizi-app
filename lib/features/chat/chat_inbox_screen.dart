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
import 'package:homizi/features/listings/domain/poster_kind.dart';
import 'package:homizi/features/post_property/partner_property_chats.dart';
import 'package:homizi/features/post_property/partner_shell.dart';
import 'package:homizi/features/post_property/pg_owner_mode.dart';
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
    final partnerDesk =
        ref.watch(partnerShellProvider) &&
        ref.watch(currentRoleProvider) == HomiziRole.broker;
    if (partnerDesk && !widget.embedded) {
      return const PartnerPropertyChats();
    }
    final now = DateTime.now();
    final visible = _visible;
    return MinTouchScope(
      child: HandoffScaffold(
        scaffoldKey: const Key('chat-inbox-screen'),
        bar: widget.embedded
            ? null
            : HandoffBar(title: homiziText(context, 'Chats'), titleSize: 28),
        body: _loading
            ? const RowListSkeleton()
            : Column(
                children: [
                  Material(
                    color: HomiziColors.white,
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(16, 10, 16, 10),
                      child: HandoffSearchBox(
                        fieldKey: const Key('chat-inbox-search'),
                        controller: _search,
                        hint: homiziText(context, 'Search by name'),
                      ),
                    ),
                  ),
                  if (_error != null)
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
                      child: LiveNotice(message: homiziText(context, _error!)),
                    ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 4, 16, 0),
                    child: Align(
                      alignment: Alignment.centerLeft,
                      child: _FilterChips(
                        selected: _filter,
                        onSelected: (value) => setState(() => _filter = value),
                      ),
                    ),
                  ),
                  Expanded(child: _sections(context, visible, now)),
                ],
              ),
      ),
    );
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
    final rows = switch (_filter) {
      1 => roommates,
      2 => flats,
      _ => [...roommates, ...flats],
    };
    final empty = switch (_filter) {
      1 => 'No flatmate chats yet. Message someone from their profile.',
      2 =>
        'No owner chats yet. Message an owner, broker, or PG from their listing.',
      _ =>
        'No chats yet. Message an owner from a listing, or a flatmate from their profile.',
    };
    return ListView(
      key: const Key('chat-inbox-list'),
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
      children: [
        if (rows.isEmpty && !searching)
          const Center(
            child: HomiziAnimation(
              HomiziAnim.emptyChats,
              repeat: true,
              width: 200,
              height: 200,
            ),
          ),
        if (rows.isEmpty)
          Padding(
            padding: const EdgeInsets.fromLTRB(4, 16, 4, 8),
            child: Text(
              homiziText(
                context,
                searching ? 'No chats match this search.' : empty,
              ),
              style: const TextStyle(color: HomiziColors.muted, height: 1.4),
            ),
          )
        else
          DecoratedBox(
            decoration: kitCardDecoration(),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(22),
              child: Column(
                children: [
                  for (var i = 0; i < rows.length; i++) ...[
                    if (i > 0)
                      const Divider(
                        height: 1,
                        indent: 82,
                        color: HomiziColors.hairline,
                      ),
                    _thread(context, rows[i], now),
                  ],
                ],
              ),
            ),
          ),
        Padding(
          padding: const EdgeInsets.fromLTRB(4, 16, 4, 0),
          child: Text(
            homiziText(
              context,
              'Phone numbers are hidden in chat until you both choose to share.',
            ),
            style: const TextStyle(color: HomiziColors.muted, fontSize: 12.5),
          ),
        ),
      ],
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
    return Material(
      color: HomiziColors.white,
      child: InkWell(
        key: Key('chat-thread-${row.matchId}'),
        onTap: () {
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
        },
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
          child: Row(
            children: [
              HostAvatar(name: name, photoRef: row.avatarUrl, radius: 27),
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
                              fontWeight: FontWeight.w700,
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
                    if (title != null)
                      Text(
                        homiziText(context, title),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: handoffLabel,
                      ),
                    Text(
                      homiziText(context, row.lastMessage),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: handoffLabel.copyWith(color: HomiziColors.ink),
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
                    style: handoffLabel.copyWith(fontSize: 12),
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
      decoration: const BoxDecoration(
        color: HomiziColors.accent,
        shape: BoxShape.circle,
      ),
      child: SizedBox(
        width: 22,
        height: 22,
        child: Center(
          child: Text(
            label,
            style: const TextStyle(
              color: HomiziColors.ink,
              fontSize: 11,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
      ),
    );
  }
}

class _FilterChips extends StatelessWidget {
  const _FilterChips({required this.selected, required this.onSelected});

  final int selected;
  final ValueChanged<int> onSelected;

  static const _labels = ['All', 'Flatmates', 'Owners'];

  @override
  Widget build(BuildContext context) {
    return Wrap(
      runSpacing: 8,
      children: [
        for (var i = 0; i < _labels.length; i++)
          Padding(
            padding: const EdgeInsets.only(right: 8),
            child: GestureDetector(
              key: Key('chat-filter-$i'),
              onTap: () => onSelected(i),
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 180),
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 9,
                ),
                decoration: BoxDecoration(
                  color: i == selected
                      ? HomiziColors.primary
                      : HomiziColors.white,
                  borderRadius: BorderRadius.circular(999),
                  border: Border.all(
                    color: i == selected
                        ? HomiziColors.primary
                        : HomiziColors.hairline,
                  ),
                ),
                child: Text(
                  homiziText(context, _labels[i]),
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: i == selected
                        ? HomiziColors.white
                        : HomiziColors.ink,
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }
}
