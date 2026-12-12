import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:homizi/core/l10n/translate.dart';
import 'package:homizi/core/theme/homizi_colors.dart';
import 'package:homizi/core/widgets/glass_surface.dart';
import 'package:homizi/features/fit/fit_providers.dart';
import 'package:homizi/features/fit/fit_result.dart';
import 'package:homizi/features/session/sign_in_source.dart';

/// "What Homizi learned" on the Priorities screen, with a reset.
class LearnedWeightsPanel extends ConsumerWidget {
  const LearnedWeightsPanel({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (!ref.watch(signedInProvider)) {
      return const SizedBox.shrink();
    }
    final learned = ref.watch(learnedWeightsProvider);
    // UI kit (C1): the panel shows only once likes and passes taught
    // something, so a new account sees the ranked list first.
    final rows = learned.asData?.value;
    if (rows == null || rows.isEmpty) {
      return const SizedBox.shrink();
    }
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
      child: DecoratedBox(
        decoration: glassCardDecoration(),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
          child: learned.when(
            loading: () => const Text('What Homizi learned'),
            error: (_, _) => const SizedBox.shrink(),
            data: (rows) => _Body(rows: rows),
          ),
        ),
      ),
    );
  }
}

class _Body extends ConsumerStatefulWidget {
  const _Body({required this.rows});

  final List<LearnedWeight> rows;

  @override
  ConsumerState<_Body> createState() => _BodyState();
}

class _BodyState extends ConsumerState<_Body> {
  var _busy = false;
  String? _note;

  Future<void> _reset() async {
    setState(() {
      _busy = true;
      _note = null;
    });
    try {
      await ref.read(fitClientProvider).resetLearnedWeights();
      refreshFits(ref.read(fitEpochProvider.notifier));
      ref.invalidate(learnedWeightsProvider);
      if (mounted) {
        setState(
          () => _note = 'Reset. The next matches use your saved priorities.',
        );
      }
    } on Object {
      if (mounted) {
        setState(() => _note = 'Reset did not save. Try again.');
      }
    } finally {
      if (mounted) {
        setState(() => _busy = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final rows = widget.rows;
    return Column(
      key: const Key('what-homizi-learned'),
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          homiziText(context, 'What Homizi learned'),
          style: theme.textTheme.titleMedium?.copyWith(
            fontFamily: 'PlusJakartaSans',
            color: HomiziColors.ink,
            fontWeight: FontWeight.w800,
          ),
        ),
        const SizedBox(height: 8),
        if (rows.isEmpty)
          Text(
            homiziText(
              context,
              'Nothing has shifted yet. Likes and passes teach this.',
            ),
            key: const Key('learned-weights-empty'),
            style: theme.textTheme.bodyMedium?.copyWith(
              color: HomiziColors.inkSoft,
            ),
          )
        else
          for (final row in rows)
            Padding(
              padding: const EdgeInsets.only(bottom: 6),
              child: Text(
                homiziText(context, '${row.sideLabel} · ${row.line}'),
                key: Key('learned-${row.side}-${row.factor}'),
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: HomiziColors.ink,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
        const SizedBox(height: 8),
        Align(
          alignment: Alignment.centerLeft,
          child: TextButton(
            key: const Key('learned-weights-reset'),
            onPressed: _busy ? null : _reset,
            child: Text(homiziText(context, _busy ? 'Resetting…' : 'Reset')),
          ),
        ),
        if (_note != null)
          Text(
            homiziText(context, _note!),
            style: theme.textTheme.bodySmall?.copyWith(
              color: HomiziColors.inkSoft,
            ),
          ),
      ],
    );
  }
}
