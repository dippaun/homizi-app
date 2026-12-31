import 'package:flutter/material.dart';
import 'package:homizi/core/l10n/translate.dart';
import 'package:homizi/ui/design/hz.dart';

/// Canvas parts for the one-page home brief (Requirement.dc.html).

/// `.sh`: a section heading, with its picture when the canvas has one.
class HzReqHead extends StatelessWidget {
  const HzReqHead({required this.title, this.subtitle, this.art, super.key});

  final String title;
  final String? subtitle;
  final String? art;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        if (art != null) ...[
          SizedBox(
            width: 46,
            height: 40,
            // The repo art has a clear margin the canvas crops away.
            child: Transform.scale(
              scale: 1.3,
              child: Image.asset(
                'assets/images/choice/$art.webp',
                fit: BoxFit.contain,
                excludeFromSemantics: true,
                errorBuilder: (_, _, _) => const SizedBox.shrink(),
              ),
            ),
          ),
          const SizedBox(width: 12),
        ],
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Semantics(
                header: true,
                child: Text(
                  homiziText(context, title),
                  style: const TextStyle(
                    fontFamily: 'PlusJakartaSans',
                    color: Hz.ink,
                    fontSize: 17,
                    fontWeight: FontWeight.w800,
                    letterSpacing: -0.25,
                  ),
                ),
              ),
              if (subtitle != null) ...[
                const SizedBox(height: 1),
                Text(
                  homiziText(context, subtitle!),
                  style: const TextStyle(
                    color: Hz.muted,
                    fontSize: 12.5,
                    height: 1.35,
                  ),
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }
}

/// `.sec2`: one question of the brief, 22 below the one before it.
class HzReqSection extends StatelessWidget {
  const HzReqSection({
    required this.title,
    required this.children,
    this.subtitle,
    this.art,
    this.error,
    this.errorKey,
    super.key,
  });

  final String title;
  final String? subtitle;
  final String? art;
  final List<Widget> children;
  final String? error;
  final Key? errorKey;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: 22),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          HzReqHead(title: title, subtitle: subtitle, art: art),
          ...children,
          if (error != null) ...[
            const SizedBox(height: 8),
            Text(
              error!,
              key: errorKey,
              style: const TextStyle(
                color: Color(0xFFB3261E),
                fontSize: 12.5,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ],
      ),
    );
  }
}

/// A smaller label inside a section, for a second question.
class HzReqSub extends StatelessWidget {
  const HzReqSub(this.text, {super.key});

  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: 16),
      child: Text(
        homiziText(context, text),
        style: const TextStyle(
          color: Hz.ink,
          fontSize: 13,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }
}

/// `.achs` / `.pcs`: a wrap of chips 12 below its heading.
class HzReqWrap extends StatelessWidget {
  const HzReqWrap({required this.children, super.key});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: 12),
      child: Wrap(spacing: 8, runSpacing: 8, children: children),
    );
  }
}

