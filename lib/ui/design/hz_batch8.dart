import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:homizi/core/l10n/translate.dart';
import 'package:homizi/ui/design/hz.dart';

/// `.fld`: a small dark label over a 50px white box with a soft border.
class HzField extends StatelessWidget {
  const HzField({
    required this.label,
    required this.controller,
    this.fieldKey,
    this.hint,
    this.keyboardType,
    this.maxLines = 1,
    this.textCapitalization = TextCapitalization.none,
    this.onChanged,
    this.inputFormatters,
    super.key,
  });

  final String label;
  final TextEditingController controller;
  final ValueChanged<String>? onChanged;
  final List<TextInputFormatter>? inputFormatters;
  final Key? fieldKey;
  final String? hint;
  final TextInputType? keyboardType;
  final int maxLines;
  final TextCapitalization textCapitalization;

  @override
  Widget build(BuildContext context) {
    const border = OutlineInputBorder(
      borderRadius: BorderRadius.all(Radius.circular(14)),
      borderSide: BorderSide(color: Hz.line, width: 1.5),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          homiziText(context, label),
          style: const TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.w600,
            color: Hz.ink,
          ),
        ),
        const SizedBox(height: 6),
        TextField(
          key: fieldKey,
          controller: controller,
          keyboardType: keyboardType,
          maxLines: maxLines,
          textCapitalization: textCapitalization,
          onChanged: onChanged,
          inputFormatters: inputFormatters,
          style: const TextStyle(
            fontSize: 15,
            fontWeight: FontWeight.w500,
            color: Hz.ink,
          ),
          decoration: InputDecoration(
            isDense: true,
            hintText: hint == null ? null : homiziText(context, hint!),
            hintStyle: const TextStyle(color: Color(0xFF9AA1AD)),
            filled: true,
            fillColor: Colors.white,
            contentPadding: const EdgeInsets.symmetric(
              horizontal: 14,
              vertical: 15,
            ),
            border: border,
            enabledBorder: border,
            focusedBorder: border.copyWith(
              borderSide: const BorderSide(color: Hz.orange, width: 1.5),
            ),
          ),
        ),
      ],
    );
  }
}

/// `.fld` with a drop-down: a label over a 50px white box.
class HzDropdown<T> extends StatelessWidget {
  const HzDropdown({
    required this.label,
    required this.value,
    required this.items,
    required this.onChanged,
    this.fieldKey,
    super.key,
  });

  final String label;
  final T value;

  /// (value, shown text).
  final List<(T, String)> items;
  final ValueChanged<T> onChanged;
  final Key? fieldKey;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          homiziText(context, label),
          style: const TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.w600,
            color: Hz.ink,
          ),
        ),
        const SizedBox(height: 6),
        Container(
          key: fieldKey,
          height: 50,
          padding: const EdgeInsets.symmetric(horizontal: 12),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: Hz.line, width: 1.5),
          ),
          child: DropdownButtonHideUnderline(
            child: DropdownButton<T>(
              value: value,
              isExpanded: true,
              borderRadius: BorderRadius.circular(14),
              icon: const Icon(
                Icons.keyboard_arrow_down_rounded,
                color: Hz.muted,
              ),
              style: const TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w500,
                color: Hz.ink,
              ),
              items: [
                for (final item in items)
                  DropdownMenuItem<T>(
                    value: item.$1,
                    child: Text(
                      homiziText(context, item.$2),
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
              ],
              onChanged: (next) {
                if (next != null) {
                  onChanged(next);
                }
              },
            ),
          ),
        ),
      ],
    );
  }
}

/// `.hero2`: the peach money card with a picture on the right.
class HzMoneyHero extends StatelessWidget {
  const HzMoneyHero({
    required this.eyebrow,
    required this.amount,
    required this.line,
    required this.art,
    this.amountKey,
    super.key,
  });

  final String eyebrow;
  final String amount;
  final String line;
  final String art;
  final Key? amountKey;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(20, 18, 16, 18),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: const Color(0xFFF6E4D9)),
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFFFFF6F1), Colors.white],
        ),
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      width: 8,
                      height: 8,
                      decoration: const BoxDecoration(
                        color: Hz.orange,
                        shape: BoxShape.circle,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Flexible(
                      child: Text(
                        homiziText(context, eyebrow),
                        style: const TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                          color: Color(0xFFB3330F),
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: Text(
                    amount,
                    key: amountKey,
                    style: Hz.display.copyWith(fontSize: 34, height: 1.1),
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  homiziText(context, line),
                  style: const TextStyle(fontSize: 12.5, color: Hz.muted),
                ),
              ],
            ),
          ),
          const SizedBox(width: 12),
          HzArt(art, size: 92),
        ],
      ),
    );
  }
}

/// `.bar`: a 10px rounded track with the orange fill.
class HzBar extends StatelessWidget {
  const HzBar({required this.fraction, super.key});

