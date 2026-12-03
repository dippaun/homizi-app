import 'package:flutter/material.dart';
import 'package:homizi/core/l10n/translate.dart';
import 'package:homizi/core/theme/homizi_colors.dart';
import 'package:homizi/features/profile_create/profile_create_draft.dart';
import 'package:homizi/features/profile_create/profile_create_widgets.dart';
import 'package:homizi/ui/kit/kit.dart';

/// Role step. Layout matches `docs/handoff/screens/RoleSelect.html`:
/// a stacked list of cards, not the old 2×2 grid. The ids and toggle stay.
class ProfileRoleSelect extends StatelessWidget {
  const ProfileRoleSelect({
    required this.selected,
    required this.onToggle,
    this.goals = profileWizardRoles,
    this.heading = 'What brings you here?',
    this.intro =
        'Pick one to start. You can add more later from your profile, without filling anything twice.',
    this.error,
    this.errorKey,
    this.progressStep,
    super.key,
  });

  final Set<String> selected;
  final ValueChanged<String> onToggle;
  final List<(String, String, String)> goals;
  final String heading;
  final String intro;
  final String? error;
  final Key? errorKey;
  final int? progressStep;

  @override
  Widget build(BuildContext context) {
    final step = progressStep;
    return Column(
      key: const Key('profile-role-page'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          homiziText(context, heading),
          style: const TextStyle(
            fontFamily: 'PlusJakartaSans',
            fontSize: 24,
            height: 1.15,
            fontWeight: FontWeight.w800,
            color: HomiziColors.ink,
          ),
        ),
        const SizedBox(height: 8),
        Text(
          homiziText(context, intro),
          style: const TextStyle(
            fontFamily: 'Inter',
            fontSize: 14,
            height: 1.5,
            fontWeight: FontWeight.w500,
            color: HomiziColors.muted,
          ),
        ),
        if (step != null) ...[
          const SizedBox(height: 12),
          ProfileCreateProgress(step: step),
        ],
        const SizedBox(height: 12),
        for (var i = 0; i < goals.length; i++)
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: _RoleCard(
              index: i,
              roleId: goals[i].$1,
              title: goals[i].$2,
              subtitle: goals[i].$3,
              selected: selected.contains(goals[i].$1),
              onTap: () => onToggle(goals[i].$1),
            ),
          ),
        if (error != null)
          Text(
            homiziText(context, error!),
            key: errorKey,
            style: const TextStyle(
              fontFamily: 'Inter',
              fontSize: 13,
              height: 1.35,
              color: HomiziColors.error,
            ),
          ),
      ],
    );
  }
}

class _RoleCard extends StatelessWidget {
  const _RoleCard({
    required this.index,
    required this.roleId,
    required this.title,
    required this.subtitle,
    required this.selected,
    required this.onTap,
  });

  final int index;
  final String roleId;
  final String title;
  final String subtitle;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final meaning = switch (roleId) {
      'host' => IconTileMeaning.home,
      'partner' => IconTileMeaning.money,
      'sharer' => IconTileMeaning.people,
      'finder' => IconTileMeaning.likes,
      _ => IconTileMeaning.location,
    };
    final icon = switch (roleId) {
      'host' => Icons.home_outlined,
      'partner' => Icons.badge_outlined,
      'sharer' => Icons.bedroom_parent_outlined,
      'finder' => Icons.groups_outlined,
      _ => Icons.vpn_key_outlined,
    };
    final card = FadeUp(
      delay: Duration(milliseconds: 60 * index),
      child: Material(
        color: HomiziColors.white,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: BorderSide(
            color: selected ? HomiziColors.accent : HomiziColors.line,
            width: selected ? 2 : 1,
          ),
        ),
        child: InkWell(
          key: Key('profile-role-$roleId'),
          borderRadius: BorderRadius.circular(16),
          onTap: onTap,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 84),
            child: Padding(
              padding: const EdgeInsets.all(10),
              child: Row(
                children: [
                  IconTile(icon: icon, meaning: meaning, label: title),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          homiziText(context, title),
                          style: const TextStyle(
                            fontWeight: FontWeight.w700,
                            fontSize: 15.5,
                            color: HomiziColors.ink,
                          ),
                        ),
                        Text(
                          homiziText(context, subtitle),
                          style: const TextStyle(
                            fontSize: 13,
                            color: HomiziColors.muted,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const Icon(Icons.chevron_right, color: HomiziColors.muted),
                ],
              ),
            ),
          ),
        ),
      ),
    );
    if (!selected) {
      return card;
    }
    return RepeatingAnimation(
      builder: (context, t) {
        final glow = 0.15 + 0.25 * (0.5 - (t - 0.5).abs());
        return DecoratedBox(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(18),
            boxShadow: [
              BoxShadow(
                color: HomiziColors.accent.withValues(alpha: glow),
                blurRadius: 12,
              ),
            ],
          ),
          child: card,
        );
      },
    );
  }
}
