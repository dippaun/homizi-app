import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:homizi/core/backend/registration_repository.dart';
import 'package:homizi/core/l10n/translate.dart';
import 'package:homizi/core/storage/member_state_store.dart';
import 'package:homizi/features/office/office_repository.dart';
import 'package:homizi/ui/design/hz.dart';
import 'package:homizi/ui/design/hz_signup.dart';
import 'package:homizi/ui/design/hz_social.dart';
import 'package:homizi/ui/kit/homizi_sheet.dart';

/// Per-person flag in member_app_state. The database sets it to 'pending'
/// for the offices that still held the column defaults (two-wheeler, 30 min)
/// and to 'done' once save_my_office gets both answers. Never asked again.
const commuteReaskKey = 'homizi.commute_reask';

var _askedThisVisit = false;

/// Shows the one-time "How do you travel?" sheet when the flag is pending.
/// Nothing is chosen for the person; Save needs both answers.
Future<void> maybeAskCommuteAgain(BuildContext context, WidgetRef ref) async {
  if (_askedThisVisit) {
    return;
  }
  final value = await MemberStateStore.read(commuteReaskKey);
  if (value != 'pending' || !context.mounted || _askedThisVisit) {
    return;
  }
  _askedThisVisit = true;
  final saved = await showHomiziSheet<bool>(
    context: context,
    isScrollControlled: true,
    builder: (_) => const CommuteReaskSheet(),
  );
  if (saved == true) {
    ref.read(officeRevisionProvider.notifier).bump();
  }
}

/// Runs [maybeAskCommuteAgain] once after the first frame.
class CommuteReaskTrigger extends ConsumerStatefulWidget {
  const CommuteReaskTrigger({required this.child, super.key});

  final Widget child;

  @override
  ConsumerState<CommuteReaskTrigger> createState() =>
      _CommuteReaskTriggerState();
}

class _CommuteReaskTriggerState extends ConsumerState<CommuteReaskTrigger> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        unawaited(maybeAskCommuteAgain(context, ref));
      }
    });
  }

  @override
  Widget build(BuildContext context) => widget.child;
}

const _modes = <(String, String, IconData)>[
  ('two_wheeler', 'Two-wheeler', Icons.two_wheeler_rounded),
  ('car', 'Car', Icons.directions_car_filled_rounded),
  ('public_transport', 'Bus or metro', Icons.directions_transit_filled_rounded),
  ('walk', 'Walk', Icons.directions_walk_rounded),
];

const _limits = <int>[15, 30, 45, 60];

class CommuteReaskSheet extends StatefulWidget {
  const CommuteReaskSheet({super.key});

  @override
  State<CommuteReaskSheet> createState() => _CommuteReaskSheetState();
}

class _CommuteReaskSheetState extends State<CommuteReaskSheet> {
  String? _mode;
  int? _minutes;
  var _saving = false;
  String? _error;

