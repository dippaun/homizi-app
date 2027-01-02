import 'package:flutter/material.dart';
import 'package:homizi/core/l10n/translate.dart';
import 'package:homizi/ui/design/hz.dart';
import 'package:homizi/ui/design/hz_signup.dart';

/// The dim behind every HOMIZI dialog (DialogLogout.dc.html): a light ink
/// wash, never a dark page.
final homiziDialogBarrier = Hz.ink.withValues(alpha: 0.32);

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
    this.cancelLabel,
    this.confirmKey,
    this.cancelKey,
    this.destructive = false,
    this.art,
    this.italic,
    this.leading,
    super.key,
  });

  final IconData icon;
  final String title;
  final String body;
  final String confirmLabel;

  /// Left out for a notice with one button.
  final String? cancelLabel;
  final Key? confirmKey;
  final Key? cancelKey;

  /// Red main button, for steps that remove something.
  final bool destructive;

  /// HOMIZI picture under assets/images/choice, shown in place of [icon].
  final String? art;

  /// A word of [title] set in orange italic serif ("Log *out* of HOMIZI?").
  final String? italic;

  /// Shown in place of [art] and [icon], such as two initials circles.
  final Widget? leading;

  @override
  Widget build(BuildContext context) {
    final still = MediaQuery.disableAnimationsOf(context);
    return Dialog(
      backgroundColor: Colors.white,
      surfaceTintColor: Colors.white,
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
              child: leading != null
                  ? leading!
                  : art != null
                  ? HzArt(art!, size: 110)
                  : Container(
                      width: 64,
                      height: 64,
                      decoration: BoxDecoration(
                        color: destructive ? Hz.dangerWash : Hz.wash,
                        shape: BoxShape.circle,
                      ),
                      child: Icon(
                        icon,
                        size: 28,
                        color: destructive ? Hz.danger : Hz.orange,
                      ),
                    ),
            ),
            const SizedBox(height: 14),
            _title(context),
            const SizedBox(height: 8),
            Text(
              homiziText(context, body),
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontSize: 14.5,
                height: 1.4,
                color: Hz.muted,
              ),
            ),
            const SizedBox(height: 20),
            if (destructive)
              SizedBox(
                width: double.infinity,
                height: 54,
                child: FilledButton(
                  key: confirmKey,
                  style: FilledButton.styleFrom(
                    backgroundColor: Hz.danger,
                    foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(16),
                    ),
                    textStyle: const TextStyle(
                      fontFamily: 'PlusJakartaSans',
                      fontWeight: FontWeight.w700,
                      fontSize: 17,
                    ),
                  ),
                  onPressed: () => Navigator.pop(context, true),
                  child: Text(homiziText(context, confirmLabel)),
                ),
              )
            else
              HzSignupButton(
                buttonKey: confirmKey,
                label: confirmLabel,
                onPressed: () => Navigator.pop(context, true),
              ),
            if (cancelLabel != null) ...[
              const SizedBox(height: 4),
              SizedBox(
                width: double.infinity,
                height: 46,
                child: TextButton(
                  key: cancelKey,
                  style: TextButton.styleFrom(
                    foregroundColor: Hz.ink,
                    textStyle: const TextStyle(
                      fontFamily: 'PlusJakartaSans',
                      fontWeight: FontWeight.w700,
                      fontSize: 16,
                    ),
                  ),
                  onPressed: () => Navigator.pop(context, false),
                  child: Text(homiziText(context, cancelLabel!)),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _title(BuildContext context) {
    final text = homiziText(context, title);
    final word = italic == null ? null : homiziText(context, italic!);
    const style = TextStyle(
      fontFamily: 'PlusJakartaSans',
      fontSize: 21,
      fontWeight: FontWeight.w800,
      letterSpacing: -0.3,
      color: Hz.ink,
    );
    final at = word == null ? -1 : text.indexOf(word);
    if (word == null || at < 0) {
      return Text(text, textAlign: TextAlign.center, style: style);
    }
    return Text.rich(
      TextSpan(
        children: [
          TextSpan(text: text.substring(0, at)),
          TextSpan(text: word, style: Hz.serif.copyWith(fontSize: 23)),
          TextSpan(text: text.substring(at + word.length)),
        ],
      ),
      textAlign: TextAlign.center,
      style: style,
    );
  }
}
