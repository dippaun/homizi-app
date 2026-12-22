import 'package:flutter/material.dart';
import 'package:homizi/core/l10n/translate.dart';
import 'package:homizi/core/widgets/listing_widgets.dart';
import 'package:homizi/ui/design/hz.dart';

/// The canvas chat header: a plain back chevron, the person's face, their
/// name with a verified shield, a small line under it and actions.
class HzChatHeader extends StatelessWidget {
  const HzChatHeader({
    required this.name,
    required this.avatar,
    required this.onBack,
    required this.onProfile,
    this.line = '',
    this.verified = false,
    this.profileKey,
    this.actions = const [],
    super.key,
  });

  final String name;
  final String? avatar;
  final String line;
  final bool verified;
  final VoidCallback onBack;
  final VoidCallback onProfile;
  final Key? profileKey;
  final List<Widget> actions;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: const BoxDecoration(
        color: Colors.white,
        border: Border(bottom: BorderSide(color: Color(0xFFF0EBE6))),
      ),
      child: SafeArea(
        bottom: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(6, 8, 8, 10),
          child: Row(
            children: [
              IconButton(
                tooltip: homiziText(context, 'Back'),
                onPressed: onBack,
                icon: const Icon(Icons.chevron_left_rounded, size: 30),
                color: Hz.ink,
              ),
              Expanded(
                child: InkWell(
                  key: profileKey,
                  borderRadius: BorderRadius.circular(12),
                  onTap: onProfile,
                  child: Row(
                    children: [
                      HostAvatar(name: name, photoRef: avatar, radius: 22),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Row(
                              children: [
                                Flexible(
                                  child: Text(
                                    homiziText(context, name),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                      fontSize: 16,
                                      fontWeight: FontWeight.w800,
                                      color: Hz.ink,
                                    ),
                                  ),
                                ),
                                if (verified) ...[
                                  const SizedBox(width: 5),
                                  const Icon(
                                    Icons.verified_user_outlined,
                                    size: 16,
                                    color: Hz.orange,
                                  ),
                                ],
                              ],
                            ),
                            if (line.isNotEmpty)
                              Text(
                                homiziText(context, line),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontSize: 12,
                                  color: Hz.muted,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              ...actions,
            ],
          ),
        ),
      ),
    );
  }
}

/// The home this chat is about: photo, title, a muted line and a chevron.
class HzListingStrip extends StatelessWidget {
  const HzListingStrip({
    required this.title,
    required this.onTap,
    this.line = '',
    this.photo = '',
    this.trailing,
    this.stripKey,
    super.key,
  });

  final String title;
  final String line;
  final String photo;
  final VoidCallback? onTap;
  final Widget? trailing;
  final Key? stripKey;

  @override
  Widget build(BuildContext context) {
    Widget picture() {
      if (photo.startsWith('http')) {
        return Image.network(
          photo,
          fit: BoxFit.cover,
          errorBuilder: (_, _, _) => const HzArt('glass_2bhk', size: 48),
        );
      }
      if (photo.startsWith('assets/')) {
        return Image.asset(photo, fit: BoxFit.cover);
      }
      return const Center(child: HzArt('glass_2bhk', size: 48));
    }

    return Material(
      key: stripKey,
      color: const Color(0xFFFFFAF7),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: const BorderSide(color: Color(0xFFF6DDD0)),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(8),
          child: Row(
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(10),
                child: SizedBox(
                  width: 48,
                  height: 48,
                  child: ColoredBox(color: Hz.wash, child: picture()),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      homiziText(context, title),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w800,
                        color: Hz.ink,
                      ),
                    ),
                    if (line.isNotEmpty)
                      Text(
                        homiziText(context, line),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontSize: 12.5, color: Hz.muted),
                      ),
                  ],
                ),
              ),
              ?trailing,
              if (onTap != null)
                const Icon(Icons.chevron_right_rounded, color: Hz.ink),
            ],
          ),
        ),
      ),
    );
  }
}

/// A day label between messages ("Today").
class HzDayLabel extends StatelessWidget {
  const HzDayLabel(this.label, {super.key});

  final String label;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10, top: 2),
      child: Center(
        child: Text(
          homiziText(context, label),
          style: const TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w600,
            color: Hz.muted,
          ),
        ),
      ),
    );
  }
}

/// A canvas chat bubble: yours in deep orange, theirs in soft blue, with
/// the time (and your read ticks) inside the bubble.
class HzChatBubble extends StatelessWidget {
  const HzChatBubble({
    required this.text,
    required this.mine,
    required this.time,
    this.read = false,
    this.textKey,
    this.tickKey,
    super.key,
  });

