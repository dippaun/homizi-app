import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:homizi/core/ids/uuid_id.dart';
import 'package:homizi/core/l10n/translate.dart';
import 'package:homizi/core/routing/route_paths.dart';
import 'package:homizi/core/theme/homizi_colors.dart';
import 'package:homizi/core/widgets/homizi_back.dart';
import 'package:homizi/features/chat/chat_repository.dart';
import 'package:homizi/features/chat/domain/chat_format.dart';
import 'package:homizi/features/chat/domain/chat_rules.dart';
import 'package:homizi/features/chat/domain/thread_state.dart';
import 'package:homizi/features/chat/host_greeting.dart';
import 'package:homizi/features/chat/opened_direct_chats.dart';
import 'package:homizi/features/chat/request_visit_action.dart';
import 'package:homizi/features/chat/thread_providers.dart';
import 'package:homizi/features/chat/visit_from_direct_chat.dart';
import 'package:homizi/features/fit/seeker_host_fit.dart';
import 'package:homizi/features/likes/social_graph_controller.dart';
import 'package:homizi/features/shell/min_touch.dart';
import 'package:homizi/ui/design/hz.dart';
import 'package:homizi/ui/design/hz_chat.dart';
import 'package:homizi/ui/kit/kit.dart';

/// Thread with one other profile, always on the server with realtime.
/// When the server cannot open it, the real error shows; nothing is faked.
class DirectChatScreen extends ConsumerStatefulWidget {
  const DirectChatScreen({
    required this.otherUserId,
    this.otherName = 'Chat',
    this.avatarUrl,
    this.listingId,
    this.listingTitle,
    this.place,
    this.suggestGreeting = false,
    this.profilePath,
    this.offerVisits = false,
    super.key,
  });

  final String otherUserId;
  final String otherName;
  final String? avatarUrl;
  final String? listingId;
  final String? listingTitle;
  final String? place;
  final bool suggestGreeting;
  final String? profilePath;

  /// Shows Offer visit times. Set when an owner opens the chat from a lead.
  final bool offerVisits;

  @override
  ConsumerState<DirectChatScreen> createState() => _DirectChatScreenState();
}

