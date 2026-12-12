import 'package:flutter/material.dart';
import 'package:homizi/core/l10n/translate.dart';
import 'package:homizi/core/theme/homizi_colors.dart';

/// One tile in a three-up compartment bar.
class CompartmentSpec {
  const CompartmentSpec({
    required this.tileKey,
    required this.icon,
    required this.label,
    this.count = 0,
  });

  final Key tileKey;
  final IconData icon;
  final String label;
  final int count;
}

/// Segmented control from the UI kit (Dec 2026): a grey track with equal
/// parts; the picked part is a white thumb. Counts follow the label
/// ("Liked · 6"). [CompartmentSpec.icon] stays for callers.
class CompartmentBar extends StatelessWidget {
  const CompartmentBar({
    required this.items,
    required this.selected,
    required this.onSelected,
    super.key,
  });

  final List<CompartmentSpec> items;
  final int selected;
  final ValueChanged<int> onSelected;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(
        color: HomiziColors.field,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Row(
        children: [
          for (var i = 0; i < items.length; i++)
            Expanded(
              child: _Part(
                spec: items[i],
                selected: i == selected,
                onTap: () => onSelected(i),
              ),
            ),
        ],
      ),
    );
  }
}

class _Part extends StatelessWidget {
  const _Part({
    required this.spec,
    required this.selected,
    required this.onTap,
  });

  final CompartmentSpec spec;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final label = homiziText(context, spec.label);
    final text = spec.count > 0
        ? '$label · ${spec.count > 99 ? '99+' : spec.count}'
        : label;
    return Semantics(
      button: true,
      selected: selected,
      label: label,
      child: GestureDetector(
        key: spec.tileKey,
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          curve: Curves.easeOutCubic,
          height: 40,
          alignment: Alignment.center,
          padding: const EdgeInsets.symmetric(horizontal: 6),
          decoration: BoxDecoration(
            color: selected ? HomiziColors.white : null,
            borderRadius: BorderRadius.circular(11),
            boxShadow: selected
                ? const [
                    BoxShadow(
                      color: HomiziColors.glassShadowSoft,
                      blurRadius: 8,
                      offset: Offset(0, 2),
                    ),
                  ]
                : null,
          ),
          child: ExcludeSemantics(
            child: Text(
              text,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontFamily: 'Inter',
                fontSize: 13,
                fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                color: selected ? HomiziColors.ink : HomiziColors.muted,
              ),
            ),
          ),
        ),
      ),
    );
  }
}
