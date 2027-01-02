import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:homizi/core/theme/homizi_colors.dart';
import 'package:homizi/ui/design/hz.dart';

/// The looks a toast can take, from Toasts.dc.html.
enum HomiziToastKind {
  /// A HOMIZI picture with a bold line and a muted detail, on white.
  done,

  /// Saved or liked: deep orange with a heart and an Undo pill.
  saved,

  /// A picture over a thin orange progress bar.
  progress,

  /// Light red with a red tile and a Retry chip.
  error,

  /// A small peach pill with a picture.
  tip,
}

/// Guesses the look from the words, so every existing call gets the right
/// toast without naming a kind.
HomiziToastKind homiziToastKindFor(String message) {
  final lower = message.trim().toLowerCase();
  const errors = [
    "couldn't",
    'could not',
    "can't",
    'cannot',
    'did not',
    "didn't",
    'not saved',
    'were not',
    'was not',
    'failed',
    'error',
    'try again',
    'check the connection',
    'check your internet',
    'went wrong',
    'unable',
    'no internet',
  ];
  if (errors.any(lower.contains)) {
    return HomiziToastKind.error;
  }
  if (lower.startsWith('saved to') ||
      lower.startsWith('liked') ||
      lower == 'saved.' ||
      lower == 'saved') {
    return HomiziToastKind.saved;
  }
  if (lower.endsWith('…') ||
      lower.endsWith('...') ||
      lower.startsWith('uploading') ||
      lower.startsWith('sending')) {
    return HomiziToastKind.progress;
  }
  if (lower.startsWith('pick ') ||
      lower.startsWith('add ') ||
      lower.startsWith('still needed') ||
      lower.startsWith('sign in')) {
    return HomiziToastKind.tip;
  }
  return HomiziToastKind.done;
}

/// The HOMIZI picture (assets/images/choice) that fits the words.
String homiziToastArtFor(String message, HomiziToastKind kind) {
  final lower = message.toLowerCase();
  bool has(List<String> words) => words.any(lower.contains);
  if (has(['visit'])) {
    return 'visit_yes';
  }
  if (has(['match', 'flatmate', 'homi house', 'invite'])) {
    return 'glass_flatmates';
  }
  if (has(['chat', 'message', 'hello', 'interest', 'enquir', 'lead'])) {
    return 'scene_chat';
  }
  if (has(['photo', 'crop', 'upload'])) {
    return 'step_photo';
  }
  if (has(['copied', 'link', 'code', 'share'])) {
    return 'who_friends';
  }
  if (has(['priorit', 'preference', 'search', 'area'])) {
    return 'step_areas';
  }
  if (has(['verif', 'kyc', 'aadhaar', 'approved'])) {
    return 'scene_verified';
  }
  if (has(['publish', 'live', 'listing', 'post', 'draft', 'home', 'flat'])) {
    return 'glass_2bhk';
  }
  return switch (kind) {
    HomiziToastKind.saved => 'glass_2bhk',
    HomiziToastKind.progress => 'step_photo',
    HomiziToastKind.tip => 'step_rules',
    _ => 'scene_verified',
  };
}

/// Shows the HOMIZI toast: it slides down from the top and leaves on its own.
///
/// [kind] and [art] are guessed from [message] when left out. [detail] is the
/// muted second line.
void showHomiziToast(
  BuildContext context,
  String message, {
  String? detail,
  HomiziToastKind? kind,
  String? art,
  String? actionLabel,
  VoidCallback? onAction,
  Duration? duration,
}) {
  if (context.mounted) {
    ScaffoldMessenger.maybeOf(context)?.hideCurrentSnackBar();
  }
  HomiziToast.show(
    context,
    message,
    detail: detail,
    kind: kind,
    art: art,
    actionLabel: actionLabel,
    onAction: onAction,
    duration: duration,
  );
}

/// One toast's words and look.
@immutable
class HomiziToastData {
  const HomiziToastData({
    required this.title,
    required this.kind,
    required this.art,
    this.detail,
    this.actionLabel,
    this.onAction,
    this.duration = const Duration(seconds: 4),
  });

  factory HomiziToastData.from(
    String message, {
    String? detail,
    HomiziToastKind? kind,
    String? art,
    String? actionLabel,
    VoidCallback? onAction,
    Duration? duration,
  }) {
    final text = message.trim();
    final look = kind ?? homiziToastKindFor(text);
    final more = detail?.trim();
    return HomiziToastData(
      title: text,
      detail: more == null || more.isEmpty ? null : more,
      kind: look,
      art: art ?? homiziToastArtFor(text, look),
      actionLabel: actionLabel,
      onAction: onAction,
      duration: duration ?? const Duration(seconds: 4),
    );
  }

  final String title;
  final String? detail;
  final HomiziToastKind kind;
  final String art;
  final String? actionLabel;
  final VoidCallback? onAction;
  final Duration duration;
}

