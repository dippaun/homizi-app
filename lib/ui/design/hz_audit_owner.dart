import 'package:flutter/material.dart';
import 'package:homizi/core/l10n/translate.dart';
import 'package:homizi/ui/design/hz.dart';
import 'package:homizi/ui/design/hz_social.dart';
import 'package:homizi/ui/kit/homizi_reveal.dart';

/// Owner pages on the Dec 2026 canvas: titles, mini bar charts, orange
/// segments and picture actions.

/// The canvas owner title: round back button, a Plus Jakarta word and an
/// italic orange word ("My *listings*"), an optional orange eyebrow over it
/// ("FOR YOUR 2 BHK, KHARADI"), a muted line under it and an action.
class HzOwnerTitle extends StatelessWidget {
  const HzOwnerTitle({
    required this.plain,
    this.italic = '',
    this.onBack,
    this.eyebrow = '',
    this.subtitle = '',
    this.onSubtitle,
    this.trailing,
    super.key,
  });

  final String plain;
  final String italic;
  final String eyebrow;
  final String subtitle;

  /// Makes the subtitle a small switch (a chevron follows it), such as
  /// picking which home Top matches is for.
  final VoidCallback? onSubtitle;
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
                if (eyebrow.isNotEmpty)
                  Text(
                    homiziText(context, eyebrow).toUpperCase(),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontFamily: 'Inter',
                      fontSize: 11.5,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 0.9,
                      color: Hz.accent,
                    ),
                  ),
                Text.rich(
                  TextSpan(
                    children: [
                      TextSpan(
                        text: homiziText(context, plain),
                        style: Hz.display.copyWith(fontSize: 21, height: 1.2),
                      ),
                      if (italic.isNotEmpty)
                        TextSpan(
                          text: ' ${homiziText(context, italic)}',
                          style: Hz.serif.copyWith(fontSize: 21, height: 1.2),
                        ),
                    ],
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                if (subtitle.isNotEmpty && onSubtitle == null)
                  Text(
                    homiziText(context, subtitle),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 12.5, color: Hz.muted),
                  )
                else if (subtitle.isNotEmpty)
                  GestureDetector(
                    key: const Key('hz-owner-title-switch'),
                    onTap: onSubtitle,
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Flexible(
                          child: Text(
                            homiziText(context, subtitle),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 12.5,
                              color: Hz.muted,
                            ),
                          ),
                        ),
                        const Icon(
                          Icons.expand_more_rounded,
                          size: 16,
                          color: Hz.muted,
                        ),
                      ],
                    ),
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

/// `.bars`: seven small rounded bars, the last one strong. Heights follow
/// [values]; an empty or all-zero list draws nothing.
class HzMiniBars extends StatelessWidget {
  const HzMiniBars({
    required this.values,
    this.height = 34,
    this.barWidth = 6,
    this.gap = 3,
    this.onDark = false,
    super.key,
  });

  final List<int> values;
  final double height;
  final double barWidth;
  final double gap;

  /// White bars on the orange banner.
  final bool onDark;

