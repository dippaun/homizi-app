import 'package:flutter/material.dart';
import 'package:homizi/core/l10n/translate.dart';
import 'package:homizi/ui/design/hz.dart';

/// Parts of the owner, PG and broker desks on the Dec 2026 canvas.

/// The orange HOMIZI banner of a desk home: brand, a short italic line,
/// a picture on the right, a headline on white and three soft pills.
class HzDeskBanner extends StatelessWidget {
  const HzDeskBanner({
    required this.tagline,
    required this.headline,
    required this.italic,
    required this.pills,
    this.art = 'role_owner',
    super.key,
  });

  final String tagline;
  final String headline;
  final String italic;
  final List<String> pills;
  final String art;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 236,
      child: Stack(
        children: [
          Positioned.fill(
            child: ClipPath(
              clipper: _WaveClipper(),
              child: const DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [
                      Color(0xFFB8350D),
                      Color(0xFFD63E12),
                      Color(0xFFF26A35),
                    ],
                    stops: [0, 0.5, 1],
                  ),
                ),
              ),
            ),
          ),
          Positioned(right: 12, top: 18, child: HzArt(art, size: 140)),
          const Positioned(
            left: 20,
            top: 18,
            child: Text(
              'HOMIZI',
              style: TextStyle(
                fontFamily: 'Fraunces',
                fontWeight: FontWeight.w700,
                fontSize: 17,
                letterSpacing: 3,
                color: Colors.white,
              ),
            ),
          ),
          Positioned(
            left: 20,
            top: 44,
            width: 200,
            child: Text(
              homiziText(context, tagline),
              style: const TextStyle(
                fontFamily: 'Fraunces',
                fontStyle: FontStyle.italic,
                fontWeight: FontWeight.w500,
                fontSize: 15.5,
                height: 1.3,
                color: Color(0xF2FFFFFF),
              ),
            ),
          ),
          Positioned(
            left: 20,
            top: 128,
            right: 150,
            child: Text.rich(
              TextSpan(
                children: [
                  TextSpan(text: '${homiziText(context, headline)} '),
                  TextSpan(
                    text: homiziText(context, italic),
                    style: Hz.serif.copyWith(fontSize: 24),
                  ),
                ],
              ),
              maxLines: 2,
              style: Hz.display.copyWith(
                fontSize: 23,
                height: 1.2,
                letterSpacing: -0.6,
              ),
            ),
          ),
          Positioned(
            left: 20,
            right: 12,
            bottom: 14,
            child: FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child: Row(
                children: [
                  for (var i = 0; i < pills.length; i++) ...[
                    if (i > 0) const SizedBox(width: 6),
                    HzSoftPill(pills[i], check: i == 0),
                  ],
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _WaveClipper extends CustomClipper<Path> {
  @override
  Path getClip(Size size) {
    final w = size.width;
    return Path()
      ..lineTo(w, 0)
      ..lineTo(w, 86)
      ..cubicTo(w * 0.72, 120, w * 0.5, 80, w * 0.28, 104)
      ..cubicTo(w * 0.16, 116, w * 0.06, 112, 0, 106)
      ..close();
  }

  @override
  bool shouldReclip(covariant CustomClipper<Path> oldClipper) => false;
}

/// `.hpl`: a soft orange pill, the first one with a tick.
class HzSoftPill extends StatelessWidget {
  const HzSoftPill(this.label, {this.check = false, super.key});

  final String label;
  final bool check;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: const Color(0xFFFFE6DA),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (check) ...[
            Container(
              width: 15,
              height: 15,
              decoration: const BoxDecoration(
                color: Hz.accent,
                shape: BoxShape.circle,
              ),
              child: const Icon(Icons.check, size: 11, color: Colors.white),
            ),
            const SizedBox(width: 5),
          ],
          Text(
            homiziText(context, label),
            style: const TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w700,
              color: Hz.accent,
            ),
          ),
        ],
      ),
    );
  }
}

/// One stop in the desk's picture row: art, label and an orange dash
/// under the chosen one.
class HzDeskStop {
  const HzDeskStop({
    required this.art,
    required this.label,
    required this.onTap,
    this.key,
  });

  final String art;
  final String label;
  final VoidCallback onTap;
  final Key? key;
}

/// The row of picture stops under a desk banner. The first is current.
class HzDeskStops extends StatelessWidget {
  const HzDeskStops({required this.stops, this.selected = 0, super.key});

