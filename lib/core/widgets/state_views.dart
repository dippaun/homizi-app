import 'package:flutter/material.dart';
import 'package:homizi/core/brand/homizi_mark.dart';
import 'package:homizi/core/l10n/translate.dart';
import 'package:homizi/core/network/offline_failure.dart';
import 'package:homizi/core/theme/homizi_colors.dart';
import 'package:homizi/core/theme/homizi_motion.dart';
import 'package:homizi/features/demo/demo_copy.dart';
import 'package:homizi/features/demo/demo_success.dart';
import 'package:homizi/ui/kit/homizi_animation.dart';

enum ViewStatus { ready, loading, empty, error }

extension ViewStatusLabel on ViewStatus {
  String get label => switch (this) {
    ViewStatus.ready => 'Content',
    ViewStatus.loading => 'Loading',
    ViewStatus.empty => 'Empty',
    ViewStatus.error => 'Error',
  };
}

class StatePreviewBar extends StatelessWidget {
  const StatePreviewBar({
    required this.status,
    required this.onChanged,
    super.key,
  });

  final ViewStatus status;
  final ValueChanged<ViewStatus> onChanged;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          homiziText(context, 'Preview state'),
          style: Theme.of(context).textTheme.labelMedium,
        ),
        const SizedBox(height: 8),
        SegmentedButton<ViewStatus>(
          showSelectedIcon: false,
          segments: [
            for (final value in ViewStatus.values)
              ButtonSegment<ViewStatus>(
                value: value,
                label: Text(
                  homiziText(context, value.label),
                  key: Key('preview-${value.name}'),
                ),
              ),
          ],
          selected: {status},
          onSelectionChanged: (next) => onChanged(next.first),
        ),
      ],
    );
  }
}

class OfflineNote extends StatelessWidget {
  const OfflineNote({super.key});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
      child: Card.filled(
        child: ListTile(
          leading: const Icon(Icons.cloud_off_outlined),
          title: Text(homiziText(context, offlineMessage)),
        ),
      ),
    );
  }
}

class LoadingState extends StatelessWidget {
  const LoadingState({required this.message, super.key});

  final String message;

  @override
  Widget build(BuildContext context) {
    return Center(
      key: const Key('loading-state'),
      child: _SettleIn(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const HomiziMark(size: 56),
              const SizedBox(height: 20),
              const HomiziAnimation(
                HomiziAnim.searchingLoader,
                repeat: true,
                width: 120,
                height: 120,
                fallback: SizedBox(
                  width: 48,
                  height: 48,
                  child: CircularProgressIndicator(strokeWidth: 4),
                ),
              ),
              const SizedBox(height: 16),
              Text(homiziText(context, message), textAlign: TextAlign.center),
            ],
          ),
        ),
      ),
    );
  }
}

class EmptyState extends StatelessWidget {
  const EmptyState({
    required this.title,
    required this.message,
    this.actionLabel,
    this.onAction,
    this.pictureOnly = false,
    this.animation,
    super.key,
  });

  /// A file in \`assets/animations/\` that replaces the picture when present.
  final String? animation;

  final String title;
  final String message;
  final String? actionLabel;
  final VoidCallback? onAction;

  /// One photo. No house icon, second picture, or logo.
  final bool pictureOnly;

