import 'package:flutter/material.dart';
import 'package:homizi/core/format/inr.dart';
import 'package:homizi/core/l10n/translate.dart';
import 'package:homizi/core/theme/homizi_colors.dart';

/// Rent as one "Up to" amount. Homes start at [floor] (₹501), so there is
/// no lower handle: the slider and the quick picks only move the top.
class UpToRentField extends StatelessWidget {
  const UpToRentField({
    required this.floor,
    required this.ceiling,
    required this.value,
    required this.onChanged,
    this.picks = const [10000, 15000, 20000, 30000, 40000],
    super.key,
  });

  final int floor;
  final int ceiling;
  final int value;
  final ValueChanged<int> onChanged;
  final List<int> picks;

  static const _step = 500;

  String _label(BuildContext context, int amount) => amount >= ceiling
      ? homiziText(context, 'Any rent')
      : homiziText(context, 'Up to ${formatInr(amount)}');

  @override
  Widget build(BuildContext context) {
    final shown = value.clamp(floor, ceiling);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          _label(context, shown),
          key: const Key('search-budget-value'),
          style: const TextStyle(
            fontFamily: 'PlusJakartaSans',
            fontSize: 20,
            fontWeight: FontWeight.w800,
            color: HomiziColors.ink,
          ),
        ),
        SliderTheme(
          data: SliderTheme.of(context).copyWith(
            activeTrackColor: HomiziColors.logoOrange,
            inactiveTrackColor: HomiziColors.line,
            thumbColor: HomiziColors.white,
            overlayColor: HomiziColors.logoOrange.withValues(alpha: 0.12),
            trackHeight: 4,
          ),
          child: Slider(
            key: const Key('search-budget-slider'),
            min: floor.toDouble(),
            max: ceiling.toDouble(),
            value: shown.toDouble(),
            semanticFormatterCallback: (v) => _label(context, v.round()),
            onChanged: (v) {
              final snapped = v >= ceiling
                  ? ceiling
                  : ((v / _step).round() * _step).clamp(floor, ceiling);
              onChanged(snapped);
            },
          ),
        ),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              homiziText(context, 'From ${formatInr(floor)}'),
              style: const TextStyle(fontSize: 12, color: HomiziColors.muted),
            ),
            Text(
              homiziText(context, '${formatInr(ceiling)}+'),
              style: const TextStyle(fontSize: 12, color: HomiziColors.muted),
            ),
          ],
        ),
        const SizedBox(height: 10),
        Wrap(
          spacing: 6,
          runSpacing: 6,
          children: [
            for (final pick in [...picks, ceiling])
              ChoiceChip(
                key: Key('search-budget-pick-$pick'),
                label: Text(
                  pick >= ceiling
                      ? homiziText(context, 'Any')
                      : formatInrCompact(pick),
                ),
                selected: shown == pick,
                onSelected: (_) => onChanged(pick),
              ),
          ],
        ),
      ],
    );
  }
}
