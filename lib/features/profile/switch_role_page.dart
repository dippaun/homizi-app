import 'package:flutter/material.dart';
import 'package:homizi/core/l10n/translate.dart';
import 'package:homizi/ui/design/hz.dart';
import 'package:homizi/ui/design/hz_social.dart';

/// One role on the Switch role page: its id, name, line and picture.
typedef SwitchRoleOption = (String, String, String, String);

/// The roles a person can switch to, as the canvas lists them.
const switchRoleOptions = <SwitchRoleOption>[
  (
    'tenant',
    'Tenant',
    'Find a flat, room or PG',
    'assets/images/category/flats.webp',
  ),
  (
    'flatmate',
    'Flatmate seeker',
    'Find people to share with',
    'assets/images/category/flatmates.webp',
  ),
  (
    'owner',
    'Owner',
    'List your home, meet tenants',
    'assets/images/category/villas.webp',
  ),
  (
    'pg',
    'PG owner',
    'Beds, enquiries and residents',
    'assets/images/category/pgs.webp',
  ),
  (
    'broker',
    'Broker',
    'Briefs, leads and visits',
    'assets/images/category/rooms.webp',
  ),
];

/// The canvas "Switch role" page. Pops with the picked role id, or null.
class SwitchRolePage extends StatelessWidget {
  const SwitchRolePage({required this.current, super.key});

  /// The role id that is on now.
  final String current;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      body: SafeArea(
        bottom: false,
        child: ListView(
          key: const Key('profile-switch-role-sheet'),
          padding: const EdgeInsets.only(bottom: 40),
          children: [
            HzTitleBar(
              plain: 'Switch',
              italic: 'role',
              subtitle: 'Your profile and chats stay the same',
              onBack: () => Navigator.of(context).pop(),
            ),
            const SizedBox(height: 4),
            for (final option in switchRoleOptions)
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 0, 20, 10),
                child: _RoleRow(
                  key: Key('profile-switch-role-${option.$1}'),
                  option: option,
                  selected: option.$1 == current,
                  onTap: () => Navigator.of(context).pop(option.$1),
                ),
              ),
            Container(
              margin: const EdgeInsets.fromLTRB(20, 6, 20, 0),
              padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
              decoration: BoxDecoration(
                color: const Color(0xFFF6F1EC),
                borderRadius: BorderRadius.circular(14),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Padding(
                    padding: EdgeInsets.only(top: 1),
                    child: Icon(
                      Icons.info_outline_rounded,
                      size: 17,
                      color: Hz.muted,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      homiziText(
                        context,
                        'Switching changes your home screen. Your listings '
                        'and saved homes are kept.',
                      ),
                      style: const TextStyle(
                        fontSize: 12.5,
                        height: 1.4,
                        color: Hz.muted,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _RoleRow extends StatelessWidget {
  const _RoleRow({
    required this.option,
    required this.selected,
    required this.onTap,
    super.key,
  });

  final SwitchRoleOption option;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      selected: selected,
      child: Material(
        color: selected ? const Color(0xFFFFF6F1) : Colors.white,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: BorderSide(
            color: selected ? Hz.orange : Colors.transparent,
            width: 1.5,
          ),
        ),
        child: InkWell(
          borderRadius: BorderRadius.circular(16),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(10, 10, 14, 10),
            child: Row(
              children: [
                Image.asset(
                  option.$4,
                  width: 76,
                  height: 64,
                  fit: BoxFit.contain,
                  excludeFromSemantics: true,
                  errorBuilder: (_, _, _) =>
                      const SizedBox(width: 76, height: 64),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        homiziText(context, option.$2),
                        style: Hz.display.copyWith(
                          fontSize: 15,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        homiziText(context, option.$3),
                        style: const TextStyle(fontSize: 12.5, color: Hz.muted),
                      ),
                    ],
                  ),
                ),
                Container(
                  width: 24,
                  height: 24,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: selected ? Hz.orange : Colors.transparent,
                    border: Border.all(
                      color: selected ? Hz.orange : const Color(0xFFD8D1CA),
                      width: 2,
                    ),
                  ),
                  child: selected
                      ? const Icon(Icons.check, size: 14, color: Colors.white)
                      : null,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
