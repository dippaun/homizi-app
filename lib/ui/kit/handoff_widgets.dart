import 'dart:async';

import 'package:flutter/material.dart';
import 'package:homizi/core/theme/homizi_colors.dart';
import 'package:homizi/core/theme/homizi_motion.dart';
import 'package:homizi/core/widgets/glass_surface.dart';
import 'package:homizi/ui/kit/handoff_svg.dart';

/// Meaning of a 40×40 gradient icon tile.
enum IconTileMeaning {
  home,
  chat,
  safety,
  people,
  likes,
  alerts,
  money,
  location,
}

/// Shared design-handoff widgets. Primary stays HOMIZI orange #F47B0B.
/// The HOMIZI picture (under assets/images/choice) shown for each icon an
/// [IconTile] is given. Icons not listed keep their glyph.
const iconTileArt = <IconData, String>{
  Icons.home_outlined: 'role_home',
  Icons.verified_outlined: 'scene_verified',
  Icons.verified_user_outlined: 'scene_verified',
  Icons.health_and_safety_outlined: 'scene_verified',
  Icons.person_outline: 'who_single',
  Icons.badge_outlined: 'who_single',
  Icons.people_outline: 'who_friends',
  Icons.favorite_border: 'who_couple',
  Icons.favorite: 'who_couple',
  Icons.lock_outline: 'step_rules',
  Icons.policy_outlined: 'step_rules',
  Icons.gavel: 'step_rules',
  Icons.description_outlined: 'step_rules',
  Icons.settings_outlined: 'step_rules',
  Icons.groups_outlined: 'glass_flatmates',
  Icons.apartment_outlined: 'role_pg',
  Icons.domain_outlined: 'role_pg',
  Icons.event_outlined: 'visit_yes',
  Icons.schedule_outlined: 'visit_yes',
  Icons.schedule: 'visit_yes',
  Icons.bedroom_parent_outlined: 'home_room',
  Icons.meeting_room_outlined: 'home_room',
  Icons.search: 'step_areas',
  Icons.place_outlined: 'step_areas',
  Icons.place: 'step_areas',
  Icons.home_repair_service_outlined: 'clean_help',
  Icons.handyman_outlined: 'clean_help',
  Icons.carpenter_outlined: 'clean_help',
  Icons.plumbing: 'clean_help',
  Icons.electrical_services_outlined: 'clean_help',
  Icons.format_paint_outlined: 'clean_help',
  Icons.cleaning_services_outlined: 'clean_help',
  Icons.pest_control_outlined: 'clean_help',
  Icons.chat_bubble_outline: 'scene_chat',
  Icons.support_agent_outlined: 'scene_chat',
  Icons.mail_outline: 'scene_chat',
  Icons.help_outline: 'scene_chat',
  Icons.workspace_premium_outlined: 'paid_both',
  Icons.star_outline: 'paid_both',
  Icons.payments_outlined: 'paid_tenant',
  Icons.currency_rupee: 'paid_tenant',
  Icons.savings_outlined: 'paid_tenant',
  Icons.calculate_outlined: 'paid_tenant',
  Icons.receipt_long_outlined: 'paid_owner',
  Icons.home_work_outlined: 'role_owner',
  Icons.add_home_outlined: 'role_owner',
  Icons.storefront_outlined: 'role_broker',
  Icons.handshake_outlined: 'role_broker',
  Icons.photo_camera_outlined: 'step_photo',
  Icons.kitchen_outlined: 'cook_myself',
  Icons.language: 'lang_english',
  Icons.local_shipping_outlined: 'home_house',
};

class IconTile extends StatelessWidget {
  const IconTile({
    required this.icon,
    required this.meaning,
    required this.label,
    this.glyph,
    super.key,
  });

  final IconData icon;
  final IconTileMeaning meaning;
  final String label;

  /// Exact handoff glyph. When set, it is drawn instead of [icon].
  final Widget? glyph;

