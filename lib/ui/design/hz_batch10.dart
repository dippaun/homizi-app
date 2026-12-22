import 'package:flutter/material.dart';
import 'package:homizi/core/l10n/translate.dart';
import 'package:homizi/ui/design/hz.dart';

/// Parts of the broker detail pages on the Dec 2026 canvas (lead, brief,
/// listing and visit).

/// The orange HOMIZI gradient of `.lp`, `.ph2` and `.tk`.
BoxDecoration hzBrokerHot({double radius = 24}) => BoxDecoration(
  borderRadius: BorderRadius.circular(radius),
  gradient: const LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [Color(0xFFE04A1A), Color(0xFFD63E12), Color(0xFFA82F0C)],
    stops: [0, 0.45, 1],
  ),
  boxShadow: const [
    BoxShadow(color: Color(0x42D63E12), blurRadius: 28, offset: Offset(0, 14)),
  ],
);

/// `.bt`: round back button, "Lead: *Aditi R.*" and a small grey line.
class HzBrokerTop extends StatelessWidget {
  const HzBrokerTop({
    required this.plain,
    required this.italic,
    required this.onBack,
    this.sub = '',
    super.key,
  });

  final String plain;
  final String italic;
  final String sub;
  final VoidCallback onBack;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 10, 20, 0),
      child: Row(
        children: [
          HzBackButton(onPressed: onBack),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text.rich(
                  TextSpan(
                    children: [
                      if (plain.isNotEmpty)
                        TextSpan(text: '${homiziText(context, plain)} '),
                      TextSpan(
                        text: homiziText(context, italic),
                        style: Hz.serif,
                      ),
                    ],
                  ),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: Hz.display.copyWith(fontSize: 23, height: 1.15),
                ),
                if (sub.trim().isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.only(top: 3),
                    child: Text(
                      homiziText(context, sub),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontSize: 12.5, color: Hz.muted),
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// `.sh`: a bold section title with a small grey note on the right.
class HzBrokerHead extends StatelessWidget {
  const HzBrokerHead(this.title, {this.note = '', this.onNote, super.key});

  final String title;
  final String note;
  final VoidCallback? onNote;

  @override
  Widget build(BuildContext context) {
    final noteText = Text(
      homiziText(context, note),
      style: TextStyle(
        fontSize: 12,
        fontWeight: FontWeight.w600,
        color: onNote == null ? const Color(0xFF7A8396) : Hz.accent,
      ),
    );
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 24, 20, 12),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          Expanded(
            child: Text(
              homiziText(context, title),
              style: Hz.display.copyWith(fontSize: 17, letterSpacing: -0.25),
            ),
          ),
          if (note.isNotEmpty)
            onNote == null
                ? noteText
                : GestureDetector(onTap: onNote, child: noteText),
        ],
      ),
    );
  }
}

/// `.pl`: a small status pill. Tones: new, ok, visit, grey, amber.
class HzBrokerPill extends StatelessWidget {
  const HzBrokerPill(this.label, {this.tone = 'grey', super.key});

  final String label;
  final String tone;

  @override
  Widget build(BuildContext context) {
    final (bg, fg) = switch (tone) {
      'new' => (const Color(0xFFFFF1EB), const Color(0xFFB3330F)),
      'ok' => (const Color(0xFFE7F5EC), const Color(0xFF1E6B3A)),
      'visit' => (const Color(0xFFEEF0FF), const Color(0xFF3B3FB0)),
      'amber' => (const Color(0xFFFFF6E6), const Color(0xFF9A5B00)),
      _ => (const Color(0xFFF0EBE6), const Color(0xFF4A5262)),
    };
    return Container(
      height: 22,
      padding: const EdgeInsets.symmetric(horizontal: 9),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(99),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (tone == 'new' || tone == 'ok') ...[
            Container(
              width: 6,
              height: 6,
              decoration: BoxDecoration(
                color: tone == 'new' ? Hz.accent : const Color(0xFF1E9E4F),
                shape: BoxShape.circle,
              ),
            ),
            const SizedBox(width: 5),
          ],
          Text(
            homiziText(context, label),
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w700,
              color: fg,
            ),
          ),
        ],
      ),
    );
  }
}

