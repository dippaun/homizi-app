import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:homizi/core/config/app_config_provider.dart';
import 'package:homizi/core/ids/uuid_id.dart';
import 'package:homizi/core/l10n/translate.dart';
import 'package:homizi/core/routing/route_paths.dart';
import 'package:homizi/core/supabase/supabase_ready.dart';
import 'package:homizi/core/theme/homizi_colors.dart';
import 'package:homizi/core/widgets/homizi_back.dart';
import 'package:homizi/core/widgets/listing_widgets.dart';
import 'package:homizi/core/widgets/state_views.dart';
import 'package:homizi/features/analytics/analytics_providers.dart';
import 'package:homizi/features/chat/chat_repository.dart';
import 'package:homizi/features/chat/domain/chat_format.dart';
import 'package:homizi/features/chat/domain/chat_rules.dart';
import 'package:homizi/features/chat/domain/thread_state.dart';
import 'package:homizi/features/chat/open_profile_chat.dart';
import 'package:homizi/features/chat/thread_gateway.dart';
import 'package:homizi/features/chat/thread_providers.dart';
import 'package:homizi/features/demo/demo_success.dart';
import 'package:homizi/features/fit/match_badge.dart';
import 'package:homizi/features/owner/owner_providers.dart';
import 'package:homizi/features/shell/min_touch.dart';
import 'package:homizi/features/trust/trust_badge_row.dart';
import 'package:homizi/features/trust/user_badges.dart';
import 'package:homizi/ui/kit/kit.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class ChatScreen extends ConsumerStatefulWidget {
  const ChatScreen({
    required this.matchId,
    this.otherName = 'Match',
    this.listingTitle,
    this.otherUserId,
    this.avatarUrl,
    this.trust,
    super.key,
  });

  final String matchId;
  final String otherName;
  final String? listingTitle;
  final String? otherUserId;
  final String? avatarUrl;
  final UserBadges? trust;

  @override
  ConsumerState<ChatScreen> createState() => _ChatScreenState();
}

class _ChatScreenState extends ConsumerState<ChatScreen> {
  final _body = TextEditingController();
  final _scroll = ScrollController();
  var _loading = true;
  var _busy = false;
  String? _note;
  ThreadSnapshot _thread = ThreadSnapshot.empty;
  UserBadges _trust = const UserBadges();
  late String _otherName = widget.otherName;
  late String? _listingTitle = widget.listingTitle;
  late String? _otherUserId = widget.otherUserId;
  late String? _avatarUrl = widget.avatarUrl;
  StreamSubscription<ChatMessage>? _live;
  RealtimeChannel? _typingChannel;
  Timer? _typingIdle;
  var _otherTyping = false;

  @override
  void initState() {
    super.initState();
    _trust = widget.trust ?? const UserBadges();
    unawaited(_load());
    _bindTyping();
    if (widget.trust == null) {
      unawaited(_loadTrust());
    }
  }

  @override
  void dispose() {
    unawaited(_live?.cancel());
    _typingIdle?.cancel();
    final channel = _typingChannel;
    if (channel != null) {
      unawaited(Supabase.instance.client.removeChannel(channel));
    }
    _body.dispose();
    _scroll.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    try {
      final thread = await ref.read(threadGatewayProvider).load(widget.matchId);
      if (!mounted) {
        return;
      }
      setState(() {
        _thread = thread;
        _loading = false;
        _note = thread.note;
      });
      _bindLive();
      unawaited(_fillFromInbox());
      unawaited(_acknowledge());
      _jumpToEnd();
      unawaited(
        ref
            .read(analyticsGatewayProvider)
            .log('match_opened', properties: {'match_id': widget.matchId}),
      );
    } on ThreadFailure catch (error) {
      if (!mounted) {
        return;
      }
      setState(() {
        _loading = false;
        _note = error.message;
      });
    }
  }