  @override
  Widget build(BuildContext context) {
    // Dec 2026 design: a HOMIZI picture with no box behind it wherever one
    // fits the meaning. Other icons keep the calm orange glyph on a light
    // orange tile. [meaning] stays for callers.
    final art = glyph == null ? iconTileArt[icon] : null;
    if (art != null) {
      return Semantics(
        label: label,
        child: Image.asset(
          'assets/images/choice/$art.webp',
          width: 44,
          height: 44,
          fit: BoxFit.contain,
          excludeFromSemantics: true,
          errorBuilder: (_, _, _) => SizedBox(
            width: 44,
            height: 44,
            child: Center(
              child: handoffGlyph(icon, color: HomiziColors.primary),
            ),
          ),
        ),
      );
    }
    return Semantics(
      label: label,
      child: Container(
        width: 40,
        height: 40,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: HomiziColors.primaryTint,
          borderRadius: BorderRadius.circular(12),
        ),
        child: glyph ?? handoffGlyph(icon, color: HomiziColors.primary),
      ),
    );
  }
}

class RowTile extends StatelessWidget {
  const RowTile({
    required this.title,
    required this.onTap,
    this.subtitle,
    this.leading,
    this.trailing,
    super.key,
  });

  final String title;
  final String? subtitle;
  final Widget? leading;
  final Widget? trailing;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: HomiziColors.white,
      borderRadius: BorderRadius.circular(16),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(16),
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 44),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            child: Row(
              children: [
                if (leading != null) ...[leading!, const SizedBox(width: 12)],
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title,
                        style: const TextStyle(
                          color: HomiziColors.ink,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      if (subtitle != null && subtitle!.trim().isNotEmpty)
                        Text(
                          subtitle!,
                          style: const TextStyle(color: HomiziColors.muted),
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

class PrimaryButton extends StatelessWidget {
  const PrimaryButton({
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
    return PressScale(
      child: FilledButton(
        key: buttonKey,
        onPressed: onPressed,
        style: FilledButton.styleFrom(
          minimumSize: const Size.fromHeight(52),
          backgroundColor: HomiziColors.accent,
          foregroundColor: HomiziColors.onPrimary,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
          ),
        ),
        child: Text(label),
      ),
    );
  }
}

class SecondaryButton extends StatelessWidget {
  const SecondaryButton({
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
    return PressScale(
      child: OutlinedButton(
        key: buttonKey,
        onPressed: onPressed,
        style: OutlinedButton.styleFrom(
          minimumSize: const Size.fromHeight(52),
          foregroundColor: HomiziColors.ink,
          side: const BorderSide(color: HomiziColors.line),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
          ),
        ),
        child: Text(label),
      ),
    );
  }
}

class HomiziChip extends StatelessWidget {
  const HomiziChip({
    required this.label,
    required this.selected,
    required this.onSelected,
    super.key,
  });

  final String label;
  final bool selected;
  final ValueChanged<bool>? onSelected;

  @override
  Widget build(BuildContext context) {
    return FilterChip(
      label: Text(label),
      selected: selected,
      onSelected: onSelected,
      showCheckmark: false,
      selectedColor: HomiziColors.accentWash,
      backgroundColor: HomiziColors.white,
      side: const BorderSide(color: HomiziColors.line),
      labelStyle: const TextStyle(
        color: HomiziColors.ink,
        fontWeight: FontWeight.w600,
      ),
    );
  }
}

class StatCard extends StatelessWidget {
  const StatCard({required this.label, required this.value, super.key});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: glassCardDecoration(radius: 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            value,
            style: const TextStyle(
              color: HomiziColors.ink,
              fontSize: 22,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 4),
          Text(label, style: const TextStyle(color: HomiziColors.muted)),
        ],
      ),
    );
  }
}

class InfoNote extends StatelessWidget {
  const InfoNote({required this.text, this.caution = false, super.key});

  final String text;
  final bool caution;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: caution ? HomiziColors.cautionWash : HomiziColors.roommateWash,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Text(
        text,
        style: TextStyle(
          color: caution ? HomiziColors.caution : HomiziColors.roommate,
          height: 1.35,
        ),
      ),
    );
  }
}

/// Clears a toast when the route changes.
class HomiziToastRouteObserver extends NavigatorObserver {
  @override
  void didPush(Route<dynamic> route, Route<dynamic>? previousRoute) {
    HomiziToast.clear();
  }

  @override
  void didPop(Route<dynamic> route, Route<dynamic>? previousRoute) {
    HomiziToast.clear();
  }

  @override
  void didReplace({Route<dynamic>? newRoute, Route<dynamic>? oldRoute}) {
    HomiziToast.clear();
  }
}

