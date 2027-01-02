import 'dart:async';

import 'package:flutter/material.dart';
import 'package:homizi/core/l10n/translate.dart';
import 'package:homizi/core/theme/homizi_colors.dart';
import 'package:homizi/ui/kit/homizi_loader.dart';

/// How long the loader stays up after it appears, so a fast reply does not flash.
const matchLoaderMin = Duration(milliseconds: 1200);

/// Time left before [matchLoaderMin] has passed. Zero once the wait is over.
Duration matchLoaderHoldLeft(DateTime started, DateTime now) {
  final left = matchLoaderMin - now.difference(started);
  if (left <= Duration.zero) {
    return Duration.zero;
  }
  return left;
}

/// Waits only for the remainder of [matchLoaderMin]. A slow load is not extended.
Future<void> holdMatchReveal(DateTime started) {
  final left = matchLoaderHoldLeft(started, DateTime.now());
  if (left == Duration.zero) {
    return Future<void>.value();
  }
  return Future<void>.delayed(left);
}

enum HomiziAiKind { homes, roommates }

/// Keeps [child] hidden until loading has finished and [matchLoaderMin] has passed.
///
/// A load that is already over the minimum shows [child] on the next frame.
class HomiziAiMatchGate extends StatefulWidget {
  const HomiziAiMatchGate({
    required this.loading,
    required this.kind,
    required this.child,
    super.key,
  });

  final bool loading;
  final HomiziAiKind kind;
  final Widget child;

  @override
  State<HomiziAiMatchGate> createState() => _HomiziAiMatchGateState();
}

class _HomiziAiMatchGateState extends State<HomiziAiMatchGate> {
  DateTime? _started;
  Timer? _release;
  var _show = false;

  @override
  void initState() {
    super.initState();
    if (widget.loading) {
      _started = DateTime.now();
      _show = true;
    }
  }

  @override
  void didUpdateWidget(covariant HomiziAiMatchGate oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.loading) {
      _release?.cancel();
      _started ??= DateTime.now();
      _show = true;
      return;
    }
    if (!_show) {
      return;
    }
    final left = matchLoaderHoldLeft(
      _started ?? DateTime.now(),
      DateTime.now(),
    );
    if (left == Duration.zero) {
      _show = false;
      _started = null;
      return;
    }
    _release?.cancel();
    _release = Timer(left, () {
      if (!mounted) {
        return;
      }
      setState(() {
        _show = false;
        _started = null;
      });
    });
  }

  @override
  void dispose() {
    _release?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (widget.loading || _show) {
      return HomiziAiMatchLoader(kind: widget.kind);
    }
    return widget.child;
  }
}

/// The full-page wait before matches show: the one HOMIZI loader
/// ([HomiziLoader]), the wordmark and a line that walks through what is
/// being compared.
class HomiziAiMatchLoader extends StatefulWidget {
  const HomiziAiMatchLoader({required this.kind, super.key});

  final HomiziAiKind kind;

  @override
  State<HomiziAiMatchLoader> createState() => _HomiziAiMatchLoaderState();
}

class _HomiziAiMatchLoaderState extends State<HomiziAiMatchLoader>
    with SingleTickerProviderStateMixin {
  late final AnimationController _steps = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 4200),
  )..repeat();

  @override
  void dispose() {
    _steps.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final lines = switch (widget.kind) {
      HomiziAiKind.homes => const [
        'Checking budget',
        'Comparing locations',
        'Matching preferences',
      ],
      HomiziAiKind.roommates => const [
        'Comparing lifestyles',
        'Checking habits',
        'Matching preferences',
      ],
    };
    final title = switch (widget.kind) {
      HomiziAiKind.homes => 'Finding homes for you…',
      HomiziAiKind.roommates => 'Finding roommates for you…',
    };
    return ColoredBox(
      key: const Key('homizi-ai-loader'),
      color: HomiziColors.white,
      child: Center(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 28),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const HomiziLoader(size: 64),
              const SizedBox(height: 18),
              const Text(
                'HOMIZI',
                style: TextStyle(
                  fontFamily: 'PlusJakartaSans',
                  fontSize: 18,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 3.2,
                  color: HomiziColors.ink,
                ),
              ),
              const SizedBox(height: 14),
              Text(
                homiziText(context, title),
                key: const Key('homizi-ai-title'),
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontFamily: 'PlusJakartaSans',
                  fontSize: 16,
                  height: 1.35,
                  fontWeight: FontWeight.w700,
                  color: HomiziColors.ink,
                ),
              ),
              const SizedBox(height: 6),
              AnimatedBuilder(
                animation: _steps,
                builder: (context, _) {
                  final step = (_steps.value * lines.length).floor().clamp(
                    0,
                    lines.length - 1,
                  );
                  return Text(
                    homiziText(context, '${lines[step]}…'),
                    key: const Key('homizi-ai-status'),
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      fontFamily: 'Inter',
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                      color: HomiziColors.inkSoft,
                    ),
                  );
                },
              ),
            ],
          ),
        ),
      ),
    );
  }
}
