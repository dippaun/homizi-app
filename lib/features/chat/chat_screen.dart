import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:homizi/core/ids/uuid_id.dart';
import 'package:homizi/core/l10n/translate.dart';
import 'package:homizi/core/routing/route_paths.dart';
import 'package:homizi/core/supabase/supabase_ready.dart';
import 'package:homizi/core/theme/homizi_colors.dart';
import 'package:homizi/core/widgets/homizi_back.dart';
import 'package:homizi/features/analytics/analytics_providers.dart';
import 'package:homizi/features/chat/chat_repository.dart';
import 'package:homizi/features/chat/domain/chat_format.dart';
import 'package:homizi/features/chat/domain/chat_rules.dart';
import 'package:homizi/features/chat/domain/thread_state.dart';
import 'package:homizi/features/chat/open_profile_chat.dart';
import 'package:homizi/features/chat/thread_gateway.dart';
import 'package:homizi/features/chat/thread_providers.dart';
import 'package:homizi/features/demo/demo_success.dart';
import 'package:homizi/features/fit/seeker_host_fit.dart';
import 'package:homizi/features/owner/owner_providers.dart';
import 'package:homizi/features/shell/min_touch.dart';
import 'package:homizi/features/trust/user_badges.dart';
import 'package:homizi/ui/design/hz.dart';
import 'package:homizi/ui/design/hz_chat.dart';
import 'package:homizi/ui/design/hz_social.dart';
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
    final name = containsContactText(_otherName) ? 'Match' : _otherName;
    final title = _listingTitle;
    final safeTitle = title != null && !containsContactText(title)
        ? title
        : null;
    final verified = _trust.anyIdentity;
    return MinTouchScope(
      child: Scaffold(
        backgroundColor: Colors.white,
        bottomNavigationBar: _loading
            ? null
            : Padding(
                padding: EdgeInsets.only(
                  bottom: MediaQuery.viewInsetsOf(context).bottom,
                ),
                child: HzComposer(
                  controller: _body,
                  onChanged: (_) => _signalTyping(),
                  hint: 'Message ${name.split(' ').first}',
                  onSend: _busy ? null : () => unawaited(_send()),
                  // The canvas "+" asks for a visit.
                  onPlus: _busy ? null : () => unawaited(_requestVisit()),
                ),
              ),
        body: Column(
          children: [
            HzChatHeader(
              name: name,
              avatar: _avatarUrl,
              verified: verified,
              line: _otherTyping
                  ? 'typing…'
                  : verified
                  ? 'Verified'
                  : (safeTitle == null ? '' : 'About a home'),
              profileKey: const Key('chat-open-profile'),
              onBack: () => HomiziBackButton.leave(context),
              onProfile: () =>
                  openChatProfile(context, otherUserId: _otherUserId),
              actions: [
                if (_otherUserId != null && isUuid(_otherUserId!))
                  // The same server fit as the inbox row and direct chats.
                  ChatFitBadge(
                    otherUserId: _otherUserId!,
                    badgeKey: const Key('chat-match-badge'),
                  ),
                if (_otherUserId != null && _otherUserId!.isNotEmpty)
                  IconButton(
                    key: const Key('report-match'),
                    tooltip: homiziText(context, 'Report or block'),
                    onPressed: () => context.push(
                      RoutePaths.reportLocation(
                        targetType: 'user',
                        targetId: _otherUserId!,
                        blockedUserId: _otherUserId,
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
                      child: ListView(
                        key: const Key('chat-log'),
                        controller: _scroll,
                        padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
                        children: [
                          if (safeTitle != null) ...[
                            HzListingStrip(
                              title: safeTitle,
                              line: homiziText(context, 'About this home'),
                              onTap: null,
                            ),
                            const SizedBox(height: 10),
                          ],
                          if (_note == ThreadCopy.contactRejected)
                            Padding(
                              padding: const EdgeInsets.only(bottom: 10),
                              child: _ContactWarning(
                                message: homiziText(context, _note!),
                              ),
                            )
                          else if (_note != null)
                            Padding(
                              padding: const EdgeInsets.only(bottom: 10),
                              child: LiveNotice(
                                key: const Key('chat-note'),
                                message: homiziText(context, _note!),
                              ),
                            ),
                          _VisitPanel(
                            visits: _thread.visits,
                            busy: _busy,
                            onRespond: _respond,
                            onPropose: _propose,
                          ),
                          if (_thread.messages.isEmpty)
                            const HzEmptyLine(
                              'No messages yet. Say hello without a phone '
                              'number or an email address.',
                              art: 'scene_chat',
                            )
                          else
                            ..._bubbles(context),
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
        children.add(HzDayLabel(label, key: Key('chat-date-$label')));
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
    required this.busy,
    required this.onRespond,
    required this.onPropose,
  });

  final List<VisitRequest> visits;
  final bool busy;
  final Future<void> Function(String visitId, String status) onRespond;
  final Future<void> Function(String visitId) onPropose;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final visit in visits)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Align(
              alignment: Alignment.centerLeft,
              child: FractionallySizedBox(
                widthFactor: 0.8,
                child: _VisitCard(
                  visit: visit,
                  busy: busy,
                  onRespond: onRespond,
                  onPropose: onPropose,
                ),
              ),
            ),
          ),
      ],
    );
  }
}

/// The canvas visit card: "VISIT *request*", the time, a status pill and
/// the door picture.
class _VisitCard extends StatelessWidget {
  const _VisitCard({
    required this.visit,
    required this.busy,
    required this.onRespond,
    required this.onPropose,
  });

  final VisitRequest visit;
  final bool busy;
  final Future<void> Function(String visitId, String status) onRespond;
  final Future<void> Function(String visitId) onPropose;

  @override
  Widget build(BuildContext context) {
    final accepted = visit.status == 'accepted' || visit.status == 'completed';
    Widget small(
      String key,
      String label,
      VoidCallback onTap, {
      bool hot = false,
    }) {
      return TextButton(
        key: Key(key),
        style: TextButton.styleFrom(
          foregroundColor: hot ? Hz.accent : Hz.ink,
          padding: const EdgeInsets.symmetric(horizontal: 10),
          minimumSize: const Size(0, 36),
          textStyle: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700),
        ),
        onPressed: busy ? null : onTap,
        child: Text(homiziText(context, label)),
      );
    }

    return Container(
      padding: const EdgeInsets.fromLTRB(14, 14, 14, 12),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: const Color(0xFFF5DDD0)),
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFFFFF1EB), Colors.white],
          stops: [0, 0.75],
        ),
      ),
      child: Stack(
        children: [
          const Positioned(
            right: -6,
            top: -1,
            child: SizedBox(
              width: 76,
              height: 64,
              child: HzArt('visit_yes', size: 76),
            ),
          ),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text.rich(
                TextSpan(
                  children: [
                    TextSpan(text: '${homiziText(context, 'VISIT')} '),
                    TextSpan(
                      text: homiziText(context, 'request'),
                      style: Hz.serif.copyWith(
                        fontSize: 14,
                        letterSpacing: 0,
                        color: Hz.orange,
                      ),
                    ),
                  ],
                ),
                style: const TextStyle(
                  fontSize: 10.5,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 0.8,
                  color: Color(0xFFB3330F),
                ),
              ),
              const SizedBox(height: 6),
              for (final slot in visit.slots)
                Padding(
                  padding: const EdgeInsets.only(right: 70, bottom: 2),
                  child: Text(
                    homiziText(context, formatVisitSlot(slot)),
                    style: Hz.display.copyWith(fontSize: 17),
                  ),
                ),
              const SizedBox(height: 8),
              Container(
                height: 34,
                padding: const EdgeInsets.symmetric(horizontal: 12),
                decoration: BoxDecoration(
                  color: accepted
                      ? const Color(0xFFE7F5EC)
                      : const Color(0xFFF3EFEA),
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      width: 8,
                      height: 8,
                      decoration: BoxDecoration(
                        color: accepted
                            ? const Color(0xFF1E9E55)
                            : const Color(0xFFB9B1A9),
                        shape: BoxShape.circle,
                      ),
                    ),
                    const SizedBox(width: 6),
                    Text(
                      homiziText(context, _statusLabel(visit.status)),
                      key: Key('visit-status-${visit.id}'),
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                        color: accepted ? const Color(0xFF1E6B3A) : Hz.muted,
                      ),
                    ),
                  ],
                ),
              ),
              if (visit.status == 'requested') ...[
                const SizedBox(height: 6),
                Text(
                  homiziText(
                    context,
                    'The street address is not part of this request.',
                  ),
                  style: const TextStyle(fontSize: 11.5, color: Hz.muted),
                ),
              ],
              if (visit.addressLine != null) ...[
                const SizedBox(height: 6),
                Text(
                  homiziText(
                    context,
                    'Street address, shown only after this visit was accepted.',
                  ),
                  style: const TextStyle(fontSize: 11.5, color: Hz.muted),
                ),
                Text(
                  visit.addressLine!,
                  key: Key('visit-address-${visit.id}'),
                  style: const TextStyle(fontSize: 13.5, color: Hz.ink),
                ),
              ],
              if (visit.status == 'requested' && visit.mine)
                small(
                  'cancel-visit-${visit.id}',
                  'Cancel request',
                  () => unawaited(onRespond(visit.id, 'cancelled')),
                ),
              if ((visit.status == 'requested' && !visit.mine) ||
                  (visit.status == 'rescheduled' && visit.mine))
                Wrap(
                  children: [
                    small(
                      'accept-visit-${visit.id}',
                      'Accept',
                      () => unawaited(onRespond(visit.id, 'accepted')),
                      hot: true,
                    ),
                    small(
                      'decline-visit-${visit.id}',
                      'Decline',
                      () => unawaited(onRespond(visit.id, 'declined')),
                    ),
                    if (!visit.mine)
                      small(
                        'propose-visit-${visit.id}',
                        'Propose another time',
                        () => unawaited(onPropose(visit.id)),
                      )
                    else
                      small(
                        'cancel-visit-${visit.id}',
                        'Cancel request',
                        () => unawaited(onRespond(visit.id, 'cancelled')),
                      ),
                  ],
                ),
              if (visit.status == 'accepted')
                small(
                  'complete-visit-${visit.id}',
                  'Mark completed',
                  () => unawaited(onRespond(visit.id, 'completed')),
                ),
            ],
          ),
        ],
      ),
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
