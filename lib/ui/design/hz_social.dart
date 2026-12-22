import 'package:flutter/material.dart';
import 'package:homizi/core/l10n/translate.dart';
import 'package:homizi/ui/design/hz.dart';

/// `.ringg`: a round photo inside an orange ring (new) or a grey one (seen).
class HzRing extends StatelessWidget {
  const HzRing({
    required this.photo,
    required this.name,
    this.size = 58,
    this.fresh = true,
    super.key,
  });

  /// An https or asset path. Empty shows the first letter of [name].
  final String photo;
  final String name;
  final double size;
  final bool fresh;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(2.5),
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: fresh ? null : Hz.line,
        gradient: fresh
            ? const SweepGradient(
                colors: [Hz.orange, Color(0xFFFFB59A), Hz.orange],
              )
            : null,
      ),
      child: Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: Hz.wash,
          border: Border.all(color: Colors.white, width: 2.5),
        ),
        clipBehavior: Clip.antiAlias,
        child: _photo(),
      ),
    );
  }

  Widget _photo() {
    final value = photo.trim();
    Widget letter() {
      final trimmed = name.trim();
      return Center(
        child: Text(
          trimmed.isEmpty ? '?' : trimmed.characters.first.toUpperCase(),
          style: TextStyle(
            color: Hz.accent,
            fontSize: size * 0.38,
            fontWeight: FontWeight.w800,
          ),
        ),
      );
    }

    if (value.startsWith('http')) {
      return Image.network(
        value,
        fit: BoxFit.cover,
        errorBuilder: (_, _, _) => letter(),
      );
    }
    if (value.startsWith('assets/')) {
      return Image.asset(
        value,
        fit: BoxFit.cover,
        errorBuilder: (_, _, _) => letter(),
      );
    }
    return letter();
  }
}

/// One story in the row under a title: a ringed photo and a short name.
class HzStory extends StatelessWidget {
  const HzStory({
    required this.photo,
    required this.label,
    required this.onTap,
    this.fresh = true,
    super.key,
  });

  final String photo;
  final String label;
  final bool fresh;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      behavior: HitTestBehavior.opaque,
      child: SizedBox(
        width: 70,
        child: Column(
          children: [
            HzRing(photo: photo, name: label, fresh: fresh),
            const SizedBox(height: 4),
            Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w600,
                color: Hz.ink,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// One tab in [HzTabs].
class HzTab {
  const HzTab({required this.label, this.icon, this.live = false, this.key});

  final String label;
  final IconData? icon;

  /// A pulsing orange dot in place of the icon, for something new.
  final bool live;
  final Key? key;
}

/// Tabs with an orange line under the chosen one, as in Likes and Chats.
class HzTabs extends StatelessWidget {
  const HzTabs({
    required this.tabs,
    required this.selected,
    required this.onSelected,
    super.key,
  });

  final List<HzTab> tabs;
  final int selected;
  final ValueChanged<int> onSelected;

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.fromLTRB(20, 6, 20, 0),
      decoration: const BoxDecoration(
        border: Border(bottom: BorderSide(color: Color(0xFFECE6E0))),
      ),
      child: LayoutBuilder(
        builder: (context, box) {
          final width = box.maxWidth / tabs.length;
          return Stack(
            children: [
              Row(
                children: [
                  for (var i = 0; i < tabs.length; i++)
                    Expanded(child: _tab(context, i)),
                ],
              ),
              AnimatedPositioned(
                duration: const Duration(milliseconds: 380),
                curve: Curves.easeOutBack,
                left: width * selected,
                bottom: 0,
                width: width,
                height: 2.5,
                child: const DecoratedBox(
                  decoration: BoxDecoration(
                    color: Hz.orange,
                    borderRadius: BorderRadius.all(Radius.circular(3)),
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }

  Widget _tab(BuildContext context, int index) {
    final tab = tabs[index];
    final on = index == selected;
    final color = on ? Hz.ink : Hz.muted;
    return Semantics(
      selected: on,
      button: true,
      child: InkWell(
        key: tab.key,
        onTap: () => onSelected(index),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 11),
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (tab.live)
                  Container(
                    width: 7,
                    height: 7,
                    margin: const EdgeInsets.only(right: 6),
                    decoration: const BoxDecoration(
                      color: Hz.orange,
                      shape: BoxShape.circle,
                    ),
                  )
                else if (tab.icon != null) ...[
                  Icon(tab.icon, size: 15, color: color),
                  const SizedBox(width: 6),
                ],
                Text(
                  homiziText(context, tab.label),
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: on ? FontWeight.w700 : FontWeight.w600,
                    color: color,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// A list row with a ringed photo, a bold title, a line under it and
/// anything on the right (a button, an unread dot).
class HzPersonRow extends StatelessWidget {
  const HzPersonRow({
    required this.photo,
    required this.title,
    required this.subtitle,
    this.fresh = false,
    this.unread = false,
    this.trailing,
    this.onTap,
    this.rowKey,
    super.key,
  });

  final String photo;
  final String title;
  final String subtitle;
  final bool fresh;
  final bool unread;
  final Widget? trailing;
  final VoidCallback? onTap;
  final Key? rowKey;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      key: rowKey,
      onTap: onTap,
      hoverColor: Hz.wash,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
        child: Row(
          children: [
            HzRing(photo: photo, name: title, size: 54, fresh: fresh),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: unread ? FontWeight.w800 : FontWeight.w700,
                      color: Hz.ink,
                    ),
                  ),
                  if (subtitle.isNotEmpty) ...[
                    const SizedBox(height: 2),
                    Text(
                      subtitle,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 12.5,
                        fontWeight: unread ? FontWeight.w600 : FontWeight.w400,
                        color: unread ? Hz.ink : Hz.muted,
                      ),
                    ),
                  ],
                ],
              ),
            ),
            if (trailing != null) ...[const SizedBox(width: 8), trailing!],
            if (unread)
              Container(
                width: 9,
                height: 9,
                margin: const EdgeInsets.only(left: 8),
                decoration: const BoxDecoration(
                  color: Hz.orange,
                  shape: BoxShape.circle,
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// A small orange pill button (`.lb`), such as "Like back".
class HzPillButton extends StatelessWidget {
  const HzPillButton({
    required this.label,
    required this.onPressed,
    this.icon,
    super.key,
  });

  final String label;
  final IconData? icon;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Hz.accent,
      shape: const StadiumBorder(),
      child: InkWell(
        customBorder: const StadiumBorder(),
        onTap: onPressed,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (icon != null) ...[
                Icon(icon, size: 14, color: Colors.white),
                const SizedBox(width: 5),
              ],
              Text(
                homiziText(context, label),
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 12.5,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// A quiet empty line inside a list, in the design's muted text.
class HzEmptyLine extends StatelessWidget {
  const HzEmptyLine(
    this.text, {
    this.art = 'glass_2bhk',
    this.title,
    super.key,
  });

  final String text;
  final String art;

  /// A bold line above [text], when the empty state needs a heading.
  final String? title;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(24, 28, 24, 28),
      child: Column(
        children: [
          HzArt(art, size: 96),
          const SizedBox(height: 14),
          if (title != null) ...[
            Text(
              homiziText(context, title!),
              textAlign: TextAlign.center,
              style: Hz.display.copyWith(fontSize: 18),
            ),
            const SizedBox(height: 6),
          ],
          Text(
            homiziText(context, text),
            textAlign: TextAlign.center,
            style: const TextStyle(color: Hz.muted, fontSize: 14, height: 1.45),
          ),
        ],
      ),
    );
  }
}
