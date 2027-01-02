import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:homizi/core/widgets/homizi_back.dart';
import 'package:homizi/features/homi_house/homi_house_extras.dart';
import 'package:homizi/features/homi_house/homi_house_models.dart';
import 'package:homizi/features/homi_house/homi_house_repository.dart';
import 'package:homizi/features/session/session_controller.dart';
import 'package:homizi/ui/design/hz.dart';
import 'package:homizi/ui/design/hz_audit_flatmate.dart';
import 'package:homizi/ui/kit/homizi_toast.dart';

/// Canvas "House chat": everyone in the Homi House, newest at the bottom.
/// Empty until someone writes; never sample messages.
class HomiHouseChatScreen extends ConsumerStatefulWidget {
  const HomiHouseChatScreen({required this.houseId, super.key});

  final String houseId;

  @override
  ConsumerState<HomiHouseChatScreen> createState() =>
      _HomiHouseChatScreenState();
}

class _HomiHouseChatScreenState extends ConsumerState<HomiHouseChatScreen> {
  final _text = TextEditingController();
  var _sending = false;

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    final body = _text.text.trim();
    if (body.isEmpty || _sending) {
      return;
    }
    setState(() => _sending = true);
    try {
      await ref
          .read(homiHouseRepositoryProvider)
          .sendMessage(widget.houseId, body);
      _text.clear();
      ref.invalidate(homiHouseChatProvider(widget.houseId));
    } on HomiHouseFailure catch (error) {
      if (mounted) {
        showHomiziToast(context, error.message, kind: HomiziToastKind.error);
      }
    } finally {
      if (mounted) {
        setState(() => _sending = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final me = ref.watch(sessionProvider).userId;
    final house = ref.watch(myHomiHouseProvider).asData?.value;
    final messages =
        ref.watch(homiHouseChatProvider(widget.houseId)).asData?.value ??
        const <HomiHouseMessage>[];
    final people = house == null || house.id != widget.houseId
        ? const <HomiOccupant>[]
        : house.occupants;
    final names = [
      for (final p in people)
        if (p.userId == me) 'You' else p.firstName,
    ];
    return Scaffold(
      key: const Key('homi-chat-screen'),
      backgroundColor: Colors.white,
      body: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 9, 20, 8),
              child: Row(
                children: [
                  HzBackButton(
                    onPressed: () => HomiziBackButton.leave(context),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const FmHeadline(
                          plain: 'House',
                          italic: 'chat',
                          size: 21,
                          maxLines: 1,
                        ),
                        Row(
                          children: [
                            Container(
                              width: 12,
                              height: 12,
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                color: const Color(0xFF22A55B),
                                border: Border.all(
                                  color: const Color(0xFFCDEBD8),
                                  width: 2.5,
                                ),
                              ),
                            ),
                            const SizedBox(width: 5),
                            Expanded(
                              child: Text(
                                [
                                  'Our HOMI house',
                                  if (names.isNotEmpty) names.join(', '),
                                ].join(' · '),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontSize: 12.5,
                                  color: Hz.muted,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  if (people.isNotEmpty)
                    SizedBox(
                      width: 22.0 * (people.take(3).length - 1) + 28,
                      height: 28,
                      child: Stack(
                        children: [
                          for (var i = 0; i < people.take(3).length; i++)
                            Positioned(
                              left: 22.0 * i,
                              child: _Initials(
                                name: people[i].userId == me
                                    ? 'You'
                                    : people[i].name,
                                mine: people[i].userId == me,
                                size: 28,
                              ),
                            ),
                        ],
                      ),
                    ),
                ],
              ),
            ),
            Expanded(
              child: messages.isEmpty
                  ? const Center(
                      child: Padding(
                        padding: EdgeInsets.all(32),
                        child: Text(
                          'Say hi to your flatmates. Only people in this house see it.',
                          key: Key('homi-chat-empty'),
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontSize: 13.5,
                            color: Hz.muted,
                            height: 1.4,
                          ),
                        ),
                      ),
                    )
                  : ListView.builder(
                      key: const Key('homi-chat-list'),
                      reverse: true,
                      padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
                      itemCount: messages.length,
                      itemBuilder: (context, i) {
                        final message = messages[messages.length - 1 - i];
                        return _Bubble(
                          message: message,
                          mine: message.senderId == me,
                        );
                      },
                    ),
            ),
            Container(
              padding: const EdgeInsets.fromLTRB(16, 10, 16, 10),
              decoration: const BoxDecoration(
                border: Border(top: BorderSide(color: Color(0xFFEEE9E4))),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: Container(
                      height: 48,
                      padding: const EdgeInsets.symmetric(horizontal: 18),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(999),
                        border: Border.all(color: Hz.line),
                      ),
                      alignment: Alignment.centerLeft,
                      child: TextField(
                        key: const Key('homi-chat-field'),
                        controller: _text,
                        maxLength: 1000,
                        textInputAction: TextInputAction.send,
                        onSubmitted: (_) => unawaited(_send()),
                        decoration: const InputDecoration(
                          hintText: 'Message the house',
                          counterText: '',
                          isDense: true,
                          border: InputBorder.none,
                          enabledBorder: InputBorder.none,
                          focusedBorder: InputBorder.none,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Semantics(
                    button: true,
                    label: 'Send',
                    child: GestureDetector(
                      key: const Key('homi-chat-send'),
                      onTap: _sending ? null : () => unawaited(_send()),
                      child: Container(
                        width: 48,
                        height: 48,
                        decoration: const BoxDecoration(
                          shape: BoxShape.circle,
                          gradient: LinearGradient(
                            begin: Alignment.topLeft,
                            end: Alignment.bottomRight,
                            colors: [Color(0xFFE04A1A), Color(0xFFA82F0C)],
                          ),
                          boxShadow: [
                            BoxShadow(
                              color: Color(0x47D63E12),
                              blurRadius: 14,
                              offset: Offset(0, 6),
                            ),
                          ],
                        ),
                        child: const Icon(
                          Icons.arrow_forward_rounded,
                          color: Colors.white,
                          size: 22,
                        ),
                      ),
                    ),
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

class _Initials extends StatelessWidget {
  const _Initials({required this.name, required this.mine, this.size = 30});

  final String name;
  final bool mine;
  final double size;

  @override
  Widget build(BuildContext context) {
    final parts = name.trim().split(RegExp(r'\s+'));
    final text = mine
        ? 'You'
        : parts
              .where((p) => p.isNotEmpty)
              .take(2)
              .map((p) => p[0].toUpperCase())
              .join();
    return Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: mine ? const Color(0xFFFFF1EB) : const Color(0xFFE8EEF9),
        border: Border.all(color: Colors.white, width: 2),
      ),
      child: Text(
        text,
        style: Hz.display.copyWith(
          fontSize: size * 0.34,
          color: mine ? const Color(0xFFB3330F) : const Color(0xFF24408E),
        ),
      ),
    );
  }
}

class _Bubble extends StatelessWidget {
  const _Bubble({required this.message, required this.mine});

  final HomiHouseMessage message;
  final bool mine;

  @override
  Widget build(BuildContext context) {
    final time = TimeOfDay.fromDateTime(message.sentAt.toLocal());
    final bubble = Container(
      padding: const EdgeInsets.fromLTRB(14, 10, 14, 8),
      constraints: const BoxConstraints(maxWidth: 270),
      decoration: BoxDecoration(
        color: mine ? const Color(0xFFFF5A1F) : const Color(0xFFF1F2F4),
        borderRadius: BorderRadius.circular(18),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            message.body,
            style: TextStyle(
              fontSize: 15,
              height: 1.4,
              color: mine ? Colors.white : Hz.ink,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            time.format(context),
            style: TextStyle(
              fontSize: 11.5,
              color: mine ? const Color(0xE6FFFFFF) : Hz.muted,
            ),
          ),
        ],
      ),
    );
    if (mine) {
      return Padding(
        padding: const EdgeInsets.only(top: 10),
        child: Align(alignment: Alignment.centerRight, child: bubble),
      );
    }
    return Padding(
      padding: const EdgeInsets.only(top: 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.only(left: 40, bottom: 4),
            child: Text(
              message.name,
              style: const TextStyle(fontSize: 12.5, color: Hz.muted),
            ),
          ),
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              _Initials(name: message.name, mine: false),
              const SizedBox(width: 10),
              Flexible(child: bubble),
            ],
          ),
        ],
      ),
    );
  }
}
