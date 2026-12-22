import 'package:flutter/material.dart';
import 'package:homizi/core/l10n/translate.dart';
import 'package:homizi/ui/design/hz.dart';
import 'package:homizi/ui/design/hz_desk.dart';

/// The canvas `.fld`: a small bold label above a 50px rounded box.
class HzLabeledField extends StatelessWidget {
  const HzLabeledField({
    required this.label,
    required this.controller,
    this.fieldKey,
    this.hint,
    this.number = false,
    this.maxLines = 1,
    this.onChanged,
    super.key,
  });

  final String label;
  final TextEditingController controller;
  final Key? fieldKey;
  final String? hint;
  final bool number;
  final int maxLines;
  final ValueChanged<String>? onChanged;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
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
          maxLines: maxLines,
          onChanged: onChanged,
          keyboardType: number ? TextInputType.number : null,
          style: const TextStyle(
            fontSize: 15,
            fontWeight: FontWeight.w500,
            color: Hz.ink,
          ),
          decoration: hzFieldDecoration(context, hint: hint),
        ),
      ],
    );
  }
}

/// The canvas peach result panel (`.hero2`): soft gradient, thin warm line.
class HzPeachPanel extends StatelessWidget {
  const HzPeachPanel({
    required this.child,
    this.panelKey,
    this.padding = const EdgeInsets.fromLTRB(20, 18, 16, 18),
    super.key,
  });

  final Widget child;
  final Key? panelKey;
  final EdgeInsets padding;

  @override
  Widget build(BuildContext context) {
    return Container(
      key: panelKey,
      width: double.infinity,
      padding: padding,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: const Color(0xFFF6E4D9)),
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFFFFF6F1), Colors.white],
        ),
      ),
      child: child,
    );
  }
}

/// The canvas `.note`: a small picture and a grey line on a peach wash.
class HzWashNote extends StatelessWidget {
  const HzWashNote(this.text, {required this.art, this.noteKey, super.key});

  final String text;
  final String art;
  final Key? noteKey;

  @override
  Widget build(BuildContext context) {
    return Container(
      key: noteKey,
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
      decoration: BoxDecoration(
        color: Hz.wash,
        borderRadius: BorderRadius.circular(18),
      ),
      child: Row(
        children: [
          HzArt(art),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              homiziText(context, text),
              style: const TextStyle(
                fontSize: 12.5,
                height: 1.5,
                color: Hz.muted,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
