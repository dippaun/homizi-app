import 'dart:ui' show ImageFilter;

import 'package:flutter/material.dart';
import 'package:homizi/core/l10n/translate.dart';
import 'package:homizi/ui/design/hz.dart';

/// Dark frosted glass from the canvas photo: rgba(23,32,51,.42), a white
/// hairline at 22% and a 12px blur.
const _glassFill = Color(0x6B172033);
const _glassEdge = Color(0x38FFFFFF);

/// A frosted round over a photo, 42px, white icon. Visual only.
class HzGlassCircle extends StatelessWidget {
  const HzGlassCircle({
    required this.icon,
    this.iconSize = 18,
    this.iconColor = Colors.white,
    super.key,
  });

  final IconData icon;
  final double iconSize;
  final Color iconColor;

  @override
  Widget build(BuildContext context) {
    return ClipOval(
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 12, sigmaY: 12),
        child: Container(
          width: 42,
          height: 42,
          decoration: BoxDecoration(
            color: _glassFill,
            shape: BoxShape.circle,
            border: Border.all(color: _glassEdge),
          ),
          child: Icon(icon, size: iconSize, color: iconColor),
        ),
      ),
    );
  }
}

/// A tappable [HzGlassCircle] with a tooltip, as on the listing photo.
class HzGlassButton extends StatelessWidget {
  const HzGlassButton({
    required this.icon,
    required this.tooltip,
    required this.onPressed,
    this.iconSize = 18,
    this.iconColor = Colors.white,
    super.key,
  });

  final IconData icon;
  final String tooltip;
  final VoidCallback? onPressed;
  final double iconSize;
  final Color iconColor;

  @override
  Widget build(BuildContext context) {
    final label = homiziText(context, tooltip);
    return Semantics(
      button: true,
      label: label,
      child: Tooltip(
        message: label,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: onPressed,
          child: HzGlassCircle(
            icon: icon,
            iconSize: iconSize,
            iconColor: iconColor,
          ),
        ),
      ),
    );
  }
}

/// A frosted pill over a photo.
class HzGlassPill extends StatelessWidget {
  const HzGlassPill({
    required this.child,
    this.padding = const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
    this.radius = 99,
    super.key,
  });

  final Widget child;
  final EdgeInsetsGeometry padding;
  final double radius;

  @override
  Widget build(BuildContext context) {
    final shape = BorderRadius.circular(radius);
    return ClipRRect(
      borderRadius: shape,
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 12, sigmaY: 12),
        child: Container(
          padding: padding,
          decoration: BoxDecoration(
            color: _glassFill,
            borderRadius: shape,
            border: Border.all(color: _glassEdge),
          ),
          child: DefaultTextStyle.merge(
            style: const TextStyle(color: Colors.white),
            child: child,
          ),
        ),
      ),
    );
  }
}

/// The story bar at the top of the listing photo: one segment per photo,
/// filled up to the one on screen.
class HzStorySegments extends StatelessWidget {
  const HzStorySegments({
    required this.count,
    required this.index,
    super.key,
  });

