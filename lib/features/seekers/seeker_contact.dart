import 'package:flutter/material.dart';
import 'package:homizi/core/l10n/translate.dart';
import 'package:homizi/core/theme/homizi_colors.dart';
import 'package:homizi/core/widgets/glass_surface.dart';
import 'package:homizi/features/priorities/host_seeker_score.dart';
import 'package:homizi/features/priorities/priority_preferences.dart';
import 'package:homizi/features/seekers/domain/seeker_profile.dart';
import 'package:homizi/ui/design/hz_final_priorities.dart';

/// Contact on a seeker card. A seeker's number is never on a public brief:
/// the server returns it only inside an active match, with no block, after
/// the seeker chooses to share it (get_contact_visibility). So the card has
/// no WhatsApp or Call button, only HOMIZI chat, plus one line saying why.
class SeekerContactButtons extends StatelessWidget {
  const SeekerContactButtons({
    required this.profile,
    required this.onChat,
    required this.keyPrefix,
    super.key,
  });

  final SeekerPublicProfile profile;
  final VoidCallback onChat;
  final String keyPrefix;

  @override
  Widget build(BuildContext context) {
    final first = profile.name.split(' ').first;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        FilledButton.icon(
          key: Key('$keyPrefix-message-${profile.id}'),
          style: FilledButton.styleFrom(
            backgroundColor: HomiziColors.primary,
            foregroundColor: HomiziColors.white,
            minimumSize: const Size.fromHeight(40),
          ),
          onPressed: onChat,
          icon: const Icon(Icons.chat_bubble_outline, size: 18),
          label: Text(homiziText(context, 'Message in HOMIZI')),
        ),
        const SizedBox(height: 6),
        Row(
          key: Key('$keyPrefix-number-hidden-${profile.id}'),
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Icon(
              Icons.lock_outline,
              size: 14,
              color: HomiziColors.inkSoft,
            ),
            const SizedBox(width: 4),
            Flexible(
              child: Text(
                homiziText(
                  context,
                  "$first's number stays hidden until you match and $first shares it.",
                ),
                textAlign: TextAlign.center,
                style: const TextStyle(
                  color: HomiziColors.inkSoft,
                  fontSize: 12,
                ),
              ),
            ),
          ],
        ),
      ],
    );
  }
}

/// "Top 5 priority match (your selection)" on a seeker's profile.
class SeekerPriorityBreakdown extends StatelessWidget {
  const SeekerPriorityBreakdown({required this.match, super.key});

  final HostPriorityMatch match;

  @override
  Widget build(BuildContext context) {
    return Container(
      key: const Key('seeker-priority-match'),
      decoration: glassCardDecoration(radius: 16),
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            decoration: const BoxDecoration(
              gradient: LinearGradient(
                colors: [HomiziColors.accent, HomiziColors.accent],
              ),
            ),
            child: Text(
              homiziText(
                context,
                'Top ${match.lines.length} priority match (your selection)',
              ),
              style: const TextStyle(
                color: HomiziColors.white,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
          for (final line in match.lines)
            Padding(
              key: Key('seeker-priority-${hostCriterionWire(line.criterion)}'),
              padding: const EdgeInsets.fromLTRB(12, 8, 12, 8),
              child: Row(
                children: [
                  PriRankNumber(rank: line.rank, must: true),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      homiziText(context, hostCriterionTitle(line.criterion)),
                      style: const TextStyle(
                        color: HomiziColors.ink,
                        fontWeight: FontWeight.w600,
                        fontSize: 13,
                      ),
                    ),
                  ),
                  Flexible(
                    child: Text(
                      homiziText(context, line.value),
                      textAlign: TextAlign.end,
                      style: const TextStyle(
                        color: HomiziColors.inkSoft,
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Icon(
                    line.matched
                        ? Icons.check_circle
                        : line.missed
                        ? Icons.cancel
                        : Icons.remove_circle_outline,
                    size: 20,
                    color: line.matched
                        ? HomiziColors.success
                        : line.missed
                        ? HomiziColors.error
                        : HomiziColors.warning,
                    semanticLabel: line.matched
                        ? 'Fits'
                        : line.missed
                        ? 'Does not fit'
                        : 'Partly fits or not shared',
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}
