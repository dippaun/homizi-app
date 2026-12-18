import 'package:flutter/material.dart';
import 'package:homizi/core/l10n/translate.dart';
import 'package:homizi/core/theme/homizi_colors.dart';

/// Ink on a pale wash. Never white on yellow.
class ListedByBrokerBadge extends StatelessWidget {
  const ListedByBrokerBadge({super.key});

  @override
  Widget build(BuildContext context) {
    return Container(
      key: const Key('broker-listed-badge'),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: HomiziColors.accentWash,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: HomiziColors.accent),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(Icons.badge_outlined, size: 16, color: HomiziColors.ink),
          const SizedBox(width: 6),
          Text(
            homiziText(context, 'Listed by Broker'),
            style: const TextStyle(
              color: HomiziColors.ink,
              fontWeight: FontWeight.w700,
              fontSize: 13,
            ),
          ),
        ],
      ),
    );
  }
}
