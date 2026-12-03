import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:homizi/core/routing/route_paths.dart';
import 'package:homizi/core/theme/homizi_colors.dart';
import 'package:homizi/features/session/session_controller.dart';
import 'package:homizi/features/session/session_state.dart';

/// A role an admin can look at the app as, without registering for it.
enum AdminViewRole {
  tenant('Tenant', 'tenant', Icons.person_search_outlined),
  roomie('Roomie', 'roommate', Icons.people_alt_outlined),
  owner('Owner', 'host', Icons.home_work_outlined),
  pgOwner('PG owner', 'host', Icons.apartment_outlined),
  broker('Broker', 'broker', Icons.handshake_outlined);

  const AdminViewRole(this.label, this.wire, this.icon);

  final String label;

  /// The app role the screens read. PG owners use the owner screens.
  final String wire;
  final IconData icon;
}

class AdminPreviewState {
  const AdminPreviewState({required this.role, required this.originalWire});

  final AdminViewRole role;

  /// The admin's own role, restored when the preview ends.
  final String? originalWire;
}

class AdminPreview extends Notifier<AdminPreviewState?> {
  @override
  AdminPreviewState? build() => null;

  void start(AdminViewRole role) {
    final original =
        state?.originalWire ?? ref.read(sessionProvider).homiziWire;
    ref.read(sessionProvider.notifier).previewRole(role.wire);
    state = AdminPreviewState(role: role, originalWire: original);
  }

  void stop() {
    final current = state;
    if (current == null) {
      return;
    }
    state = null;
    final original = current.originalWire;
    if (original != null && isHomiziRoleWire(original)) {
      ref.read(sessionProvider.notifier).previewRole(original);
    }
  }
}

final adminPreviewProvider = NotifierProvider<AdminPreview, AdminPreviewState?>(
  AdminPreview.new,
);

/// Shown on Home while an admin is looking at another role's view.
class AdminPreviewBanner extends ConsumerWidget {
  const AdminPreviewBanner({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final preview = ref.watch(adminPreviewProvider);
    if (preview == null) {
      return const SizedBox.shrink();
    }
    return Container(
      key: const Key('admin-preview-banner'),
      margin: const EdgeInsets.fromLTRB(16, 8, 16, 0),
      padding: const EdgeInsets.fromLTRB(12, 6, 6, 6),
      decoration: BoxDecoration(
        color: HomiziColors.ink,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        children: [
          const Icon(
            Icons.visibility_outlined,
            color: HomiziColors.white,
            size: 18,
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              'Admin preview: viewing as ${preview.role.label}',
              style: const TextStyle(
                color: HomiziColors.white,
                fontWeight: FontWeight.w700,
                fontSize: 13,
              ),
            ),
          ),
          TextButton(
            key: const Key('admin-preview-switch'),
            style: TextButton.styleFrom(foregroundColor: HomiziColors.white),
            onPressed: () => context.push(RoutePaths.adminHome),
            child: const Text('Switch'),
          ),
          TextButton(
            key: const Key('admin-preview-exit'),
            style: TextButton.styleFrom(foregroundColor: HomiziColors.white),
            onPressed: () => ref.read(adminPreviewProvider.notifier).stop(),
            child: const Text('Exit'),
          ),
        ],
      ),
    );
  }
}