/// Slide-in notice. It closes itself and also clears when the route changes.
abstract final class HomiziToast {
  static OverlayEntry? _entry;

  static void clear() {
    _entry?.remove();
    _entry = null;
  }

  static void show(BuildContext context, String message) {
    final text = message.trim();
    final overlay = Overlay.maybeOf(context);
    if (overlay == null || text.isEmpty) {
      return;
    }
    clear();
    late final OverlayEntry entry;
    entry = OverlayEntry(
      builder: (context) => _ToastBanner(
        message: text,
        onDone: () {
          if (identical(_entry, entry)) {
            clear();
          }
        },
      ),
    );
    _entry = entry;
    overlay.insert(entry);
  }
}

class _ToastBanner extends StatefulWidget {
  const _ToastBanner({required this.message, required this.onDone});

  final String message;
  final VoidCallback onDone;

  @override
  State<_ToastBanner> createState() => _ToastBannerState();
}

class _ToastBannerState extends State<_ToastBanner>
    with SingleTickerProviderStateMixin {
  late final AnimationController _motion;
  Timer? _hold;

  @override
  void initState() {
    super.initState();
    _motion = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 280),
    );
    _motion.forward();
    _hold = Timer(const Duration(milliseconds: 2800), () {
      if (!mounted) {
        return;
      }
      _motion.reverse().whenComplete(widget.onDone);
    });
  }

  @override
  void dispose() {
    _hold?.cancel();
    _motion.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final still = MediaQuery.disableAnimationsOf(context);
    return Positioned(
      left: 16,
      right: 16,
      top: MediaQuery.paddingOf(context).top + 12,
      child: AnimatedBuilder(
        animation: _motion,
        builder: (context, child) {
          final t = still ? 1.0 : _motion.value;
          return Opacity(
            opacity: t,
            child: Transform.translate(
              offset: Offset(0, (1 - t) * -16),
              child: child,
            ),
          );
        },
        child: _ToastCard(message: widget.message),
      ),
    );
  }
}

/// Saved and Liked show on deep orange with a heart; anything else on the
/// dark card. Both are rounded with a soft shadow.
class _ToastCard extends StatelessWidget {
  const _ToastCard({required this.message});

  final String message;

