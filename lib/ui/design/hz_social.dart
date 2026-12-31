import 'package:flutter/material.dart';
import 'package:homizi/core/l10n/translate.dart';
import 'package:homizi/ui/design/hz.dart';
import 'package:homizi/ui/kit/homizi_reveal.dart';
import 'package:homizi/ui/kit/picture_glow.dart';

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
        child: _photo(context),
      ),
    );
  }

  Widget _photo(BuildContext context) {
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
        frameBuilder: homiziPhotoFade,
        cacheWidth: homiziPhotoCacheWidth(context, size),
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

/// `.chip`: a 36px pill, ink when chosen.
class HzChip extends StatelessWidget {
  const HzChip({
    required this.label,
    required this.selected,
    required this.onTap,
    this.chipKey,
    super.key,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;
  final Key? chipKey;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      selected: selected,
      button: true,
      child: GestureDetector(
        key: chipKey,
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 220),
          height: 36,
          padding: const EdgeInsets.symmetric(horizontal: 14),
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: selected ? Hz.ink : Colors.white,
            borderRadius: BorderRadius.circular(999),
            border: Border.all(color: selected ? Hz.ink : Hz.line),
          ),
          child: Text(
            homiziText(context, label),
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w600,
              color: selected ? Colors.white : Hz.ink,
            ),
          ),
        ),
      ),
    );
  }
}

/// `.ib`: a 44px white round icon button with a soft shadow.
class HzIconButton extends StatelessWidget {
  const HzIconButton({
    required this.icon,
    required this.label,
    required this.onPressed,
    this.buttonKey,
    super.key,
  });

  final IconData icon;
  final String label;
  final VoidCallback onPressed;
  final Key? buttonKey;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: homiziText(context, label),
      child: GestureDetector(
        key: buttonKey,
        onTap: onPressed,
        child: Container(
          width: 44,
          height: 44,
          decoration: const BoxDecoration(
            color: Colors.white,
            shape: BoxShape.circle,
            boxShadow: [
              BoxShadow(
                color: Color(0x1A172033),
                blurRadius: 12,
                offset: Offset(0, 2),
              ),
            ],
          ),
          child: Icon(icon, color: Hz.ink, size: 21),
        ),
      ),
    );
  }
}

/// The HOMIZI main button: 54px, deep orange gradient with a warm glow.
class HzCta extends StatelessWidget {
  const HzCta({
    required this.label,
    required this.onPressed,
    this.buttonKey,
    super.key,
  });

  final String label;
  final VoidCallback onPressed;
  final Key? buttonKey;

