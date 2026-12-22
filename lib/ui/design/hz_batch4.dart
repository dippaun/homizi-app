import 'package:flutter/material.dart';
import 'package:homizi/core/l10n/translate.dart';
import 'package:homizi/ui/design/hz.dart';

/// Form parts of the Dec 2026 canvas: `.fld` labels, `.inp` boxes, the
/// `.hs` picture tiles and the `.hero2` peach summary panel.

/// `.fld>span`: the 13px semibold label above a field.
class HzFieldLabel extends StatelessWidget {
  const HzFieldLabel(this.text, {super.key});

  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Text(
        homiziText(context, text),
        style: const TextStyle(
          color: Hz.ink,
          fontSize: 13,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }
}

/// `.inp` decoration: 50px, 14px corners, warm hairline, orange on focus.
InputDecoration hzInputDecoration({String? hint}) {
  OutlineInputBorder border(Color color) => OutlineInputBorder(
    borderRadius: BorderRadius.circular(14),
    borderSide: BorderSide(color: color, width: 1.5),
  );
  return InputDecoration(
    hintText: hint,
    hintStyle: const TextStyle(color: Hz.muted, fontSize: 15),
    isDense: true,
    filled: true,
    fillColor: Colors.white,
    contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 15),
    border: border(Hz.line),
    enabledBorder: border(Hz.line),
    focusedBorder: border(Hz.orange),
  );
}

/// A labelled `.inp` text box.
class HzTextField extends StatelessWidget {
  const HzTextField({
    required this.label,
    required this.controller,
    this.fieldKey,
    this.hint,
    this.maxLines = 1,
    this.onChanged,
    super.key,
  });

  final String label;
  final TextEditingController controller;
  final Key? fieldKey;
  final String? hint;
  final int maxLines;
  final ValueChanged<String>? onChanged;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        HzFieldLabel(label),
        TextField(
          key: fieldKey,
          controller: controller,
          minLines: maxLines,
          maxLines: maxLines,
          onChanged: onChanged,
          style: const TextStyle(
            color: Hz.ink,
            fontSize: 15,
            fontWeight: FontWeight.w500,
          ),
          decoration: hzInputDecoration(
            hint: hint == null ? null : homiziText(context, hint!),
          ),
        ),
      ],
    );
  }
}

/// A labelled `.inp` box that opens a picker, such as the moving date.
class HzPickBox extends StatelessWidget {
  const HzPickBox({
    required this.label,
    required this.value,
    required this.icon,
    required this.onTap,
    this.boxKey,
    super.key,
  });

  final String label;
  final String value;
  final IconData icon;
  final VoidCallback onTap;
  final Key? boxKey;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        HzFieldLabel(label),
        Material(
          color: Colors.white,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
            side: const BorderSide(color: Hz.line, width: 1.5),
          ),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            key: boxKey,
            onTap: onTap,
            child: SizedBox(
              height: 50,
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 14),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        value,
                        style: const TextStyle(
                          color: Hz.ink,
                          fontSize: 15,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ),
                    Icon(icon, size: 18, color: Hz.muted),
                  ],
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

/// `.hs label`: a bordered picture tile that turns peach and orange when
/// chosen.
class HzPictureTile extends StatelessWidget {
  const HzPictureTile({
    required this.art,
    required this.label,
    required this.selected,
    required this.onTap,
    this.tileKey,
    super.key,
  });

  /// File name under assets/images/choice, without `.webp`.
  final String art;
  final String label;
  final bool selected;
  final VoidCallback onTap;
  final Key? tileKey;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      selected: selected,
      child: Material(
        color: selected ? Hz.wash : Colors.white,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: BorderSide(color: selected ? Hz.orange : Hz.line, width: 1.5),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          key: tileKey,
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(4, 10, 4, 9),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                HzArt(art, size: 46),
                const SizedBox(height: 4),
                Text(
                  homiziText(context, label),
                  textAlign: TextAlign.center,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: selected ? const Color(0xFFB3330F) : Hz.ink,
                    fontSize: 12.5,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// `.hero2`: the peach summary panel with a label, a bold line, a muted
/// line and a floating picture on the right.
class HzHeroPanel extends StatelessWidget {
  const HzHeroPanel({
    required this.label,
    required this.title,
    required this.art,
    this.subtitle,
    this.panelKey,
    super.key,
  });

  final String label;
  final Widget title;
  final String art;
  final String? subtitle;
  final Key? panelKey;

  @override
  Widget build(BuildContext context) {
    return Container(
      key: panelKey,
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
                Text(
                  homiziText(context, label).toUpperCase(),
                  style: Hz.label.copyWith(color: const Color(0xFFB3330F)),
                ),
                const SizedBox(height: 8),
                title,
                if (subtitle != null && subtitle!.isNotEmpty) ...[
                  const SizedBox(height: 4),
                  Text(
                    subtitle!,
                    style: const TextStyle(fontSize: 12.5, color: Hz.muted),
                  ),
                ],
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

/// `.note`: the peach note with a small picture.
class HzPeachNote extends StatelessWidget {
  const HzPeachNote(this.text, {this.art = 'scene_chat', super.key});

  final String text;
  final String art;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
      decoration: BoxDecoration(
        color: Hz.wash,
        borderRadius: BorderRadius.circular(18),
      ),
      child: Row(
        children: [
          HzArt(art, size: 44),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              homiziText(context, text),
              style: const TextStyle(
                color: Hz.muted,
                fontSize: 12.5,
                height: 1.5,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// `.pill`: a small status pill.
class HzStatusPill extends StatelessWidget {
  const HzStatusPill(this.text, {this.good = false, super.key});

  final String text;
  final bool good;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 24,
      padding: const EdgeInsets.symmetric(horizontal: 9),
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: good ? const Color(0xFFE7F5EC) : const Color(0xFFFFF1EB),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        text,
        style: TextStyle(
          color: good ? const Color(0xFF1E6B3A) : const Color(0xFFB3330F),
          fontSize: 11.5,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }
}
