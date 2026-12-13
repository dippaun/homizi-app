import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:homizi/core/l10n/translate.dart';
import 'package:homizi/core/theme/homizi_colors.dart';
import 'package:homizi/features/ranking/deck_rank.dart';

/// "Active today" / "Active this week" from the server's activity_labels.
/// Nothing shows when the person has not been active this week.
String? activityText(String? label) {
  return switch (label) {
    'today' => 'Active today',
    'week' => 'Active this week',
    _ => null,
  };
}

class ActivityChip extends StatelessWidget {
  const ActivityChip({required this.label, super.key});

  final String? label;

  @override
  Widget build(BuildContext context) {
    final text = activityText(label);
    if (text == null) {
      return const SizedBox.shrink();
    }
    final today = label == 'today';
    return AnimatedSwitcher(
      duration: const Duration(milliseconds: 240),
      child: Container(
        key: ValueKey(label),
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
        decoration: BoxDecoration(
          color: today ? HomiziColors.successWash : HomiziColors.primaryTint,
          borderRadius: BorderRadius.circular(999),
          border: Border.all(
            color: today ? HomiziColors.success : HomiziColors.logoOrange,
            width: 0.8,
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              today ? Icons.bolt_rounded : Icons.history_toggle_off_rounded,
              size: 14,
              color: today ? HomiziColors.success : HomiziColors.logoOrange,
            ),
            const SizedBox(width: 4),
            Text(
              homiziText(context, text),
              style: TextStyle(
                color: today ? HomiziColors.success : HomiziColors.ink,
                fontWeight: FontWeight.w700,
                fontSize: 12,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Watches one person's label. Use on cards inside the app's ProviderScope.
class PersonActivityChip extends ConsumerWidget {
  const PersonActivityChip({required this.userId, super.key});

  final String userId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final label = ref.watch(personActivityProvider(userId)).asData?.value;
    return KeyedSubtree(
      key: Key('activity-$userId'),
      child: ActivityChip(label: label),
    );
  }
}
