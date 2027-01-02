import 'package:flutter/material.dart';
import 'package:homizi/ui/kit/homizi_loader.dart';

/// Pull to refresh with the HOMIZI loader.
///
/// The rolling HOMIZI mark ([HomiziLoader]) shows at the top of the list
/// while the person pulls and while the refresh runs. No Material spinner.
class HomiziRefreshIndicator extends StatefulWidget {
  const HomiziRefreshIndicator({
    required this.onRefresh,
    required this.child,
    this.bundle,
    super.key,
  });

  final Future<void> Function() onRefresh;
  final Widget child;

  /// Kept so existing callers compile. The loader needs no asset.
  final AssetBundle? bundle;

  @override
  State<HomiziRefreshIndicator> createState() => _HomiziRefreshIndicatorState();
}

class _HomiziRefreshIndicatorState extends State<HomiziRefreshIndicator> {
  var _active = false;

  @override
  Widget build(BuildContext context) {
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
          const Positioned(
            top: 12,
            left: 0,
            right: 0,
            child: IgnorePointer(
              child: Center(
                key: Key('homizi-refresh-loader'),
                child: HomiziLoader(size: 34),
              ),
            ),
          ),
      ],
    );
  }
}