/// Shows one toast at a time, above every page and sheet.
abstract final class HomiziToast {
  static OverlayEntry? _entry;
  static OverlayState? _overlay;
  static DateTime? _shownAt;

  /// Removes the toast that is showing, if any.
  static void clear() {
    final entry = _entry;
    final overlay = _overlay;
    _entry = null;
    _overlay = null;
    if (entry != null && overlay != null && overlay.mounted) {
      entry.remove();
    }
    HomiziToastHost._live?._hide();
  }

  /// Clears a toast that has been up for a while. A toast shown just before
  /// a page change ("Published", then Home) stays for the new page.
  static void clearStale() {
    final at = _shownAt;
    if (at == null ||
        DateTime.now().difference(at) > const Duration(milliseconds: 700)) {
      clear();
    }
  }

  static void show(
    BuildContext context,
    String message, {
    String? detail,
    HomiziToastKind? kind,
    String? art,
    String? actionLabel,
    VoidCallback? onAction,
    Duration? duration,
  }) {
    if (message.trim().isEmpty) {
      return;
    }
    final data = HomiziToastData.from(
      message,
      detail: detail,
      kind: kind,
      art: art,
      actionLabel: actionLabel,
      onAction: onAction,
      duration: duration,
    );
    clear();
    _shownAt = DateTime.now();
    final host = HomiziToastHost._live;
    if (host != null && host.mounted) {
      host._show(data);
      return;
    }
    if (!context.mounted) {
      return;
    }
    final overlay = Overlay.maybeOf(context, rootOverlay: true);
    if (overlay == null) {
      return;
    }
    late final OverlayEntry entry;
    entry = OverlayEntry(
      builder: (context) => HomiziToastBanner(
        data: data,
        onDone: () {
          if (identical(_entry, entry)) {
            clear();
          }
        },
      ),
    );
    _entry = entry;
    _overlay = overlay;
    overlay.insert(entry);
  }
}

/// Holds the toast layer over the whole app, so a toast stays when the page
/// under it changes. Put it in `MaterialApp.builder`.
class HomiziToastHost extends StatefulWidget {
  const HomiziToastHost({required this.child, super.key});

  final Widget child;

  static _HomiziToastHostState? _live;

  @override
  State<HomiziToastHost> createState() => _HomiziToastHostState();
}

class _HomiziToastHostState extends State<HomiziToastHost> {
  HomiziToastData? _data;
  var _serial = 0;

  @override
  void initState() {
    super.initState();
    HomiziToastHost._live = this;
  }

  @override
  void dispose() {
    if (identical(HomiziToastHost._live, this)) {
      HomiziToastHost._live = null;
    }
    super.dispose();
  }

  void _show(HomiziToastData data) {
    _safely(() {
      _serial++;
      _data = data;
    });
  }

  void _hide() {
    if (_data != null) {
      _safely(() => _data = null);
    }
  }

  /// Route changes can clear a toast while a frame is building; the change
  /// then waits for the end of that frame.
  void _safely(VoidCallback change) {
    if (!mounted) {
      return;
    }
    final phase = SchedulerBinding.instance.schedulerPhase;
    if (phase == SchedulerPhase.persistentCallbacks) {
      SchedulerBinding.instance.addPostFrameCallback((_) {
        if (mounted) {
          setState(change);
        }
      });
      return;
    }
    setState(change);
  }

  @override
  Widget build(BuildContext context) {
    final data = _data;
    final serial = _serial;
    return Stack(
      fit: StackFit.expand,
      children: [
        widget.child,
        if (data != null)
          HomiziToastBanner(
            key: ValueKey<int>(serial),
            data: data,
            onDone: () {
              if (mounted && serial == _serial) {
                setState(() => _data = null);
              }
            },
          ),
      ],
    );
  }
}

/// Slides the card down from the top, holds it, then slides it away.
class HomiziToastBanner extends StatefulWidget {
  const HomiziToastBanner({
    required this.data,
    required this.onDone,
    super.key,
  });

  final HomiziToastData data;
  final VoidCallback onDone;

  @override
  State<HomiziToastBanner> createState() => _HomiziToastBannerState();
}