  @override
  Widget build(BuildContext context) {
    final lower = message.toLowerCase();
    final liked = lower.startsWith('saved') || lower.startsWith('liked');
    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(20),
        gradient: liked
            ? const LinearGradient(
                colors: [
                  HomiziColors.brandDeepRed,
                  HomiziColors.brandRedOrange,
                ],
              )
            : null,
        color: liked ? null : HomiziColors.ink,
        boxShadow: [
          BoxShadow(
            color: liked ? const Color(0x57CC3015) : HomiziColors.shadowStrong,
            blurRadius: 28,
            offset: const Offset(0, 12),
            spreadRadius: -6,
          ),
        ],
      ),
      child: Material(
        type: MaterialType.transparency,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(12, 10, 16, 10),
          child: Row(
            children: [
              Container(
                width: 32,
                height: 32,
                decoration: const BoxDecoration(
                  color: Color(0x29FFFFFF),
                  shape: BoxShape.circle,
                ),
                child: Icon(
                  liked ? Icons.favorite_rounded : Icons.info_outline_rounded,
                  size: 17,
                  color: HomiziColors.white,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  message,
                  style: const TextStyle(
                    color: HomiziColors.white,
                    fontWeight: FontWeight.w700,
                    fontSize: 14,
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

/// Slide-in notice used for every "Stays here" result in the screen flow.
void showHomiziToast(BuildContext context, String message) {
  final messenger = ScaffoldMessenger.maybeOf(context);
  messenger?.hideCurrentSnackBar();
  HomiziToast.show(context, message);
}

/// Handoff `rise`: 12px, 500ms, cubic-bezier(.2,.8,.2,1). Delay is 60ms per section.
class FadeUp extends StatefulWidget {
  const FadeUp({required this.child, this.delay = Duration.zero, super.key});

  final Widget child;
  final Duration delay;

  @override
  State<FadeUp> createState() => _FadeUpState();
}

class _FadeUpState extends State<FadeUp> with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  late final CurvedAnimation _curved;

  @override
  void initState() {
    super.initState();
    const rise = Duration(milliseconds: 500);
    final total = widget.delay + rise;
    final start = total.inMilliseconds == 0
        ? 0.0
        : widget.delay.inMilliseconds / total.inMilliseconds;
    _controller = AnimationController(vsync: this, duration: total);
    _curved = CurvedAnimation(
      parent: _controller,
      curve: Interval(start, 1, curve: const Cubic(0.2, 0.8, 0.2, 1)),
    );
    _controller.forward();
  }

  @override
  void dispose() {
    _curved.dispose();
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (MediaQuery.disableAnimationsOf(context)) {
      return widget.child;
    }
    return AnimatedBuilder(
      animation: _curved,
      builder: (context, child) {
        final t = _curved.value;
        return Opacity(
          opacity: t,
          child: Transform.translate(
            offset: Offset(0, 12 * (1 - t)),
            child: child,
          ),
        );
      },
      child: widget.child,
    );
  }
}

/// Handoff `pop`: scale from 0.85 with a slight overshoot.
class HandoffPop extends StatelessWidget {
  const HandoffPop({required this.child, super.key});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    if (MediaQuery.disableAnimationsOf(context)) {
      return child;
    }
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0.85, end: 1),
      duration: const Duration(milliseconds: 400),
      curve: const Cubic(0.3, 1.4, 0.5, 1),
      builder: (context, value, child) {
        return Opacity(
          opacity: ((value - 0.85) / 0.15).clamp(0.0, 1.0),
          child: Transform.scale(scale: value, child: child),
        );
      },
      child: child,
    );
  }
}

/// Looping handoff motion (`shine`, `pul`). Off when reduced motion is on
/// or [TickerMode] is disabled. Widget tests disable tickers, so the loop
/// does not keep `pumpAndSettle` running.
class RepeatingAnimation extends StatefulWidget {
  const RepeatingAnimation({
    required this.builder,
    this.duration = const Duration(milliseconds: 1800),
    super.key,
  });

  final Widget Function(BuildContext context, double t) builder;
  final Duration duration;

  @override
  State<RepeatingAnimation> createState() => _RepeatingAnimationState();
}

class _RepeatingAnimationState extends State<RepeatingAnimation>
    with SingleTickerProviderStateMixin {
  AnimationController? _controller;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final binding = WidgetsBinding.instance.runtimeType.toString();
    final tests = binding.contains('Test');
    final run =
        !tests &&
        TickerMode.valuesOf(context).enabled &&
        !MediaQuery.disableAnimationsOf(context);
    if (!run) {
      _controller?.stop();
      return;
    }
    final controller = _controller ??= AnimationController(
      vsync: this,
      duration: widget.duration,
    );
    if (!controller.isAnimating) {
      controller.repeat();
    }
  }

  @override
  void dispose() {
    _controller?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final controller = _controller;
    if (controller == null || !controller.isAnimating) {
      return widget.builder(context, 0);
    }
    return AnimatedBuilder(
      animation: controller,
      builder: (context, _) => widget.builder(context, controller.value),
    );
  }
}

/// Circular progress ring matching the handoff SVG dash animation.
class HandoffRing extends StatelessWidget {
  const HandoffRing({
    required this.progress,
    this.size = 70,
    this.color = HomiziColors.accent,
    this.trackColor = const Color(0xFFF1EFEB),
    super.key,
  });

  /// 0 to 1.
  final double progress;
  final double size;
  final Color color;

  /// Home and listing rings use `#F1EFEB`.
  final Color trackColor;

  @override
  Widget build(BuildContext context) {
    final still =
        MediaQuery.disableAnimationsOf(context) ||
        !TickerMode.valuesOf(context).enabled;
    final end = progress.clamp(0.0, 1.0);
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: still ? end : 0, end: end),
      duration: still ? Duration.zero : const Duration(milliseconds: 1100),
      curve: const Cubic(0.2, 0.8, 0.2, 1),
      builder: (context, value, _) {
        return CustomPaint(
          size: Size.square(size),
          painter: _RingPainter(
            progress: value,
            color: color,
            trackColor: trackColor,
          ),
        );
      },
    );
  }
}

class _RingPainter extends CustomPainter {
  const _RingPainter({
    required this.progress,
    required this.color,
    required this.trackColor,
  });