  /// A chat opened from a notification carries only the match id. Take the
  /// other person's name, listing and photo from the inbox row for that match.
  Future<void> _fillFromInbox() async {
    final needsName = _otherName == 'Match' || _otherName.trim().isEmpty;
    if (!needsName && _listingTitle != null && _otherUserId != null) {
      return;
    }
    try {
      final repo = ref.read(chatRepositoryProvider);
      final rows = repo != null
          ? await repo.listConversations()
          : await ref.read(threadGatewayProvider).listConversations();
      for (final row in rows) {
        if (row.matchId != widget.matchId) {
          continue;
        }
        if (!mounted) {
          return;
        }
        setState(() {
          if (needsName && row.name.trim().isNotEmpty) {
            _otherName = row.name;
          }
          _listingTitle ??= row.listingTitle;
          _otherUserId ??= row.otherUserId;
          _avatarUrl ??= row.avatarUrl;
        });
        if (widget.trust == null && widget.otherUserId == null) {
          unawaited(_loadTrust());
        }
        return;
      }
    } catch (_) {
      // The header keeps its generic name when the inbox cannot be read.
    }
  }

  Future<void> _send() async {
    final text = _body.text;
    if (containsContactText(text)) {
      setState(() => _note = ThreadCopy.contactRejected);
      return;
    }
    if (text.trim().isEmpty) {
      return;
    }
    // Show the message straight away, the way a chat app does. The server
    // copy replaces it when the send returns; a failed send takes it out and
    // puts the words back in the box.
    final pending = ChatMessage(
      id: 'pending-${DateTime.now().microsecondsSinceEpoch}',
      senderId: '',
      body: displayMessageBody(text),
      createdAt: DateTime.now(),
      mine: true,
    );
    setState(() {
      _thread = _thread.withMessage(pending);
      _note = null;
    });
    _body.clear();
    _jumpToEnd();
    try {
      final thread = await ref
          .read(threadGatewayProvider)
          .send(widget.matchId, text);
      if (!mounted) {
        return;
      }
      setState(() {
        _thread = thread;
        _note = thread.note;
      });
      unawaited(_acknowledge());
      _jumpToEnd();
      _bindLive();
      unawaited(
        ref
            .read(analyticsGatewayProvider)
            .log('message_sent', properties: {'match_id': widget.matchId}),
      );
    } on ThreadFailure catch (error) {
      if (!mounted) {
        return;
      }
      setState(() {
        _thread = ThreadSnapshot(
          conversationId: _thread.conversationId,
          messages: [
            for (final message in _thread.messages)
              if (message.id != pending.id) message,
          ],
          visits: _thread.visits,
          note: _thread.note,
        );
        _note = error.message;
      });
      if (_body.text.isEmpty) {
        _body.text = text;
      }
    }
  }

  Future<void> _requestVisit() async {
    final ok = await _run(
      () => ref
          .read(threadGatewayProvider)
          .requestVisit(widget.matchId, defaultVisitSlots(DateTime.now())),
    );
    if (ok) {
      _visitDone(
        title: 'Visit requested',
        detail: 'The times are in the chat. The street address stays hidden.',
      );
    }
  }

  Future<void> _respond(String visitId, String status) async {
    final ok = await _run(
      () => ref.read(threadGatewayProvider).respondVisit(visitId, status),
    );
    if (ok && status == 'accepted') {
      _visitDone(
        title: 'Visit booked',
        detail: 'A time is saved. The street address stays hidden.',
      );
    }
  }

  /// The confirmation page, only after the server saved the visit. A failed
  /// call shows its error in the chat instead.
  void _visitDone({required String title, required String detail}) {
    if (!mounted) {
      return;
    }
    openDemoSuccess(context, title: title, detail: detail);
  }

  Future<void> _propose(String visitId) async {
    await _run(
      () => ref
          .read(threadGatewayProvider)
          .proposeVisitTime(visitId, defaultVisitSlots(DateTime.now())),
    );
  }

