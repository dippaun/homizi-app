import 'package:flutter/material.dart';
import 'package:homizi/core/l10n/translate.dart';
import 'package:homizi/core/widgets/listing_widgets.dart';
import 'package:homizi/ui/design/hz.dart';

/// The canvas experience choices and the years each one saves.
const hzBrokerYearChips = ['0–2', '3–5', '6–10', '10+'];
const hzBrokerYearValues = [1, 4, 8, 12];

/// The chip that covers a saved number of years.
int hzBrokerYearChipFor(int years) {
  if (years <= 2) {
    return 0;
  }
  if (years <= 5) {
    return 1;
  }
  if (years <= 10) {
    return 2;
  }
  return 3;
}

/// Small bold label above a canvas field.
class HzBrokerLabel extends StatelessWidget {
  const HzBrokerLabel(this.text, {super.key});

  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Text(
        homiziText(context, text),
        style: const TextStyle(
          fontFamily: 'Inter',
          fontSize: 12.5,
          fontWeight: FontWeight.w700,
          color: Hz.ink,
        ),
      ),
    );
  }
}

const hzBrokerFieldText = TextStyle(
  fontFamily: 'Inter',
  fontSize: 15,
  fontWeight: FontWeight.w600,
  color: Hz.ink,
);

/// The canvas field: 52 high, round 16, a picture inside on the left and a
/// green tick on the right once the answer is valid.
InputDecoration hzBrokerField(
  BuildContext context, {
  required String art,
  String? hint,
  String? helper,
  bool ok = false,
}) {
  OutlineInputBorder border(Color color) => OutlineInputBorder(
    borderRadius: BorderRadius.circular(16),
    borderSide: BorderSide(color: color, width: 1.5),
  );
  return InputDecoration(
    hintText: hint == null ? null : homiziText(context, hint),
    hintStyle: hzBrokerFieldText.copyWith(color: const Color(0xFF8A92A3)),
    helperText: helper == null ? null : homiziText(context, helper),
    helperStyle: const TextStyle(fontSize: 11.5, color: Color(0xFF7A8396)),
    filled: true,
    fillColor: Colors.white,
    contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 15),
    prefixIcon: Padding(
      padding: const EdgeInsets.only(left: 10, right: 6),
      child: HzArt(art, size: 34),
    ),
    prefixIconConstraints: const BoxConstraints(minWidth: 50, minHeight: 34),
    suffixIcon: ok ? const HzBrokerTick() : null,
    suffixIconConstraints: const BoxConstraints(minWidth: 46, minHeight: 22),
    enabledBorder: border(const Color(0xFFE7DED8)),
    border: border(const Color(0xFFE7DED8)),
    focusedBorder: border(Hz.accent),
  );
}

/// Green round tick shown inside a valid field.
class HzBrokerTick extends StatelessWidget {
  const HzBrokerTick({super.key});

  @override
  Widget build(BuildContext context) {
    return Center(
      widthFactor: 1,
      child: Container(
        width: 22,
        height: 22,
        decoration: const BoxDecoration(
          color: Color(0xFF1E9E4F),
          shape: BoxShape.circle,
        ),
        child: const Icon(Icons.check_rounded, size: 14, color: Colors.white),
      ),
    );
  }
}

/// The round profile photo with a white ring and the camera badge.
class HzBrokerAvatar extends StatelessWidget {
  const HzBrokerAvatar({
    required this.name,
    required this.photoRef,
    this.onChange,
    super.key,
  });

  final String name;
  final String? photoRef;

  /// Opens the photo picker. Without it the photo is shown read-only.
  final VoidCallback? onChange;

  @override
  Widget build(BuildContext context) {
    final photo = Container(
      width: 96,
      height: 96,
      decoration: const BoxDecoration(
        color: Colors.white,
        shape: BoxShape.circle,
        boxShadow: [
          BoxShadow(
            color: Color(0x24172033),
            blurRadius: 24,
            offset: Offset(0, 10),
          ),
        ],
      ),
      padding: const EdgeInsets.all(4),
      child: HostAvatar(
        name: name.trim().isEmpty ? 'You' : name.trim(),
        photoRef: photoRef,
        radius: 44,
      ),
    );
    return Center(
      child: SizedBox(
        width: 96,
        height: 96,
        child: Stack(
          clipBehavior: Clip.none,
          children: [
            photo,
            if (onChange != null)
              Positioned(
                right: -2,
                bottom: 2,
                child: Semantics(
                  button: true,
                  label: homiziText(context, 'Choose photo'),
                  child: GestureDetector(
                    key: const Key('broker-avatar-change'),
                    behavior: HitTestBehavior.opaque,
                    onTap: onChange,
                    child: Container(
                      width: 34,
                      height: 34,
                      alignment: Alignment.center,
                      decoration: const BoxDecoration(
                        color: Colors.white,
                        shape: BoxShape.circle,
                        boxShadow: [
                          BoxShadow(
                            color: Color(0x26172033),
                            blurRadius: 12,
                            offset: Offset(0, 4),
                          ),
                        ],
                      ),
                      child: const HzArt('step_photo', size: 24),
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// The canvas experience card: a picture and four year chips.
class HzBrokerYears extends StatelessWidget {
  const HzBrokerYears({
    required this.selected,
    required this.onSelected,
    super.key,
  });

  /// Index into [hzBrokerYearChips], or null when nothing is chosen yet.
  final int? selected;
  final ValueChanged<int> onSelected;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: const Color(0xFFFBF7F4),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        children: [
          const HzArt('broker_individual', size: 50),
          const SizedBox(width: 12),
          const Spacer(),
          for (var i = 0; i < hzBrokerYearChips.length; i++) ...[
            if (i > 0) const SizedBox(width: 6),
            _YearChip(
              key: Key('broker-years-$i'),
              label: hzBrokerYearChips[i],
              on: selected == i,
              onTap: () => onSelected(i),
            ),
          ],
        ],
      ),
    );
  }
}

class _YearChip extends StatelessWidget {
  const _YearChip({
    required this.label,
    required this.on,
    required this.onTap,
    super.key,
  });

  final String label;
  final bool on;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      selected: on,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 300),
          width: 44,
          height: 36,
          alignment: Alignment.center,
          transform: Matrix4.translationValues(0, on ? -2 : 0, 0),
          decoration: BoxDecoration(
            color: on ? Hz.accent : Colors.white,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: on ? Hz.accent : const Color(0xFFEDE5DF),
              width: 1.5,
            ),
          ),
          child: Text(
            label,
            maxLines: 1,
            style: TextStyle(
              fontFamily: 'Inter',
              fontSize: 12.5,
              fontWeight: FontWeight.w800,
              color: on ? Colors.white : Hz.ink,
            ),
          ),
        ),
      ),
    );
  }
}