/// `.ab a`: a next-step tile with a picture, a bold line and a small line.
class HzBrokerStep extends StatelessWidget {
  const HzBrokerStep({
    required this.art,
    required this.title,
    required this.line,
    required this.onTap,
    this.tapKey,
    super.key,
  });

  final String art;
  final String title;
  final String line;
  final VoidCallback? onTap;
  final Key? tapKey;

  @override
  Widget build(BuildContext context) {
    return Opacity(
      opacity: onTap == null ? 0.5 : 1,
      child: InkWell(
        key: tapKey,
        borderRadius: BorderRadius.circular(20),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SizedBox(
                width: 48,
                height: 42,
                child: Align(
                  alignment: Alignment.centerLeft,
                  child: HzArt(art, size: 42),
                ),
              ),
              const SizedBox(height: 6),
              Text(
                homiziText(context, title),
                style: Hz.display.copyWith(
                  fontSize: 14,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 0,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                homiziText(context, line),
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontSize: 11.5,
                  color: Color(0xFF7A8396),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// `.ab`: next-step tiles two to a row.
class HzBrokerStepGrid extends StatelessWidget {
  const HzBrokerStepGrid({required this.children, super.key});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final rows = <Widget>[];
    for (var i = 0; i < children.length; i += 2) {
      rows.add(
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(child: children[i]),
            const SizedBox(width: 10),
            Expanded(
              child: i + 1 < children.length
                  ? children[i + 1]
                  : const SizedBox.shrink(),
            ),
          ],
        ),
      );
    }
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20),
      child: Column(children: rows),
    );
  }
}

/// `.ac a`: a manage row with a picture, a bold line, a small line and a
/// chevron. [danger] makes the bold line red.
class HzBrokerAction extends StatelessWidget {
  const HzBrokerAction({
    required this.art,
    required this.title,
    required this.line,
    required this.onTap,
    this.tapKey,
    this.danger = false,
    super.key,
  });

  final String art;
  final String title;
  final String line;
  final VoidCallback? onTap;
  final Key? tapKey;
  final bool danger;

