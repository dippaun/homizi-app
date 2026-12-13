import 'package:flutter/material.dart';
import 'package:homizi/core/theme/homizi_colors.dart';
import 'package:homizi/ui/kit/homizi_animation.dart';

/// Pull to refresh in HOMIZI colours.
///
/// When `pull_refresh.json` exists, its animation plays at the top of the
/// list while the person pulls and while the refresh runs. Until then, and if
/// the file is invalid, the usual spinner shows in brand colours.
class HomiziRefreshIndicator extends StatefulWidget {
  const HomiziRefreshIndicator({
    required this.onRefresh,
    required this.child,
    this.bundle,
    super.key,
  });

  final Future<void> Function() onRefresh;
  final Widget child;
  final AssetBundle? bundle;

  @override
  State<HomiziRefreshIndicator> createState() => _HomiziRefreshIndicatorState();
}

class _HomiziRefreshIndicatorState extends State<HomiziRefreshIndicator> {
  var _available = false;
  var _requested = false;
  var _active = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_requested) {
      return;
    }
    _requested = true;
    HomiziAnimations.load(
      HomiziAnim.pullRefresh,
      bundle: widget.bundle ?? DefaultAssetBundle.of(context),
    ).then((found) {
      if (mounted && found != null) {
        setState(() => _available = true);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    if (!_available) {
      return RefreshIndicator(
        color: HomiziColors.logoOrange,
        backgroundColor: HomiziColors.white,
        onRefresh: widget.onRefresh,
        child: widget.child,
      );
    }
    return Stack(
      children: [
        RefreshIndicator.noSpinner(
          onRefresh: widget.onRefresh,
          onStatusChange: (status) {
            // The indicator reports done or canceled when it starts to fade
            // out and never reports the end, so those count as finished.
            final next =
                status != null &&
                status != RefreshIndicatorStatus.done &&
                status != RefreshIndicatorStatus.canceled;
            if (next != _active) {
              setState(() => _active = next);
            }
          },
          child: widget.child,
        ),
        if (_active)
          Positioned(
            top: 8,
            left: 0,
            right: 0,
            child: IgnorePointer(
              child: Center(
                child: HomiziAnimation(
                  HomiziAnim.pullRefresh,
                  repeat: true,
                  width: 56,
                  height: 56,
                  bundle: widget.bundle,
                ),
              ),
            ),
          ),
      ],
    );
  }
}
