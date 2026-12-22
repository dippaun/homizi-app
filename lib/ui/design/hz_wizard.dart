import 'package:flutter/material.dart';
import 'package:homizi/core/l10n/translate.dart';
import 'package:homizi/ui/design/hz.dart';

/// Canvas gradient used by the wizard's Continue and Publish buttons.
const hzWizardGradient = LinearGradient(
  begin: Alignment.topLeft,
  end: Alignment.bottomRight,
  colors: [Color(0xFFE04A1A), Color(0xFFD63E12), Color(0xFFA82F0C)],
  stops: [0, 0.45, 1],
);

/// Wizard header from WizardType: round back, "Post your property",
/// a Save draft link, one bar per step and "STEP 1 OF 5 · LABEL".
class HzWizardHeader extends StatelessWidget {
  const HzWizardHeader({
    required this.title,
    required this.onBack,
    required this.step,
    required this.total,
    required this.label,
    this.backKey,
    this.onSaveDraft,
    this.saveKey,
    this.stepKeyPrefix,
    super.key,
  });

  final String title;
  final VoidCallback onBack;
  final Key? backKey;
  final VoidCallback? onSaveDraft;
  final Key? saveKey;

  /// Zero-based index of the current step.
  final int step;
  final int total;
  final String label;

  /// Each bar gets `Key('$stepKeyPrefix$i')` when set.
  final String? stepKeyPrefix;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 4),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              KeyedSubtree(
                key: backKey,
                child: HzBackButton(onPressed: onBack),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  homiziText(context, title),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: Hz.ink,
                    fontSize: 17,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              if (onSaveDraft != null)
                InkWell(
                  key: saveKey,
                  onTap: onSaveDraft,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 8),
                    child: Text(
                      homiziText(context, 'Save draft'),
                      style: const TextStyle(
                        color: Hz.ink,
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                        decoration: TextDecoration.underline,
                      ),
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              for (var i = 0; i < total; i++) ...[
                if (i > 0) const SizedBox(width: 6),
                Expanded(
                  child: Container(
                    key: stepKeyPrefix == null
                        ? null
                        : Key('$stepKeyPrefix$i'),
                    height: 4,
                    decoration: BoxDecoration(
                      color: i <= step ? Hz.orange : const Color(0xFFE9E4DE),
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                ),
              ],
            ],
          ),
          const SizedBox(height: 10),
          Text(
            '${homiziText(context, 'Step')} ${step + 1} '
                    '${homiziText(context, 'of')} $total · '
                    '${homiziText(context, label)}'
                .toUpperCase(),
            style: Hz.label,
          ),
        ],
      ),
    );
  }
}

/// A picture choice from WizardType: art with a warm glow when picked,
/// the name in orange, a short bar and a muted line below.
class HzPictureChoice extends StatelessWidget {
  const HzPictureChoice({
    required this.art,
    required this.title,
    required this.selected,
    required this.onTap,
    this.subtitle,
    this.artSize = 64,
    super.key,
  });

  final String art;
  final String title;
  final String? subtitle;
  final bool selected;
  final VoidCallback onTap;
  final double artSize;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      selected: selected,
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 4),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                decoration: selected
                    ? const BoxDecoration(
                        shape: BoxShape.circle,
                        boxShadow: [
                          BoxShadow(
                            color: Color(0x40F75620),
                            blurRadius: 26,
                            spreadRadius: 2,
                          ),
                        ],
                      )
                    : null,
                child: HzArt(art, size: artSize),
              ),
              const SizedBox(height: 8),
              Text(
                homiziText(context, title),
                textAlign: TextAlign.center,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: selected ? Hz.accent : Hz.ink,
                  fontSize: 13.5,
                  fontWeight: FontWeight.w700,
                  height: 1.2,
                ),
              ),
              const SizedBox(height: 6),
              Container(
                width: 22,
                height: 3,
                decoration: BoxDecoration(
                  color: selected ? Hz.orange : Colors.transparent,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
              if (subtitle != null) ...[
                const SizedBox(height: 6),
                Text(
                  homiziText(context, subtitle!),
                  textAlign: TextAlign.center,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: Hz.muted,
                    fontSize: 12.5,
                    height: 1.3,
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

/// Canvas photo progress: "Photos, room by room" title with the camera art,
/// an orange bar and "3 of 6".
class HzPhotoProgress extends StatelessWidget {
  const HzPhotoProgress({
    required this.done,
    required this.total,
    required this.note,
    super.key,
  });

  final int done;
  final int total;
  final String note;

  @override
  Widget build(BuildContext context) {
    final share = total == 0 ? 0.0 : (done / total).clamp(0.0, 1.0);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: Text.rich(
                TextSpan(
                  children: [
                    TextSpan(text: homiziText(context, 'Photos, ')),
                    TextSpan(
                      text: homiziText(context, 'room by room'),
                      style: Hz.serif.copyWith(fontSize: 27),
                    ),
                  ],
                ),
                style: Hz.display.copyWith(fontSize: 27, height: 1.15),
              ),
            ),
            const HzArt('step_photo', size: 72),
          ],
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            Expanded(
              child: ClipRRect(
                borderRadius: BorderRadius.circular(4),
                child: Stack(
                  children: [
                    Container(height: 7, color: const Color(0xFFEDE8E3)),
                    FractionallySizedBox(
                      widthFactor: share,
                      child: Container(
                        height: 7,
                        decoration: const BoxDecoration(
                          gradient: hzWizardGradient,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(width: 10),
            Text(
              '$done ${homiziText(context, 'of')} $total',
              style: const TextStyle(
                color: Hz.ink,
                fontSize: 13,
                fontWeight: FontWeight.w700,
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        Text(
          homiziText(context, note),
          style: const TextStyle(color: Hz.muted, fontSize: 13, height: 1.4),
        ),
      ],
    );
  }
}

/// White outlined secondary button used beside the gradient one.
class HzOutlineButton extends StatelessWidget {
  const HzOutlineButton({
    required this.label,
    required this.onPressed,
    this.buttonKey,
    super.key,
  });

  final String label;
  final VoidCallback? onPressed;
  final Key? buttonKey;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.white,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: const BorderSide(color: Hz.line),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        key: buttonKey,
        onTap: onPressed,
        child: SizedBox(
          height: 54,
          child: Center(
            child: Text(
              homiziText(context, label),
              style: const TextStyle(
                color: Hz.ink,
                fontSize: 16,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ),
      ),
    );
  }
}
