import 'package:flutter/material.dart';
import 'package:homizi/core/l10n/translate.dart';
import 'package:homizi/core/theme/homizi_colors.dart';
import 'package:homizi/features/profile_create/profile_create_draft.dart';
import 'package:homizi/ui/kit/kit.dart';

/// Occupation as icon tiles. The older "Working professional" value selects
/// Salaried until the person picks again.
///
/// Other opens a field for the person's own words. That text is the occupation.
class OccupationPicker extends StatefulWidget {
  const OccupationPicker({
    required this.selected,
    required this.onSelected,
    this.error,
    super.key,
  });

  final String? selected;
  final ValueChanged<String> onSelected;
  final String? error;

  static IconData iconFor(String tile) {
    return switch (tile) {
      'Student' => RealLifeIcons.school,
      'Salaried' => RealLifeIcons.work,
      'Business' => RealLifeIcons.briefcase,
      'Freelancer' => RealLifeIcons.freelancer,
      _ => RealLifeIcons.more,
    };
  }

  @override
  State<OccupationPicker> createState() => _OccupationPickerState();
}

class _OccupationPickerState extends State<OccupationPicker> {
  final _custom = TextEditingController();
  final _customFocus = FocusNode();

  static const _wires = <String>{
    'student',
    'working_professional',
    'self_employed',
    'homemaker',
    'retired',
    'other',
  };

  @override
  void initState() {
    super.initState();
    _custom.text = _customText(widget.selected);
  }

  @override
  void didUpdateWidget(OccupationPicker oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.selected == oldWidget.selected) {
      return;
    }
    final next = _customText(widget.selected);
    if (next == _custom.text) {
      return;
    }
    _custom.value = TextEditingValue(
      text: next,
      selection: TextSelection.collapsed(offset: next.length),
    );
  }

  @override
  void dispose() {
    _custom.dispose();
    _customFocus.dispose();
    super.dispose();
  }

  String? _tile(String? stored) {
    if (stored == null || stored.trim().isEmpty) {
      return stored;
    }
    if (profileOccupationTiles.contains(stored)) {
      return stored;
    }
    if (profileOccupationSelected('Salaried', stored)) {
      return 'Salaried';
    }
    if (_wires.contains(stored)) {
      return stored == 'other' ? 'Other' : stored;
    }
    return 'Other';
  }

  bool _preset(String value) {
    final text = value.trim();
    return profileOccupationOptions.contains(text) || _wires.contains(text);
  }

  /// Typed job, kept as entered so a trailing space can still be typed.
  String _customText(String? stored) {
    if (stored == null || _preset(stored)) {
      return '';
    }
    return stored;
  }

  void _choose(String value) {
    if (value != 'Other') {
      widget.onSelected(value);
      return;
    }
    if (_tile(widget.selected) != 'Other') {
      widget.onSelected('Other');
    }
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        _customFocus.requestFocus();
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final stored = widget.selected;
    final open = _tile(stored) == 'Other';
    final motionOff = MediaQuery.disableAnimationsOf(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          KitChoiceField<String>(
            key: const Key('profile-occupation-tiles'),
            boxed: true,
            gap: 0,
            label: 'Occupation',
            icon: RealLifeIcons.work,
            error: open ? null : widget.error,
            selected: _tile(stored),
            options: [
              for (final tile in profileOccupationTiles)
                KitOption(
                  value: tile,
                  label: tile,
                  icon: OccupationPicker.iconFor(tile),
                  key: Key('occupation-$tile'),
                ),
            ],
            onChanged: _choose,
          ),
          AnimatedSize(
            duration: motionOff
                ? Duration.zero
                : const Duration(milliseconds: 220),
            curve: Curves.easeOutCubic,
            alignment: Alignment.topCenter,
            child: open
                ? _otherField(context)
                : const SizedBox(width: double.infinity),
          ),
        ],
      ),
    );
  }

  Widget _otherField(BuildContext context) {
    final problem = widget.error;
    return Padding(
      padding: const EdgeInsets.only(top: 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            homiziText(context, 'Your occupation'),
            style: kitFieldLabelStyle,
          ),
          const SizedBox(height: 6),
          TextField(
            key: const Key('profile-occupation-other'),
            controller: _custom,
            focusNode: _customFocus,
            maxLength: 40,
            textCapitalization: TextCapitalization.words,
            style: const TextStyle(color: HomiziColors.ink, fontSize: 16),
            cursorColor: HomiziColors.logoOrange,
            onChanged: (value) {
              widget.onSelected(value.isEmpty ? 'Other' : value);
            },
            decoration: kitInputDecoration(
              hint: homiziText(context, 'Your occupation'),
            ).copyWith(counterText: ''),
          ),
          if (problem != null) ...[
            const SizedBox(height: 6),
            Text(
              homiziText(context, problem),
              style: const TextStyle(color: HomiziColors.error, fontSize: 12),
            ),
          ],
        ],
      ),
    );
  }
}
