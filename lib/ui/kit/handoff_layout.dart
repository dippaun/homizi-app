import 'package:flutter/material.dart';
import 'package:homizi/core/theme/homizi_colors.dart';
import 'package:homizi/core/theme/homizi_motion.dart';
import 'package:homizi/core/widgets/glass_surface.dart';
import 'package:homizi/core/widgets/homizi_back.dart';
import 'package:homizi/ui/kit/handoff_icons.dart';
import 'package:homizi/ui/kit/handoff_svg.dart';
import 'package:homizi/ui/kit/handoff_widgets.dart';
import 'package:homizi/ui/kit/homizi_loader.dart';

/// Shared phone layout from `docs/handoff/screens/*.html`.
///
/// Primary actions stay [HomiziColors.accent] (`#F47B0B`). The HTML sample
/// red `#D63E12` is not used. Sample names, cities and prices are not widgets
/// here; screens pass real values or omit the section.

const handoffTitle = TextStyle(
  fontFamily: 'PlusJakartaSans',
  fontWeight: FontWeight.w700,
  letterSpacing: -0.3,
  color: HomiziColors.ink,
  fontSize: 17,
);

const handoffHeadline = TextStyle(
  fontFamily: 'PlusJakartaSans',
  fontWeight: FontWeight.w700,
  letterSpacing: -0.3,
  color: HomiziColors.ink,
  fontSize: 24,
  height: 1.15,
);

const handoffSectionTitle = TextStyle(
  fontFamily: 'PlusJakartaSans',
  fontWeight: FontWeight.w700,
  letterSpacing: -0.3,
  color: HomiziColors.ink,
  fontSize: 18,
);

const handoffBody = TextStyle(
  fontFamily: 'Inter',
  fontSize: 15,
  fontWeight: FontWeight.w500,
  color: HomiziColors.ink,
  height: 1.35,
);

const handoffLabel = TextStyle(
  fontFamily: 'Inter',
  fontSize: 13,
  fontWeight: FontWeight.w500,
  color: HomiziColors.muted,
  height: 1.35,
);

/// Soft page with an optional top bar and a sticky bottom.
class HandoffScaffold extends StatelessWidget {
  const HandoffScaffold({
    required this.body,
    this.bar,
    this.bottom,
    this.backgroundColor = HomiziColors.soft,
    this.scaffoldKey,
    super.key,
  });

  final Widget body;
  final Widget? bar;
  final Widget? bottom;
  final Color backgroundColor;
  final Key? scaffoldKey;

  @override
  Widget build(BuildContext context) {
    final warm = backgroundColor == HomiziColors.soft;
    return Scaffold(
      key: scaffoldKey,
      backgroundColor: warm ? HomiziColors.meshPeach : backgroundColor,
      body: Column(
        children: [
          ?bar,
          Expanded(child: warm ? WarmMeshBackground(child: body) : body),
          ?bottom,
        ],
      ),
    );
  }
}

/// 56px bar from `.bar`: back, title, trailing.
class HandoffBar extends StatelessWidget {
  const HandoffBar({
    required this.title,
    this.subtitle,
    this.onBack,
    this.backKey,
    this.trailing,
    this.leading,
    this.backgroundColor = HomiziColors.glassStrong,
    this.showDivider = true,
    this.titleSize = 17,
    super.key,
  });

  final String title;
  final String? subtitle;
  final VoidCallback? onBack;
  final Key? backKey;
  final Widget? trailing;
  final Widget? leading;
  final Color backgroundColor;
  final bool showDivider;
  final double titleSize;

