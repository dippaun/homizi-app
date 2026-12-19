import 'package:flutter/material.dart';
import 'package:homizi/core/l10n/translate.dart';
import 'package:homizi/core/theme/homizi_colors.dart';

/// A centred yes-or-no card: a round icon, a bold question, one line on what
/// happens, a full-width main button and a quiet button to stay.
///
/// Pops `true` for the main button and `false` for the other.
class HomiziConfirmDialog extends StatelessWidget {
  const HomiziConfirmDialog({
    required this.icon,
    required this.title,
    required this.body,
    required this.confirmLabel,
    required this.cancelLabel,
    this.confirmKey,
    this.cancelKey,
    this.destructive = false,
    super.key,
  });

  final IconData icon;
  final String title;
  final String body;
  final String confirmLabel;
  final String cancelLabel;
  final Key? confirmKey;
  final Key? cancelKey;

  /// Red main button, for steps that remove something.
  final bool destructive;

  @override
  Widget build(BuildContext context) {
    final still = MediaQuery.disableAnimationsOf(context);
    return Dialog(
      backgroundColor: HomiziColors.white,
      surfaceTintColor: HomiziColors.white,
      insetPadding: const EdgeInsets.symmetric(horizontal: 28, vertical: 24),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(26)),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(22, 26, 22, 16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TweenAnimationBuilder<double>(
              tween: Tween(begin: still ? 1 : 0.6, end: 1),
              duration: const Duration(milliseconds: 420),
              curve: Curves.easeOutBack,
              builder: (context, scale, child) =>
                  Transform.scale(scale: scale, child: child),
              child: Container(
                width: 64,
                height: 64,
                decoration: BoxDecoration(
                  color: destructive
                      ? HomiziColors.errorWash
                      : HomiziColors.accentWash,
                  shape: BoxShape.circle,
                ),
                child: Icon(
                  icon,
                  size: 28,
                  color: destructive
                      ? HomiziColors.error
                      : HomiziColors.logoOrange,
                ),
              ),
            ),
            const SizedBox(height: 14),
            Text(
              homiziText(context, title),
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontFamily: 'PlusJakartaSans',
                fontSize: 21,
                fontWeight: FontWeight.w800,
                color: HomiziColors.ink,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              homiziText(context, body),
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontSize: 14.5,
                height: 1.4,
                color: HomiziColors.muted,
              ),
            ),
            const SizedBox(height: 20),
            SizedBox(
              width: double.infinity,
              height: 52,
              child: FilledButton(
                key: confirmKey,
                style: FilledButton.styleFrom(
                  backgroundColor: destructive
                      ? HomiziColors.error
                      : HomiziColors.ink,
                  foregroundColor: HomiziColors.white,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(16),
                  ),
                  textStyle: const TextStyle(
                    fontFamily: 'PlusJakartaSans',
                    fontWeight: FontWeight.w700,
                    fontSize: 16,
                  ),
                ),
                onPressed: () => Navigator.pop(context, true),
                child: Text(homiziText(context, confirmLabel)),
              ),
            ),
            const SizedBox(height: 4),
            SizedBox(
              width: double.infinity,
              height: 46,
              child: TextButton(
                key: cancelKey,
                style: TextButton.styleFrom(
                  foregroundColor: HomiziColors.ink,
                  textStyle: const TextStyle(
                    fontWeight: FontWeight.w700,
                    fontSize: 15,
                  ),
                ),
                onPressed: () => Navigator.pop(context, false),
                child: Text(homiziText(context, cancelLabel)),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
