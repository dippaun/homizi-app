import 'package:flutter/material.dart';
import 'package:homizi/core/l10n/translate.dart';
import 'package:homizi/ui/design/hz.dart';

/// The plain title bar of the canvas empty pages ("Saved homes", "My
/// visits"): a round back button and a 21px bold sans title, no italic.
class HzPlainTitleBar extends StatelessWidget {
  const HzPlainTitleBar({
    required this.title,
    this.onBack,
    this.subtitle = '',
    this.trailing,
    this.titleStyle,
    super.key,
  });

  final String title;

  /// Overrides the 21px bold sans, e.g. the serif of a filled list.
  final TextStyle? titleStyle;
  final VoidCallback? onBack;
  final String subtitle;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 6),
      child: Row(
        children: [
          if (onBack != null) ...[
            HzBackButton(onPressed: onBack!),
            const SizedBox(width: 12),
          ],
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  homiziText(context, title),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style:
                      titleStyle ??
                      Hz.display.copyWith(fontSize: 21, height: 1.2),
                ),
                if (subtitle.isNotEmpty)
                  Text(
                    homiziText(context, subtitle),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 12.5, color: Hz.muted),
                  ),
              ],
            ),
          ),
          ?trailing,
        ],
      ),
    );
  }
}

/// A text link with a small leading icon, as the canvas "Open chats" under
/// My visits.
class HzIconLink extends StatelessWidget {
  const HzIconLink({
    required this.label,
    required this.icon,
    required this.onTap,
    this.linkKey,
    super.key,
  });

  final String label;
  final IconData icon;
  final VoidCallback onTap;
  final Key? linkKey;

  @override
  Widget build(BuildContext context) {
    return Align(
      alignment: Alignment.centerLeft,
      child: Semantics(
        button: true,
        child: InkWell(
          key: linkKey,
          onTap: onTap,
          borderRadius: BorderRadius.circular(10),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 2),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(icon, size: 17, color: Hz.ink),
                const SizedBox(width: 8),
                Text(
                  homiziText(context, label),
                  style: const TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                    color: Hz.ink,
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

/// The canvas `.chip.on` of the flatmate pages: a peach pill with a soft
/// orange border and deep orange text ("Say hi").
class HzPeachPill extends StatelessWidget {
  const HzPeachPill({
    required this.label,
    required this.onTap,
    this.pillKey,
    super.key,
  });

  final String label;
  final VoidCallback onTap;
  final Key? pillKey;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      child: GestureDetector(
        key: pillKey,
        onTap: onTap,
        child: Container(
          height: 36,
          padding: const EdgeInsets.symmetric(horizontal: 14),
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: const Color(0xFFFFF1EB),
            borderRadius: BorderRadius.circular(999),
            border: Border.all(color: const Color(0xFFF2B79F)),
          ),
          child: Text(
            homiziText(context, label),
            style: const TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w600,
              color: Color(0xFFB3330F),
            ),
          ),
        ),
      ),
    );
  }
}
