import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:homizi/core/ids/uuid_id.dart';
import 'package:homizi/core/l10n/translate.dart';
import 'package:homizi/core/routing/route_paths.dart';
import 'package:homizi/core/theme/homizi_colors.dart';
import 'package:homizi/core/widgets/listing_widgets.dart';
import 'package:homizi/features/chat/chat_repository.dart';
import 'package:homizi/features/chat/domain/chat_format.dart';
import 'package:homizi/features/chat/domain/chat_rules.dart';
import 'package:homizi/features/chat/domain/thread_state.dart';
import 'package:homizi/features/chat/open_profile_chat.dart';
import 'package:homizi/features/chat/opened_direct_chats.dart';
import 'package:homizi/features/chat/thread_gateway.dart';
import 'package:homizi/features/chat/thread_providers.dart';
import 'package:homizi/features/discovery/discovery_controller.dart';
import 'package:homizi/features/discovery/poster_badge.dart';
import 'package:homizi/features/fit/fit_providers.dart';
import 'package:homizi/features/listings/domain/poster_kind.dart';
import 'package:homizi/features/post_property/pg_owner_mode.dart';
import 'package:homizi/features/roles/flatmate_mode.dart';
import 'package:homizi/features/roles/role_provider.dart';
import 'package:homizi/features/shell/min_touch.dart';
import 'package:homizi/ui/design/hz.dart';
import 'package:homizi/ui/design/hz_social.dart';
import 'package:homizi/ui/kit/handoff_layout.dart';
import 'package:homizi/ui/kit/handoff_widgets.dart';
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

  /// The search field opens from the round search button in the header.
  var _searchOpen = false;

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
    final host = _hostInbox;
    final counts = _counts(visible);
    final labels = host
        ? ['All', 'Unread · ${counts[1]}', 'Read · ${counts[2]}']
        : ['All', 'Homes · ${counts[1]}', 'Flatmates · ${counts[2]}'];
    return MinTouchScope(
      child: Scaffold(
        key: const Key('chat-inbox-screen'),
        backgroundColor: Colors.white,
        body: SafeArea(
          bottom: false,
          child: AnimatedSwitcher(
            duration: const Duration(milliseconds: 260),
            switchInCurve: const Cubic(0.2, 0.8, 0.2, 1),
            child: _loading
                ? const RowListSkeleton(key: ValueKey('chat-loading'))
                : Column(
                    key: const ValueKey('chat-ready'),
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      if (!widget.embedded) _header(context),
                      if (_searchOpen || _search.text.isNotEmpty)
                        Padding(
                          padding: const EdgeInsets.fromLTRB(20, 10, 20, 0),
                          child: _SearchPill(controller: _search),
                        ),
                      if (_error != null)
                        Padding(
                          padding: const EdgeInsets.fromLTRB(20, 8, 20, 0),
                          child: LiveNotice(
                            message: homiziText(context, _error!),
                          ),
                        ),
                      SizedBox(
                        height: 58,
                        child: ListView(
                          scrollDirection: Axis.horizontal,
                          padding: const EdgeInsets.fromLTRB(20, 14, 20, 8),
                          children: [
                            for (var i = 0; i < labels.length; i++)
                              Padding(
                                padding: const EdgeInsets.only(right: 8),
                                child: HzChip(
                                  chipKey: Key('chat-filter-$i'),
                                  label: labels[i],
                                  selected: _filter == i,
                                  onTap: () => setState(() => _filter = i),
                                ),
                              ),
                          ],
                        ),
                      ),
                      Expanded(
                        child: AnimatedSwitcher(
                          duration: const Duration(milliseconds: 220),
                          switchInCurve: const Cubic(0.2, 0.8, 0.2, 1),
                          transitionBuilder: (child, animation) =>
                              FadeTransition(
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
      ),
    );
  }

  Widget _header(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 14, 20, 0),
      child: Row(
        children: [
          Expanded(
            child: Text(
              homiziText(context, 'Chats'),
              style: Hz.display.copyWith(fontSize: 28),
            ),
          ),
          HzIconButton(
            buttonKey: const Key('chat-inbox-search-toggle'),
            icon: _searchOpen ? Icons.close_rounded : Icons.search_rounded,
            label: 'Search chats',
            onPressed: () => setState(() {
              _searchOpen = !_searchOpen;
              if (!_searchOpen) {
                _search.clear();
              }
            }),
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
    return [visible.length, visible.length - mates, mates];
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
            1 => flats,
            2 => roommates,
            _ => [
              ...flats,
              ...roommates,
            ]..sort((a, b) => b.lastAt.compareTo(a.lastAt)),
          };
    final empty = host
        ? 'Tenants who message you about a listing show up here.'
        : switch (_filter) {
            1 => 'Message an owner, broker or PG from their listing.',
            2 => 'Message someone from their profile to start one.',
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
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 110),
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
              children: [
                for (final row in rows)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: _thread(context, row, now),
                  ),
              ],
            ),
          ),
        ],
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
      padding: const EdgeInsets.fromLTRB(4, 4, 0, 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            homiziText(context, 'Matches waiting for you').toUpperCase(),
            style: Hz.label,
          ),
          const SizedBox(height: 10),
          SizedBox(
            height: 88,
            child: ListView(
              scrollDirection: Axis.horizontal,
              clipBehavior: Clip.none,
              children: [
                for (final row in waiting)
                  Builder(
                    builder: (context) {
                      final name = containsContactText(row.name)
                          ? 'Match'
                          : row.name;
                      final first = name.trim().split(RegExp(r'\s+')).first;
                      return HzStory(
                        key: Key('chat-waiting-${row.matchId}'),
                        photo: row.avatarUrl ?? '',
                        label: homiziText(context, first),
                        onTap: () => _open(row, name, row.listingTitle),
                      );
                    },
                  ),
              ],
            ),
          ),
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
    final listingId = (row.listingId ?? '').trim();
    final fit = mate && row.otherUserId != null
        ? watchFlatmateFit(ref, row.otherUserId!)
        : listingId.isNotEmpty
        ? watchListingFit(ref, listingId)
        : null;
    final scored = fit != null && fit.hasScore && (fit.score ?? 0) > 0;
    final reasons = [
      if (fit != null)
        for (final factor in fit.factors)
          if (factor.state == 'full' && factor.label.trim().isNotEmpty)
            factor.label.trim(),
    ].take(2).toList();
    final tag = title ?? (mate ? 'Flatmate' : null);
    final home = listingId.isEmpty
        ? null
        : ref.watch(discoveryProvider).byId(listingId);
    final picture = home == null || home.photoAssets.isEmpty
        ? null
        : home.photoAssets.first;
    final unread = row.unread > 0;
    Widget photo() {
      if (picture != null && picture.startsWith('http')) {
        return Image.network(
          picture,
          fit: BoxFit.cover,
          errorBuilder: (_, _, _) => _threadArt(mate),
        );
      }
      if (picture != null && picture.startsWith('assets/')) {
        return Image.asset(
          picture,
          fit: BoxFit.cover,
          errorBuilder: (_, _, _) => _threadArt(mate),
        );
      }
      return _threadArt(mate);
    }

    return Material(
      color: Colors.white,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(18),
        side: const BorderSide(color: Color(0xFFEDE7E1)),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        key: Key('chat-thread-${row.matchId}'),
        onTap: () => _open(row, name, title),
        child: Padding(
          padding: const EdgeInsets.all(10),
          child: Row(
            children: [
              SizedBox(
                width: 92,
                height: 92,
                child: Stack(
                  clipBehavior: Clip.none,
                  children: [
                    Positioned.fill(
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          color: const Color(0xFFFFEDE4),
                          borderRadius: BorderRadius.circular(14),
                        ),
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(14),
                          child: photo(),
                        ),
                      ),
                    ),
                    Positioned(
                      left: -4,
                      bottom: -4,
                      child: Container(
                        key: !mate && listingId.isNotEmpty
                            ? Key('chat-home-badge-${row.matchId}')
                            : null,
                        decoration: const BoxDecoration(
                          shape: BoxShape.circle,
                          color: Colors.white,
                        ),
                        padding: const EdgeInsets.all(2),
                        child: HostAvatar(
                          name: name,
                          photoRef: row.avatarUrl,
                          radius: 15,
                        ),
                      ),
                    ),
                  ],
                ),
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
                            style: TextStyle(
                              fontWeight: unread
                                  ? FontWeight.w800
                                  : FontWeight.w700,
                              fontSize: 15,
                              color: Hz.ink,
                            ),
                          ),
                        ),
                        if (row.posterKind != null &&
                            !_badgeRepeatsName(row.posterKind!, name)) ...[
                          const SizedBox(width: 6),
                          PosterKindBadge(kind: row.posterKind!),
                        ],
                        const Spacer(),
                        Text(
                          formatChatListTime(row.lastAt, now),
                          style: TextStyle(
                            fontSize: 12,
                            color: unread ? Hz.accent : Hz.muted,
                            fontWeight: unread
                                ? FontWeight.w700
                                : FontWeight.w400,
                          ),
                        ),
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
                          color: Color(0xFFCC3015),
                        ),
                      ),
                    if (scored || reasons.isNotEmpty) ...[
                      const SizedBox(height: 5),
                      Wrap(
                        spacing: 5,
                        runSpacing: 4,
                        children: [
                          if (scored)
                            HzFitPill(
                              label:
                                  '${mate ? 'Preferences' : 'Priorities'} '
                                  '${fit.percentLabel}',
                              art: mate ? 'home_flatmate' : 'step_rules',
                              strong: true,
                            ),
                          for (final reason in reasons.take(scored ? 1 : 2))
                            HzFitPill(label: reason),
                        ],
                      ),
                    ],
                    const SizedBox(height: 5),
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            homiziText(context, row.lastMessage),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 13.5,
                              color: unread ? Hz.ink : Hz.muted,
                              fontWeight: unread
                                  ? FontWeight.w600
                                  : FontWeight.w400,
                            ),
                          ),
                        ),
                        if (unread) ...[
                          const SizedBox(width: 8),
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
            ],
          ),
        ),
      ),
    );
  }
}