  final String text;
  final bool mine;
  final String time;
  final bool read;
  final Key? textKey;
  final Key? tickKey;

  @override
  Widget build(BuildContext context) {
    final fg = mine ? Colors.white : Hz.ink;
    final soft = mine ? const Color(0xC7FFFFFF) : Hz.muted;
    return Align(
      alignment: mine ? Alignment.centerRight : Alignment.centerLeft,
      child: Container(
        margin: const EdgeInsets.only(bottom: 10),
        padding: const EdgeInsets.fromLTRB(15, 11, 13, 8),
        constraints: const BoxConstraints(maxWidth: 280, minWidth: 90),
        decoration: BoxDecoration(
          color: mine ? Hz.accent : const Color(0xFFE9EEF9),
          border: mine ? null : Border.all(color: const Color(0xFFDCE3F2)),
          borderRadius: BorderRadius.only(
            topLeft: const Radius.circular(20),
            topRight: const Radius.circular(20),
            bottomLeft: Radius.circular(mine ? 20 : 6),
            bottomRight: Radius.circular(mine ? 6 : 20),
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            Align(
              alignment: Alignment.centerLeft,
              child: Text(
                text,
                key: textKey,
                style: TextStyle(color: fg, fontSize: 15, height: 1.4),
              ),
            ),
            const SizedBox(height: 4),
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(time, style: TextStyle(color: soft, fontSize: 11)),
                if (mine) ...[
                  const SizedBox(width: 4),
                  Icon(
                    read ? Icons.done_all : Icons.done,
                    key: tickKey,
                    size: 14,
                    color: read ? Colors.white : soft,
                  ),
                ],
              ],
            ),
          ],
        ),
      ),
    );
  }
}

/// The canvas composer: a round plus, a soft pill field and the orange
/// send button.
class HzComposer extends StatelessWidget {
  const HzComposer({
    required this.controller,
    required this.onSend,
    required this.hint,
    this.onChanged,
    this.onPlus,
    super.key,
  });

  final TextEditingController controller;
  final VoidCallback? onSend;
  final String hint;
  final ValueChanged<String>? onChanged;
  final VoidCallback? onPlus;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: const BoxDecoration(
        color: Colors.white,
        border: Border(top: BorderSide(color: Color(0xFFF0EBE6))),
      ),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(12, 10, 12, 12),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              if (onPlus != null) ...[
                Material(
                  color: const Color(0xFFF3F0EC),
                  shape: const CircleBorder(),
                  child: InkWell(
                    key: const Key('chat-plus'),
                    customBorder: const CircleBorder(),
                    onTap: onPlus,
                    child: const SizedBox(
                      width: 44,
                      height: 44,
                      child: Icon(Icons.add_rounded, color: Hz.ink),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
              ],
              Expanded(
                child: TextField(
                  key: const Key('chat-body'),
                  controller: controller,
                  onChanged: onChanged,
                  keyboardType: TextInputType.text,
                  minLines: 1,
                  maxLines: 4,
                  style: const TextStyle(fontSize: 15, color: Hz.ink),
                  decoration: InputDecoration(
                    hintText: homiziText(context, hint),
                    hintStyle: const TextStyle(fontSize: 15, color: Hz.muted),
                    filled: true,
                    fillColor: const Color(0xFFF3F0EC),
                    contentPadding: const EdgeInsets.symmetric(
                      horizontal: 18,
                      vertical: 12,
                    ),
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
                      borderSide: const BorderSide(
                        color: Hz.accent,
                        width: 1.5,
                      ),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Semantics(
                button: true,
                label: homiziText(context, 'Send'),
                child: GestureDetector(
                  key: const Key('chat-send'),
                  onTap: onSend,
                  child: AnimatedOpacity(
                    duration: const Duration(milliseconds: 160),
                    opacity: onSend == null ? 0.5 : 1,
                    child: Container(
                      width: 48,
                      height: 48,
                      decoration: const BoxDecoration(
                        shape: BoxShape.circle,
                        gradient: LinearGradient(
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                          colors: [Color(0xFFF26A3A), Color(0xFFD63E12)],
                        ),
                        boxShadow: [
                          BoxShadow(
                            color: Color(0x40D63E12),
                            blurRadius: 12,
                            offset: Offset(0, 5),
                          ),
                        ],
                      ),
                      child: const Icon(
                        Icons.send_rounded,
                        color: Colors.white,
                        size: 20,
                      ),
                    ),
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