  @override
  Widget build(BuildContext context) {
    final top = values.fold<int>(0, (a, b) => b > a ? b : a);
    if (values.isEmpty || top <= 0) {
      return const SizedBox.shrink();
    }
    final soft = onDark ? const Color(0x73FFFFFF) : const Color(0xFFF2B79F);
    final strong = onDark ? Colors.white : Hz.accent;
    return ExcludeSemantics(
      child: SizedBox(
        height: height,
        child: Row(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            for (var i = 0; i < values.length; i++) ...[
              if (i > 0) SizedBox(width: gap),
              Container(
                width: barWidth,
                height: (height * (0.1 + 0.9 * values[i] / top)).clamp(
                  3,
                  height,
                ),
                decoration: BoxDecoration(
                  color: i == values.length - 1 ? strong : soft,
                  borderRadius: BorderRadius.circular(barWidth / 2),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// `.seg` on My listings: three labels, the chosen one a filled orange pill.
/// With [white] the chosen one is a white card with a soft shadow, as on
/// Leads & visits.
class HzOrangeSegments extends StatelessWidget {
  const HzOrangeSegments({
    required this.labels,
    required this.selected,
    required this.onSelected,
    this.keyPrefix = 'seg',
    this.white = false,
    super.key,
  });

  final List<String> labels;
  final int selected;
  final ValueChanged<int> onSelected;
  final String keyPrefix;
  final bool white;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.all(4),
      child: Row(
        children: [
          for (var i = 0; i < labels.length; i++) ...[
            if (i > 0) const SizedBox(width: 6),
            Expanded(
              child: Semantics(
                button: true,
                selected: i == selected,
                child: GestureDetector(
                  key: Key('$keyPrefix-$i'),
                  behavior: HitTestBehavior.opaque,
                  onTap: () => onSelected(i),
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 250),
                    padding: const EdgeInsets.symmetric(vertical: 9),
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: i == selected
                          ? (white ? Colors.white : Hz.accent)
                          : Colors.transparent,
                      borderRadius: BorderRadius.circular(white ? 14 : 11),
                      boxShadow: i == selected
                          ? [
                              BoxShadow(
                                color: white
                                    ? const Color(0x1F172033)
                                    : const Color(0x3DD63E12),
                                blurRadius: 12,
                                offset: const Offset(0, 4),
                              ),
                            ]
                          : null,
                    ),
                    child: Text(
                      homiziText(context, labels[i]),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontFamily: 'Inter',
                        fontSize: white ? 13.5 : 13,
                        fontWeight: white && i != selected
                            ? FontWeight.w600
                            : FontWeight.w700,
                        color: i == selected
                            ? (white ? Hz.ink : Colors.white)
                            : Hz.muted,
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

/// `.acts a`: a picture over a bold word, split from its neighbour by a thin
/// line. Used in a [Row] of three.
class HzArtAction extends StatelessWidget {
  const HzArtAction({
    required this.art,
    required this.label,
    required this.onTap,
    this.divider = false,
    this.actionKey,
    super.key,
  });

  final String art;
  final String label;
  final VoidCallback? onTap;

  /// Draws the thin line on the left.
  final bool divider;
  final Key? actionKey;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Row(
        children: [
          if (divider)
            Container(width: 1, height: 20, color: Hz.line)
          else
            const SizedBox(width: 1),
          Expanded(
            child: InkWell(
              key: actionKey,
              borderRadius: BorderRadius.circular(12),
              onTap: onTap,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(0, 8, 0, 10),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    SizedBox(
                      width: 46,
                      height: 40,
                      child: HzArt(art, size: 40),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      homiziText(context, label),
                      style: const TextStyle(
                        fontFamily: 'Inter',
                        fontSize: 12.5,
                        fontWeight: FontWeight.w700,
                        color: Hz.ink,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// `.emp`: a dashed peach panel with a floating picture, a bold line, a
/// muted line and an optional dark pill button.
class HzSoftEmpty extends StatelessWidget {
  const HzSoftEmpty({
    required this.art,
    required this.title,
    required this.body,
    this.action,
    this.onAction,
    super.key,
  });

  final String art;
  final String title;
  final String body;
  final String? action;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    return CustomPaint(
      painter: const _DashedRect(color: Color(0xFFF3D3C4), radius: 22),
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.fromLTRB(22, 26, 22, 22),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(22),
          gradient: const LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [Color(0xFFFFF7F2), Colors.white],
          ),
        ),
        child: Column(
          children: [
            HzArt(art, size: 110),
            const SizedBox(height: 12),
            Text(
              homiziText(context, title),
              textAlign: TextAlign.center,
              style: Hz.display.copyWith(fontSize: 17),
            ),
            const SizedBox(height: 6),
            ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 260),
              child: Text(
                homiziText(context, body),
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontSize: 13,
                  height: 1.45,
                  color: Hz.muted,
                ),
              ),
            ),
            if (action != null && onAction != null) ...[
              const SizedBox(height: 14),
              GestureDetector(
                onTap: onAction,
                child: Container(
                  height: 40,
                  padding: const EdgeInsets.symmetric(horizontal: 18),
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: Hz.ink,
                    borderRadius: BorderRadius.circular(99),
                  ),
                  child: Text(
                    homiziText(context, action!),
                    style: const TextStyle(
                      fontFamily: 'Inter',
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                      color: Colors.white,
                    ),
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// A peach card with a dashed orange border, a picture, a bold line, a
/// muted line and a chevron ("Offer visit times").
class HzDashedLink extends StatelessWidget {
  const HzDashedLink({
    required this.art,
    required this.title,
    required this.subtitle,
    required this.onTap,
    this.linkKey,
    super.key,
  });

  final String art;
  final String title;
  final String subtitle;
  final VoidCallback onTap;
  final Key? linkKey;

  @override
  Widget build(BuildContext context) {
    return CustomPaint(
      painter: const _DashedRect(color: Color(0xFFF3C3AE), radius: 18),
      child: Material(
        color: const Color(0xFFFFF7F2),
        borderRadius: BorderRadius.circular(18),
        child: InkWell(
          key: linkKey,
          borderRadius: BorderRadius.circular(18),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(14, 14, 14, 14),
            child: Row(
              children: [
                HzArt(art, size: 52),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        homiziText(context, title),
                        style: Hz.display.copyWith(
                          fontSize: 14.5,
                          letterSpacing: 0,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        homiziText(context, subtitle),
                        style: const TextStyle(fontSize: 12.5, color: Hz.muted),
                      ),
                    ],
                  ),
                ),
                const Icon(Icons.chevron_right_rounded, color: Hz.accent),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// `.pill`: a small tinted word ("New", "Offer", "Visit").
class HzTintPill extends StatelessWidget {
  const HzTintPill({required this.label, this.tone = 'warn', super.key});

  final String label;

  /// warn (peach), info (blue), ok (green) or grey.
  final String tone;

  @override
  Widget build(BuildContext context) {
    final (bg, fg) = switch (tone) {
      'info' => (const Color(0xFFE8EEF9), const Color(0xFF24408E)),
      'ok' => (const Color(0xFFE7F5EC), const Color(0xFF1E6B3A)),
      'grey' => (const Color(0xFFF0EBE6), const Color(0xFF4A5262)),
      _ => (const Color(0xFFFFF1EB), const Color(0xFFB3330F)),
    };
    return Container(
      height: 24,
      padding: const EdgeInsets.symmetric(horizontal: 9),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(99),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Flexible(
            child: Text(
              homiziText(context, label),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontFamily: 'Inter',
                fontSize: 11.5,
                fontWeight: FontWeight.w700,
                color: fg,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// The canvas empty page for owners: a picture panel (peach, or orange for
/// My listings) with an optional live badge, a title with an italic orange
/// word, a line, three numbered steps joined by a dashed line, the main
/// button and a small note.
class HzOwnerEmpty extends StatelessWidget {
  const HzOwnerEmpty({
    required this.art,
    required this.title,
    required this.italic,
    required this.body,
    required this.steps,
    required this.cta,
    required this.onCta,
    this.badge = '',
    this.orange = false,
    this.footnote,
    this.ctaKey,
    super.key,
  });

  final String art;
  final String badge;
  final bool orange;
  final String title;
  final String italic;
  final String body;

  /// Three (art, title, small line).
  final List<(String, String, String)> steps;
  final String cta;
  final VoidCallback onCta;
  final Key? ctaKey;
  final String? footnote;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Container(
          height: 230,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(24),
            gradient: orange
                ? const LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [
                      Color(0xFFEE6A3C),
                      Color(0xFFD63E12),
                      Color(0xFFC2370F),
                    ],
                  )
                : const LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [Color(0xFFFFE9DE), Color(0xFFFFF6F1)],
                  ),
            boxShadow: orange
                ? const [
                    BoxShadow(
                      color: Color(0x33D63E12),
                      blurRadius: 22,
                      offset: Offset(0, 10),
                    ),
                  ]
                : null,
          ),
          child: Stack(
            children: [
              Center(child: HzArt(art, size: 190)),
              if (badge.isNotEmpty)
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
                      boxShadow: const [
                        BoxShadow(
                          color: Color(0x14172033),
                          blurRadius: 8,
                          offset: Offset(0, 2),
                        ),
                      ],
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Container(
                          width: 10,
                          height: 10,
                          decoration: BoxDecoration(
                            color: const Color(0xFF22A45D),
                            shape: BoxShape.circle,
                            border: Border.all(
                              color: const Color(0x5522A45D),
                              width: 2,
                            ),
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
          Stack(
            children: [
              const Positioned(
                left: 60,
                right: 60,
                top: 27,
                child: CustomPaint(
                  size: Size(double.infinity, 2),
                  painter: _DashedLine(color: Color(0xFFF2B79F)),
                ),
              ),
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  for (var i = 0; i < steps.length; i++)
                    Expanded(child: _step(context, i, steps[i])),
                ],
              ),
            ],
          ),
        ],
        const SizedBox(height: 20),
        HzCta(label: cta, onPressed: onCta, buttonKey: ctaKey),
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
            Container(color: Colors.white, child: HzArt(s.$1, size: 56)),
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

class _DashedLine extends CustomPainter {
  const _DashedLine({required this.color});

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..strokeWidth = 1.5;
    var x = 0.0;
    while (x < size.width) {
      canvas.drawLine(Offset(x, 0), Offset(x + 5, 0), paint);
      x += 9;
    }
  }

  @override
  bool shouldRepaint(_DashedLine oldDelegate) => oldDelegate.color != color;
}

/// The HOMIZI main button without the arrow ("List my property").
class HzPlainCta extends StatelessWidget {
  const HzPlainCta({
    required this.label,
    required this.onPressed,
    this.buttonKey,
    this.height = 54,
    this.fontSize = 17,
    super.key,
  });

  final String label;
  final VoidCallback? onPressed;
  final Key? buttonKey;
  final double height;
  final double fontSize;

  @override
  Widget build(BuildContext context) {
    final radius = BorderRadius.circular(height >= 50 ? 16 : 12);
    final on = onPressed != null;
    return Semantics(
      button: true,
      enabled: on,
      child: GestureDetector(
        key: buttonKey,
        onTap: onPressed,
        child: Opacity(
          opacity: on ? 1 : 0.5,
          child: Container(
            height: height,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              borderRadius: radius,
              gradient: const LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [
                  Color(0xFFE04A1A),
                  Color(0xFFD63E12),
                  Color(0xFFA82F0C),
                ],
                stops: [0, 0.45, 1],
              ),
              boxShadow: const [
                BoxShadow(
                  color: Color(0x47D63E12),
                  blurRadius: 18,
                  offset: Offset(0, 8),
                ),
              ],
            ),
            child: Text(
              homiziText(context, label),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: Colors.white,
                fontSize: fontSize,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// A white outlined button beside [HzPlainCta] ("Open chat", "Back to edit").
class HzLineButton extends StatelessWidget {
  const HzLineButton({
    required this.label,
    required this.onPressed,
    this.buttonKey,
    this.height = 54,
    this.fontSize = 16,
    this.soft = false,
    super.key,
  });

  final String label;
  final VoidCallback? onPressed;
  final Key? buttonKey;
  final double height;
  final double fontSize;

  /// A borderless warm grey fill ("Chat" on a lead card).
  final bool soft;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      child: GestureDetector(
        key: buttonKey,
        onTap: onPressed,
        child: Container(
          height: height,
          alignment: Alignment.center,
          padding: const EdgeInsets.symmetric(horizontal: 12),
          decoration: BoxDecoration(
            color: soft ? const Color(0xFFF4EFEA) : Colors.white,
            borderRadius: BorderRadius.circular(height >= 50 ? 16 : 12),
            border: soft ? null : Border.all(color: Hz.line, width: 1.5),
          ),
          child: Text(
            homiziText(context, label),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              color: Hz.ink,
              fontSize: fontSize,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
      ),
    );
  }
}

/// A photo with no ring: round by default, or a rounded square with
/// [radius]. An optional white [border]. Empty shows the first letter.
class HzPhoto extends StatelessWidget {
  const HzPhoto({
    required this.photo,
    required this.name,
    this.size = 44,
    this.radius,
    this.border = 0,
    super.key,
  });

  final String photo;
  final String name;
  final double size;
  final double? radius;
  final double border;

  @override
  Widget build(BuildContext context) {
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

    final Widget image;
    if (value.startsWith('http')) {
      image = Image.network(
        value,
        frameBuilder: homiziPhotoFade,
        cacheWidth: homiziPhotoCacheWidth(context, size),
        fit: BoxFit.cover,
        errorBuilder: (_, _, _) => letter(),
      );
    } else if (value.startsWith('assets/')) {
      image = Image.asset(
        value,
        fit: BoxFit.cover,
        errorBuilder: (_, _, _) => letter(),
      );
    } else {
      image = letter();
    }
    return Container(
      width: size,
      height: size,
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: Hz.wash,
        shape: radius == null ? BoxShape.circle : BoxShape.rectangle,
        borderRadius: radius == null ? null : BorderRadius.circular(radius!),
        border: border > 0
            ? Border.all(color: Colors.white, width: border)
            : null,
      ),
      child: image,
    );
  }
}

class _DashedRect extends CustomPainter {
  const _DashedRect({required this.color, required this.radius});

  final Color color;
  final double radius;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.5;
    final path = Path()
      ..addRRect(
        RRect.fromRectAndRadius(Offset.zero & size, Radius.circular(radius)),
      );
    for (final metric in path.computeMetrics()) {
      var distance = 0.0;
      while (distance < metric.length) {
        canvas.drawPath(metric.extractPath(distance, distance + 6), paint);
        distance += 10;
      }
    }
  }

  @override
  bool shouldRepaint(_DashedRect oldDelegate) =>
      oldDelegate.color != color || oldDelegate.radius != radius;
}