  @override
  Widget build(BuildContext context) {
    return Opacity(
      opacity: onTap == null ? 0.5 : 1,
      child: InkWell(
        key: tapKey,
        borderRadius: BorderRadius.circular(20),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
          child: Row(
            children: [
              HzArt(art),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      homiziText(context, title),
                      style: Hz.display.copyWith(
                        fontSize: 14.5,
                        fontWeight: FontWeight.w700,
                        letterSpacing: 0,
                        color: danger ? const Color(0xFFB3330F) : Hz.ink,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      homiziText(context, line),
                      style: const TextStyle(
                        fontSize: 12,
                        color: Color(0xFF7A8396),
                      ),
                    ),
                  ],
                ),
              ),
              const Icon(
                Icons.chevron_right_rounded,
                color: Color(0xFF7A8396),
                size: 22,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// `.ow2`: a soft beige box with a picture, a bold line and a small line.
class HzBrokerNote extends StatelessWidget {
  const HzBrokerNote({
    required this.art,
    required this.title,
    this.line = '',
    super.key,
  });

  final String art;
  final String title;
  final String line;

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 20),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: const Color(0xFFFBF7F4),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        children: [
          HzArt(art),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  homiziText(context, title),
                  style: Hz.display.copyWith(
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 0,
                  ),
                ),
                if (line.isNotEmpty) ...[
                  const SizedBox(height: 2),
                  Text(
                    homiziText(context, line),
                    style: const TextStyle(fontSize: 12, color: Hz.muted),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// A white initial circle with a white ring, for a person with no photo.
class HzBrokerFace extends StatelessWidget {
  const HzBrokerFace({required this.name, this.size = 84, super.key});

  final String name;
  final double size;

  @override
  Widget build(BuildContext context) {
    final letter = name.trim().isEmpty
        ? '?'
        : name.trim().characters.first.toUpperCase();
    return Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: const Color(0xFFFFE6DA),
        border: Border.all(color: Colors.white, width: size > 50 ? 3 : 2),
        boxShadow: const [
          BoxShadow(
            color: Color(0x24172033),
            blurRadius: 18,
            offset: Offset(0, 8),
          ),
        ],
      ),
      child: Text(
        letter,
        style: Hz.display.copyWith(fontSize: size * 0.4, color: Hz.accent),
      ),
    );
  }
}

/// A broker detail page: white, a header, scrolling content and an
/// optional bottom button bar over a white fade (`.cta`).
class HzBrokerDetail extends StatelessWidget {
  const HzBrokerDetail({
    required this.screenKey,
    required this.children,
    this.header,
    this.bottom,
    super.key,
  });

  final Key screenKey;
  final Widget? header;
  final List<Widget> children;
  final Widget? bottom;

  @override
  Widget build(BuildContext context) {
    final bar = bottom;
    return Scaffold(
      key: screenKey,
      backgroundColor: Colors.white,
      body: SafeArea(
        bottom: false,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            ?header,
            Expanded(
              child: Stack(
                children: [
                  Positioned.fill(
                    child: ListView(
                      padding: EdgeInsets.only(bottom: bar == null ? 110 : 130),
                      children: children,
                    ),
                  ),
                  if (bar != null)
                    Positioned(
                      left: 0,
                      right: 0,
                      bottom: 0,
                      child: Container(
                        padding: const EdgeInsets.fromLTRB(20, 14, 20, 30),
                        decoration: const BoxDecoration(
                          gradient: LinearGradient(
                            begin: Alignment.topCenter,
                            end: Alignment.bottomCenter,
                            colors: [Color(0x00FFFFFF), Colors.white],
                            stops: [0, 0.3],
                          ),
                        ),
                        child: bar,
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

/// `.btn`: a 54px button, the orange gradient when [primary], else white
/// with a thin line. No arrow, so two fit side by side.
class HzBrokerButton extends StatelessWidget {
  const HzBrokerButton({
    required this.label,
    required this.onPressed,
    this.primary = true,
    this.danger = false,
    this.buttonKey,
    super.key,
  });

  final String label;
  final VoidCallback? onPressed;
  final bool primary;
  final bool danger;
  final Key? buttonKey;

  @override
  Widget build(BuildContext context) {
    const radius = BorderRadius.all(Radius.circular(16));
    final color = primary
        ? Colors.white
        : danger
        ? const Color(0xFFB3330F)
        : Hz.ink;
    return Semantics(
      button: true,
      child: Opacity(
        opacity: onPressed == null ? 0.5 : 1,
        child: GestureDetector(
          key: buttonKey,
          onTap: onPressed,
          child: Container(
            height: 54,
            alignment: Alignment.center,
            padding: const EdgeInsets.symmetric(horizontal: 10),
            decoration: primary
                ? hzBrokerHot(radius: 16).copyWith(
                    borderRadius: radius,
                    boxShadow: const [
                      BoxShadow(
                        color: Color(0x42D63E12),
                        blurRadius: 18,
                        offset: Offset(0, 8),
                      ),
                    ],
                  )
                : BoxDecoration(
                    color: Colors.white,
                    borderRadius: radius,
                    border: Border.all(color: Hz.line, width: 1.5),
                  ),
            child: Text(
              homiziText(context, label),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontFamily: 'PlusJakartaSans',
                fontSize: 16,
                fontWeight: FontWeight.w700,
                color: color,
              ),
            ),
          ),
        ),
      ),
    );
  }
}
