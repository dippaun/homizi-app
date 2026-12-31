import 'package:flutter/material.dart';
import 'package:homizi/core/l10n/translate.dart';
import 'package:homizi/ui/design/hz.dart';

/// Canvas parts for the flatmate and Homi House pages (Dec 31 audit).
/// They follow the canvas CSS exactly: the title is Plus Jakarta 800 21px
/// with one Fraunces italic word, the main button carries no arrow unless
/// the canvas draws one, and pictures have no box behind them.

/// `h1.d` with an `.sf` word, a back button and an optional subtitle.
class FmTitleBar extends StatelessWidget {
  const FmTitleBar({
    required this.plain,
    required this.italic,
    required this.onBack,
    this.after = '',
    this.subtitle = '',
    this.trailing,
    super.key,
  });

  /// Words before the italic word.
  final String plain;
  final String italic;

  /// Words after the italic word ("Edit your *HOMI* house").
  final String after;
  final String subtitle;
  final VoidCallback? onBack;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 9, 20, 0),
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
                FmHeadline(
                  plain: plain,
                  italic: italic,
                  after: after,
                  size: 21,
                  maxLines: 1,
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

/// A Plus Jakarta headline with one Fraunces italic word in orange.
class FmHeadline extends StatelessWidget {
  const FmHeadline({
    required this.plain,
    required this.italic,
    this.after = '',
    this.size = 25,
    this.align = TextAlign.start,
    this.maxLines,
    super.key,
  });

  final String plain;
  final String italic;
  final String after;
  final double size;
  final TextAlign align;
  final int? maxLines;

  @override
  Widget build(BuildContext context) {
    return Text.rich(
      TextSpan(
        children: [
          if (plain.isNotEmpty)
            TextSpan(
              text: italic.isEmpty
                  ? homiziText(context, plain)
                  : '${homiziText(context, plain)} ',
            ),
          if (italic.isNotEmpty)
            TextSpan(
              text: homiziText(context, italic),
              style: Hz.serif.copyWith(fontSize: size + 1),
            ),
          if (after.isNotEmpty)
            TextSpan(text: ' ${homiziText(context, after)}'),
        ],
      ),
      textAlign: align,
      maxLines: maxLines,
      overflow: maxLines == null ? null : TextOverflow.ellipsis,
      style: Hz.display.copyWith(fontSize: size, height: 1.2),
    );
  }
}

/// A HOMIZI picture with nothing drawn behind it.
class FmArt extends StatelessWidget {
  const FmArt(this.name, {this.size = 44, this.height, super.key});

  /// File name under assets/images/choice, without `.webp`.
  final String name;
  final double size;
  final double? height;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: size,
      height: height ?? size,
      child: Image.asset(
        'assets/images/choice/$name.webp',
        fit: BoxFit.contain,
        excludeFromSemantics: true,
        errorBuilder: (_, _, _) => const SizedBox.shrink(),
      ),
    );
  }
}

/// `.btn.pri`: the 54px gradient button. [sub] adds the small line above the
/// label; [arrow] adds the arrow some canvas buttons carry.
class FmCta extends StatelessWidget {
  const FmCta({
    required this.label,
    required this.onPressed,
    this.sub = '',
    this.arrow = false,
    this.busy = false,
    this.icon,
    this.buttonKey,
    super.key,
  });

  final String label;
  final VoidCallback? onPressed;
  final String sub;
  final bool arrow;
  final bool busy;
  final IconData? icon;
  final Key? buttonKey;

  @override
  Widget build(BuildContext context) {
    const radius = BorderRadius.all(Radius.circular(16));
    final off = onPressed == null || busy;
    return Semantics(
      button: true,
      enabled: !off,
      label: homiziText(context, label),
      excludeSemantics: true,
      child: GestureDetector(
        key: buttonKey,
        onTap: off ? null : onPressed,
        child: Opacity(
          opacity: onPressed == null ? 0.55 : 1,
          child: Container(
            height: 54,
            decoration: const BoxDecoration(
              borderRadius: radius,
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [
                  Color(0xFFE04A1A),
                  Color(0xFFD63E12),
                  Color(0xFFA82F0C),
                ],
                stops: [0, 0.45, 1],
              ),
              boxShadow: [
                BoxShadow(
                  color: Color(0x42D63E12),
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
              child: busy
                  ? const Center(
                      child: SizedBox(
                        width: 22,
                        height: 22,
                        child: CircularProgressIndicator(
                          strokeWidth: 2.4,
                          color: Colors.white,
                        ),
                      ),
                    )
                  : sub.isNotEmpty
                  ? Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Text(
                          homiziText(context, sub),
                          style: const TextStyle(
                            color: Color(0xE6FFFFFF),
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            height: 1.15,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          homiziText(context, label),
                          style: const TextStyle(
                            fontFamily: 'PlusJakartaSans',
                            color: Colors.white,
                            fontSize: 17,
                            fontWeight: FontWeight.w700,
                            height: 1.15,
                          ),
                        ),
                      ],
                    )
                  : Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        if (icon != null) ...[
                          Icon(icon, color: Colors.white, size: 19),
                          const SizedBox(width: 8),
                        ],
                        Flexible(
                          child: Text(
                            homiziText(context, label),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontFamily: 'PlusJakartaSans',
                              color: Colors.white,
                              fontSize: 17,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                        if (arrow) ...[
                          const SizedBox(width: 8),
                          const Icon(
                            Icons.arrow_forward_rounded,
                            color: Colors.white,
                            size: 19,
                          ),
                        ],
                      ],
                    ),
            ),
          ),
        ),
      ),
    );
  }
}