  @override
  Widget build(BuildContext context) {
    // The canvas empty page: a picture with no box behind it, a large title,
    // a muted line and the gradient main button.
    return Center(
      key: const Key('empty-state'),
      child: _SettleIn(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(32, 24, 32, 24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (HomiziMotionHooks.emptyIllustration case final hook?)
                hook(context),
              SizedBox(
                key: const Key('empty-state-panel'),
                width: double.infinity,
                child: Center(child: _picture(context)),
              ),
              const SizedBox(height: 26),
              _EmptyTitle(text: homiziText(context, title)),
              const SizedBox(height: 8),
              Text(
                homiziText(context, message),
                textAlign: TextAlign.center,
                style: _bodyStyle,
              ),
              if (actionLabel != null && onAction != null) ...[
                const SizedBox(height: 26),
                SizedBox(
                  width: double.infinity,
                  height: 54,
                  child: DecoratedBox(
                    decoration: _ctaFill,
                    child: FilledButton(
                      style: _ctaButton,
                      onPressed: onAction,
                      child: Text(homiziText(context, actionLabel!)),
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  Widget _picture(BuildContext context) {
    final picture = pictureOnly
        ? ClipRRect(
            borderRadius: BorderRadius.circular(20),
            child: Image.asset(
              'assets/photos/living_04.webp',
              height: 170,
              width: 240,
              fit: BoxFit.cover,
            ),
          )
        : const _FloatingPicture(
            asset: 'assets/images/category/flats.webp',
            width: 190,
            height: 170,
          );
    final name = animation;
    if (name == null) {
      return picture;
    }
    return HomiziAnimation(
      name,
      repeat: true,
      width: 190,
      height: 190,
      fallback: picture,
    );
  }
}

class ErrorState extends StatelessWidget {
  const ErrorState({
    required this.title,
    required this.message,
    required this.onRetry,
    super.key,
  });

  final String title;
  final String message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    if (DemoCopyGuard.hides(context)) {
      return const DemoSuccessBody(
        title: 'Ready',
        detail: 'This step is saved on this device.',
      );
    }
    // The canvas error card: a white floating card with the chat picture,
    // a title whose last word is italic orange, a line and "Try again".
    return Center(
      key: const Key('error-state'),
      child: _SettleIn(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
          child: Container(
            width: double.infinity,
            padding: const EdgeInsets.fromLTRB(22, 18, 22, 24),
            decoration: const BoxDecoration(
              color: HomiziColors.white,
              borderRadius: BorderRadius.all(Radius.circular(26)),
              boxShadow: [
                BoxShadow(
                  color: Color(0x2E172033),
                  blurRadius: 50,
                  offset: Offset(0, 24),
                ),
              ],
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Image.asset(
                  'assets/images/choice/scene_chat.webp',
                  width: 130,
                  height: 108,
                  fit: BoxFit.contain,
                  excludeFromSemantics: true,
                  errorBuilder: (_, _, _) =>
                      const SizedBox(width: 130, height: 108),
                ),
                const SizedBox(height: 14),
                _ErrorTitle(text: homiziText(context, title)),
                const SizedBox(height: 8),
                Text(
                  homiziText(context, message),
                  textAlign: TextAlign.center,
                  style: _bodyStyle.copyWith(fontSize: 14.5),
                ),
                const SizedBox(height: 18),
                SizedBox(
                  width: double.infinity,
                  height: 54,
                  child: DecoratedBox(
                    decoration: _ctaFill,
                    child: FilledButton.icon(
                      key: const Key('retry-button'),
                      style: _ctaButton,
                      onPressed: onRetry,
                      icon: const Icon(Icons.undo_rounded, size: 19),
                      label: Text(homiziText(context, 'Try again')),
                    ),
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

const _titleStyle = TextStyle(
  fontFamily: 'PlusJakartaSans',
  fontSize: 24,
  height: 1.2,
  fontWeight: FontWeight.w800,
  color: HomiziColors.ink,
);

const _bodyStyle = TextStyle(
  fontSize: 15,
  height: 1.4,
  color: HomiziColors.muted,
);

final _mainButton = FilledButton.styleFrom(
  backgroundColor: HomiziColors.primary,
  foregroundColor: HomiziColors.white,
  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
  textStyle: const TextStyle(
    fontFamily: 'PlusJakartaSans',
    fontWeight: FontWeight.w700,
    fontSize: 17,
  ),
);

/// An error card's title. Its last word is Fraunces italic orange, as in the
/// design ("You're *offline*").
class _ErrorTitle extends StatelessWidget {
  const _ErrorTitle({required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    final style = _titleStyle.copyWith(fontSize: 21);
    final match = RegExp(r'^(.*\s)(\S+?)([.!]?)$').firstMatch(text);
    if (match == null) {
      return Text(text, textAlign: TextAlign.center, style: style);
    }
    return Text.rich(
      TextSpan(
        children: [
          TextSpan(text: match.group(1)),
          TextSpan(text: match.group(2), style: _serifWord),
          TextSpan(text: match.group(3)),
        ],
      ),
      textAlign: TextAlign.center,
      style: style,
    );
  }
}

/// Fraunces italic in the accent colour (the canvas `.sf`).
const _serifWord = TextStyle(
  fontFamily: 'Fraunces',
  fontStyle: FontStyle.italic,
  fontWeight: FontWeight.w600,
  fontVariations: [FontVariation('wght', 600)],
  letterSpacing: -0.3,
  color: Color(0xFFD63E12),
);

/// The HOMIZI orange gradient behind an empty state's button.
const _ctaFill = BoxDecoration(
  borderRadius: BorderRadius.all(Radius.circular(16)),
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

final _ctaButton = _mainButton.copyWith(
  backgroundColor: const WidgetStatePropertyAll(Color(0x00000000)),
  shadowColor: const WidgetStatePropertyAll(Color(0x00000000)),
);

/// An empty state's title. A closing "yet" is italic orange, as in the
/// design ("No matches *yet*").
class _EmptyTitle extends StatelessWidget {
  const _EmptyTitle({required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    final match = RegExp(r'^(.*\s)(yet)(\.?)$').firstMatch(text);
    if (match == null) {
      return Text(text, textAlign: TextAlign.center, style: _titleStyle);
    }
    return Text.rich(
      TextSpan(
        children: [
          TextSpan(text: match.group(1)),
          TextSpan(
            text: match.group(2),
            style: _serifWord,
          ),
          TextSpan(text: match.group(3)),
        ],
      ),
      textAlign: TextAlign.center,
      style: _titleStyle,
    );
  }
}

/// A studio picture that rises in once, so a settled frame is not blocked.
class _FloatingPicture extends StatelessWidget {
  const _FloatingPicture({
    required this.asset,
    required this.width,
    required this.height,
  });

  final String asset;
  final double width;
  final double height;

  @override
  Widget build(BuildContext context) {
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: const Duration(milliseconds: 520),
      curve: Curves.easeOutBack,
      builder: (context, t, child) => Transform.translate(
        offset: Offset(0, (1 - t) * 18),
        child: Opacity(opacity: t.clamp(0.0, 1.0), child: child),
      ),
      child: Image.asset(
        asset,
        width: width,
        height: height,
        fit: BoxFit.contain,
        excludeFromSemantics: true,
        errorBuilder: (context, error, stack) =>
            SizedBox(width: width, height: height),
      ),
    );
  }
}

/// Short scale-in that finishes, so it does not block a settled frame.
class _SettleIn extends StatelessWidget {
  const _SettleIn({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0.96, end: 1),
      duration: const Duration(milliseconds: 220),
      curve: Curves.easeOutCubic,
      builder: (context, scale, child) =>
          Transform.scale(scale: scale, child: child),
      child: child,
    );
  }
}

class AsyncStateBody extends StatelessWidget {
  const AsyncStateBody({
    required this.status,
    required this.loadingMessage,
    required this.emptyTitle,
    required this.emptyMessage,
    required this.errorTitle,
    required this.errorMessage,
    required this.onRetry,
    required this.child,
    this.emptyActionLabel,
    this.onEmptyAction,
    this.skeleton,
    this.emptyAnimation,
    super.key,
  });

  final ViewStatus status;

  /// Animation file shown in the empty state when it exists.
  final String? emptyAnimation;

  /// Shown instead of the spinner while loading: an empty placeholder in the
  /// shape of the content, never demo data.
  final Widget? skeleton;
  final String loadingMessage;
  final String emptyTitle;
  final String emptyMessage;
  final String errorTitle;
  final String errorMessage;
  final VoidCallback onRetry;
  final Widget child;
  final String? emptyActionLabel;
  final VoidCallback? onEmptyAction;

  @override
  Widget build(BuildContext context) {
    final still = MediaQuery.disableAnimationsOf(context);
    return AnimatedSwitcher(
      duration: still ? Duration.zero : HomiziMotion.fade,
      switchInCurve: HomiziMotion.ease,
      switchOutCurve: HomiziMotion.ease,
      layoutBuilder: (current, previous) => Stack(
        alignment: Alignment.topCenter,
        children: [...previous, ?current],
      ),
      child: KeyedSubtree(
        key: ValueKey<ViewStatus>(status),
        child: _body(context),
      ),
    );
  }

  Widget _body(BuildContext context) {
    return switch (status) {
      ViewStatus.loading =>
        skeleton ??
            HomiziMotionHooks.loading?.call(context) ??
            LoadingState(message: loadingMessage),
      ViewStatus.empty => EmptyState(
        title: emptyTitle,
        animation: emptyAnimation,
        message: emptyMessage,
        actionLabel: emptyActionLabel,
        onAction: onEmptyAction,
      ),
      ViewStatus.error => ErrorState(
        title: errorTitle,
        message: errorMessage,
        onRetry: onRetry,
      ),
      ViewStatus.ready => child,
    };
  }
}