  final double fraction;

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(99),
      child: SizedBox(
        height: 10,
        child: ColoredBox(
          color: const Color(0xFFF3E7E0),
          child: Align(
            alignment: Alignment.centerLeft,
            child: FractionallySizedBox(
              widthFactor: fraction.clamp(0.0, 1.0).toDouble(),
              child: const DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(colors: [Hz.orange, Hz.accent]),
                ),
                child: SizedBox.expand(),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// `.pill.warn`: a small peach count pill.
class HzWarnPill extends StatelessWidget {
  const HzWarnPill(this.label, {super.key});

  final String label;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 24,
      padding: const EdgeInsets.symmetric(horizontal: 9),
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: const Color(0xFFFFEDE4),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        homiziText(context, label),
        style: const TextStyle(
          fontSize: 11.5,
          fontWeight: FontWeight.w700,
          color: Color(0xFFB3330F),
        ),
      ),
    );
  }
}

/// `.li`: a canvas list row with a 56px picture, a bold title over a muted
/// line, and something on the right.
class HzListRow extends StatelessWidget {
  const HzListRow({
    required this.art,
    required this.title,
    this.subtitle,
    this.trailing,
    this.onTap,
    this.rowKey,
    super.key,
  });

  final String art;
  final String title;
  final String? subtitle;
  final Widget? trailing;
  final VoidCallback? onTap;
  final Key? rowKey;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      key: rowKey,
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        child: Row(
          children: [
            HzArt(art, size: 56),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    homiziText(context, title),
                    style: Hz.display.copyWith(fontSize: 15),
                  ),
                  if (subtitle != null && subtitle!.trim().isNotEmpty) ...[
                    const SizedBox(height: 2),
                    Text(
                      homiziText(context, subtitle!),
                      style: const TextStyle(
                        fontSize: 12.5,
                        color: Hz.muted,
                      ),
                    ),
                  ],
                ],
              ),
            ),
            if (trailing != null) ...[const SizedBox(width: 10), trailing!],
          ],
        ),
      ),
    );
  }
}

/// White card around canvas list rows, a hairline between them.
class HzRowCard extends StatelessWidget {
  const HzRowCard({required this.children, super.key});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: Hz.card(),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(20),
        child: Material(
          type: MaterialType.transparency,
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 4),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (var i = 0; i < children.length; i++) ...[
                  if (i > 0)
                    const Divider(
                      height: 1,
                      thickness: 1,
                      color: Color(0xFFF0EBE6),
                    ),
                  children[i],
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// `dd Mon yyyy`, as the canvas writes dates.
String hzDay(DateTime day) {
  const months = [
    'Jan',
    'Feb',
    'Mar',
    'Apr',
    'May',
    'Jun',
    'Jul',
    'Aug',
    'Sep',
    'Oct',
    'Nov',
    'Dec',
  ];
  return '${day.day} ${months[day.month - 1]} ${day.year}';
}

/// `.stp`: a label with round minus and plus buttons and a big count.
class HzStepper extends StatelessWidget {
  const HzStepper({
    required this.label,
    required this.value,
    required this.onChanged,
    this.min = 0,
    this.max = 99,
    this.keyPrefix = 'hz-stepper',
    super.key,
  });

  final String label;

  /// Below [min]+1 shows a dash: not answered yet.
  final int value;
  final ValueChanged<int> onChanged;
  final int min;
  final int max;
  final String keyPrefix;

  @override
  Widget build(BuildContext context) {
    Widget round(String id, IconData icon, VoidCallback? onTap) {
      return Semantics(
        button: true,
        child: GestureDetector(
          key: Key('$keyPrefix-$id'),
          onTap: onTap,
          child: Container(
            width: 38,
            height: 38,
            decoration: BoxDecoration(
              color: Colors.white,
              shape: BoxShape.circle,
              border: Border.all(color: const Color(0xFFE7DCD3), width: 1.5),
            ),
            child: Icon(
              icon,
              size: 18,
              color: onTap == null ? const Color(0xFFC9C2BB) : Hz.ink,
            ),
          ),
        ),
      );
    }

    return Row(
      children: [
        Expanded(
          child: Text(
            homiziText(context, label),
            style: Hz.display.copyWith(fontSize: 15),
          ),
        ),
        round(
          'minus',
          Icons.remove_rounded,
          value > min ? () => onChanged(value - 1) : null,
        ),
        SizedBox(
          width: 64,
          child: Text(
            value <= min ? '–' : '$value',
            key: Key('$keyPrefix-value'),
            textAlign: TextAlign.center,
            style: Hz.display.copyWith(fontSize: 20),
          ),
        ),
        round(
          'plus',
          Icons.add_rounded,
          value < max ? () => onChanged(value + 1) : null,
        ),
      ],
    );
  }
}

/// `.box`: a soft white panel with a warm hairline.
BoxDecoration hzBox() => BoxDecoration(
  color: Colors.white,
  borderRadius: BorderRadius.circular(20),
  border: Border.all(color: const Color(0xFFEFE4DA)),
  boxShadow: const [
    BoxShadow(color: Color(0x0D172033), blurRadius: 24, offset: Offset(0, 10)),
  ],
);

/// `.lbl2`: a small spaced grey capital label above a group.
class HzGroupLabel extends StatelessWidget {
  const HzGroupLabel(this.text, {super.key});

  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Text(
        homiziText(context, text).toUpperCase(),
        style: const TextStyle(
          fontSize: 11,
          fontWeight: FontWeight.w700,
          letterSpacing: 1.1,
          color: Color(0xFF7A8396),
        ),
      ),
    );
  }
}
