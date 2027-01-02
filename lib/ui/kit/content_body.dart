import 'package:flutter/material.dart';
import 'package:homizi/core/layout/homizi_frame.dart';
import 'package:homizi/ui/kit/page_background.dart';
import 'package:homizi/ui/kit/page_variant.dart';

/// Designer wash and a centred column. Drop this in as a scaffold body.
class ContentBody extends StatelessWidget {
  const ContentBody({
    required this.pageId,
    required this.child,
    this.variant,
    this.maxWidth = HomiziFrame.maxWidth,
    super.key,
  });

  final String pageId;
  final Widget child;

  /// When set, this wash is used instead of the hash for [pageId].
  final PageBackgroundVariant? variant;
  final double maxWidth;

  @override
  Widget build(BuildContext context) {
    return PageBackground(
      variant: variant ?? pageVariantFor(pageId),
      child: Align(
        alignment: Alignment.topCenter,
        child: ConstrainedBox(
          constraints: BoxConstraints(maxWidth: maxWidth),
          child: child,
        ),
      ),
    );
  }
}