class _HomiziToastBannerState extends State<HomiziToastBanner>
    with SingleTickerProviderStateMixin {
  late final AnimationController _motion;
  Timer? _hold;

  @override
  void initState() {
    super.initState();
    _motion = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 420),
      reverseDuration: const Duration(milliseconds: 220),
    );
    _motion.forward();
    _hold = Timer(widget.data.duration, _leave);
  }

  void _leave() {
    _hold?.cancel();
    if (!mounted) {
      return;
    }
    _motion.reverse().whenComplete(() {
      if (mounted) {
        widget.onDone();
      }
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
    final still = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    final width = MediaQuery.maybeSizeOf(context)?.width ?? 390;
    final side = width > 520 ? (width - 480) / 2 : 16.0;
    final data = widget.data;
    Widget card = HomiziToastCard(
      data: data,
      onAction: data.onAction == null
          ? null
          : () {
              _leave();
              data.onAction!();
            },
    );
    if (data.kind == HomiziToastKind.tip) {
      card = Center(child: card);
    }
    return Positioned(
      left: side,
      right: side,
      top: (MediaQuery.maybePaddingOf(context)?.top ?? 0) + 12,
      child: Semantics(
        liveRegion: true,
        container: true,
        child: AnimatedBuilder(
          animation: _motion,
          builder: (context, child) {
            final t = still
                ? 1.0
                : Curves.easeOutBack.transform(_motion.value.clamp(0.0, 1.0));
            return Opacity(
              opacity: _motion.value.clamp(0.0, 1.0),
              child: Transform.translate(
                offset: Offset(0, (1 - t) * -16),
                child: Transform.scale(scale: 0.94 + 0.06 * t, child: child),
              ),
            );
          },
          child: Dismissible(
            key: const ValueKey<String>('homizi-toast'),
            direction: DismissDirection.up,
            onDismissed: (_) => widget.onDone(),
            child: card,
          ),
        ),
      ),
    );
  }
}

/// The toast card itself, as drawn on Toasts.dc.html.
class HomiziToastCard extends StatelessWidget {
  const HomiziToastCard({required this.data, this.onAction, super.key});

  final HomiziToastData data;
  final VoidCallback? onAction;

  static const _shadow = [
    BoxShadow(
      color: Color(0x1A172033),
      blurRadius: 28,
      offset: Offset(0, 12),
      spreadRadius: -4,
    ),
  ];

  @override
  Widget build(BuildContext context) {
    return Material(
      key: const ValueKey<String>('homizi-toast-card'),
      type: MaterialType.transparency,
      child: switch (data.kind) {
        HomiziToastKind.saved => _saved(),
        HomiziToastKind.error => _error(),
        HomiziToastKind.tip => _tip(),
        _ => _done(),
      },
    );
  }

  Widget _title(Color color, {double size = 14}) => Text(
    data.title,
    maxLines: 4,
    overflow: TextOverflow.ellipsis,
    style: TextStyle(
      fontFamily: 'Inter',
      fontWeight: FontWeight.w700,
      fontSize: size,
      height: 1.3,
      color: color,
    ),
  );

  Widget? _detail(Color color) => data.detail == null
      ? null
      : Padding(
          padding: const EdgeInsets.only(top: 2),
          child: Text(
            data.detail!,
            maxLines: 3,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontFamily: 'Inter',
              fontSize: 12,
              height: 1.35,
              color: color,
            ),
          ),
        );

  Widget _pill({
    required String label,
    required Color background,
    required Color foreground,
  }) {
    return Padding(
      padding: const EdgeInsets.only(left: 10),
      child: GestureDetector(
        key: const ValueKey<String>('homizi-toast-action'),
        behavior: HitTestBehavior.opaque,
        onTap: onAction,
        child: Container(
          constraints: const BoxConstraints(minHeight: 32),
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
          decoration: BoxDecoration(
            color: background,
            borderRadius: BorderRadius.circular(99),
          ),
          child: Text(
            label,
            style: TextStyle(
              fontFamily: 'Inter',
              fontWeight: FontWeight.w800,
              fontSize: 13,
              color: foreground,
            ),
          ),
        ),
      ),
    );
  }

  /// Done and In progress: picture, bold line, muted detail, on white.
  Widget _done() {
    final detail = _detail(Hz.muted);
    return Container(
      padding: const EdgeInsets.fromLTRB(12, 12, 14, 12),
      decoration: BoxDecoration(
        color: HomiziColors.white,
        borderRadius: BorderRadius.circular(20),
        boxShadow: _shadow,
      ),
      child: Row(
        children: [
          HzArt(data.art, size: 48),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _title(Hz.ink),
                ?detail,
                if (data.kind == HomiziToastKind.progress) const _UploadBar(),
              ],
            ),
          ),
          if (data.actionLabel != null)
            _pill(
              label: data.actionLabel!,
              background: Hz.wash,
              foreground: Hz.accent,
            ),
        ],
      ),
    );
  }

  /// Saved to Likes: deep orange, white words, a white Undo pill and the
  /// bar that shows how long Undo stays.
  Widget _saved() {
    final detail = _detail(const Color(0xEBFFFFFF));
    return ClipRRect(
      borderRadius: BorderRadius.circular(20),
      child: DecoratedBox(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            colors: [HomiziColors.brandDeepRed, HomiziColors.brandRedOrange],
          ),
          boxShadow: [
            BoxShadow(
              color: Color(0x57CC3015),
              blurRadius: 34,
              offset: Offset(0, 16),
              spreadRadius: -6,
            ),
          ],
        ),
        child: Stack(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(10, 10, 12, 12),
              child: Row(
                children: [
                  Container(
                    width: 44,
                    height: 44,
                    decoration: BoxDecoration(
                      color: HomiziColors.white,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    alignment: Alignment.center,
                    child: HzArt(data.art, size: 38),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            const Icon(
                              Icons.favorite_rounded,
                              size: 15,
                              color: HomiziColors.white,
                            ),
                            const SizedBox(width: 6),
                            Flexible(child: _title(HomiziColors.white)),
                          ],
                        ),
                        ?detail,
                      ],
                    ),
                  ),
                  if (data.actionLabel != null)
                    _pill(
                      label: data.actionLabel!,
                      background: HomiziColors.white,
                      foreground: HomiziColors.brandDeepRed,
                    ),
                ],
              ),
            ),
            if (data.actionLabel != null)
              Positioned(
                left: 0,
                right: 0,
                bottom: 0,
                child: _Countdown(duration: data.duration),
              ),
          ],
        ),
      ),
    );
  }

  /// Something went wrong: light red, red tile, red line, Retry chip.
  Widget _error() {
    final lower = '${data.title} ${data.detail ?? ''}'.toLowerCase();
    final offline =
        lower.contains('internet') ||
        lower.contains('connection') ||
        lower.contains('offline') ||
        lower.contains('network');
    final detail = _detail(Hz.muted);
    return Container(
      padding: const EdgeInsets.fromLTRB(12, 12, 14, 12),
      decoration: BoxDecoration(
        color: const Color(0xFFFFF5F4),
        borderRadius: BorderRadius.circular(20),
        boxShadow: _shadow,
      ),
      child: Row(
        children: [
          Container(
            width: 38,
            height: 38,
            decoration: BoxDecoration(
              color: Hz.danger,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(
              offline ? Icons.wifi_off_rounded : Icons.error_outline_rounded,
              size: 19,
              color: HomiziColors.white,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [_title(Hz.danger), ?detail],
            ),
          ),
          if (data.actionLabel != null)
            _pill(
              label: data.actionLabel!,
              background: Hz.danger,
              foreground: HomiziColors.white,
            ),
        ],
      ),
    );
  }

  /// Tip: a small peach pill with a picture.
  Widget _tip() {
    return Container(
      padding: const EdgeInsets.fromLTRB(12, 6, 14, 6),
      decoration: BoxDecoration(
        color: Hz.wash,
        borderRadius: BorderRadius.circular(99),
        boxShadow: const [
          BoxShadow(
            color: Color(0x1A172033),
            blurRadius: 22,
            offset: Offset(0, 10),
            spreadRadius: -4,
          ),
        ],
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          HzArt(data.art, size: 34),
          const SizedBox(width: 10),
          Flexible(
            child: Text(
              data.title,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                fontFamily: 'Inter',
                fontWeight: FontWeight.w600,
                fontSize: 13,
                height: 1.3,
                color: Hz.ink,
              ),
            ),
          ),
          if (data.actionLabel != null)
            _pill(
              label: data.actionLabel!,
              background: HomiziColors.white,
              foreground: Hz.accent,
            ),
        ],
      ),
    );
  }
}