  /// True when [action] succeeded.
  Future<bool> _run(Future<ThreadSnapshot> Function() action) async {
    setState(() => _busy = true);
    try {
      final thread = await action();
      if (!mounted) {
        return false;
      }
      setState(() {
        _thread = thread;
        _note = thread.note;
        _busy = false;
      });
      _bindLive();
      return true;
    } on ThreadFailure catch (error) {
      if (!mounted) {
        return false;
      }
      setState(() {
        _note = error.message;
        _busy = false;
      });
      return false;
    }
  }

  void _bindLive() {
    unawaited(_live?.cancel());
    _live = ref
        .read(threadGatewayProvider)
        .watchMessages(widget.matchId)
        .listen(_onLiveMessage, onError: _onLiveError);
  }

  void _onLiveMessage(ChatMessage incoming) {
    if (!mounted) {
      return;
    }
    final safe = ChatMessage(
      id: incoming.id,
      senderId: incoming.senderId,
      body: displayMessageBody(incoming.body),
      createdAt: incoming.createdAt,
      mine: incoming.mine,
    );
    setState(() {
      _thread = _thread.withMessage(safe);
    });
    if (!safe.mine) {
      unawaited(_acknowledge());
    }
    _jumpToEnd();
  }

  Future<void> _acknowledge() async {
    try {
      await ref.read(threadGatewayProvider).markRead(widget.matchId);
    } on Object {
      // The thread still shows. Unread clears on the next successful open.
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

  Future<void> _loadTrust() async {
    final id = _otherUserId;
    if (id == null || id.isEmpty) {
      return;
    }
    try {
      final badges = await ref.read(ownerGatewayProvider).badgesFor(id);
      if (!mounted) {
        return;
      }
      setState(() => _trust = badges);
    } catch (_) {
      // Badges stay unverified when the server cannot be read.
    }
  }

  void _onLiveError(Object error) {
    if (!mounted) {
      return;
    }
    final message = error is ThreadFailure
        ? error.message
        : threadErrorMessage(null);
    setState(() => _note = message);
  }

  @override
  Widget build(BuildContext context) {
    final connected = ref.watch(appConfigProvider).connectsToSupabase;
    final name = containsContactText(_otherName) ? 'Match' : _otherName;
    final title = _listingTitle;
    final safeTitle = title != null && !containsContactText(title)
        ? title
        : null;
    return FadeUp(
      child: MinTouchScope(
        child: HandoffScaffold(
          bar: HandoffBar(
            title: homiziText(context, name),
            leading: const HomiziBackButton(),
            trailing: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (_otherUserId != null && isUuid(_otherUserId!))
                  FlatmateFitBadge(
                    userId: _otherUserId!,
                    badgeKey: const Key('chat-match-badge'),
                  ),
                InkWell(
                  key: const Key('chat-open-profile'),
                  onTap: () =>
                      openChatProfile(context, otherUserId: _otherUserId),
                  customBorder: const CircleBorder(),
                  child: HostAvatar(
                    name: name,
                    photoRef: _avatarUrl,
                    radius: 18,
                  ),
                ),
                if (_otherUserId != null && _otherUserId!.isNotEmpty)
                  IconButton(
                    key: const Key('report-match'),
                    tooltip: homiziText(context, 'Report'),
                    onPressed: () => context.push(
                      RoutePaths.reportLocation(
                        targetType: 'user',
                        targetId: _otherUserId!,
                        blockedUserId: _otherUserId,
                      ),
                    ),
                    icon: const Icon(
                      Icons.flag_outlined,
                      color: HomiziColors.error,
                    ),
                  ),
              ],
            ),
          ),
          bottom: _loading
              ? null
              : HandoffBottomBar(
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Expanded(
                        child: TextField(
                          key: const Key('chat-body'),
                          controller: _body,
                          onChanged: (_) => _signalTyping(),
                          keyboardType: TextInputType.text,
                          style: handoffBody,
                          decoration: InputDecoration(
                            hintText: homiziText(context, 'Write a message…'),
                            hintStyle: handoffLabel.copyWith(fontSize: 15),
                            filled: true,
                            fillColor: HomiziColors.soft,
                            contentPadding: const EdgeInsets.symmetric(
                              horizontal: 16,
                              vertical: 12,
                            ),
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(24),
                              borderSide: const BorderSide(
                                color: HomiziColors.line,
                              ),
                            ),
                            enabledBorder: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(24),
                              borderSide: const BorderSide(
                                color: HomiziColors.line,
                              ),
                            ),
                            focusedBorder: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(24),
                              borderSide: const BorderSide(
                                color: HomiziColors.accent,
                                width: 1.5,
                              ),
                            ),
                          ),
                          minLines: 1,
                          maxLines: 4,
                        ),
                      ),
                      const SizedBox(width: 8),
                      FilledButton(
                        key: const Key('chat-send'),
                        style: FilledButton.styleFrom(
                          backgroundColor: HomiziColors.accent,
                          foregroundColor: HomiziColors.onPrimary,
                          disabledBackgroundColor: HomiziColors.accentDisabled,
                          disabledForegroundColor: HomiziColors.ink,
                          minimumSize: const Size(48, 48),
                          shape: const CircleBorder(),
                          padding: EdgeInsets.zero,
                        ),
                        onPressed: _busy ? null : () => unawaited(_send()),
                        child: const Icon(Icons.send, size: 20),
                      ),
                    ],
                  ),
                ),
          body: _loading
              ? const LoadingState(message: 'Opening the conversation…')
              : Column(
                  children: [
                    if (safeTitle != null)
                      Material(
                        color: HomiziColors.white,
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 10,
                          ),
                          child: Row(
                            children: [
                              const IconTile(
                                icon: Icons.home_outlined,
                                meaning: IconTileMeaning.home,
                                label: 'Listing',
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Text(
                                  homiziText(context, safeTitle),
                                  style: handoffBody.copyWith(
                                    fontSize: 14,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ),
                              if (_trust.anyIdentity)
                                HandoffPill(
                                  label: homiziText(context, 'Verified'),
                                  icon: Icons.verified_user_outlined,
                                  tone: HandoffTone.success,
                                ),
                            ],
                          ),
                        ),
                      ),
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
                      child: IdentityBadgeRow(badges: _trust),
                    ),
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
                      child: HandoffBanner(
                        text: homiziText(
                          context,
                          connected
                              ? 'Messages stay on the match and arrive as they are sent. Phone numbers and email addresses are refused. A visit time is not a street address.'
                              : 'This chat stays on the device until you sign in. You can send, and the other person replies here. Phone numbers and email addresses are still refused.',
                        ),
                        tone: HandoffTone.roommate,
                        icon: Icons.lock_outline,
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
                    Expanded(
                      child: ListView(
                        key: const Key('chat-log'),
                        controller: _scroll,
                        padding: const EdgeInsets.all(14),
                        children: [
                          _VisitPanel(
                            visits: _thread.visits,
                            counterpart: name,
                            busy: _busy,
                            onRequest: _requestVisit,
                            onRespond: _respond,
                            onPropose: _propose,
                          ),
                          const SizedBox(height: 10),
                          if (_thread.messages.isEmpty)
                            Text(
                              homiziText(
                                context,
                                'No messages yet. Say hello without a phone number or an email address.',
                              ),
                              style: handoffLabel,
                            )
                          else
                            ..._bubbles(context),
                        ],
                      ),
                    ),
                  ],
                ),
        ),
      ),
    );
  }

  List<Widget> _bubbles(BuildContext context) {
    final messages = _thread.messages;
    final laterFromOther = <DateTime>[
      for (final message in messages)
        if (!message.mine) message.createdAt,
    ];
    final now = DateTime.now();
    final children = <Widget>[];
    String? day;
    for (final message in messages) {
      final label = formatChatDay(message.createdAt, now);
      if (label != day) {
        day = label;
        children.add(
          Padding(
            key: Key('chat-date-$label'),
            padding: const EdgeInsets.only(bottom: 12),
            child: Center(
              child: Text(
                homiziText(context, label),
                style: Theme.of(
                  context,
                ).textTheme.labelMedium?.copyWith(color: HomiziColors.muted),
              ),
            ),
          ),
        );
      }
      final read = chatMessageWasRead(
        createdAt: message.createdAt,
        mine: message.mine,
        laterFromOther: laterFromOther,
        readAt: message.readAt,
      );
      children.add(
        Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: Column(
            crossAxisAlignment: message.mine
                ? CrossAxisAlignment.end
                : CrossAxisAlignment.start,
            children: [
              HandoffBubble(
                key: Key('chat-message-${message.id}'),
                text: homiziText(context, message.body),
                mine: message.mine,
              ),
              const SizedBox(height: 2),
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    formatChatClock(message.createdAt),
                    style: handoffLabel.copyWith(fontSize: 11),
                  ),
                  if (message.mine) ...[
                    const SizedBox(width: 4),
                    Icon(
                      read ? Icons.done_all : Icons.done,
                      key: Key('chat-tick-${message.id}'),
                      size: 14,
                      color: read ? HomiziColors.accent : HomiziColors.muted,
                    ),
                  ],
                ],
              ),
            ],
          ),
        ),
      );
    }
    if (_otherTyping) {
      children.add(
        const Align(
          alignment: Alignment.centerLeft,
          child: HandoffTypingDots(),
        ),
      );
    }
    return children;
  }

  void _bindTyping() {
    final client = supabaseClientOrNull();
    final me = client?.auth.currentUser?.id;
    if (client == null || me == null || _typingChannel != null) {
      return;
    }
    final channel = client.channel('chat-typing:${widget.matchId}');
    channel
        .onBroadcast(
          event: 'typing',
          callback: (payload) {
            final nested = payload['payload'];
            final data = nested is Map ? nested : payload;
            final from = data['from']?.toString();
            if (!mounted || from == null || from == me) {
              return;
            }
            setState(() => _otherTyping = data['typing'] == true);
          },
        )
        .subscribe();
    _typingChannel = channel;
  }

  void _signalTyping() {
    final channel = _typingChannel;
    if (channel == null) {
      return;
    }
    final me = supabaseClientOrNull()?.auth.currentUser?.id;
    if (me == null) {
      return;
    }
    unawaited(
      channel.sendBroadcastMessage(
        event: 'typing',
        payload: {'from': me, 'typing': _body.text.trim().isNotEmpty},
      ),
    );
    _typingIdle?.cancel();
    _typingIdle = Timer(const Duration(milliseconds: 1500), () {
      if (!mounted || _typingChannel == null || me.isEmpty) {
        return;
      }
      unawaited(
        channel.sendBroadcastMessage(
          event: 'typing',
          payload: {'from': me, 'typing': false},
        ),
      );
    });
  }
}

