import 'package:flutter/material.dart';
import 'package:homizi/core/l10n/translate.dart';
import 'package:homizi/ui/design/hz.dart';

/// One art choice from the canvas forms: a picture, a label under it, an
/// orange glow and a tick when picked.
class HzPickTile extends StatelessWidget {
  const HzPickTile({
    required this.art,
    required this.label,
    required this.selected,
    required this.onTap,
    this.sub,
    this.artSize = 46,
    this.underline = false,
    super.key,
  });

  final String art;
  final String label;
  final String? sub;
  final bool selected;
  final VoidCallback onTap;
  final double artSize;

  /// A short orange bar under a picked single choice, instead of a tick.
  final bool underline;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      selected: selected,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(16),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 2),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Stack(
                clipBehavior: Clip.none,
                children: [
                  DecoratedBox(
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      boxShadow: selected
                          ? const [
                              BoxShadow(
                                color: Color(0x33F75620),
                                blurRadius: 18,
                                spreadRadius: 2,
                              ),
                            ]
                          : null,
                    ),
                    child: HzArt(art, size: artSize),
                  ),
                  if (selected && !underline)
                    Positioned(
                      right: -10,
                      top: -4,
                      child: Container(
                        width: 18,
                        height: 18,
                        decoration: const BoxDecoration(
                          color: Hz.orange,
                          shape: BoxShape.circle,
                        ),
                        child: const Icon(
                          Icons.check,
                          size: 12,
                          color: Colors.white,
                        ),
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 6),
              Text(
                homiziText(context, label),
                textAlign: TextAlign.center,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 12,
                  height: 1.2,
                  fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                  color: selected ? Hz.accent : Hz.ink,
                ),
              ),
              if (sub != null)
                Text(
                  homiziText(context, sub!),
                  textAlign: TextAlign.center,
                  style: const TextStyle(fontSize: 11, color: Hz.muted),
                ),
              if (underline && selected) ...[
                const SizedBox(height: 6),
                Container(
                  width: 22,
                  height: 3,
                  decoration: BoxDecoration(
                    color: Hz.accent,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

/// Tiles in rows of [columns], each the same width.
class HzPickGrid extends StatelessWidget {
  const HzPickGrid({required this.children, this.columns = 4, super.key});

  final List<Widget> children;
  final int columns;

  @override
  Widget build(BuildContext context) {
    final rows = <Widget>[];
    for (var i = 0; i < children.length; i += columns) {
      rows.add(
        Padding(
          padding: const EdgeInsets.only(bottom: 6),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              for (var j = i; j < i + columns; j++)
                Expanded(
                  child: j < children.length
                      ? children[j]
                      : const SizedBox.shrink(),
                ),
            ],
          ),
        ),
      );
    }
    return Column(mainAxisSize: MainAxisSize.min, children: rows);
  }
}

/// The bold form heading ("Size", "Furnishing") with an optional small
/// grey line at the right ("Tick all that apply").
class HzFormLabel extends StatelessWidget {
  const HzFormLabel(this.text, {this.trailing, this.small = false, super.key});

  final String text;
  final String? trailing;

  /// A smaller sub heading, like "Inside the flat".
  final bool small;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: 6, bottom: 8),
      child: Row(
        children: [
          Expanded(
            child: Text(
              homiziText(context, text),
              style: TextStyle(
                fontFamily: 'PlusJakartaSans',
                fontSize: small ? 14 : 16,
                fontWeight: FontWeight.w800,
                color: Hz.ink,
              ),
            ),
          ),
          if (trailing != null)
            Text(
              homiziText(context, trailing!),
              style: const TextStyle(fontSize: 12, color: Hz.muted),
            ),
        ],
      ),
    );
  }
}

/// The canvas form box: white, rounded, a thin line.
InputDecoration hzFieldDecoration(
  BuildContext context, {
  String? hint,
  String? prefix,
}) {
  OutlineInputBorder border(Color color) => OutlineInputBorder(
    borderRadius: BorderRadius.circular(14),
    borderSide: BorderSide(color: color),
  );
  return InputDecoration(
    hintText: hint == null ? null : homiziText(context, hint),
    prefixText: prefix,
    filled: true,
    fillColor: Colors.white,
    contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
    enabledBorder: border(Hz.line),
    border: border(Hz.line),
    focusedBorder: border(Hz.accent),
  );
}

/// Picture for an amenity key in the listing drafts.
String hzAmenityArt(String key) => switch (key) {
  'wifi' => 'am_wifi',
  'fridge' => 'am_fridge',
  'ac' => 'am_ac',
  'fans' => 'am_fan',
  'washing_machine' => 'am_washing',
  'tv' => 'am_tv',
  'gas_pipeline' => 'am_gas',
  'geyser' => 'am_geyser',
  'ro' || 'water_purifier' => 'am_ro',
  'balcony' => 'am_balcony',
  'lift' => 'am_lift',
  'security' => 'am_security',
  'power_backup' => 'am_power',
  'gym' => 'am_gym',
  _ => 'am_wifi',
};