/// `.upb`: the thin orange bar under an In progress toast.
class _UploadBar extends StatelessWidget {
  const _UploadBar();

  @override
  Widget build(BuildContext context) {
    final still = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    return Padding(
      padding: const EdgeInsets.only(top: 7),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(4),
        child: Container(
          height: 4,
          color: const Color(0xFFF0EBE6),
          alignment: Alignment.centerLeft,
          child: TweenAnimationBuilder<double>(
            tween: Tween(begin: still ? 0.66 : 0, end: 0.66),
            duration: const Duration(milliseconds: 1400),
            curve: const Cubic(0.22, 1, 0.36, 1),
            builder: (context, value, _) => FractionallySizedBox(
              widthFactor: value,
              child: const DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    colors: [HomiziColors.brandDeepOrange, Hz.accent],
                  ),
                ),
                child: SizedBox.expand(),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// `.cd`: the white line that shrinks while Undo stays.
class _Countdown extends StatelessWidget {
  const _Countdown({required this.duration});

  final Duration duration;

  @override
  Widget build(BuildContext context) {
    final still = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 1, end: still ? 1 : 0),
      duration: duration,
      builder: (context, value, _) => Align(
        alignment: Alignment.centerLeft,
        child: FractionallySizedBox(
          widthFactor: value,
          child: const SizedBox(
            height: 3,
            child: ColoredBox(color: Color(0xD9FFFFFF)),
          ),
        ),
      ),
    );
  }
}