class _DirectChatScreenState extends ConsumerState<DirectChatScreen> {
  final _body = TextEditingController();
  final _scroll = ScrollController();
  var _loading = true;
  var _busy = false;
  String? _note;
  String? _conversationId;
  List<ChatMessage> _messages = const [];
  StreamSubscription<ChatMessage>? _remoteLive;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        unawaited(_open());
      }
    });
  }

  @override
  void dispose() {
    unawaited(_remoteLive?.cancel());
    _body.dispose();
    _scroll.dispose();
    super.dispose();
  }

  bool get _demoPerson => !isUuid(widget.otherUserId);

  void _remember({String? conversationId}) {
    ref
        .read(openedDirectChatsProvider.notifier)
        .remember(
          otherUserId: widget.otherUserId,
          name: widget.otherName,
          avatarUrl: widget.avatarUrl,
          listingId: widget.listingId,
          listingTitle: widget.listingTitle,
          conversationId: conversationId,
        );
  }

  Future<void> _open() async {
    final repo = ref.read(chatRepositoryProvider);
    if (repo == null || _demoPerson) {
      _remember();
      setState(() {
        _loading = false;
        _note = _demoPerson
            ? 'This is a sample profile, so there is nobody to message.'
            : 'Sign in to send a message. It is saved for them and they read it whenever they open HOMIZI.';
      });
      return;
    }
    setState(() {
      _loading = true;
      _note = null;
    });
    try {
      final id = await repo.openDirect(
        otherUserId: widget.otherUserId,
        listingId: widget.listingId,
      );
      _remember(conversationId: id);
      final messages = await repo.loadMessages(id);
      if (!mounted) {
        return;
      }
      setState(() {
        _conversationId = id;
        _messages = messages;
        _loading = false;
        _note = null;
      });
      _offerGreeting(messages.isEmpty);
      _bindRemote(repo, id);
      unawaited(_markRead(repo, id));
      _jumpToEnd();
    } on ChatFailure catch (error) {
      if (!mounted) {
        return;
      }
      _remember();
      setState(() {
        _loading = false;
        _note = 'Could not open this chat. ${error.message}';
      });
    }
  }

  void _offerGreeting(bool empty) {
    if (!widget.suggestGreeting || !empty || _body.text.trim().isNotEmpty) {
      return;
    }
    _body.text = hostGreeting(
      name: widget.otherName,
      listingTitle: widget.listingTitle ?? '',
      locality: widget.place ?? '',
    );
  }

  void _bindRemote(ChatRepository repo, String conversationId) {
    unawaited(_remoteLive?.cancel());
    _remoteLive = repo.watchMessages(conversationId).listen((incoming) {
      if (!mounted) {
        return;
      }
      final safe = ChatMessage(
        id: incoming.id,
        senderId: incoming.senderId,
        body: displayMessageBody(incoming.body),
        createdAt: incoming.createdAt,
        mine: incoming.mine,
        readAt: incoming.readAt,
      );
      setState(() {
        _messages = [
          for (final message in _messages)
            if (message.id != safe.id) message,
          safe,
        ]..sort((a, b) => a.createdAt.compareTo(b.createdAt));
      });
      if (!safe.mine) {
        unawaited(_markRead(repo, conversationId));
      }
      _jumpToEnd();
    });
  }

  Future<void> _markRead(ChatRepository repo, String conversationId) async {
    try {
      await repo.markRead(conversationId);
    } on Object {
      // The thread still shows. Receipts catch up on the next open.
    }
  }

  Future<void> _send() async {
    final text = _body.text;
    if (text.trim().isEmpty) {
      return;
    }
    if (containsContactText(text)) {
      setState(() => _note = ThreadCopy.contactRejected);
      return;
    }
    setState(() => _busy = true);
    try {
      final repo = ref.read(chatRepositoryProvider);
      if (repo == null || _demoPerson) {
        throw const ChatFailure(
          'Sign in to send a message. It is saved for them to read later.',
        );
      }
      // The thread may not have opened yet (a slow network on the first try).
      // Opening it again here means a signed-in sender can always send.
      final id =
          _conversationId ??
          await repo.openDirect(
            otherUserId: widget.otherUserId,
            listingId: widget.listingId,
          );
      if (_conversationId == null) {
        _remember(conversationId: id);
        _conversationId = id;
        _bindRemote(repo, id);
      }
      await repo.send(id, text);
      final messages = await repo.loadMessages(id);
      if (mounted) {
        setState(() => _messages = messages);
      }
      if (!mounted) {
        return;
      }
      _body.clear();
      setState(() {
        _busy = false;
        if (_note == ThreadCopy.contactRejected) {
          _note = null;
        }
      });
      _jumpToEnd();
    } on ChatFailure catch (error) {
      if (!mounted) {
        return;
      }
      setState(() {
        _busy = false;
        _note = error.message;
      });
    }
  }

  void _jumpToEnd() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !_scroll.hasClients) {
        return;
      }
      _scroll.jumpTo(_scroll.position.maxScrollExtent);
    });
  }

  void _openProfile() {
    final router = GoRouter.maybeOf(context);
    if (router == null) {
      return;
    }
    final profile = widget.profilePath?.trim() ?? '';
    if (profile.startsWith('/')) {
      router.push(profile);
      return;
    }
    final listing = widget.listingId?.trim() ?? '';
    if (listing.isNotEmpty) {
      router.push(RoutePaths.listing(listing));
      return;
    }
    final user = widget.otherUserId.trim();
    if (user.isNotEmpty && !isUuid(user)) {
      router.push(RoutePaths.roommatePerson(user));
    }
  }

  /// Opens the match with this tenant, offers the default visit times and
  /// shows them in the match chat, where the tenant accepts or proposes.
  Future<void> _offerVisitTimes() async {
    if (_busy) {
      return;
    }
    setState(() => _busy = true);
    try {
      final match = await ref.read(visitMatchOpenerProvider)(
        widget.otherUserId,
      );
      final matchId = match.matchId;
      if (matchId == null) {
        if (mounted) {
          setState(() => _note = match.message);
        }
        return;
      }
      await ref
          .read(threadGatewayProvider)
          .requestVisit(matchId, defaultVisitSlots(DateTime.now()));
      if (!mounted) {
        return;
      }
      unawaited(
        context.push(
          RoutePaths.chat(
            matchId,
            name: widget.otherName,
            title: widget.listingTitle,
            otherUserId: widget.otherUserId,
            avatar: widget.avatarUrl,
          ),
        ),
      );
    } on Object catch (error) {
      if (mounted) {
        setState(() => _note = visitOfferError(error));
      }
    } finally {
      if (mounted) {
        setState(() => _busy = false);
      }
    }
  }

  /// The match with the owner of a home you showed interest in. Set only
  /// when you matched with that owner, which is when a visit can be asked.
  String? get _visitMatchId {
    final graph = ref.watch(socialGraphProvider).asData?.value;
    if (graph == null || _demoPerson || widget.offerVisits) {
      return null;
    }
    final home = graph.homeBetween(widget.otherUserId);
    if (home == null || home.hostUserId != widget.otherUserId) {
      return null;
    }
    return graph.activeMatchIds[widget.otherUserId];
  }

  Future<void> _askForVisit(String matchId) async {
    if (_busy) {
      return;
    }
    setState(() => _busy = true);
    try {
      await requestVisitFromMatch(
        context,
        ref,
        matchId: matchId,
        name: widget.otherName,
        title: widget.listingTitle,
        otherUserId: widget.otherUserId,
        avatar: widget.avatarUrl,
      );
    } finally {
      if (mounted) {
        setState(() => _busy = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final visitMatchId = _visitMatchId;
    final name = containsContactText(widget.otherName)
        ? 'Chat'
        : widget.otherName;
    final title = widget.listingTitle;
    final safeTitle = title != null && !containsContactText(title)
        ? title
        : null;
    return MinTouchScope(
      child: Scaffold(
        key: const Key('direct-chat-screen'),
        backgroundColor: Colors.white,
        bottomNavigationBar: _loading
            ? null
            : Padding(
                padding: EdgeInsets.only(
                  bottom: MediaQuery.viewInsetsOf(context).bottom,
                ),
                child: HzComposer(
                  controller: _body,
                  hint: 'Message ${name.split(' ').first}',
                  onSend: _busy || _demoPerson
                      ? null
                      : () => unawaited(_send()),
                ),
              ),
        body: Column(
          children: [
            HzChatHeader(
              name: name,
              avatar: widget.avatarUrl,
              line: safeTitle ?? '',
              profileKey: const Key('direct-chat-profile'),
              onBack: () => HomiziBackButton.leave(context),
              onProfile: _openProfile,
              actions: [
                ChatFitBadge(
                  otherUserId: widget.otherUserId,
                  listingId: widget.listingId,
                  badgeKey: const Key('chat-match-badge'),
                ),
                if (widget.otherUserId.isNotEmpty)
                  IconButton(
                    key: const Key('report-match'),
                    tooltip: homiziText(context, 'Report or block'),
                    onPressed: () => context.push(
                      RoutePaths.reportLocation(
                        targetType: 'user',
                        targetId: widget.otherUserId,
                        blockedUserId: widget.otherUserId,
                      ),
                    ),
                    icon: const Icon(Icons.more_horiz_rounded, color: Hz.ink),
                  ),
              ],
            ),
            Expanded(
              child: _loading
                  ? const ChatSkeleton()
                  : HomiziReveal(
                      child: Column(
                        children: [
                          if ((widget.listingId ?? '').trim().isNotEmpty &&
                              safeTitle != null &&
                              !widget.suggestGreeting)
                            Padding(
                              padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
                              child: HzListingStrip(
                                title: safeTitle,
                                line: (widget.place ?? '').trim(),
                                onTap: () => context.push(
                                  RoutePaths.listing(widget.listingId!.trim()),
                                ),
                              ),
                            ),
                          Padding(
                            padding: const EdgeInsets.fromLTRB(16, 10, 16, 0),
                            child: Text(
                              homiziText(
                                context,
                                'Messages stay on HOMIZI. A phone number, an email, or a WhatsApp link is not sent.',
                              ),
                              textAlign: TextAlign.center,
                              style: const TextStyle(
                                fontSize: 12,
                                color: Hz.muted,
                              ),
                            ),
                          ),
                          if (_note == ThreadCopy.contactRejected)
                            Padding(
                              padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
                              child: _ContactWarning(
                                message: homiziText(context, _note!),
                              ),
                            )
                          else if (_note != null)
                            Padding(
                              padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
                              child: LiveNotice(
                                key: const Key('chat-note'),
                                message: homiziText(context, _note!),
                              ),
                            ),
                          if (_conversationId == null && !_demoPerson)
                            Padding(
                              padding: const EdgeInsets.fromLTRB(16, 4, 16, 0),
                              child: Align(
                                alignment: Alignment.centerLeft,
                                child: TextButton.icon(
                                  key: const Key('chat-retry'),
                                  onPressed: () => unawaited(_open()),
                                  icon: const Icon(Icons.refresh),
                                  label: Text(homiziText(context, 'Try again')),
                                ),
                              ),
                            ),
                          Expanded(
                            child: _messages.isEmpty
                                ? _NoMessagesYet(
                                    key: const Key('direct-chat-empty'),
                                    otherName: name,
                                  )
                                : ListView(
                                    key: const Key('chat-log'),
                                    controller: _scroll,
                                    padding: const EdgeInsets.fromLTRB(
                                      16,
                                      12,
                                      16,
                                      12,
                                    ),
                                    children: _bubbles(context),
                                  ),
                          ),
                          if (widget.offerVisits &&
                              !_demoPerson &&
                              (widget.listingId ?? '').trim().isNotEmpty)
                            Padding(
                              padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
                              child: Align(
                                alignment: Alignment.centerLeft,
                                child: OutlinedButton.icon(
                                  key: const Key('offer-visit-times'),
                                  onPressed: _busy
                                      ? null
                                      : () => unawaited(_offerVisitTimes()),
                                  icon: const Icon(
                                    Icons.event_available_outlined,
                                  ),
                                  label: Text(
                                    homiziText(context, 'Offer visit times'),
                                  ),
                                ),
                              ),
                            ),
                          if (visitMatchId != null)
                            Padding(
                              padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
                              child: Align(
                                alignment: Alignment.centerLeft,
                                child: OutlinedButton.icon(
                                  key: const Key('request-visit-direct'),
                                  onPressed: _busy
                                      ? null
                                      : () => unawaited(
                                          _askForVisit(visitMatchId),
                                        ),
                                  icon: const Icon(
                                    Icons.event_available_outlined,
                                  ),
                                  label: Text(
                                    homiziText(context, 'Request a visit'),
                                  ),
                                ),
                              ),
                            ),
                          if (widget.suggestGreeting &&
                              (widget.listingId ?? '').trim().isNotEmpty)
                            Padding(
                              padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
                              child: HzListingStrip(
                                stripKey: const Key('host-listing-card'),
                                title:
                                    (widget.listingTitle ?? '').trim().isEmpty
                                    ? 'Your property'
                                    : widget.listingTitle!.trim(),
                                line: (widget.place ?? '').trim(),
                                onTap: () => context.push(
                                  RoutePaths.listing(widget.listingId!.trim()),
                                ),
                              ),
                            ),
                        ],
                      ),
                    ),
            ),
          ],
        ),
      ),
    );
  }

  List<Widget> _bubbles(BuildContext context) {
    final laterFromOther = <DateTime>[
      for (final message in _messages)
        if (!message.mine) message.createdAt,
    ];
    final now = DateTime.now();
    final children = <Widget>[];
    String? day;
    for (final message in _messages) {
      final label = formatChatDay(message.createdAt, now);
      if (label != day) {
        day = label;
        children.add(HzDayLabel(label));
      }
      final read = chatMessageWasRead(
        createdAt: message.createdAt,
        mine: message.mine,
        laterFromOther: laterFromOther,
        readAt: message.readAt,
      );
      children.add(
        HzChatBubble(
          text: homiziText(context, message.body),
          mine: message.mine,
          time: formatChatClock(message.createdAt),
          read: read,
          textKey: Key('chat-message-${message.id}'),
          tickKey: message.mine ? Key('chat-tick-${message.id}') : null,
        ),
      );
    }
    return children;
  }
}

class _ContactWarning extends StatelessWidget {
  const _ContactWarning({required this.message});

  final String message;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      liveRegion: true,
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: HomiziColors.white,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: HomiziColors.accent, width: 1.5),
        ),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Icon(
                Icons.info_outline,
                color: HomiziColors.accent,
                size: 20,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  message,
                  key: const Key('chat-contact-warning'),
                  style: const TextStyle(color: HomiziColors.brandDeepOrange),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Empty thread. Text and an icon only, no photo.
class _NoMessagesYet extends StatelessWidget {
  const _NoMessagesYet({required this.otherName, super.key});

  final String otherName;

  @override
  Widget build(BuildContext context) {
    // Scrolls instead of overflowing when the bar and the keyboard leave
    // little room, and stays centred when there is room.
    return LayoutBuilder(
      builder: (context, constraints) => SingleChildScrollView(
        child: ConstrainedBox(
          constraints: BoxConstraints(minHeight: constraints.maxHeight),
          child: Center(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: 64,
                    height: 64,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: HomiziColors.logoOrange.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: const Icon(
                      RealLifeIcons.chat,
                      color: HomiziColors.logoOrange,
                      size: 30,
                    ),
                  ),
                  const SizedBox(height: 14),
                  Text(
                    homiziText(context, 'No messages yet'),
                    style: const TextStyle(
                      color: HomiziColors.ink,
                      fontWeight: FontWeight.w800,
                      fontSize: 18,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    homiziText(
                      context,
                      'Say hello without a phone number or an email address. $otherName reads it whenever they open HOMIZI.',
                    ),
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      color: HomiziColors.inkSoft,
                      height: 1.35,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