  final List<HzDeskStop> stops;
  final int selected;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 0),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          for (var i = 0; i < stops.length; i++)
            Expanded(child: _stop(context, stops[i], i == selected)),
        ],
      ),
    );
  }

  Widget _stop(BuildContext context, HzDeskStop stop, bool on) {
    return Semantics(
      button: true,
      selected: on,
      child: InkWell(
        key: stop.key,
        borderRadius: BorderRadius.circular(12),
        onTap: stop.onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 2),
          child: Column(
            children: [
              HzArt(stop.art),
              const SizedBox(height: 3),
              Text(
                homiziText(context, stop.label),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: on ? FontWeight.w700 : FontWeight.w500,
                  color: on ? const Color(0xFFCC3015) : Hz.ink,
                ),
              ),
              const SizedBox(height: 4),
              Container(
                width: 16,
                height: 3,
                decoration: BoxDecoration(
                  color: on ? Hz.orange : Colors.transparent,
                  borderRadius: BorderRadius.circular(3),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// A plain link row under the stops: art, bold line, small line, chevron.
class HzDeskLink extends StatelessWidget {
  const HzDeskLink({
    required this.art,
    required this.title,
    required this.subtitle,
    required this.onTap,
    this.trailing,
    this.linkKey,
    super.key,
  });

  final String art;
  final String title;
  final String subtitle;
  final VoidCallback onTap;
  final Widget? trailing;
  final Key? linkKey;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      key: linkKey,
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 8, 14, 8),
        child: Row(
          children: [
            HzArt(art, size: 40),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    homiziText(context, title),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: Hz.display.copyWith(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 0,
                    ),
                  ),
                  Text(
                    homiziText(context, subtitle),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 11.5, color: Hz.muted),
                  ),
                ],
              ),
            ),
            ?trailing,
            const Icon(Icons.chevron_right, color: Hz.ink, size: 22),
          ],
        ),
      ),
    );
  }
}

/// A section head: big title on the left, an optional link on the right.
class HzDeskHead extends StatelessWidget {
  const HzDeskHead(this.title, {this.link, this.onLink, super.key});

  final String title;
  final String? link;
  final VoidCallback? onLink;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 8),
      child: Row(
        children: [
          Expanded(
            child: Text(
              homiziText(context, title),
              style: Hz.display.copyWith(fontSize: 20),
            ),
          ),
          if (link != null && onLink != null)
            GestureDetector(
              onTap: onLink,
              child: Text(
                homiziText(context, link!),
                style: const TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w700,
                  color: Hz.ink,
                  decoration: TextDecoration.underline,
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// `.myl-s span`: a bordered count tile with a small picture.
class HzStatTile extends StatelessWidget {
  const HzStatTile({
    required this.art,
    required this.value,
    required this.label,
    this.onTap,
    this.tileKey,
    super.key,
  });

  final String art;
  final String value;
  final String label;
  final VoidCallback? onTap;
  final Key? tileKey;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.white,
      borderRadius: BorderRadius.circular(14),
      child: InkWell(
        key: tileKey,
        borderRadius: BorderRadius.circular(14),
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 8),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: Hz.line),
          ),
          child: Column(
            children: [
              HzArt(art, size: 30),
              const SizedBox(height: 2),
              Text(
                value,
                style: Hz.display.copyWith(fontSize: 16, letterSpacing: 0),
              ),
              Text(
                homiziText(context, label),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontSize: 11.5, color: Hz.muted),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// `.myl-c a`: a 40px card button, filled orange when [primary].
class HzCardButton extends StatelessWidget {
  const HzCardButton({
    required this.label,
    required this.onPressed,
    this.primary = false,
    this.buttonKey,
    super.key,
  });

  final String label;
  final VoidCallback? onPressed;
  final bool primary;
  final Key? buttonKey;

  @override
  Widget build(BuildContext context) {
    const radius = BorderRadius.all(Radius.circular(12));
    return Semantics(
      button: true,
      enabled: onPressed != null,
      child: GestureDetector(
        key: buttonKey,
        onTap: onPressed,
        child: Opacity(
          opacity: onPressed == null ? 0.5 : 1,
          child: Container(
            height: 40,
            alignment: Alignment.center,
            padding: const EdgeInsets.symmetric(horizontal: 10),
            decoration: primary
                ? const BoxDecoration(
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
                        color: Color(0x40D63E12),
                        blurRadius: 14,
                        offset: Offset(0, 6),
                      ),
                    ],
                  )
                : BoxDecoration(
                    color: Colors.white,
                    borderRadius: radius,
                    border: Border.all(color: Hz.line),
                  ),
            child: Text(
              homiziText(context, label),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontFamily: 'PlusJakartaSans',
                fontSize: 13.5,
                fontWeight: FontWeight.w700,
                color: primary ? Colors.white : Hz.ink,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// A status pill: green for live, amber for draft or review, grey otherwise.
class HzStatusPill extends StatelessWidget {
  const HzStatusPill({
    required this.label,
    required this.tone,
    this.pillKey,
    super.key,
  });

  final String label;

  /// live, wait or off.
  final String tone;
  final Key? pillKey;

  @override
  Widget build(BuildContext context) {
    final (bg, fg) = switch (tone) {
      'live' => (const Color(0xFFE6F6EC), const Color(0xFF1E7A43)),
      'wait' => (const Color(0xFFFFF1D6), const Color(0xFF8A5A00)),
      _ => (const Color(0xFFF0EEEC), Hz.muted),
    };
    return Container(
      key: pillKey,
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 7,
            height: 7,
            decoration: BoxDecoration(color: fg, shape: BoxShape.circle),
          ),
          const SizedBox(width: 5),
          Text(
            homiziText(context, label),
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w700,
              color: fg,
            ),
          ),
        ],
      ),
    );
  }
}