  @override
  Widget build(BuildContext context) {
    final top = MediaQuery.paddingOf(context).top;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: backgroundColor,
        border: showDivider
            ? const Border(bottom: BorderSide(color: HomiziColors.glassEdge))
            : null,
      ),
      child: Padding(
        padding: EdgeInsets.only(top: top),
        child: SizedBox(
          height: 56,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 8),
            child: Row(
              children: [
                if (leading != null)
                  leading!
                else if (onBack != null)
                  HandoffIconButton(
                    buttonKey: backKey,
                    label: 'Back',
                    mark: const HandoffSvg(HandoffIcons.chevronBack, size: 22),
                    onPressed: onBack,
                  )
                else
                  const SizedBox(width: 4),
                const SizedBox(width: 4),
                Expanded(
                  child: subtitle == null
                      ? Text(
                          title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: handoffTitle.copyWith(fontSize: titleSize),
                        )
                      : Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              title,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: handoffTitle.copyWith(fontSize: titleSize),
                            ),
                            Text(
                              subtitle!,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: handoffLabel.copyWith(fontSize: 12.5),
                            ),
                          ],
                        ),
                ),
                ?trailing,
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// 44×44 icon control from `.ib`.
class HandoffIconButton extends StatelessWidget {
  const HandoffIconButton({
    required this.label,
    required this.onPressed,
    this.mark,
    this.icon,
    this.buttonKey,
    this.filled = false,
    super.key,
  });

  final String label;
  final Widget? mark;
  final IconData? icon;
  final VoidCallback? onPressed;
  final Key? buttonKey;
  final bool filled;

  @override
  Widget build(BuildContext context) {
    final glyph =
        mark ??
        (icon == null
            ? const HandoffSvg(HandoffIcons.chevronBack, size: 22)
            : handoffGlyph(icon!, size: 22));
    return IconButton(
      key: buttonKey,
      tooltip: label,
      onPressed: onPressed,
      style: IconButton.styleFrom(
        minimumSize: const Size(44, 44),
        backgroundColor: filled ? HomiziColors.soft : HomiziColors.clear,
        foregroundColor: HomiziColors.ink,
      ),
      icon: glyph,
    );
  }
}

/// Pops, or opens the role home, matching [HomiziBackButton].
void handoffLeave(BuildContext context) => HomiziBackButton.leave(context);

/// 4px step fill. [progress] is 0 to 1.
class HandoffStepFill extends StatelessWidget {
  const HandoffStepFill({required this.progress, this.label, super.key});

  final double progress;
  final String? label;

  @override
  Widget build(BuildContext context) {
    final value = progress.clamp(0.0, 1.0);
    return Semantics(
      label: label,
      child: SizedBox(
        height: 4,
        width: double.infinity,
        child: ColoredBox(
          color: HomiziColors.line,
          child: Align(
            alignment: Alignment.centerLeft,
            child: FractionallySizedBox(
              widthFactor: value,
              child: const ColoredBox(color: HomiziColors.accent),
            ),
          ),
        ),
      ),
    );
  }
}

/// Column with 16px side padding and staggered [FadeUp] children.
class HandoffPage extends StatelessWidget {
  const HandoffPage({
    required this.children,
    this.padding = const EdgeInsets.fromLTRB(16, 14, 16, 24),
    this.gap = 12,
    this.controller,
    super.key,
  });

  final List<Widget> children;
  final EdgeInsets padding;
  final double gap;
  final ScrollController? controller;

  @override
  Widget build(BuildContext context) {
    return ListView(
      controller: controller,
      padding: padding,
      children: [
        for (var i = 0; i < children.length; i++) ...[
          if (i > 0) SizedBox(height: gap),
          FadeUp(
            delay: Duration(milliseconds: 60 * i.clamp(0, 5)),
            child: children[i],
          ),
        ],
      ],
    );
  }
}

/// White card, radius 16, hairline border, soft shadow.
class HandoffSection extends StatelessWidget {
  const HandoffSection({
    required this.child,
    this.padding = const EdgeInsets.all(14),
    this.onTap,
    this.sectionKey,
    super.key,
  });

  final Widget child;
  final EdgeInsets padding;
  final VoidCallback? onTap;
  final Key? sectionKey;