  Future<void> _save() async {
    final mode = _mode;
    final minutes = _minutes;
    if (mode == null || minutes == null) {
      return;
    }
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      await RegistrationRepository.saveMyOffice(
        transportMode: mode,
        maxCommuteMinutes: minutes,
      );
      await MemberStateStore.write(commuteReaskKey, 'done');
      if (mounted) {
        Navigator.of(context).pop(true);
      }
    } on Object {
      if (mounted) {
        setState(() {
          _saving = false;
          _error = 'That could not be saved. Try again.';
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final ready = _mode != null && _minutes != null && !_saving;
    return SafeArea(
      child: SingleChildScrollView(
        key: const Key('commute-reask-sheet'),
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                const HzArt('step_areas', size: 44),
                const SizedBox(width: 10),
                Expanded(
                  child: Text.rich(
                    TextSpan(
                      children: [
                        TextSpan(
                          text:
                              '${homiziText(context, 'Quick check on your')} ',
                          style: Hz.display.copyWith(fontSize: 20, height: 1.2),
                        ),
                        TextSpan(
                          text: homiziText(context, 'commute'),
                          style: Hz.serif.copyWith(fontSize: 20, height: 1.2),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Text(
              homiziText(
                context,
                'Tell us how you get to your office or college, so the '
                'commute on every home is right for you.',
              ),
              style: const TextStyle(
                fontSize: 14,
                height: 1.4,
                color: Hz.muted,
              ),
            ),
            const SizedBox(height: 18),
            Text(
              homiziText(context, 'How do you usually travel?'),
              style: Hz.display.copyWith(fontSize: 16),
            ),
            const SizedBox(height: 10),
            GridView.count(
              crossAxisCount: 2,
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              mainAxisSpacing: 10,
              crossAxisSpacing: 10,
              childAspectRatio: 2.6,
              children: [
                for (final (wire, label, icon) in _modes)
                  _ModeTile(
                    tileKey: Key('commute-reask-mode-$wire'),
                    label: label,
                    icon: icon,
                    selected: _mode == wire,
                    onTap: () => setState(() => _mode = wire),
                  ),
              ],
            ),
            const SizedBox(height: 18),
            Text(
              homiziText(context, 'Longest trip you are happy with'),
              style: Hz.display.copyWith(fontSize: 16),
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                for (final minutes in _limits) ...[
                  if (minutes != _limits.first) const SizedBox(width: 8),
                  Expanded(
                    child: HzChip(
                      chipKey: Key('commute-reask-minutes-$minutes'),
                      label: '$minutes min',
                      selected: _minutes == minutes,
                      onTap: () => setState(() => _minutes = minutes),
                    ),
                  ),
                ],
              ],
            ),
            if (_error != null) ...[
              const SizedBox(height: 12),
              Text(
                homiziText(context, _error!),
                style: const TextStyle(color: Hz.danger, fontSize: 13),
              ),
            ],
            const SizedBox(height: 20),
            HzSignupButton(
              buttonKey: const Key('commute-reask-save'),
              label: 'Save',
              busy: _saving,
              onPressed: ready ? () => unawaited(_save()) : null,
            ),
            const SizedBox(height: 4),
            TextButton(
              key: const Key('commute-reask-later'),
              onPressed: _saving
                  ? null
                  : () => Navigator.of(context).pop(false),
              child: Text(
                homiziText(context, 'Later'),
                style: const TextStyle(
                  fontFamily: 'PlusJakartaSans',
                  fontSize: 15,
                  fontWeight: FontWeight.w700,
                  color: Hz.ink,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// A travel mode as a canvas option card: the mode in a peach tile and its
/// name; the chosen one has an ink line and an orange tile.
class _ModeTile extends StatelessWidget {
  const _ModeTile({
    required this.tileKey,
    required this.label,
    required this.icon,
    required this.selected,
    required this.onTap,
  });

  final Key tileKey;
  final String label;
  final IconData icon;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      selected: selected,
      label: homiziText(context, label),
      excludeSemantics: true,
      child: GestureDetector(
        key: tileKey,
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          padding: const EdgeInsets.symmetric(horizontal: 10),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: selected ? Hz.ink : Hz.line,
              width: selected ? 1.5 : 1,
            ),
          ),
          child: Row(
            children: [
              AnimatedContainer(
                duration: const Duration(milliseconds: 200),
                width: 34,
                height: 34,
                decoration: BoxDecoration(
                  color: selected ? Hz.orange : const Color(0xFFFFF0EA),
                  borderRadius: BorderRadius.circular(11),
                ),
                child: Icon(
                  icon,
                  size: 19,
                  color: selected ? Colors.white : Hz.accent,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  homiziText(context, label),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 13.5,
                    fontWeight: selected ? FontWeight.w700 : FontWeight.w600,
                    color: selected ? const Color(0xFFCC3015) : Hz.ink,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