/// `.btn.sec`: the white 54px button with a 1.5px line.
class FmSecondary extends StatelessWidget {
  const FmSecondary({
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
    return Semantics(
      button: true,
      child: Material(
        color: Colors.white,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: const BorderSide(color: Hz.line, width: 1.5),
        ),
        child: InkWell(
          key: buttonKey,
          customBorder: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
          ),
          onTap: onPressed,
          child: SizedBox(
            height: 54,
            child: Center(
              child: Text(
                homiziText(context, label),
                style: const TextStyle(
                  fontFamily: 'PlusJakartaSans',
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
                  color: Hz.ink,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// The flatmates `.chip`: white pill, peach when picked, an optional
/// picture on the left, faded when it cannot be picked.
class FmChip extends StatelessWidget {
  const FmChip({
    required this.label,
    required this.selected,
    required this.onTap,
    this.art,
    this.chipKey,
    super.key,
  });

  final String label;
  final bool selected;
  final VoidCallback? onTap;
  final String? art;
  final Key? chipKey;

  @override
  Widget build(BuildContext context) {
    final off = onTap == null;
    return Semantics(
      selected: selected,
      button: true,
      enabled: !off,
      child: GestureDetector(
        key: chipKey,
        onTap: onTap,
        child: Opacity(
          opacity: off ? 0.45 : 1,
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 220),
            height: 36,
            padding: EdgeInsets.fromLTRB(art == null ? 14 : 8, 0, 14, 0),
            decoration: BoxDecoration(
              color: off
                  ? const Color(0xFFF7F4F1)
                  : selected
                  ? const Color(0xFFFFF1EB)
                  : Colors.white,
              borderRadius: BorderRadius.circular(999),
              border: Border.all(
                color: selected ? const Color(0xFFF2B79F) : Hz.line,
              ),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (art != null) ...[
                  FmArt(art!, size: 24, height: 22),
                  const SizedBox(width: 6),
                ],
                Text(
                  homiziText(context, label),
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: selected ? const Color(0xFFB3330F) : Hz.ink,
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

/// `.opt`: a radio card with a picture, a title and a line.
class FmOption extends StatelessWidget {
  const FmOption({
    required this.art,
    required this.title,
    required this.line,
    required this.selected,
    required this.onTap,
    this.titleKey,
    super.key,
  });

  final String art;
  final String title;
  final String line;
  final bool selected;
  final VoidCallback onTap;
  final Key? titleKey;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      selected: selected,
      button: true,
      child: GestureDetector(
        key: titleKey,
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 220),
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(
              color: selected ? Hz.accent : Hz.line,
              width: 1.5,
            ),
            boxShadow: selected
                ? const [
                    BoxShadow(
                      color: Color(0x1FD63E12),
                      blurRadius: 24,
                      offset: Offset(0, 10),
                    ),
                  ]
                : null,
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
                    color: selected ? Hz.accent : const Color(0xFFD8D1CA),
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
              FmArt(art, size: 54, height: 46),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      homiziText(context, title),
                      style: const TextStyle(
                        fontSize: 14.5,
                        fontWeight: FontWeight.w700,
                        color: Hz.ink,
                      ),
                    ),
                    Text(
                      homiziText(context, line),
                      style: const TextStyle(
                        fontSize: 12.5,
                        color: Hz.muted,
                        height: 1.35,
                      ),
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

/// A Plus Jakarta 13.5px group heading (`legend`).
class FmLegend extends StatelessWidget {
  const FmLegend(this.text, {super.key});

  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Text(
        homiziText(context, text),
        style: Hz.display.copyWith(fontSize: 13.5, fontWeight: FontWeight.w700),
      ),
    );
  }
}

/// A white page with the canvas title and an optional bottom area that
/// fades in over the content, as the canvas pages do.
class FmPage extends StatelessWidget {
  const FmPage({
    required this.title,
    required this.body,
    this.bottom,
    this.scaffoldKey,
    super.key,
  });

  final Widget title;
  final Widget body;
  final Widget? bottom;
  final Key? scaffoldKey;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      key: scaffoldKey,
      backgroundColor: Colors.white,
      body: SafeArea(
        bottom: false,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            title,
            Expanded(child: body),
            if (bottom != null)
              SafeArea(
                top: false,
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(20, 10, 20, 16),
                  child: bottom,
                ),
              ),
          ],
        ),
      ),
    );
  }
}