Widget _threadArt(bool mate) =>
    Center(child: HzArt(mate ? 'glass_flatmates' : 'glass_2bhk', size: 84));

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
        color: Hz.orange,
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
    if (searching) {
      return HzEmptyLine(message, art: 'scene_chat');
    }
    if (host) {
      return HzEmptyPage(
        art: 'scene_chat',
        badge: 'Chats show here',
        title: filter == 1 ? 'Nothing unread' : 'No tenant chats',
        italic: 'yet',
        body: message,
        steps: const [],
        cta: 'Open my listings',
        ctaKey: const Key('chat-empty-listings'),
        onCta: () => context.go(RoutePaths.ownerDashboard),
        footnote: 'Chats are only with verified people',
      );
    }
    final flatmates = filter == 2 || flatmateOnly;
    return HzEmptyPage(
      art: 'scene_chat',
      badge: 'Chats show here',
      title: switch (filter) {
        1 => 'No owner chats',
        2 => 'No flatmate chats',
        _ => 'No chats',
      },
      italic: 'yet',
      body:
          'When you like a home or a flatmate and they reply, your chat '
          'starts here. Your number stays private.',
      steps: [
        (
          flatmates ? 'glass_flatmates' : 'glass_2bhk',
          flatmates ? 'Like a flatmate' : 'Like a home',
          flatmates ? 'Or a home' : 'Or a flatmate',
        ),
        ('scene_verified', 'They reply', 'Verified people'),
        ('scene_chat', 'Chat here', 'Number private'),
      ],
      cta: flatmates ? 'Find flatmates' : 'Find homes',
      ctaKey: Key(flatmates ? 'chat-empty-flatmates' : 'chat-empty-homes'),
      onCta: () =>
          context.go(flatmates ? RoutePaths.roommate : RoutePaths.explore),
      secondary: flatmates || filter == 1
          ? null
          : TextButton(
              key: const Key('chat-empty-flatmates'),
              onPressed: () => context.go(RoutePaths.roommate),
              child: Text(
                homiziText(context, 'Find flatmates instead'),
                style: const TextStyle(
                  color: Hz.accent,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
      footnote: 'Chats are only with verified people',
    );
  }
}
