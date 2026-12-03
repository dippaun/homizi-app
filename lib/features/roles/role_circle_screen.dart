import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:homizi/core/l10n/translate.dart';
import 'package:homizi/core/routing/route_paths.dart';
import 'package:homizi/core/theme/homizi_colors.dart';
import 'package:homizi/features/session/session_controller.dart';
import 'package:homizi/features/session/session_state.dart';
import 'package:homizi/ui/kit/kit.dart';

/// Create-profile role picker. Four circles in a 2×2, split by a thin cross.
class RoleCircleScreen extends ConsumerWidget {
  const RoleCircleScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return HandoffScaffold(
      scaffoldKey: const Key('role-circle-screen'),
      bar: HandoffBar(
        title: homiziText(context, 'Add a role'),
        onBack: () => handoffLeave(context),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 32),
        children: [
          Text(
            homiziText(context, 'What would you like to add?'),
            style: handoffHeadline,
          ),
          const SizedBox(height: 8),
          Text(
            homiziText(context, 'Pick one way in. You can change it later.'),
            style: handoffLabel.copyWith(fontSize: 14, height: 1.4),
          ),
          const SizedBox(height: 16),
          const _CircleGrid(),
        ],
      ),
    );
  }
}

class _CircleChoice {
  const _CircleChoice({
    required this.circleKey,
    required this.wire,
    required this.label,
    required this.path,
    required this.image,
    required this.icon,
  });

  final Key circleKey;
  final String wire;
  final String label;
  final String path;
  final String image;
  final IconData icon;
}

const _choices = <_CircleChoice>[
  _CircleChoice(
    circleKey: Key('role-circle-tenant'),
    wire: 'tenant',
    label: 'Tenant',
    path: RoutePaths.personalize,
    image: 'assets/images/real/apartment.webp',
    icon: Icons.apartment,
  ),
  _CircleChoice(
    circleKey: Key('role-circle-host'),
    wire: 'host',
    label: 'Owner/Host',
    path: '${RoutePaths.roleReady}?role=host',
    image: 'assets/images/real/exterior.webp',
    icon: Icons.house_outlined,
  ),
  _CircleChoice(
    circleKey: Key('role-circle-roommate'),
    wire: 'roommate',
    label: 'Roommate Finder',
    path: RoutePaths.sharerSetup,
    image: 'assets/images/real/people.webp',
    icon: Icons.groups_outlined,
  ),
  _CircleChoice(
    circleKey: Key('role-circle-broker'),
    wire: 'broker',
    label: 'Broker',
    path: RoutePaths.partnerSetup,
    image: 'assets/images/real/apartment.webp',
    icon: Icons.real_estate_agent_outlined,
  ),
];

class _CircleGrid extends ConsumerWidget {
  const _CircleGrid();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Column(
      children: [
        for (final choice in _choices)
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: _Circle(
              choice: choice,
              onTap: () => unawaited(_pick(context, ref, choice)),
            ),
          ),
      ],
    );
  }
}

class _Circle extends StatelessWidget {
  const _Circle({required this.choice, required this.onTap});

  final _CircleChoice choice;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final label = homiziText(context, choice.label);
    return HandoffChoice(
      choiceKey: choice.circleKey,
      title: label,
      leading: ClipRRect(
        borderRadius: BorderRadius.circular(10),
        child: Image.asset(
          choice.image,
          width: 40,
          height: 40,
          fit: BoxFit.cover,
          excludeFromSemantics: true,
          errorBuilder: (context, error, stackTrace) => ColoredBox(
            color: HomiziColors.soft,
            child: Icon(choice.icon, color: HomiziColors.accent),
          ),
        ),
      ),
      selected: false,
      onTap: onTap,
    );
  }
}

Future<void> _pick(
  BuildContext context,
  WidgetRef ref,
  _CircleChoice choice,
) async {
  final phase = ref.read(sessionProvider).phase;
  if (phase == SessionPhase.ready || phase == SessionPhase.needsRole) {
    await ref.read(sessionProvider.notifier).selectPrimaryRole(choice.wire);
  }
  if (!context.mounted) {
    return;
  }
  unawaited(context.push(choice.path));
}