  final double progress;
  final Color color;
  final Color trackColor;

  @override
  void paint(Canvas canvas, Size size) {
    // Home ring is 4px on a 36px box.
    final stroke = size.width * (4 / 36);
    final rect = Offset.zero & size;
    final center = rect.center;
    final radius = (size.shortestSide - stroke) / 2;
    final track = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke
      ..color = trackColor;
    final arc = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke
      ..strokeCap = StrokeCap.round
      ..color = color;
    canvas.drawCircle(center, radius, track);
    canvas.drawArc(
      Rect.fromCircle(center: center, radius: radius),
      -1.5708,
      6.2832 * progress,
      false,
      arc,
    );
  }

  @override
  bool shouldRepaint(covariant _RingPainter oldDelegate) {
    return oldDelegate.progress != progress ||
        oldDelegate.color != color ||
        oldDelegate.trackColor != trackColor;
  }
}

/// Handoff `grow`: a bar scales up from its bottom edge.
class HandoffGrow extends StatelessWidget {
  const HandoffGrow({
    required this.child,
    this.delay = Duration.zero,
    super.key,
  });

  final Widget child;
  final Duration delay;

  @override
  Widget build(BuildContext context) {
    if (MediaQuery.disableAnimationsOf(context)) {
      return child;
    }
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: const Duration(milliseconds: 1000) + delay,
      curve: const Cubic(0.2, 0.8, 0.2, 1),
      builder: (context, value, child) {
        return Transform.scale(
          scaleY: value,
          alignment: Alignment.bottomCenter,
          child: child,
        );
      },
      child: child,
    );
  }
}

class PressScale extends StatefulWidget {
  const PressScale({required this.child, super.key});

  final Widget child;

  @override
  State<PressScale> createState() => _PressScaleState();
}

class _PressScaleState extends State<PressScale> {
  var _down = false;

  @override
  Widget build(BuildContext context) {
    final still = MediaQuery.disableAnimationsOf(context);
    return Listener(
      onPointerDown: still ? null : (_) => setState(() => _down = true),
      onPointerUp: still ? null : (_) => setState(() => _down = false),
      onPointerCancel: still ? null : (_) => setState(() => _down = false),
      child: AnimatedScale(
        scale: still || !_down ? 1 : HomiziMotion.pressScale,
        duration: still ? Duration.zero : HomiziMotion.press,
        curve: HomiziMotion.ease,
        child: widget.child,
      ),
    );
  }
}

/// One swipe deck. Drag rotates by dx/20 and shows LIKE, SKIP, or SAVE.
class HomiziSwipeDeck extends StatefulWidget {
  const HomiziSwipeDeck({
    required this.card,
    required this.onLike,
    required this.onSkip,
    this.onSave,
    super.key,
  });

  final Widget card;
  final VoidCallback onLike;
  final VoidCallback onSkip;
  final VoidCallback? onSave;

  @override
  State<HomiziSwipeDeck> createState() => _HomiziSwipeDeckState();
}

class _HomiziSwipeDeckState extends State<HomiziSwipeDeck> {
  Offset _drag = Offset.zero;

  void _end(DragEndDetails details) {
    final dx = _drag.dx;
    final up = _drag.dy < -80;
    setState(() => _drag = Offset.zero);
    if (up && widget.onSave != null) {
      widget.onSave!();
      showHomiziToast(context, 'Saved.');
      return;
    }
    if (dx > 80) {
      widget.onLike();
      showHomiziToast(context, 'Liked.');
      return;
    }
    if (dx < -80) {
      widget.onSkip();
      showHomiziToast(context, 'Skipped.');
    }
  }