  @override
  Widget build(BuildContext context) {
    const radius = BorderRadius.all(Radius.circular(16));
    return Semantics(
      button: true,
      child: GestureDetector(
        key: buttonKey,
        onTap: onPressed,
        child: Container(
          height: 54,
          decoration: const BoxDecoration(
            borderRadius: radius,
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [Color(0xFFE04A1A), Color(0xFFD63E12), Color(0xFFA82F0C)],
              stops: [0, 0.45, 1],
            ),
            boxShadow: [
              BoxShadow(
                color: Color(0x47D63E12),
                blurRadius: 18,
                offset: Offset(0, 8),
              ),
            ],
          ),
          child: DecoratedBox(
            decoration: const BoxDecoration(
              borderRadius: radius,
              gradient: RadialGradient(
                center: Alignment.topLeft,
                radius: 1.2,
                colors: [Color(0x73FFB79C), Color(0x00FFB79C)],
                stops: [0, 0.55],
              ),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text(
                  homiziText(context, label),
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 17,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(width: 8),
                const Icon(
                  Icons.arrow_forward_rounded,
                  color: Colors.white,
                  size: 19,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// The empty page of the canvas: a peach picture panel, a title with an
/// italic orange word, a line, three numbered steps and the main button.
class HzEmptyPage extends StatelessWidget {
  const HzEmptyPage({
    required this.art,
    required this.badge,
    required this.title,
    required this.italic,
    required this.body,
    required this.steps,
    required this.cta,
    required this.onCta,
    this.footnote,
    this.ctaKey,
    this.secondary,
    super.key,
  });

  final String art;
  final String badge;
  final String title;
  final String italic;
  final String body;

  /// Up to three (art, title, small line).
  final List<(String, String, String)> steps;
  final String cta;
  final VoidCallback onCta;
  final Key? ctaKey;
  final String? footnote;
  final Widget? secondary;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Container(
          height: 230,
          clipBehavior: Clip.antiAlias,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(24),
            gradient: const LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [Color(0xFFFFE9DE), Color(0xFFFFF6F1)],
            ),
          ),
          child: Stack(
            children: [
              Center(
                child: PictureGlow(
                  show: true,
                  color: Hz.ink,
                  opacity: 0.18,
                  blur: 9,
                  drop: 18,
                  child: HzArt(art, size: 190),
                ),
              ),
              Positioned(
                left: 14,
                top: 14,
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 6,
                  ),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Container(
                        width: 8,
                        height: 8,
                        decoration: const BoxDecoration(
                          color: Color(0xFF22A45D),
                          shape: BoxShape.circle,
                        ),
                      ),
                      const SizedBox(width: 6),
                      Text(
                        homiziText(context, badge),
                        style: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          color: Hz.ink,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 18),
        Text.rich(
          TextSpan(
            children: [
              TextSpan(text: '${homiziText(context, title)} '),
              TextSpan(
                text: homiziText(context, italic),
                style: Hz.serif.copyWith(fontSize: 25),
              ),
            ],
          ),
          textAlign: TextAlign.center,
          style: Hz.display.copyWith(fontSize: 24),
        ),
        const SizedBox(height: 6),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 18),
          child: Text(
            homiziText(context, body),
            textAlign: TextAlign.center,
            style: const TextStyle(
              color: Hz.muted,
              fontSize: 13.5,
              height: 1.5,
            ),
          ),
        ),
        if (steps.isNotEmpty) ...[
          const SizedBox(height: 18),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              for (var i = 0; i < steps.length; i++)
                Expanded(child: _step(context, i, steps[i])),
            ],
          ),
        ],
        const SizedBox(height: 20),
        HzCta(label: cta, onPressed: onCta, buttonKey: ctaKey),
        if (secondary != null) ...[const SizedBox(height: 10), secondary!],
        if (footnote != null) ...[
          const SizedBox(height: 10),
          Text(
            homiziText(context, footnote!),
            textAlign: TextAlign.center,
            style: const TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: Hz.muted,
            ),
          ),
        ],
      ],
    );
  }

  Widget _step(BuildContext context, int index, (String, String, String) s) {
    return Column(
      children: [
        Stack(
          clipBehavior: Clip.none,
          children: [
            HzArt(s.$1, size: 56),
            Positioned(
              right: -8,
              top: -4,
              child: Container(
                width: 20,
                height: 20,
                alignment: Alignment.center,
                decoration: const BoxDecoration(
                  color: Hz.accent,
                  shape: BoxShape.circle,
                ),
                child: Text(
                  '${index + 1}',
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 11,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        Text(
          homiziText(context, s.$2),
          textAlign: TextAlign.center,
          style: const TextStyle(
            fontSize: 12.5,
            fontWeight: FontWeight.w700,
            color: Hz.ink,
          ),
        ),
        Text(
          homiziText(context, s.$3),
          textAlign: TextAlign.center,
          style: const TextStyle(fontSize: 11, color: Hz.muted),
        ),
      ],
    );
  }
}

/// A small tinted pill with a picture, as in the chat rows: "Priorities 88%".
class HzFitPill extends StatelessWidget {
  const HzFitPill({
    required this.label,
    this.art,
    this.strong = false,
    super.key,
  });

  final String label;
  final String? art;
  final bool strong;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 24,
      padding: const EdgeInsets.symmetric(horizontal: 7),
      decoration: BoxDecoration(
        color: strong ? const Color(0xFFFFE6DA) : const Color(0xFFF1EEEA),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (art != null) ...[HzArt(art!, size: 18), const SizedBox(width: 4)],
          Text(
            homiziText(context, label),
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w700,
              color: strong ? const Color(0xFFCC3015) : Hz.ink,
            ),
          ),
        ],
      ),
    );
  }
}

/// The canvas page title: round back button, a serif word and an italic
/// orange word ("My *visits*"), a muted line under it and an action.
class HzTitleBar extends StatelessWidget {
  const HzTitleBar({
    required this.plain,
    required this.italic,
    required this.onBack,
    this.subtitle = '',
    this.trailing,
    super.key,
  });

  final String plain;
  final String italic;
  final String subtitle;
  final VoidCallback? onBack;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 6),
      child: Row(
        children: [
          if (onBack != null) ...[
            HzBackButton(onPressed: onBack!),
            const SizedBox(width: 12),
          ],
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text.rich(
                  TextSpan(
                    children: [
                      if (plain.isNotEmpty)
                        TextSpan(
                          text: '${homiziText(context, plain)} ',
                          style: Hz.display.copyWith(fontSize: 21, height: 1.2),
                        ),
                      TextSpan(
                        text: homiziText(context, italic),
                        style: Hz.serif.copyWith(fontSize: 21, height: 1.2),
                      ),
                    ],
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                if (subtitle.isNotEmpty)
                  Text(
                    homiziText(context, subtitle),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 12.5, color: Hz.muted),
                  ),
              ],
            ),
          ),
          ?trailing,
        ],
      ),
    );
  }
}