  @override
  Widget build(BuildContext context) {
    final radius = BorderRadius.circular(20);
    return DecoratedBox(
      decoration: glassCardDecoration(),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          key: sectionKey,
          onTap: onTap,
          borderRadius: radius,
          child: Padding(padding: padding, child: child),
        ),
      ),
    );
  }
}

/// A row inside a grouped card. Last row omits the divider.
class HandoffRow extends StatelessWidget {
  const HandoffRow({
    required this.title,
    this.subtitle,
    this.leading,
    this.trailing,
    this.onTap,
    this.rowKey,
    this.divider = true,
    super.key,
  });

  final String title;
  final String? subtitle;
  final Widget? leading;
  final Widget? trailing;
  final VoidCallback? onTap;
  final Key? rowKey;
  final bool divider;

  @override
  Widget build(BuildContext context) {
    return PressScale(
      child: InkWell(
        key: rowKey,
        onTap: onTap,
        child: Container(
          constraints: const BoxConstraints(minHeight: 56),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          decoration: BoxDecoration(
            border: divider
                ? const Border(bottom: BorderSide(color: Color(0xFFF1EFEB)))
                : null,
          ),
          child: Row(
            children: [
              if (leading != null) ...[leading!, const SizedBox(width: 12)],
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: handoffBody.copyWith(fontWeight: FontWeight.w700),
                    ),
                    if (subtitle != null && subtitle!.trim().isNotEmpty)
                      Text(
                        subtitle!,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: handoffLabel,
                      ),
                  ],
                ),
              ),
              if (trailing != null) ...[const SizedBox(width: 8), trailing!],
            ],
          ),
        ),
      ),
    );
  }
}

/// Grouped rows with one card chrome.
class HandoffRowGroup extends StatelessWidget {
  const HandoffRowGroup({required this.children, super.key});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    if (children.isEmpty) {
      return const SizedBox.shrink();
    }
    return HandoffSection(
      padding: EdgeInsets.zero,
      child: Column(children: children),
    );
  }
}

enum HandoffTone { neutral, success, roommate, caution, ink, accent }

/// Pill chip. Selected uses ink, not the HTML red.
class HandoffPill extends StatelessWidget {
  const HandoffPill({
    required this.label,
    this.tone = HandoffTone.neutral,
    this.icon,
    this.onTap,
    this.pillKey,
    super.key,
  });

  final String label;
  final HandoffTone tone;
  final IconData? icon;
  final VoidCallback? onTap;
  final Key? pillKey;

  @override
  Widget build(BuildContext context) =>
      onTap == null ? _pill(context) : PressScale(child: _pill(context));

  Widget _pill(BuildContext context) {
    final (bg, fg) = switch (tone) {
      HandoffTone.neutral => (HomiziColors.soft, const Color(0xFF3D444D)),
      HandoffTone.success => (HomiziColors.successWash, HomiziColors.success),
      HandoffTone.roommate => (
        HomiziColors.roommateWash,
        HomiziColors.roommate,
      ),
      HandoffTone.caution => (
        HomiziColors.cautionWash,
        const Color(0xFFC2410C),
      ),
      HandoffTone.ink => (HomiziColors.ink, HomiziColors.white),
      HandoffTone.accent => (HomiziColors.accent, HomiziColors.onPrimary),
    };
    final child = Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (icon != null) ...[
          Icon(icon, size: 14, color: fg),
          const SizedBox(width: 4),
        ],
        Text(
          label,
          style: TextStyle(
            fontFamily: 'Inter',
            fontSize: 13,
            fontWeight: FontWeight.w600,
            color: fg,
          ),
        ),
      ],
    );
    return AnimatedContainer(
      duration: HomiziMotion.of(context, HomiziMotion.select),
      curve: HomiziMotion.ease,
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Material(
        type: MaterialType.transparency,
        child: InkWell(
          key: pillKey,
          onTap: onTap,
          borderRadius: BorderRadius.circular(999),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
            child: child,
          ),
        ),
      ),
    );
  }
}