  @override
  Widget build(BuildContext context) {
    final angle = _drag.dx / 20 * 0.017;
    final stamp = _drag.dy < -40
        ? 'SAVE'
        : _drag.dx > 24
        ? 'LIKE'
        : _drag.dx < -24
        ? 'SKIP'
        : '';
    return GestureDetector(
      onPanUpdate: (details) => setState(() => _drag += details.delta),
      onPanEnd: _end,
      child: Transform.translate(
        offset: _drag,
        child: Transform.rotate(
          angle: angle,
          child: Stack(
            children: [
              widget.card,
              if (stamp.isNotEmpty)
                Positioned(
                  top: 24,
                  left: stamp == 'SKIP' ? null : 24,
                  right: stamp == 'SKIP' ? 24 : null,
                  child: Semantics(
                    label: stamp,
                    child: Text(
                      stamp,
                      style: TextStyle(
                        color: stamp == 'LIKE'
                            ? HomiziColors.success
                            : stamp == 'SAVE'
                            ? HomiziColors.roommate
                            : HomiziColors.error,
                        fontSize: 28,
                        fontWeight: FontWeight.w800,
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

bool handoffMotionOff(BuildContext context) {
  final tests = WidgetsBinding.instance.runtimeType.toString().contains('Test');
  return tests ||
      !TickerMode.valuesOf(context).enabled ||
      MediaQuery.disableAnimationsOf(context);
}

/// Chat typing dots. `dot` is 1.2s ease-in-out, delays 0 / 150ms / 300ms.
/// 0% and 60–100% sit still; 30% lifts 3px.
class HandoffTypingDots extends StatelessWidget {
  const HandoffTypingDots({super.key});

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: 'Typing',
      child: SizedBox(
        width: 28,
        height: 14,
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            for (var i = 0; i < 3; i++)
              _TypingDot(delay: Duration(milliseconds: 150 * i)),
          ],
        ),
      ),
    );
  }
}

class _TypingDot extends StatelessWidget {
  const _TypingDot({required this.delay});

  final Duration delay;

  @override
  Widget build(BuildContext context) {
    return RepeatingAnimation(
      duration: const Duration(milliseconds: 1200),
      builder: (context, t) {
        final shifted = (t - delay.inMilliseconds / 1200) % 1;
        final y = _dotLift(shifted);
        return Transform.translate(
          offset: Offset(0, y),
          child: const DecoratedBox(
            decoration: BoxDecoration(
              color: HomiziColors.muted,
              shape: BoxShape.circle,
            ),
            child: SizedBox(width: 6, height: 6),
          ),
        );
      },
    );
  }
}

double _dotLift(double t) {
  if (t <= 0.3) {
    return -3 * Curves.easeInOut.transform(t / 0.3);
  }
  if (t <= 0.6) {
    return -3 * (1 - Curves.easeInOut.transform((t - 0.3) / 0.3));
  }
  return 0;
}

/// Home deck nudge: 3s ease-in-out, two passes, then still.
class HandoffNudge extends StatefulWidget {
  const HandoffNudge({required this.child, super.key});

  final Widget child;

  @override
  State<HandoffNudge> createState() => _HandoffNudgeState();
}

class _HandoffNudgeState extends State<HandoffNudge>
    with SingleTickerProviderStateMixin {
  AnimationController? _controller;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (handoffMotionOff(context)) {
      _controller?.stop();
      return;
    }
    final controller = _controller ??= AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 3000),
    );
    if (!controller.isAnimating && controller.value == 0) {
      controller.repeat(count: 2);
    }
  }

  @override
  void dispose() {
    _controller?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final controller = _controller;
    if (controller == null || handoffMotionOff(context)) {
      return widget.child;
    }
    return AnimatedBuilder(
      animation: controller,
      builder: (context, child) {
        final moved = _nudge(controller.value);
        return Transform.translate(
          offset: Offset(moved.$1, 0),
          child: Transform.rotate(
            angle: moved.$2 * 3.1415926535 / 180,
            child: child,
          ),
        );
      },
      child: widget.child,
    );
  }
}

(double, double) _nudge(double t) {
  double mix(double a, double b, double u) {
    return a + (b - a) * Curves.easeInOut.transform(u.clamp(0, 1));
  }

  if (t < 0.2) {
    final u = t / 0.2;
    return (mix(0, 18, u), mix(0, 2, u));
  }
  if (t < 0.4) {
    final u = (t - 0.2) / 0.2;
    return (mix(18, -18, u), mix(2, -2, u));
  }
  if (t < 0.6) {
    final u = (t - 0.4) / 0.2;
    return (mix(-18, 0, u), mix(-2, 0, u));
  }
  return (0, 0);
}

/// KYC scan line. 2.2s ease-in-out, 0 and 100% at the top, 50% at 70px.
class HandoffScanLine extends StatelessWidget {
  const HandoffScanLine({super.key});

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: 'ID card being checked',
      child: SizedBox(
        width: 130,
        height: 90,
        child: RepeatingAnimation(
          duration: const Duration(milliseconds: 2200),
          builder: (context, t) {
            final leg = t < 0.5 ? t / 0.5 : (1 - t) / 0.5;
            final y = 70 * Curves.easeInOut.transform(leg);
            return Stack(
              children: [
                Positioned.fill(
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      color: HomiziColors.white,
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: HomiziColors.ink, width: 2.5),
                    ),
                  ),
                ),
                Positioned(
                  left: 2,
                  top: 6 + y,
                  child: const SizedBox(
                    width: 126,
                    height: 3,
                    child: ColoredBox(color: Color(0xFF16803C)),
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}

/// Ring under a map pin. Spreads from 0.3 to 1 and fades, over 2.4s.
class HandoffPinRing extends StatelessWidget {
  const HandoffPinRing({super.key});

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: RepeatingAnimation(
        duration: const Duration(milliseconds: 2400),
        builder: (context, t) {
          final scale = 0.3 + 0.7 * t;
          return Opacity(
            opacity: 0.6 * (1 - t),
            child: Transform.scale(
              scale: scale,
              child: Container(
                width: 36,
                height: 36,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: HomiziColors.primary.withValues(alpha: 0.35),
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}

/// Office pin. Drops 30px in 800ms with a slight overshoot, over a pulsing ring.
class HandoffPinDrop extends StatelessWidget {
  const HandoffPinDrop({required this.child, super.key});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final still = handoffMotionOff(context);
    return Stack(
      alignment: Alignment.center,
      clipBehavior: Clip.none,
      children: [
        const HandoffPinRing(),
        TweenAnimationBuilder<double>(
          tween: Tween(begin: still ? 1 : 0, end: 1),
          duration: still ? Duration.zero : const Duration(milliseconds: 800),
          curve: const Cubic(0.3, 1.5, 0.5, 1),
          builder: (context, t, child) {
            final travel = t.clamp(0.0, 1.0);
            return Opacity(
              opacity: travel,
              child: Transform.translate(
                offset: Offset(0, -30 * (1 - travel)),
                child: child,
              ),
            );
          },
          child: child,
        ),
      ],
    );
  }
}

/// OTP caret. `car` is 1s steps(1): visible, then hidden from 50%.
class HandoffCaret extends StatelessWidget {
  const HandoffCaret({super.key});

  @override
  Widget build(BuildContext context) {
    return RepeatingAnimation(
      duration: const Duration(milliseconds: 1000),
      builder: (context, t) {
        return Opacity(
          opacity: t < 0.5 ? 1 : 0,
          child: Container(
            key: const Key('otp-caret'),
            width: 2,
            height: 26,
            color: HomiziColors.accent,
          ),
        );
      },
    );
  }
}

/// Confirmation tick drawn along its stroke.
class DrawnTick extends StatefulWidget {
  const DrawnTick({this.size = 72, this.color = HomiziColors.white, super.key});

  final double size;
  final Color color;

  @override
  State<DrawnTick> createState() => _DrawnTickState();
}

class _DrawnTickState extends State<DrawnTick>
    with SingleTickerProviderStateMixin {
  late final AnimationController _motion = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 700),
  );
  var _started = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) {
      return;
    }
    _started = true;
    if (handoffMotionOff(context)) {
      _motion.value = 1;
    } else {
      _motion.forward();
    }
  }

  @override
  void dispose() {
    _motion.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _motion,
      builder: (context, _) {
        return CustomPaint(
          size: Size.square(widget.size),
          painter: _TickPainter(progress: _motion.value, color: widget.color),
        );
      },
    );
  }
}

class _TickPainter extends CustomPainter {
  const _TickPainter({required this.progress, required this.color});

  final double progress;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final path = Path()
      ..moveTo(size.width * 0.18, size.height * 0.52)
      ..lineTo(size.width * 0.4, size.height * 0.74)
      ..lineTo(size.width * 0.82, size.height * 0.28);
    final metric = path.computeMetrics().first;
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = size.width * 0.08
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    canvas.drawPath(metric.extractPath(0, metric.length * progress), paint);
  }

  @override
  bool shouldRepaint(covariant _TickPainter oldDelegate) {
    return oldDelegate.progress != progress || oldDelegate.color != color;
  }
}