/// `.ach`: a multi-choice chip with a round tick; navy when chosen.
class HzReqChip extends StatelessWidget {
  const HzReqChip({
    required this.label,
    required this.selected,
    required this.onTap,
    super.key,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      selected: selected,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 220),
          height: 38,
          padding: const EdgeInsets.fromLTRB(10, 0, 14, 0),
          decoration: BoxDecoration(
            color: selected ? Hz.ink : Colors.white,
            borderRadius: BorderRadius.circular(99),
            border: Border.all(
              color: selected ? Hz.ink : const Color(0xFFE2DCD6),
              width: 1.5,
            ),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 18,
                height: 18,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: selected ? Hz.orange : Colors.transparent,
                  border: Border.all(
                    color: selected ? Hz.orange : const Color(0xFFD8D1CA),
                    width: 1.5,
                  ),
                ),
                child: selected
                    ? const Icon(
                        Icons.check_rounded,
                        size: 12,
                        color: Colors.white,
                      )
                    : null,
              ),
              const SizedBox(width: 6),
              Text(
                homiziText(context, label),
                style: TextStyle(
                  color: selected ? Colors.white : Hz.ink,
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// `.pc`: a one-of-many pill; orange when chosen.
class HzReqPill extends StatelessWidget {
  const HzReqPill({
    required this.label,
    required this.selected,
    required this.onTap,
    super.key,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      selected: selected,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 220),
          height: 40,
          padding: const EdgeInsets.symmetric(horizontal: 14.5),
          decoration: BoxDecoration(
            color: selected ? Hz.accent : Colors.white,
            borderRadius: BorderRadius.circular(99),
            border: Border.all(
              color: selected ? Hz.accent : const Color(0xFFE2DCD6),
              width: 1.5,
            ),
            boxShadow: selected
                ? const [
                    BoxShadow(
                      color: Color(0x40D63E12),
                      blurRadius: 14,
                      offset: Offset(0, 6),
                    ),
                  ]
                : null,
          ),
          // A row, not an aligned box, so the pill is as wide as its label.
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                homiziText(context, label),
                style: TextStyle(
                  color: selected ? Colors.white : Hz.ink,
                  fontSize: 13.5,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// `.tc`: a picture tile for the kind of home; the art lifts when chosen.
class HzReqTile extends StatelessWidget {
  const HzReqTile({
    required this.art,
    required this.title,
    required this.subtitle,
    required this.selected,
    required this.onTap,
    super.key,
  });

  final String art;
  final String title;
  final String subtitle;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      selected: selected,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(12, 10, 12, 12),
          child: Stack(
            clipBehavior: Clip.none,
            children: [
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  AnimatedScale(
                    duration: const Duration(milliseconds: 300),
                    // 1.34 crops the art's clear margin, as the canvas does.
                    scale: selected ? 1.45 : 1.34,
                    child: SizedBox(
                      height: 78,
                      width: double.infinity,
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          boxShadow: selected
                              ? const [
                                  BoxShadow(
                                    color: Color(0x2EF75620),
                                    blurRadius: 18,
                                    offset: Offset(0, 8),
                                    spreadRadius: -8,
                                  ),
                                ]
                              : null,
                        ),
                        child: Image.asset(
                          'assets/images/choice/$art.webp',
                          fit: BoxFit.contain,
                          excludeFromSemantics: true,
                          errorBuilder: (_, _, _) => const SizedBox.shrink(),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    homiziText(context, title),
                    style: TextStyle(
                      fontFamily: 'PlusJakartaSans',
                      color: selected ? const Color(0xFFCC3015) : Hz.ink,
                      fontSize: 14,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    homiziText(context, subtitle),
                    style: const TextStyle(
                      color: Hz.muted,
                      fontSize: 11.5,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ],
              ),
              Positioned(
                right: -2,
                top: 0,
                child: AnimatedScale(
                  duration: const Duration(milliseconds: 300),
                  scale: selected ? 1 : 0,
                  child: Container(
                    width: 22,
                    height: 22,
                    decoration: const BoxDecoration(
                      color: Hz.orange,
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(
                      Icons.check_rounded,
                      size: 13,
                      color: Colors.white,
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

/// A plain on/off row inside a section.
class HzReqToggle extends StatelessWidget {
  const HzReqToggle({
    required this.label,
    required this.value,
    required this.onChanged,
    this.switchKey,
    super.key,
  });

  final String label;
  final bool value;
  final ValueChanged<bool> onChanged;
  final Key? switchKey;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: 10),
      child: MergeSemantics(
        child: Row(
          children: [
            Expanded(
              child: Text(
                homiziText(context, label),
                style: const TextStyle(
                  color: Hz.ink,
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
            HzSwitch(key: switchKey, value: value, onChanged: onChanged),
          ],
        ),
      ),
    );
  }
}

/// One part of the live brief sentence; [strong] parts are the answers.
class HzBriefPart {
  const HzBriefPart(this.text, {this.strong = false});

  final String text;
  final bool strong;
}

/// `.lb`: the live brief card. The sentence holds only real answers. The
/// count and bar are the owners and brokers that match ([matching] of the
/// city's, as [percent]); both hide while the server has no count.
class HzReqLiveBrief extends StatelessWidget {
  const HzReqLiveBrief({
    required this.parts,
    this.matching,
    this.percent,
    super.key,
  });

  final List<HzBriefPart> parts;

  /// Owners and brokers whose homes or areas fit, from the server.
  final int? matching;

  /// [matching] as a share of the city's owners and brokers, 0 to 100.
  final int? percent;

  @override
  Widget build(BuildContext context) {
    final count = matching;
    final share = ((percent ?? 0) / 100).clamp(0.0, 1.0);
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 14),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: const Color(0xFFF6DDD1)),
        gradient: const LinearGradient(
          begin: Alignment(-0.6, -1),
          end: Alignment(0.6, 1),
          colors: [Color(0xFFFFF6F1), Colors.white],
          stops: [0, 0.8],
        ),
        boxShadow: const [
          BoxShadow(
            color: Color(0x1AD63E12),
            blurRadius: 30,
            offset: Offset(0, 14),
          ),
        ],
      ),
      child: ClipRect(
        child: Stack(
          clipBehavior: Clip.none,
          children: [
            Positioned(
              right: -50,
              bottom: -60,
              child: Container(
                width: 200,
                height: 160,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: RadialGradient(
                    colors: [
                      Hz.orange.withValues(alpha: 0.16),
                      Hz.orange.withValues(alpha: 0),
                    ],
                  ),
                ),
              ),
            ),
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      width: 7,
                      height: 7,
                      decoration: const BoxDecoration(
                        color: Color(0xFF3BD07A),
                        shape: BoxShape.circle,
                      ),
                    ),
                    const SizedBox(width: 6),
                    Text(
                      homiziText(context, 'Live brief').toUpperCase(),
                      style: const TextStyle(
                        color: Color(0xFFCC3015),
                        fontSize: 10.5,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 1.5,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 250),
                  child: Text.rich(
                    TextSpan(
                      children: [
                        for (final part in parts)
                          TextSpan(
                            text: part.text,
                            style: part.strong
                                ? const TextStyle(
                                    color: Hz.ink,
                                    fontWeight: FontWeight.w800,
                                    decoration: TextDecoration.underline,
                                    decorationColor: Color(0x47F75620),
                                    decorationThickness: 5,
                                  )
                                : null,
                          ),
                      ],
                    ),
                    key: const Key('requirement-brief-line'),
                    style: const TextStyle(
                      fontFamily: 'PlusJakartaSans',
                      color: Color(0xFF3A4356),
                      fontSize: 15,
                      fontWeight: FontWeight.w500,
                      height: 1.5,
                    ),
                  ),
                ),
                if (count != null) ...[
                  const SizedBox(height: 14),
                  Row(
                    key: const Key('requirement-reach'),
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Expanded(
                        child: Text.rich(
                          TextSpan(
                            children: [
                              TextSpan(
                                text: '$count ',
                                style: const TextStyle(
                                  fontFamily: 'PlusJakartaSans',
                                  color: Hz.accent,
                                  fontSize: 18,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                              TextSpan(
                                text: homiziText(
                                  context,
                                  'owners and brokers match',
                                ),
                              ),
                            ],
                          ),
                          style: const TextStyle(
                            color: Hz.muted,
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                      Padding(
                        padding: const EdgeInsets.only(bottom: 2),
                        child: Text(
                          '${percent ?? 0}%',
                          key: const Key('requirement-strength'),
                          style: const TextStyle(
                            color: Hz.muted,
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  ClipRRect(
                    key: const Key('requirement-progress'),
                    borderRadius: BorderRadius.circular(6),
                    child: Stack(
                      children: [
                        Container(height: 6, color: const Color(0xFFF3E6DE)),
                        AnimatedFractionallySizedBox(
                          duration: const Duration(milliseconds: 500),
                          curve: Curves.easeOutCubic,
                          widthFactor: share,
                          child: Container(
                            height: 6,
                            decoration: const BoxDecoration(
                              borderRadius: BorderRadius.all(
                                Radius.circular(6),
                              ),
                              gradient: LinearGradient(
                                colors: [Color(0xFFF75620), Color(0xFFFFB08F)],
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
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
