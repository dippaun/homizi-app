import 'package:flutter/material.dart';
import 'package:homizi/core/l10n/translate.dart';
import 'package:homizi/ui/design/hz.dart';
import 'package:homizi/ui/design/hz_social.dart';

/// A canvas `.card` with padding and an optional `.lbl` heading.
class HzBox extends StatelessWidget {
  const HzBox({
    required this.child,
    this.title,
    this.padding = const EdgeInsets.all(16),
    super.key,
  });

  final String? title;
  final Widget child;
  final EdgeInsets padding;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: Hz.card(),
      padding: padding,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (title != null) ...[
            Text(homiziText(context, title!).toUpperCase(), style: Hz.label),
            const SizedBox(height: 10),
          ],
          child,
        ],
      ),
    );
  }
}

/// A label and its bold value on one line, as the canvas fact rows.
class HzInfo extends StatelessWidget {
  const HzInfo({required this.label, required this.value, super.key});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 7),
      child: Row(
        children: [
          Expanded(
            child: Text(
              homiziText(context, label),
              style: const TextStyle(fontSize: 13.5, color: Hz.muted),
            ),
          ),
          const SizedBox(width: 8),
          Flexible(
            child: Text(
              homiziText(context, value),
              textAlign: TextAlign.right,
              style: const TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w700,
                color: Hz.ink,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// The main gradient button, with a busy and a disabled look.
class HzMainButton extends StatelessWidget {
  const HzMainButton({
    required this.label,
    required this.onPressed,
    this.buttonKey,
    this.busy = false,
    super.key,
  });

  final String label;
  final VoidCallback? onPressed;
  final Key? buttonKey;
  final bool busy;

  @override
  Widget build(BuildContext context) {
    final off = onPressed == null || busy;
    return IgnorePointer(
      ignoring: off,
      child: Opacity(
        opacity: off ? 0.55 : 1,
        child: HzCta(
          buttonKey: buttonKey,
          label: label,
          onPressed: onPressed ?? () {},
        ),
      ),
    );
  }
}

/// `.btn.sec`: the white 54px button with a soft border.
class HzOutlineButton extends StatelessWidget {
  const HzOutlineButton({
    required this.label,
    required this.onPressed,
    this.buttonKey,
    this.icon,
    super.key,
  });

  final String label;
  final VoidCallback? onPressed;
  final Key? buttonKey;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 54,
      width: double.infinity,
      child: OutlinedButton(
        key: buttonKey,
        onPressed: onPressed,
        style: OutlinedButton.styleFrom(
          foregroundColor: Hz.ink,
          backgroundColor: Colors.white,
          side: const BorderSide(color: Hz.line, width: 1.5),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
          ),
          textStyle: const TextStyle(
            fontFamily: 'PlusJakartaSans',
            fontSize: 16,
            fontWeight: FontWeight.w700,
          ),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            if (icon != null) ...[
              Icon(icon, size: 19),
              const SizedBox(width: 8),
            ],
            Flexible(
              child: Text(
                homiziText(context, label),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// A plain ink text link under the buttons.
class HzLinkButton extends StatelessWidget {
  const HzLinkButton({
    required this.label,
    required this.onPressed,
    this.buttonKey,
    super.key,
  });

  final String label;
  final VoidCallback? onPressed;
  final Key? buttonKey;

  @override
  Widget build(BuildContext context) {
    return TextButton(
      key: buttonKey,
      onPressed: onPressed,
      style: TextButton.styleFrom(
        foregroundColor: Hz.ink,
        minimumSize: const Size.fromHeight(44),
        textStyle: const TextStyle(fontSize: 14.5, fontWeight: FontWeight.w700),
      ),
      child: Text(homiziText(context, label)),
    );
  }
}

/// One numbered step of a timeline card: done, current or later.
class HzStepLine extends StatelessWidget {
  const HzStepLine({
    required this.index,
    required this.title,
    required this.detail,
    this.done = false,
    this.current = false,
    super.key,
  });

  final int index;
  final String title;
  final String detail;
  final bool done;
  final bool current;

  @override
  Widget build(BuildContext context) {
    final lit = done || current;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 28,
            height: 28,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: done ? Hz.orange : Colors.white,
              border: Border.all(color: lit ? Hz.orange : Hz.line, width: 2),
            ),
            child: done
                ? const Icon(Icons.check_rounded, size: 16, color: Colors.white)
                : Text(
                    '$index',
                    style: TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w700,
                      color: lit ? Hz.accent : Hz.muted,
                    ),
                  ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  homiziText(context, title),
                  style: TextStyle(
                    fontSize: 14.5,
                    fontWeight: FontWeight.w700,
                    color: lit ? Hz.ink : Hz.muted,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  homiziText(context, detail),
                  style: const TextStyle(fontSize: 13, color: Hz.muted),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// A big HOMIZI picture with a round badge, for result pages.
class HzBadgeArt extends StatelessWidget {
  const HzBadgeArt({
    required this.art,
    this.icon = Icons.check_rounded,
    this.color = const Color(0xFF2E9E5B),
    this.size = 130,
    super.key,
  });

  final String art;
  final IconData icon;
  final Color color;
  final double size;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          HzArt(art, size: size),
          Positioned(
            right: -10,
            top: -6,
            child: Container(
              width: 44,
              height: 44,
              decoration: BoxDecoration(color: color, shape: BoxShape.circle),
              child: Icon(icon, size: 26, color: Colors.white),
            ),
          ),
        ],
      ),
    );
  }
}

/// A small status pill (`.pill`): ok, warn or grey.
class HzStatusPill extends StatelessWidget {
  const HzStatusPill({required this.label, this.tone = 0, super.key});

  final String label;

  /// 0 grey, 1 ok (green), 2 warn (orange).
  final int tone;

  @override
  Widget build(BuildContext context) {
    final (bg, fg) = switch (tone) {
      1 => (const Color(0xFFE7F5EC), const Color(0xFF1E6B3A)),
      2 => (const Color(0xFFFFF1EB), const Color(0xFFB3330F)),
      _ => (const Color(0xFFF0EBE6), const Color(0xFF4A5262)),
    };
    return Container(
      height: 24,
      padding: const EdgeInsets.symmetric(horizontal: 9),
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(99),
      ),
      child: Text(
        homiziText(context, label),
        style: TextStyle(
          fontSize: 11.5,
          fontWeight: FontWeight.w700,
          color: fg,
        ),
      ),
    );
  }
}

/// A canvas choice card: picture, title, line and a radio; orange when on.
class HzPickCard extends StatelessWidget {
  const HzPickCard({
    required this.art,
    required this.title,
    required this.selected,
    required this.onTap,
    this.subtitle = '',
    this.titleKey,
    super.key,
  });

  final String art;
  final String title;
  final String subtitle;
  final bool selected;
  final VoidCallback onTap;

  /// Put on the title text, so tests can tap it.
  final Key? titleKey;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      selected: selected,
      child: GestureDetector(
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
          decoration: BoxDecoration(
            color: selected ? Hz.wash : Colors.white,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(
              color: selected ? Hz.accent : Hz.line,
              width: selected ? 1.5 : 1,
            ),
          ),
          child: Row(
            children: [
              Container(
                width: 22,
                height: 22,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: selected ? Hz.accent : Hz.line,
                    width: 2,
                  ),
                ),
                child: selected
                    ? Container(
                        width: 10,
                        height: 10,
                        decoration: const BoxDecoration(
                          color: Hz.accent,
                          shape: BoxShape.circle,
                        ),
                      )
                    : null,
              ),
              const SizedBox(width: 12),
              HzArt(art, size: 52),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      homiziText(context, title),
                      key: titleKey,
                      style: const TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                        color: Hz.ink,
                      ),
                    ),
                    if (subtitle.isNotEmpty)
                      Text(
                        homiziText(context, subtitle),
                        style: const TextStyle(fontSize: 12.5, color: Hz.muted),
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
