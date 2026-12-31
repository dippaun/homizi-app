import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:homizi/core/l10n/translate.dart';
import 'package:homizi/ui/design/hz.dart';

/// Parts of the canvas pages "Rank your priorities" (Priorities.dc.html)
/// and "Priorities saved" (PrioritiesSaved.dc.html).

const _rowMust = Color(0xFFFFF1EB);
const _rowFlex = Color(0xFFF7F4F1);
const _numFlex = Color(0xFFF0EBE6);
const _numFlexInk = Color(0xFF4A5262);
const _segTrack = Color(0xFFEBE5DF);
const _barTrack = Color(0xFFE6DFD8);
const _barFlex = Color(0xFFC9C2BB);
const _handle = Color(0xFF9AA1AE);

/// A choice picture from assets/images/choice, drawn with no box behind it.
/// The files carry transparent margins, so [zoom] crops into them the way
/// the canvas uses its tightly cropped copies.
class PriArt extends StatelessWidget {
  const PriArt(
    this.name, {
    required this.width,
    required this.height,
    this.zoom = 1.25,
    super.key,
  });

  final String name;
  final double width;
  final double height;
  final double zoom;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: width,
      height: height,
      child: OverflowBox(
        maxWidth: width * zoom,
        maxHeight: height * zoom,
        child: Image.asset(
          'assets/images/choice/$name.webp',
          width: width * zoom,
          height: height * zoom,
          fit: BoxFit.contain,
          excludeFromSemantics: true,
          errorBuilder: (_, _, _) => const SizedBox.shrink(),
        ),
      ),
    );
  }
}

/// `.pr-n`: the rank square. Orange for a must-have.
class PriRankNumber extends StatelessWidget {
  const PriRankNumber({
    required this.rank,
    required this.must,
    this.size = 24,
    super.key,
  });

  final int rank;
  final bool must;
  final double size;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: must ? Hz.accent : _numFlex,
        borderRadius: BorderRadius.circular(8),
      ),
      child: Text(
        '$rank',
        style: Hz.display.copyWith(
          fontSize: 12,
          letterSpacing: 0,
          color: must ? Colors.white : _numFlexInk,
        ),
      ),
    );
  }
}

/// `.seg`: Must | Flexible.
class PriMustSegment extends StatelessWidget {
  const PriMustSegment({
    required this.must,
    required this.onChanged,
    this.segmentKey,
    this.mustKey,
    this.flexKey,
    super.key,
  });

  final bool must;
  final ValueChanged<bool> onChanged;
  final Key? segmentKey;
  final Key? mustKey;
  final Key? flexKey;

  @override
  Widget build(BuildContext context) {
    Widget side(String label, {required bool on, required bool mustSide}) {
      return Semantics(
        button: true,
        selected: on,
        label: homiziText(context, label),
        excludeSemantics: true,
        child: GestureDetector(
          key: mustSide ? mustKey : flexKey,
          behavior: HitTestBehavior.opaque,
          onTap: () => onChanged(mustSide),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 220),
            height: 30,
            padding: const EdgeInsets.symmetric(horizontal: 9),
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: on ? (mustSide ? Hz.accent : Colors.white) : null,
              borderRadius: BorderRadius.circular(999),
              boxShadow: on && !mustSide
                  ? const [
                      BoxShadow(
                        color: Color(0x1F172033),
                        blurRadius: 4,
                        offset: Offset(0, 1),
                      ),
                    ]
                  : null,
            ),
            child: Text(
              homiziText(context, label),
              style: TextStyle(
                fontFamily: 'Inter',
                fontSize: 11.5,
                fontWeight: FontWeight.w600,
                color: on ? (mustSide ? Colors.white : Hz.ink) : Hz.muted,
              ),
            ),
          ),
        ),
      );
    }

    return Container(
      key: segmentKey,
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(
        color: _segTrack,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          side('Must', on: must, mustSide: true),
          side('Flexible', on: !must, mustSide: false),
        ],
      ),
    );
  }
}

/// `.pr-w`: how much this rank weighs in the score.
class PriWeightBar extends StatelessWidget {
  const PriWeightBar({required this.share, required this.must, super.key});

  /// 0..1 of the top rank's weight.
  final double share;
  final bool must;

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(4),
      child: Container(
        height: 4,
        color: _barTrack,
        alignment: Alignment.centerLeft,
        child: FractionallySizedBox(
          widthFactor: share.clamp(0.0, 1.0),
          child: DecoratedBox(
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(4),
              color: must ? null : _barFlex,
              gradient: must
                  ? const LinearGradient(colors: [Hz.orange, Hz.accent])
                  : null,
            ),
            child: const SizedBox.expand(),
          ),
        ),
      ),
    );
  }
}