/// A soft segmented bar with counts: the chosen side is a white pill.
class HzSegments extends StatelessWidget {
  const HzSegments({
    required this.labels,
    required this.selected,
    required this.onSelected,
    this.counts,
    this.keyPrefix = 'hz-segment',
    super.key,
  });

  final List<String> labels;
  final List<int>? counts;
  final int selected;
  final ValueChanged<int> onSelected;
  final String keyPrefix;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: const Color(0xFFF6F3F0),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Row(
        children: [
          for (var i = 0; i < labels.length; i++)
            Expanded(
              child: Semantics(
                selected: i == selected,
                button: true,
                child: GestureDetector(
                  key: Key('$keyPrefix-$i'),
                  onTap: () => onSelected(i),
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 220),
                    height: 40,
                    decoration: BoxDecoration(
                      color: i == selected ? Colors.white : Colors.transparent,
                      borderRadius: BorderRadius.circular(11),
                      boxShadow: i == selected
                          ? const [
                              BoxShadow(
                                color: Color(0x14172033),
                                blurRadius: 6,
                                offset: Offset(0, 2),
                              ),
                            ]
                          : null,
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Text(
                          homiziText(context, labels[i]),
                          style: TextStyle(
                            fontSize: 14,
                            fontWeight: i == selected
                                ? FontWeight.w700
                                : FontWeight.w600,
                            color: i == selected ? Hz.ink : Hz.muted,
                          ),
                        ),
                        if (counts != null) ...[
                          const SizedBox(width: 6),
                          Container(
                            constraints: const BoxConstraints(minWidth: 20),
                            padding: const EdgeInsets.symmetric(
                              horizontal: 6,
                              vertical: 1,
                            ),
                            decoration: BoxDecoration(
                              color: i == selected
                                  ? Hz.orange
                                  : const Color(0xFFE6E1DC),
                              borderRadius: BorderRadius.circular(99),
                            ),
                            child: Text(
                              '${counts![i]}',
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w700,
                                color: i == selected ? Colors.white : Hz.muted,
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// A soft peach note with a small picture, such as the address rule.
class HzNote extends StatelessWidget {
  const HzNote(this.text, {this.art = 'scene_verified', super.key});

  final String text;
  final String art;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(12, 12, 14, 12),
      decoration: BoxDecoration(
        color: const Color(0xFFF6F2EE),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Row(
        children: [
          HzArt(art, size: 36),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              homiziText(context, text),
              style: const TextStyle(
                fontSize: 12.5,
                height: 1.4,
                color: Hz.ink,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
