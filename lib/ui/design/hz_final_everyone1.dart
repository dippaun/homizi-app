import 'package:flutter/material.dart';
import 'package:homizi/core/l10n/translate.dart';
import 'package:homizi/ui/design/hz.dart';
import 'package:homizi/ui/design/hz_social.dart';

/// The canvas "Empty state": a picture, a two-line title, one line, the
/// main button, a plain second button and the dashed "Post your brief" card.
class HzSeenAllPage extends StatelessWidget {
  const HzSeenAllPage({
    required this.title,
    required this.body,
    required this.cta,
    required this.onCta,
    required this.secondary,
    required this.onSecondary,
    required this.onBrief,
    this.ctaKey,
    super.key,
  });

  final String title;
  final String body;
  final String cta;
  final VoidCallback onCta;
  final String secondary;
  final VoidCallback onSecondary;
  final VoidCallback onBrief;
  final Key? ctaKey;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SizedBox(height: 28),
        const Center(child: HzArt('glass_room', size: 170)),
        const SizedBox(height: 26),
        Text(
          homiziText(context, title),
          textAlign: TextAlign.center,
          style: Hz.display.copyWith(fontSize: 23, height: 1.3),
        ),
        const SizedBox(height: 10),
        Text(
          homiziText(context, body),
          textAlign: TextAlign.center,
          style: const TextStyle(fontSize: 14.5, height: 1.45, color: Hz.muted),
        ),
        const SizedBox(height: 22),
        HzCta(buttonKey: ctaKey, label: cta, onPressed: onCta),
        const SizedBox(height: 8),
        SizedBox(
          height: 54,
          child: OutlinedButton(
            onPressed: onSecondary,
            style: OutlinedButton.styleFrom(
              foregroundColor: Hz.ink,
              side: const BorderSide(color: Color(0xFFE2DCD6), width: 1.5),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16),
              ),
              textStyle: Hz.display.copyWith(
                fontSize: 17,
                fontWeight: FontWeight.w700,
              ),
            ),
            child: Text(homiziText(context, secondary)),
          ),
        ),
        const SizedBox(height: 16),
        _BriefCard(onTap: onBrief),
      ],
    );
  }
}

class _BriefCard extends StatelessWidget {
  const _BriefCard({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: const Color(0xFFFFF6F1),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: const BorderSide(color: Color(0xFFF5C3AE)),
      ),
      child: InkWell(
        key: const Key('seen-all-brief'),
        borderRadius: BorderRadius.circular(16),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(14, 14, 14, 14),
          child: Row(
            children: [
              const HzArt('paid_tenant', size: 52),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      homiziText(context, "Can't find it? Post your brief"),
                      style: Hz.display.copyWith(
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      homiziText(
                        context,
                        'Tell owners what you need. The right ones reach out '
                        'to you.',
                      ),
                      style: const TextStyle(
                        fontSize: 12.5,
                        height: 1.35,
                        color: Hz.muted,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              const Icon(Icons.arrow_forward_rounded, color: Hz.accent),
            ],
          ),
        ),
      ),
    );
  }
}
