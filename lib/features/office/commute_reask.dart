import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:homizi/core/backend/registration_repository.dart';
import 'package:homizi/core/l10n/translate.dart';
import 'package:homizi/core/storage/member_state_store.dart';
import 'package:homizi/core/theme/homizi_colors.dart';
import 'package:homizi/features/office/office_repository.dart';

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
  final saved = await showModalBottomSheet<bool>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    backgroundColor: HomiziColors.white,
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
      child: Padding(
        key: const Key('commute-reask-sheet'),
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              homiziText(context, 'Quick check on your commute'),
              style: const TextStyle(
                fontFamily: 'PlusJakartaSans',
                fontSize: 20,
                fontWeight: FontWeight.w800,
                color: HomiziColors.ink,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              homiziText(
                context,
                'Tell us how you get to your office or college, so the '
                'commute on every home is right for you.',
              ),
              style: const TextStyle(color: HomiziColors.muted, height: 1.35),
            ),
            const SizedBox(height: 16),
            Text(
              homiziText(context, 'How do you usually travel?'),
              style: const TextStyle(fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final mode in _modes)
                  ChoiceChip(
                    key: Key('commute-reask-mode-${mode.$1}'),
                    avatar: Icon(
                      mode.$3,
                      size: 18,
                      color: _chipInk(_mode == mode.$1),
                    ),
                    label: Text(homiziText(context, mode.$2)),
                    selectedColor: HomiziColors.primary,
                    backgroundColor: HomiziColors.white,
                    showCheckmark: false,
                    labelStyle: _chipLabel(_mode == mode.$1),
                    selected: _mode == mode.$1,
                    onSelected: (_) => setState(() => _mode = mode.$1),
                  ),
              ],
            ),
            const SizedBox(height: 16),
            Text(
              homiziText(context, 'Longest trip you are happy with'),
              style: const TextStyle(fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final minutes in _limits)
                  ChoiceChip(
                    key: Key('commute-reask-minutes-$minutes'),
                    avatar: Icon(
                      Icons.timer_outlined,
                      size: 18,
                      color: _chipInk(_minutes == minutes),
                    ),
                    label: Text('$minutes min'),
                    selectedColor: HomiziColors.primary,
                    backgroundColor: HomiziColors.white,
                    showCheckmark: false,
                    labelStyle: _chipLabel(_minutes == minutes),
                    selected: _minutes == minutes,
                    onSelected: (_) => setState(() => _minutes = minutes),
                  ),
              ],
            ),
            if (_error != null) ...[
              const SizedBox(height: 10),
              Text(
                homiziText(context, _error!),
                style: const TextStyle(color: HomiziColors.error),
              ),
            ],
            const SizedBox(height: 18),
            Row(
              children: [
                TextButton(
                  key: const Key('commute-reask-later'),
                  onPressed: _saving
                      ? null
                      : () => Navigator.of(context).pop(false),
                  child: Text(homiziText(context, 'Later')),
                ),
                const Spacer(),
                FilledButton(
                  key: const Key('commute-reask-save'),
                  style: FilledButton.styleFrom(
                    backgroundColor: HomiziColors.accent,
                    foregroundColor: HomiziColors.onPrimary,
                  ),
                  onPressed: ready ? () => unawaited(_save()) : null,
                  child: Text(homiziText(context, 'Save')),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

// Selected chips are solid orange with white text; the rest are white with
// ink text, so a selected chip never shows white text on a pale fill.
Color _chipInk(bool selected) =>
    selected ? HomiziColors.onPrimary : HomiziColors.ink;

TextStyle _chipLabel(bool selected) => TextStyle(
  color: _chipInk(selected),
  fontWeight: selected ? FontWeight.w700 : FontWeight.w600,
);