  final int count;
  final int index;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: 'Photo ${index + 1} of $count',
      child: Row(
        children: [
          for (var i = 0; i < count; i++) ...[
            if (i > 0) const SizedBox(width: 4),
            Expanded(
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 250),
                height: 3,
                decoration: BoxDecoration(
                  color: i <= index ? Colors.white : const Color(0x59FFFFFF),
                  borderRadius: BorderRadius.circular(3),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

/// The price on the photo: "₹26,000" over "per month".
class HzPhotoPrice extends StatelessWidget {
  const HzPhotoPrice({required this.price, this.unit = 'per month', super.key});

  final String price;
  final String unit;

  @override
  Widget build(BuildContext context) {
    return HzGlassPill(
      radius: 16,
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.end,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            price,
            style: Hz.display.copyWith(
              color: Colors.white,
              fontSize: 20,
              height: 1.1,
            ),
          ),
          Text(
            homiziText(context, unit),
            style: const TextStyle(fontSize: 11, color: Color(0xD9FFFFFF)),
          ),
        ],
      ),
    );
  }
}

/// The listing's bottom bar: an outlined "Message" and a gradient
/// "Book a visit", with an optional note above them.
class HzListingBar extends StatelessWidget {
  const HzListingBar({
    required this.onMessage,
    required this.onBook,
    this.note,
    this.busy = false,
    this.messageKey,
    this.bookKey,
    super.key,
  });

  final VoidCallback? onMessage;
  final VoidCallback? onBook;
  final String? note;
  final bool busy;
  final Key? messageKey;
  final Key? bookKey;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      key: const Key('listing-action-bar'),
      decoration: const BoxDecoration(
        color: Colors.white,
        border: Border(top: BorderSide(color: Color(0xFFEEE9E4))),
      ),
      child: SafeArea(
        top: false,
        minimum: const EdgeInsets.only(bottom: 16),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 14, 20, 0),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (note != null) ...[
                Row(
                  children: [
                    const Icon(
                      Icons.check_circle_rounded,
                      size: 16,
                      color: Color(0xFF14632F),
                    ),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        homiziText(context, note!),
                        key: const Key('interest-note'),
                        style: const TextStyle(
                          fontSize: 12.5,
                          height: 1.35,
                          fontWeight: FontWeight.w600,
                          color: Hz.muted,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
              ],
              Row(
                children: [
                  Expanded(
                    flex: 5,
                    child: _MessageButton(
                      buttonKey: messageKey,
                      onPressed: onMessage,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    flex: 7,
                    child: _BookButton(
                      buttonKey: bookKey,
                      busy: busy,
                      onPressed: busy ? null : onBook,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

const _barText = TextStyle(
  fontFamily: 'PlusJakartaSans',
  fontSize: 17,
  fontWeight: FontWeight.w700,
  letterSpacing: -0.25,
);

class _MessageButton extends StatelessWidget {
  const _MessageButton({required this.buttonKey, required this.onPressed});

  final Key? buttonKey;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.white,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: const BorderSide(color: Hz.line, width: 1.5),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        key: buttonKey,
        onTap: onPressed,
        child: SizedBox(
          height: 54,
          child: Center(
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 10),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(
                      Icons.chat_bubble_outline_rounded,
                      size: 19,
                      color: Hz.ink,
                    ),
                    const SizedBox(width: 8),
                    Text(
                      homiziText(context, 'Message'),
                      style: _barText.copyWith(color: Hz.ink),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _BookButton extends StatelessWidget {
  const _BookButton({
    required this.buttonKey,
    required this.busy,
    required this.onPressed,
  });

  final Key? buttonKey;
  final bool busy;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    const radius = BorderRadius.all(Radius.circular(16));
    return Opacity(
      opacity: onPressed == null ? 0.6 : 1,
      child: Semantics(
        button: true,
        child: GestureDetector(
          key: buttonKey,
          behavior: HitTestBehavior.opaque,
          onTap: onPressed,
          child: Container(
            height: 54,
            decoration: const BoxDecoration(
              borderRadius: radius,
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [
                  Color(0xFFE04A1A),
                  Color(0xFFD63E12),
                  Color(0xFFA82F0C),
                ],
                stops: [0, 0.45, 1],
              ),
              boxShadow: [
                BoxShadow(
                  color: Color(0x47D63E12),
                  blurRadius: 18,
                  offset: Offset(0, 8),
                ),
              ],
            ),
            child: DecoratedBox(
              decoration: const BoxDecoration(
                borderRadius: radius,
                gradient: RadialGradient(
                  center: Alignment.topLeft,
                  radius: 1.2,
                  colors: [Color(0x73FFB79C), Color(0x00FFB79C)],
                  stops: [0, 0.55],
                ),
              ),
              child: Center(
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 10),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(
                          Icons.calendar_today_outlined,
                          size: 19,
                          color: Colors.white,
                        ),
                        const SizedBox(width: 8),
                        Text(
                          homiziText(
                            context,
                            busy ? 'Saving…' : 'Book a visit',
                          ),
                          style: _barText.copyWith(color: Colors.white),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
