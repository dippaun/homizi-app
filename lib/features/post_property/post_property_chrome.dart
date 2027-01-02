import 'package:flutter/material.dart';
import 'package:homizi/core/l10n/translate.dart';
import 'package:homizi/core/theme/homizi_colors.dart';
import 'package:homizi/ui/design/hz_wizard.dart';
import 'package:homizi/ui/kit/kit.dart';

/// Canvas gradient for continue and publish actions.
const postContinueGradient = hzWizardGradient;

/// The wizard's Continue / Publish button (WizardType.dc.html `.btn.pri`).
class PostGradientButton extends StatelessWidget {
  const PostGradientButton({
    required this.label,
    required this.onPressed,
    this.buttonKey,
    this.busy = false,
    this.showArrow = false,
    this.ready = true,
    super.key,
  });

  final String label;
  final VoidCallback? onPressed;
  final Key? buttonKey;
  final bool busy;

  /// When false the button stays tappable so a tap can reveal the missing
  /// field, but it no longer uses the gradient.
  final bool ready;
  final bool showArrow;

  @override
  Widget build(BuildContext context) {
    final tappable = onPressed != null && !busy;
    final filled = tappable && ready;
    final labelColor = filled ? HomiziColors.white : HomiziColors.muted;
    return DecoratedBox(
      decoration: BoxDecoration(
        gradient: filled ? postContinueGradient : null,
        color: filled ? null : HomiziColors.mist,
        borderRadius: BorderRadius.circular(16),
        border: filled ? null : Border.all(color: HomiziColors.line),
        boxShadow: filled
            ? const [
                BoxShadow(
                  color: Color(0x47D63E12),
                  blurRadius: 18,
                  offset: Offset(0, 8),
                ),
              ]
            : null,
      ),
      child: Material(
        color: HomiziColors.clear,
        borderRadius: BorderRadius.circular(16),
        child: InkWell(
          key: buttonKey,
          onTap: tappable ? onPressed : null,
          borderRadius: BorderRadius.circular(16),
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 54),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  if (busy)
                    SizedBox(
                      width: 22,
                      height: 22,
                      child: HomiziLoader(
                        size: 20,
                        color: filled ? HomiziColors.white : HomiziColors.muted,
                      ),
                    )
                  else ...[
                    Flexible(
                      child: Text(
                        homiziText(context, label),
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          color: labelColor,
                          fontWeight: FontWeight.w700,
                          fontSize: 17,
                        ),
                      ),
                    ),
                    if (showArrow) ...[
                      const SizedBox(width: 8),
                      Icon(Icons.arrow_forward, color: labelColor, size: 20),
                    ],
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Labelled field used by this flow. Leading icon stays orange.
InputDecoration postFieldDecoration(
  BuildContext context,
  String label,
  IconData icon, {
  String? hint,
  String? helper,
  String? error,
  Widget? prefix,
}) {
  const border = OutlineInputBorder(
    borderRadius: BorderRadius.all(Radius.circular(16)),
    borderSide: BorderSide(color: HomiziColors.line, width: 1.5),
  );
  return InputDecoration(
    labelText: homiziText(context, label),
    hintText: hint == null ? null : homiziText(context, hint),
    helperText: helper == null ? null : homiziText(context, helper),
    errorText: error == null ? null : homiziText(context, error),
    prefixIcon: prefix ?? Icon(icon, color: HomiziColors.logoOrange),
    filled: true,
    fillColor: HomiziColors.white,
    labelStyle: const TextStyle(color: HomiziColors.inkSoft),
    hintStyle: const TextStyle(color: HomiziColors.muted),
    enabledBorder: border,
    border: border,
    focusedBorder: const OutlineInputBorder(
      borderRadius: BorderRadius.all(Radius.circular(16)),
      borderSide: BorderSide(color: HomiziColors.logoOrange, width: 2),
    ),
  );
}