/// Coloured stat tile used on host, broker, hub and admin homes.
class HandoffStat extends StatelessWidget {
  const HandoffStat({
    required this.value,
    required this.label,
    required this.meaning,
    required this.icon,
    this.tone = HandoffTone.caution,
    super.key,
  });

  final String value;
  final String label;
  final IconTileMeaning meaning;
  final IconData icon;
  final HandoffTone tone;

  @override
  Widget build(BuildContext context) {
    // UI kit (Dec 2026): a white card with an orange icon tile, a big ink
    // number and a muted label. [tone] stays for callers.
    return FadeUp(
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: HomiziColors.white,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: HomiziColors.hairline),
          boxShadow: const [
            BoxShadow(
              color: HomiziColors.glassShadowSoft,
              blurRadius: 18,
              spreadRadius: -6,
              offset: Offset(0, 8),
            ),
          ],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            IconTile(icon: icon, meaning: meaning, label: label),
            const SizedBox(height: 10),
            Text(
              value,
              style: handoffTitle.copyWith(
                fontSize: 26,
                letterSpacing: -0.6,
                color: HomiziColors.ink,
              ),
            ),
            Text(
              label,
              style: const TextStyle(
                fontFamily: 'Inter',
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: HomiziColors.muted,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Two or three equal tabs on a grey track.
class HandoffTabs extends StatelessWidget {
  const HandoffTabs({
    required this.labels,
    required this.index,
    required this.onChanged,
    super.key,
  });

  final List<String> labels;
  final int index;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: HomiziColors.line,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        children: [
          for (var i = 0; i < labels.length; i++)
            Expanded(
              child: Material(
                color: i == index ? HomiziColors.white : HomiziColors.clear,
                borderRadius: BorderRadius.circular(9),
                elevation: i == index ? 1 : 0,
                shadowColor: const Color(0x1F171A21),
                child: InkWell(
                  onTap: () => onChanged(i),
                  borderRadius: BorderRadius.circular(9),
                  child: SizedBox(
                    height: 40,
                    child: Center(
                      child: Text(
                        labels[i],
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontFamily: 'Inter',
                          fontSize: 14,
                          fontWeight: FontWeight.w700,
                          color: i == index
                              ? HomiziColors.ink
                              : HomiziColors.muted,
                        ),
                      ),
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

class HandoffSearchBox extends StatelessWidget {
  const HandoffSearchBox({
    required this.hint,
    this.controller,
    this.onChanged,
    this.fieldKey,
    super.key,
  });

  final String hint;
  final TextEditingController? controller;
  final ValueChanged<String>? onChanged;
  final Key? fieldKey;

  @override
  Widget build(BuildContext context) {
    return TextField(
      key: fieldKey,
      controller: controller,
      onChanged: onChanged,
      style: handoffBody,
      decoration: InputDecoration(
        hintText: hint,
        hintStyle: handoffLabel.copyWith(fontSize: 15),
        prefixIcon: const Padding(
          padding: EdgeInsets.only(left: 12, right: 8),
          // A plain magnifier. The small drawn one read as a letter Q.
          child: Icon(Icons.search, size: 20, color: HomiziColors.logoOrange),
        ),
        prefixIconConstraints: const BoxConstraints(
          minWidth: 40,
          minHeight: 44,
        ),
        filled: true,
        fillColor: HomiziColors.white,
        contentPadding: const EdgeInsets.symmetric(horizontal: 12),
        constraints: const BoxConstraints(minHeight: 48),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: Color(0xFFE4E2DE), width: 1.5),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: Color(0xFFE4E2DE), width: 1.5),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: HomiziColors.accent, width: 1.5),
        ),
      ),
    );
  }
}

/// Soft info strip (`.nt`).
class HandoffBanner extends StatelessWidget {
  const HandoffBanner({
    required this.text,
    this.tone = HandoffTone.neutral,
    this.icon = Icons.notifications_none,
    super.key,
  });

  final String text;
  final HandoffTone tone;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    final (bg, fg, meaning) = switch (tone) {
      HandoffTone.caution => (
        HomiziColors.cautionWash,
        const Color(0xFFC2410C),
        IconTileMeaning.likes,
      ),
      HandoffTone.success => (
        HomiziColors.successWash,
        HomiziColors.success,
        IconTileMeaning.safety,
      ),
      HandoffTone.roommate => (
        HomiziColors.roommateWash,
        HomiziColors.roommate,
        IconTileMeaning.people,
      ),
      _ => (HomiziColors.soft, const Color(0xFF3D444D), IconTileMeaning.alerts),
    };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        children: [
          IconTile(
            icon: icon,
            meaning: meaning,
            label: text,
            glyph: HandoffSvg(
              switch (tone) {
                HandoffTone.caution => HandoffIcons.bell,
                HandoffTone.success => HandoffIcons.shield,
                HandoffTone.roommate => HandoffIcons.people,
                _ => HandoffIcons.bell,
              },
              size: 20,
              color: HomiziColors.white,
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              text,
              style: TextStyle(
                fontFamily: 'Inter',
                fontSize: 13.5,
                fontWeight: FontWeight.w600,
                color: fg,
                height: 1.35,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// White sticky footer with a top hairline.
class HandoffBottomBar extends StatelessWidget {
  const HandoffBottomBar({required this.child, super.key});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: const BoxDecoration(
        color: HomiziColors.white,
        border: Border(top: BorderSide(color: HomiziColors.line)),
      ),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
          child: child,
        ),
      ),
    );
  }
}

/// Primary button with the HTML shine sweep. The loop stops under reduced
/// motion, [TickerMode] off, and widget tests.
/// The HOMIZI primary button fill: a warm highlight in the top-left corner
/// over a deep orange diagonal, with a soft orange shadow.
const handoffCtaGradient = BoxDecoration(
  borderRadius: BorderRadius.all(Radius.circular(14)),
  gradient: LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [Color(0xFFE04A1A), Color(0xFFD63E12), Color(0xFFA82F0C)],
    stops: [0, 0.45, 1],
  ),
  boxShadow: [
    BoxShadow(color: Color(0x47D63E12), blurRadius: 18, offset: Offset(0, 8)),
  ],
);

/// The highlight laid over [handoffCtaGradient].
const handoffCtaGlow = BoxDecoration(
  borderRadius: BorderRadius.all(Radius.circular(14)),
  gradient: RadialGradient(
    center: Alignment.topLeft,
    radius: 1.2,
    colors: [Color(0x73FFB79C), Color(0x00FFB79C)],
    stops: [0, 0.55],
  ),
);

class HandoffCta extends StatelessWidget {
  const HandoffCta({
    required this.label,
    required this.onPressed,
    this.buttonKey,
    this.icon,
    this.busy = false,
    super.key,
  });

  final String label;
  final VoidCallback? onPressed;
  final Key? buttonKey;
  final IconData? icon;
  final bool busy;

  @override
  Widget build(BuildContext context) {
    return _Pressable(
      child: SizedBox(
        height: 52,
        width: double.infinity,
        child: Stack(
          fit: StackFit.expand,
          children: [
            Positioned.fill(
              child: DecoratedBox(
                decoration: onPressed == null || busy
                    ? BoxDecoration(
                        color: HomiziColors.accentDisabled,
                        borderRadius: BorderRadius.circular(14),
                      )
                    : handoffCtaGradient,
              ),
            ),
            if (onPressed != null && !busy)
              const Positioned.fill(
                child: IgnorePointer(
                  child: DecoratedBox(decoration: handoffCtaGlow),
                ),
              ),
            FilledButton(
              key: buttonKey,
              onPressed: busy ? null : onPressed,
              style: FilledButton.styleFrom(
                backgroundColor: Colors.transparent,
                foregroundColor: HomiziColors.onPrimary,
                disabledBackgroundColor: Colors.transparent,
                shadowColor: Colors.transparent,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
                textStyle: const TextStyle(
                  fontFamily: 'Inter',
                  fontWeight: FontWeight.w700,
                  fontSize: 16,
                ),
              ),
              child: busy
                  ? const SizedBox(
                      width: 22,
                      height: 22,
                      child: HomiziLoader(
                        size: 20,
                        color: HomiziColors.onPrimary,
                      ),
                    )
                  : Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        if (icon != null) ...[
                          Icon(icon, color: HomiziColors.onPrimary, size: 20),
                          const SizedBox(width: 8),
                        ],
                        Flexible(
                          child: Text(label, overflow: TextOverflow.ellipsis),
                        ),
                      ],
                    ),
            ),
            const Positioned.fill(
              child: IgnorePointer(child: HandoffButtonShine()),
            ),
          ],
        ),
      ),
    );
  }
}

class HandoffSecondaryCta extends StatelessWidget {
  const HandoffSecondaryCta({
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
    return _Pressable(
      child: SizedBox(
        height: 52,
        width: double.infinity,
        child: OutlinedButton(
          key: buttonKey,
          onPressed: onPressed,
          style: OutlinedButton.styleFrom(
            foregroundColor: HomiziColors.ink,
            side: const BorderSide(color: Color(0xFFD9D6D0), width: 1.5),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(14),
            ),
            textStyle: const TextStyle(
              fontFamily: 'Inter',
              fontWeight: FontWeight.w700,
              fontSize: 16,
            ),
          ),
          child: Text(label),
        ),
      ),
    );
  }
}

class _Pressable extends StatefulWidget {
  const _Pressable({required this.child});

  final Widget child;

  @override
  State<_Pressable> createState() => _PressableState();
}

class _PressableState extends State<_Pressable> {
  var _down = false;

  @override
  Widget build(BuildContext context) {
    final still = MediaQuery.disableAnimationsOf(context);
    return Listener(
      onPointerDown: still ? null : (_) => setState(() => _down = true),
      onPointerUp: still ? null : (_) => setState(() => _down = false),
      onPointerCancel: still ? null : (_) => setState(() => _down = false),
      child: AnimatedScale(
        scale: still || !_down ? 1 : 0.97,
        duration: still ? Duration.zero : const Duration(milliseconds: 80),
        child: widget.child,
      ),
    );
  }
}

/// Sheen that travels across a button. Idle when motion is off.
class HandoffButtonShine extends StatelessWidget {
  const HandoffButtonShine({super.key});

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: LayoutBuilder(
        builder: (context, constraints) {
          final height = constraints.maxHeight;
          final width = constraints.maxWidth;
          if (!height.isFinite ||
              !width.isFinite ||
              height <= 0 ||
              width <= 0) {
            return const SizedBox.shrink();
          }
          return ClipRRect(
            borderRadius: BorderRadius.circular(14),
            child: SizedBox(width: width, height: height, child: _shine()),
          );
        },
      ),
    );
  }

  Widget _shine() {
    return RepeatingAnimation(
      duration: const Duration(milliseconds: 3600),
      builder: (context, t) {
        // 0–60% holds at left -60%, then eases to 130%.
        final travel = t <= 0.6
            ? 0.0
            : Curves.easeInOut.transform((t - 0.6) / 0.4);
        final x = -0.6 + (1.3 - -0.6) * travel;
        return Align(
          alignment: Alignment(x, 0),
          child: FractionallySizedBox(
            widthFactor: 0.4,
            heightFactor: 1,
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  colors: [
                    HomiziColors.white.withValues(alpha: 0),
                    HomiziColors.white.withValues(alpha: 0.28),
                    HomiziColors.white.withValues(alpha: 0),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}

/// Pulsing dot. Still when motion is off.
class HandoffPulseDot extends StatelessWidget {
  const HandoffPulseDot({this.color = HomiziColors.accent, super.key});

  final Color color;

  @override
  Widget build(BuildContext context) {
    return RepeatingAnimation(
      builder: (context, t) {
        final leg = t < 0.5 ? t / 0.5 : (1 - t) / 0.5;
        final spread = 7 * Curves.easeInOut.transform(leg);
        return Container(
          width: 8,
          height: 8,
          decoration: BoxDecoration(
            color: color,
            shape: BoxShape.circle,
            boxShadow: [
              BoxShadow(
                color: color.withValues(alpha: 0.45 * (1 - spread / 7)),
                spreadRadius: spread,
              ),
            ],
          ),
        );
      },
    );
  }
}

/// Photo tile for a saved home. No photo means a soft wash, never a sample image.
class HandoffPhotoCard extends StatelessWidget {
  const HandoffPhotoCard({
    required this.title,
    required this.subtitle,
    required this.onTap,
    this.image,
    this.badge,
    this.onSave,
    this.saved = false,
    this.cardKey,
    super.key,
  });

  final String title;
  final String subtitle;
  final VoidCallback onTap;
  final Widget? image;
  final Widget? badge;
  final VoidCallback? onSave;
  final bool saved;
  final Key? cardKey;

  @override
  Widget build(BuildContext context) {
    return HandoffSection(
      sectionKey: cardKey,
      padding: EdgeInsets.zero,
      onTap: onTap,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SizedBox(
            height: 120,
            child: Stack(
              fit: StackFit.expand,
              children: [
                image ??
                    const DecoratedBox(
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                          colors: [Color(0xFFFFE7C2), Color(0xFFF6F5F3)],
                        ),
                      ),
                      child: Center(
                        child: HandoffSvg(
                          HandoffIcons.home,
                          size: 28,
                          color: HomiziColors.muted,
                        ),
                      ),
                    ),
                if (onSave != null)
                  Positioned(
                    top: 8,
                    right: 8,
                    child: Material(
                      color: HomiziColors.white,
                      shape: const CircleBorder(),
                      child: InkWell(
                        onTap: onSave,
                        customBorder: const CircleBorder(),
                        child: const SizedBox(
                          width: 32,
                          height: 32,
                          child: HandoffSvg(
                            HandoffIcons.heart,
                            size: 16,
                            color: HomiziColors.accent,
                          ),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(10),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: handoffBody.copyWith(
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                Text(
                  subtitle,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: handoffLabel.copyWith(fontSize: 12.5),
                ),
                if (badge != null) ...[const SizedBox(height: 6), badge!],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Area card: gradient wash, name, and a real count line.
class HandoffAreaCard extends StatelessWidget {
  const HandoffAreaCard({
    required this.name,
    required this.detail,
    required this.onTap,
    this.photo,
    this.cardKey,
    super.key,
  });

  final String name;
  final String detail;
  final VoidCallback onTap;
  final Widget? photo;
  final Key? cardKey;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: HomiziColors.ink,
      borderRadius: BorderRadius.circular(16),
      child: InkWell(
        key: cardKey,
        onTap: onTap,
        borderRadius: BorderRadius.circular(16),
        child: Ink(
          height: 130,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16),
            gradient: const LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [Color(0xFF6B5344), Color(0xFF171A21)],
            ),
          ),
          child: Stack(
            fit: StackFit.expand,
            children: [
              ?photo,
              const DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [Color(0x00171A21), Color(0xCC171A21)],
                    stops: [0.35, 1],
                  ),
                ),
              ),
              Align(
                alignment: Alignment.bottomLeft,
                child: Padding(
                  padding: const EdgeInsets.all(10),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        name,
                        style: handoffTitle.copyWith(
                          color: HomiziColors.white,
                          fontSize: 16,
                        ),
                      ),
                      Text(
                        detail,
                        style: handoffLabel.copyWith(
                          color: HomiziColors.white,
                          fontSize: 12,
                        ),
                      ),
                    ],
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

/// Browse-by-type tile.
class HandoffTypeTile extends StatelessWidget {
  const HandoffTypeTile({
    required this.label,
    required this.icon,
    required this.onTap,
    this.color = HomiziColors.accent,
    this.tileKey,
    super.key,
  });

  final String label;
  final IconData icon;
  final VoidCallback onTap;
  final Color color;
  final Key? tileKey;

  @override
  Widget build(BuildContext context) {
    return HandoffSection(
      sectionKey: tileKey,
      onTap: onTap,
      padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 4),
      child: Column(
        children: [
          Icon(icon, color: color, size: 24),
          const SizedBox(height: 6),
          Text(
            label,
            textAlign: TextAlign.center,
            style: const TextStyle(
              fontFamily: 'Inter',
              fontSize: 12.5,
              fontWeight: FontWeight.w600,
              color: HomiziColors.ink,
            ),
          ),
        ],
      ),
    );
  }
}

/// Chat bubble. [mine] is the sent side.
class HandoffBubble extends StatelessWidget {
  const HandoffBubble({required this.text, required this.mine, super.key});

  final String text;
  final bool mine;

  @override
  Widget build(BuildContext context) {
    return Align(
      alignment: mine ? Alignment.centerRight : Alignment.centerLeft,
      child: FadeUp(
        child: Container(
          constraints: const BoxConstraints(maxWidth: 290),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
          decoration: BoxDecoration(
            // Your messages in ink, theirs on white, each with a small
            // tail corner on its own side.
            color: mine ? HomiziColors.ink : HomiziColors.white,
            borderRadius: BorderRadius.only(
              topLeft: const Radius.circular(20),
              topRight: const Radius.circular(20),
              bottomLeft: Radius.circular(mine ? 20 : 6),
              bottomRight: Radius.circular(mine ? 6 : 20),
            ),
            border: mine ? null : Border.all(color: HomiziColors.line),
          ),
          child: Text(
            text,
            style: handoffBody.copyWith(
              fontSize: 14.5,
              color: mine ? HomiziColors.white : HomiziColors.ink,
            ),
          ),
        ),
      ),
    );
  }
}

/// Selected choice: orange border and a filled check.
class HandoffChoice extends StatelessWidget {
  const HandoffChoice({
    required this.title,
    required this.selected,
    required this.onTap,
    this.subtitle,
    this.leading,
    this.choiceKey,
    super.key,
  });

  final String title;
  final String? subtitle;
  final bool selected;
  final VoidCallback onTap;
  final Widget? leading;
  final Key? choiceKey;

  @override
  Widget build(BuildContext context) {
    return AnimatedContainer(
      duration: const Duration(milliseconds: 180),
      decoration: BoxDecoration(
        color: HomiziColors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: selected ? HomiziColors.accent : const Color(0xFFE4E2DE),
          width: selected ? 2.5 : 1.5,
        ),
        boxShadow: selected
            ? const [
                BoxShadow(
                  color: Color(0x2EF47B0B),
                  blurRadius: 12,
                  offset: Offset(0, 4),
                ),
              ]
            : null,
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          key: choiceKey,
          onTap: onTap,
          borderRadius: BorderRadius.circular(14),
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Row(
              children: [
                if (leading != null) ...[leading!, const SizedBox(width: 10)],
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title,
                        style: handoffBody.copyWith(
                          fontWeight: FontWeight.w700,
                          fontSize: 14.5,
                        ),
                      ),
                      if (subtitle != null)
                        Text(
                          subtitle!,
                          style: handoffLabel.copyWith(fontSize: 12),
                        ),
                    ],
                  ),
                ),
                HandoffSvg(
                  selected ? HandoffIcons.mark36 : HandoffIcons.radioOff,
                  size: 24,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