class _ContactWarning extends StatelessWidget {
  const _ContactWarning({required this.message});

  final String message;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      liveRegion: true,
      container: true,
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

class _VisitPanel extends StatelessWidget {
  const _VisitPanel({
    required this.visits,
    required this.counterpart,
    required this.busy,
    required this.onRequest,
    required this.onRespond,
    required this.onPropose,
  });

  final List<VisitRequest> visits;
  final String counterpart;
  final bool busy;
  final Future<void> Function() onRequest;
  final Future<void> Function(String visitId, String status) onRespond;
  final Future<void> Function(String visitId) onPropose;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (visits.isNotEmpty)
          HandoffSection(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const Icon(
                      Icons.calendar_month_outlined,
                      color: HomiziColors.accent,
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            homiziText(
                              context,
                              visits.any((visit) => !visit.mine)
                                  ? '$counterpart offered visit times'
                                  : 'Visit times',
                            ),
                            style: handoffBody.copyWith(
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          Text(
                            homiziText(
                              context,
                              'Propose a time. The street address is not part of this request.',
                            ),
                            style: handoffLabel,
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                for (final visit in visits) ...[
                  Text(
                    homiziText(context, _statusLabel(visit.status)),
                    key: Key('visit-status-${visit.id}'),
                    style: handoffBody.copyWith(fontWeight: FontWeight.w700),
                  ),
                  for (final slot in visit.slots)
                    Padding(
                      padding: const EdgeInsets.only(top: 6),
                      child: Text(
                        homiziText(context, formatVisitSlot(slot)),
                        style: handoffBody,
                      ),
                    ),
                  if (visit.addressLine != null) ...[
                    const SizedBox(height: 6),
                    Text(
                      homiziText(
                        context,
                        'Street address, shown only after this visit was accepted.',
                      ),
                      style: handoffLabel,
                    ),
                    Text(
                      visit.addressLine!,
                      key: Key('visit-address-${visit.id}'),
                      style: handoffBody,
                    ),
                  ],
                  if (visit.status == 'requested' && visit.mine)
                    TextButton(
                      key: Key('cancel-visit-${visit.id}'),
                      onPressed: busy
                          ? null
                          : () => unawaited(onRespond(visit.id, 'cancelled')),
                      child: Text(homiziText(context, 'Cancel request')),
                    ),
                  if (visit.status == 'requested' && !visit.mine)
                    Wrap(
                      spacing: 8,
                      children: [
                        FilledButton(
                          key: Key('accept-visit-${visit.id}'),
                          onPressed: busy
                              ? null
                              : () =>
                                    unawaited(onRespond(visit.id, 'accepted')),
                          child: Text(homiziText(context, 'Accept')),
                        ),
                        OutlinedButton(
                          key: Key('decline-visit-${visit.id}'),
                          onPressed: busy
                              ? null
                              : () =>
                                    unawaited(onRespond(visit.id, 'declined')),
                          child: Text(homiziText(context, 'Decline')),
                        ),
                        OutlinedButton(
                          key: Key('propose-visit-${visit.id}'),
                          onPressed: busy
                              ? null
                              : () => unawaited(onPropose(visit.id)),
                          child: Text(
                            homiziText(context, 'Propose another time'),
                          ),
                        ),
                      ],
                    ),
                  if (visit.status == 'rescheduled' && visit.mine)
                    Wrap(
                      spacing: 8,
                      children: [
                        FilledButton(
                          key: Key('accept-visit-${visit.id}'),
                          onPressed: busy
                              ? null
                              : () =>
                                    unawaited(onRespond(visit.id, 'accepted')),
                          child: Text(homiziText(context, 'Accept')),
                        ),
                        OutlinedButton(
                          key: Key('decline-visit-${visit.id}'),
                          onPressed: busy
                              ? null
                              : () =>
                                    unawaited(onRespond(visit.id, 'declined')),
                          child: Text(homiziText(context, 'Decline')),
                        ),
                        TextButton(
                          key: Key('cancel-visit-${visit.id}'),
                          onPressed: busy
                              ? null
                              : () =>
                                    unawaited(onRespond(visit.id, 'cancelled')),
                          child: Text(homiziText(context, 'Cancel request')),
                        ),
                      ],
                    ),
                  if (visit.status == 'accepted')
                    TextButton(
                      key: Key('complete-visit-${visit.id}'),
                      onPressed: busy
                          ? null
                          : () => unawaited(onRespond(visit.id, 'completed')),
                      child: Text(homiziText(context, 'Mark completed')),
                    ),
                  const SizedBox(height: 8),
                ],
              ],
            ),
          ),
        const SizedBox(height: 8),
        Align(
          alignment: Alignment.centerLeft,
          child: OutlinedButton(
            key: const Key('request-visit'),
            onPressed: busy ? null : () => unawaited(onRequest()),
            child: Text(homiziText(context, 'Request a visit')),
          ),
        ),
      ],
    );
  }
}

String _statusLabel(String status) {
  return switch (status) {
    'accepted' => 'Accepted',
    'declined' => 'Declined',
    'cancelled' => 'Cancelled',
    'rescheduled' => 'Rescheduled',
    'completed' => 'Completed',
    _ => 'Requested',
  };
}