/// `.prl .pr`: one ranked rule. Handle, rank, picture, title and line,
/// weight bar, Must | Flexible.
class PriRankRow extends StatelessWidget {
  const PriRankRow({
    required this.wire,
    required this.index,
    required this.art,
    required this.title,
    required this.line,
    required this.must,
    required this.onMust,
    required this.onTap,
    this.ranked = true,
    this.weight,
    super.key,
  });

  final String wire;
  final int index;
  final String art;
  final String title;
  final String line;
  final bool must;
  final ValueChanged<bool> onMust;
  final VoidCallback onTap;

  /// False until the person saves or reorders: no rank number is shown, so
  /// a starting order is never presented as their choice.
  final bool ranked;

  /// Share of the top rank's weight, or null to hide the bar.
  final double? weight;

  @override
  Widget build(BuildContext context) {
    final picture = PriArt(art, width: 42, height: 38);
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Material(
        color: must ? _rowMust : _rowFlex,
        borderRadius: BorderRadius.circular(18),
        child: InkWell(
          key: Key('priority-row-$wire'),
          borderRadius: BorderRadius.circular(18),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(2, 10, 10, 10),
            child: Row(
              children: [
                ReorderableDragStartListener(
                  index: index,
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(4, 10, 2, 10),
                    child: Icon(
                      Icons.drag_indicator_rounded,
                      key: Key('priority-handle-$wire'),
                      color: _handle,
                      size: 16,
                    ),
                  ),
                ),
                const SizedBox(width: 6),
                if (ranked)
                  PriRankNumber(
                    key: Key('priority-rank-$wire'),
                    rank: index + 1,
                    must: must,
                  )
                else
                  SizedBox(
                    key: Key('priority-unranked-$wire'),
                    width: 24,
                    height: 24,
                  ),
                const SizedBox(width: 10),
                AnimatedScale(
                  duration: const Duration(milliseconds: 320),
                  scale: must ? 1.12 : 1.0,
                  child: Transform.rotate(
                    angle: must ? -4 * math.pi / 180 : 0.0,
                    child: picture,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        homiziText(context, title),
                        key: Key('priority-title-$wire'),
                        style: const TextStyle(
                          fontFamily: 'Inter',
                          fontSize: 13.5,
                          height: 1.3,
                          fontWeight: FontWeight.w600,
                          color: Hz.ink,
                        ),
                      ),
                      const SizedBox(height: 1),
                      Text(
                        homiziText(context, line),
                        key: Key('priority-value-$wire'),
                        style: const TextStyle(
                          fontFamily: 'Inter',
                          fontSize: 11.5,
                          height: 1.35,
                          color: Hz.muted,
                        ),
                      ),
                      if (weight != null) ...[
                        const SizedBox(height: 6),
                        PriWeightBar(share: weight!, must: must),
                      ],
                    ],
                  ),
                ),
                const SizedBox(width: 10),
                PriMustSegment(
                  segmentKey: Key('priority-type-$wire'),
                  mustKey: Key('priority-must-$wire'),
                  flexKey: Key('priority-flex-$wire'),
                  must: must,
                  onChanged: onMust,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// `.amx-t`: an amenity picture that can be ticked.
class PriAmenityTile extends StatelessWidget {
  const PriAmenityTile({
    required this.art,
    required this.label,
    required this.on,
    required this.onTap,
    super.key,
  });

  final String art;
  final String label;
  final bool on;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      checked: on,
      label: homiziText(context, label),
      excludeSemantics: true,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(4, 8, 4, 7),
          child: Stack(
            clipBehavior: Clip.none,
            children: [
              Column(
                children: [
                  AnimatedSlide(
                    duration: const Duration(milliseconds: 300),
                    offset: on ? const Offset(0, -0.05) : Offset.zero,
                    child: AnimatedScale(
                      duration: const Duration(milliseconds: 300),
                      scale: on ? 1.06 : 1.0,
                      child: PriArt(art, width: 64, height: 44, zoom: 1.15),
                    ),
                  ),
                  const SizedBox(height: 4),
                  Flexible(
                    child: Text(
                      homiziText(context, label),
                      textAlign: TextAlign.center,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontFamily: 'Inter',
                        fontSize: 11,
                        height: 1.2,
                        fontWeight: on ? FontWeight.w700 : FontWeight.w600,
                        color: on ? const Color(0xFFCC3015) : Hz.ink,
                      ),
                    ),
                  ),
                ],
              ),
              if (on)
                const Positioned(
                  top: -3,
                  right: 1,
                  child: PriTick(size: 14, color: Hz.orange),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

/// A small round tick (or cross) badge.
class PriTick extends StatelessWidget {
  const PriTick({
    required this.size,
    required this.color,
    this.cross = false,
    this.border = 0,
    super.key,
  });

  final double size;
  final Color color;
  final bool cross;
  final double border;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: color,
        shape: BoxShape.circle,
        border: border > 0
            ? Border.all(color: Colors.white, width: border)
            : null,
      ),
      child: Icon(
        cross ? Icons.close_rounded : Icons.check_rounded,
        size: size * 0.68,
        color: Colors.white,
      ),
    );
  }
}

/// `.ps-dc` / `.ps-pr`: a priority disc with its rank badge. An orange
/// ring marks a must-have.
class PriDisc extends StatelessWidget {
  const PriDisc({
    required this.art,
    required this.rank,
    required this.must,
    this.size = 60,
    super.key,
  });

  final String art;
  final int rank;
  final bool must;
  final double size;

  @override
  Widget build(BuildContext context) {
    final badge = size >= 56 ? 20.0 : 19.0;
    return SizedBox(
      width: size,
      height: size,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Container(
            width: size,
            height: size,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: Colors.white,
              shape: BoxShape.circle,
              border: Border.all(color: must ? Hz.orange : Hz.line, width: 1.5),
              boxShadow: must
                  ? const [
                      BoxShadow(color: Color(0xFFFFE1D4), spreadRadius: 3),
                      BoxShadow(
                        color: Color(0x2ED63E12),
                        blurRadius: 16,
                        offset: Offset(0, 8),
                      ),
                    ]
                  : const [
                      BoxShadow(
                        color: Color(0x14172033),
                        blurRadius: 14,
                        offset: Offset(0, 6),
                      ),
                    ],
            ),
            child: PriArt(art, width: size * 0.6, height: size * 0.57),
          ),
          Positioned(
            top: size >= 56 ? -4 : -5,
            right: size >= 56 ? -4 : -5,
            child: Container(
              width: badge,
              height: badge,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: must ? Hz.accent : _numFlex,
                shape: BoxShape.circle,
                border: Border.all(color: Colors.white, width: 2),
              ),
              child: Text(
                '$rank',
                style: Hz.display.copyWith(
                  fontSize: 10,
                  letterSpacing: 0,
                  color: must ? Colors.white : _numFlexInk,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// The dotted arc behind the saved priorities (`.ps-tr`).
class PriArcPainter extends CustomPainter {
  const PriArcPainter({required this.center, required this.radius});

  final Offset center;
  final double radius;

  @override
  void paint(Canvas canvas, Size size) {
    final track = Paint()
      ..color = const Color(0xFFF6D3C4)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2;
    final rect = Rect.fromCircle(center: center, radius: radius);
    canvas.drawArc(rect, math.pi * 1.08, math.pi * 0.84, false, track);
    final dot = Paint()..color = const Color(0xFFF75620).withValues(alpha: .6);
    for (var i = 0; i <= 12; i++) {
      final a = math.pi * (1.1 + 0.8 * i / 12);
      canvas.drawCircle(
        center + Offset(math.cos(a), math.sin(a)) * radius,
        1.6,
        dot,
      );
    }
  }

  @override
  bool shouldRepaint(PriArcPainter oldDelegate) =>
      oldDelegate.center != center || oldDelegate.radius != radius;
}

/// The secondary outline button (`.btn.sec`).
class PriOutlineButton extends StatelessWidget {
  const PriOutlineButton({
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
    return Material(
      color: Colors.white,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: const BorderSide(color: Hz.line, width: 1.5),
      ),
      child: InkWell(
        key: buttonKey,
        borderRadius: BorderRadius.circular(16),
        onTap: onPressed,
        child: SizedBox(
          height: 54,
          child: Center(
            child: Text(
              homiziText(context, label),
              style: Hz.display.copyWith(
                fontSize: 16,
                fontWeight: FontWeight.w700,
                letterSpacing: -0.2,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// A soft radial glow (`.ph-glow`, `.ps-glow`).
class PriGlow extends StatelessWidget {
  const PriGlow({
    required this.width,
    required this.height,
    this.color = const Color(0xFFFFE1D4),
    super.key,
  });

  final double width;
  final double height;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: Container(
        width: width,
        height: height,
        decoration: BoxDecoration(
          gradient: RadialGradient(colors: [color, color.withValues(alpha: 0)]),
        ),
      ),
    );
  }
}
