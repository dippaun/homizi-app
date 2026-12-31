import 'package:flutter/material.dart';
import 'package:homizi/core/l10n/translate.dart';
import 'package:homizi/ui/design/hz.dart';

/// Parts of the broker list pages on the Dec 2026 canvas (Tenant briefs,
/// Leads, Listings you manage, Visits, Broker home and Partner desk).

const _weekdays = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
const _months = [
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

/// "Sat 21 Dec".
String hzBkDay(DateTime when) {
  final local = when.toLocal();
  return '${_weekdays[local.weekday - 1]} ${local.day} '
      '${_months[local.month - 1]}';
}

/// "DEC".
String hzBkMonth(DateTime when) => _months[when.toLocal().month - 1];

/// "11:00 AM".
String hzBkTime(DateTime when) {
  final local = when.toLocal();
  final hour = local.hour % 12 == 0 ? 12 : local.hour % 12;
  final minute = local.minute.toString().padLeft(2, '0');
  return '$hour:$minute ${local.hour < 12 ? 'AM' : 'PM'}';
}

/// "11 AM" (or "11:30 AM").
String hzBkShortTime(DateTime when) {
  final local = when.toLocal();
  final hour = local.hour % 12 == 0 ? 12 : local.hour % 12;
  final half = local.hour < 12 ? 'AM' : 'PM';
  if (local.minute == 0) {
    return '$hour $half';
  }
  return '$hour:${local.minute.toString().padLeft(2, '0')} $half';
}

/// "2h", "1d", "1w" since [at].
String hzBkAgo(DateTime at) {
  final minutes = DateTime.now().difference(at).inMinutes;
  if (minutes < 60) {
    return '${minutes < 1 ? 1 : minutes}m';
  }
  if (minutes < 60 * 24) {
    return '${minutes ~/ 60}h';
  }
  if (minutes < 60 * 24 * 7) {
    return '${minutes ~/ (60 * 24)}d';
  }
  return '${minutes ~/ (60 * 24 * 7)}w';
}

/// The canvas orange gradient (`.hot`).
const hzBkHotGradient = LinearGradient(
  begin: Alignment.topLeft,
  end: Alignment.bottomRight,
  colors: [Color(0xFFE04A1A), Color(0xFFD63E12), Color(0xFFA82F0C)],
  stops: [0, 0.45, 1],
);

/// `.bt`: round back button, "Listings you *manage*" and a small grey
/// line, with an optional round button on the right. [plain] or [italic]
/// may be empty.
class HzBkTop extends StatelessWidget {
  const HzBkTop({
    required this.onBack,
    this.plain = '',
    this.italic = '',
    this.sub = '',
    this.trailing,
    super.key,
  });

  final String plain;
  final String italic;
  final String sub;
  final VoidCallback? onBack;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final back = onBack;
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 10, 20, 0),
      child: Row(
        children: [
          if (back != null) ...[
            HzBackButton(onPressed: back),
            const SizedBox(width: 12),
          ],
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text.rich(
                  TextSpan(
                    children: [
                      if (plain.isNotEmpty)
                        TextSpan(
                          text: italic.isEmpty
                              ? homiziText(context, plain)
                              : '${homiziText(context, plain)} ',
                        ),
                      if (italic.isNotEmpty)
                        TextSpan(
                          text: homiziText(context, italic),
                          style: Hz.serif,
                        ),
                    ],
                  ),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: Hz.display.copyWith(fontSize: 23, height: 1.15),
                ),
                if (sub.trim().isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.only(top: 3),
                    child: Text(
                      homiziText(context, sub),
                      style: const TextStyle(
                        fontSize: 12.5,
                        color: Hz.muted,
                        height: 1.4,
                      ),
                    ),
                  ),
              ],
            ),
          ),
          ?trailing,
        ],
      ),
    );
  }
}

/// `.ib`: the round white button with a soft shadow.
class HzBkRoundButton extends StatelessWidget {
  const HzBkRoundButton({
    required this.icon,
    required this.label,
    required this.onPressed,
    this.buttonKey,
    this.dot = false,
    super.key,
  });

  final IconData icon;
  final String label;
  final VoidCallback onPressed;
  final Key? buttonKey;

  /// A small orange dot (unread).
  final bool dot;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: homiziText(context, label),
      child: GestureDetector(
        key: buttonKey,
        onTap: onPressed,
        child: Container(
          width: 44,
          height: 44,
          decoration: const BoxDecoration(
            color: Colors.white,
            shape: BoxShape.circle,
            boxShadow: [
              BoxShadow(
                color: Color(0x1A172033),
                blurRadius: 12,
                offset: Offset(0, 2),
              ),
            ],
          ),
          child: Stack(
            alignment: Alignment.center,
            children: [
              Icon(icon, size: 21, color: Hz.ink),
              if (dot)
                Positioned(
                  top: 9,
                  right: 10,
                  child: Container(
                    width: 9,
                    height: 9,
                    decoration: BoxDecoration(
                      color: Hz.orange,
                      shape: BoxShape.circle,
                      border: Border.all(color: Colors.white, width: 2),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

/// `.hero.hot`: the orange card with a big line, a bold line, a small line
/// and a picture in the bottom right corner.
class HzBkHero extends StatelessWidget {
  const HzBkHero({
    required this.big,
    required this.title,
    required this.art,
    this.line = '',
    this.heroKey,
    this.onTap,
    super.key,
  });

  final String big;
  final String title;
  final String line;
  final String art;
  final Key? heroKey;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return Padding(
      key: heroKey,
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 0),
      child: GestureDetector(
        onTap: onTap,
        child: Container(
          decoration: BoxDecoration(
            gradient: hzBkHotGradient,
            borderRadius: BorderRadius.circular(24),
            boxShadow: const [
              BoxShadow(
                color: Color(0x42D63E12),
                blurRadius: 28,
                offset: Offset(0, 14),
              ),
            ],
          ),
          clipBehavior: Clip.antiAlias,
          child: Stack(
            children: [
              Positioned(
                right: -2,
                bottom: -4,
                child: SizedBox(
                  width: 140,
                  height: 128,
                  child: HzArt(art, size: 140),
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(18, 18, 140, 18),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      homiziText(context, big),
                      style: Hz.display.copyWith(
                        fontSize: 30,
                        height: 1,
                        letterSpacing: -0.9,
                        color: Colors.white,
                      ),
                    ),
                    const SizedBox(height: 5),
                    Text(
                      homiziText(context, title),
                      style: Hz.display.copyWith(
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                        letterSpacing: 0,
                        color: Colors.white,
                      ),
                    ),
                    if (line.isNotEmpty) ...[
                      const SizedBox(height: 3),
                      Text(
                        homiziText(context, line),
                        style: const TextStyle(
                          fontSize: 12,
                          height: 1.45,
                          color: Color(0xD9FFFFFF),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// `.seg2`: two tabs with a count each; the picked one is a white pill.
class HzBkSeg extends StatelessWidget {
  const HzBkSeg({
    required this.labels,
    required this.counts,
    required this.selected,
    required this.onSelected,
    required this.keyPrefix,
    super.key,
  });

  final List<String> labels;
  final List<int> counts;
  final int selected;
  final ValueChanged<int> onSelected;
  final String keyPrefix;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(24, 16, 24, 0),
      child: Row(
        children: [
          for (var i = 0; i < labels.length; i++) ...[
            if (i > 0) const SizedBox(width: 6),
            Expanded(
              child: GestureDetector(
                key: Key('$keyPrefix-$i'),
                onTap: () => onSelected(i),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 250),
                  height: 38,
                  decoration: BoxDecoration(
                    color: i == selected ? Colors.white : Colors.transparent,
                    borderRadius: BorderRadius.circular(12),
                    boxShadow: i == selected
                        ? const [
                            BoxShadow(
                              color: Color(0x14172033),
                              blurRadius: 8,
                              offset: Offset(0, 2),
                            ),
                          ]
                        : null,
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Text(
                        homiziText(context, labels[i]),
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                          color: i == selected ? Hz.ink : Hz.muted,
                        ),
                      ),
                      if (i < counts.length) ...[
                        const SizedBox(width: 6),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 7,
                            vertical: 2,
                          ),
                          decoration: BoxDecoration(
                            color: const Color(0x12172033),
                            borderRadius: BorderRadius.circular(99),
                          ),
                          child: Text(
                            '${counts[i]}',
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w800,
                              color: i == selected ? Hz.ink : Hz.muted,
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

/// `.note`: the soft green note with a picture.
class HzBkNote extends StatelessWidget {
  const HzBkNote(
    this.text, {
    this.art = 'step_rules',
    this.margin = const EdgeInsets.fromLTRB(20, 18, 20, 0),
    super.key,
  });

  final String text;
  final String art;
  final EdgeInsets margin;

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: margin,
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: const Color(0xFFF4FAF6),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: const Color(0xFFDCEFE3)),
      ),
      child: Row(
        children: [
          SizedBox(width: 42, height: 38, child: HzArt(art, size: 38)),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              homiziText(context, text),
              style: const TextStyle(
                fontSize: 12.5,
                height: 1.45,
                color: Color(0xFF2F4A3A),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// `.face`: a round photo, or the first letter on peach when there is none.
class HzBkFace extends StatelessWidget {
  const HzBkFace({
    required this.name,
    this.photo = '',
    this.size = 48,
    this.border = 0,
    super.key,
  });

  final String name;
  final String photo;
  final double size;
  final double border;

  @override
  Widget build(BuildContext context) {
    final letter = name.trim().isEmpty
        ? '?'
        : name.trim().characters.first.toUpperCase();
    final initial = Center(
      child: Text(
        letter,
        style: Hz.display.copyWith(fontSize: size * 0.4, color: Hz.accent),
      ),
    );
    final url = photo.trim();
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: const Color(0xFFFFE6DA),
        border: border > 0
            ? Border.all(color: Colors.white, width: border)
            : null,
      ),
      clipBehavior: Clip.antiAlias,
      child: url.isEmpty
          ? initial
          : url.startsWith('http')
          ? Image.network(
              url,
              fit: BoxFit.cover,
              alignment: const Alignment(0, -0.6),
              errorBuilder: (context, error, stack) => initial,
            )
          : Image.asset(
              url,
              fit: BoxFit.cover,
              errorBuilder: (context, error, stack) => initial,
            ),
    );
  }
}

/// `.pl`: a small status pill. Tones: new, ok, visit, grey, amber.
class HzBkPill extends StatelessWidget {
  const HzBkPill(this.label, {this.tone = 'grey', this.dot, super.key});

  final String label;
  final String tone;

  /// A small dot before the label; by default only on "new".
  final bool? dot;

  @override
  Widget build(BuildContext context) {
    final (bg, fg) = switch (tone) {
      'new' => (const Color(0xFFFFF1EB), const Color(0xFFB3330F)),
      'ok' => (const Color(0xFFE7F5EC), const Color(0xFF1E6B3A)),
      'visit' => (const Color(0xFFEEF0FF), const Color(0xFF3B3FB0)),
      'amber' => (const Color(0xFFFFF6E6), const Color(0xFF9A5B00)),
      _ => (const Color(0xFFF0EBE6), const Color(0xFF4A5262)),
    };
    return Container(
      height: 22,
      padding: const EdgeInsets.symmetric(horizontal: 9),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(99),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (dot ?? tone == 'new') ...[
            Container(
              width: 6,
              height: 6,
              decoration: BoxDecoration(
                color: tone == 'ok' ? const Color(0xFF1E9E4F) : Hz.accent,
                shape: BoxShape.circle,
              ),
            ),
            const SizedBox(width: 5),
          ],
          Text(
            homiziText(context, label),
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w700,
              color: fg,
            ),
          ),
        ],
      ),
    );
  }
}

/// `.sh`: a bold section title with a small grey note or link on the right.
class HzBkHead extends StatelessWidget {
  const HzBkHead(
    this.title, {
    this.note = '',
    this.onNote,
    this.noteKey,
    this.size = 17,
    this.underline = false,
    super.key,
  });

  final String title;
  final String note;
  final VoidCallback? onNote;
  final Key? noteKey;
  final double size;

  /// The note is a dark underlined link (Broker home).
  final bool underline;

  @override
  Widget build(BuildContext context) {
    final noteText = Text(
      homiziText(context, note),
      style: underline
          ? const TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w700,
              color: Hz.ink,
              decoration: TextDecoration.underline,
            )
          : const TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: Color(0xFF7A8396),
            ),
    );
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 24, 20, 12),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          Expanded(
            child: Text(
              homiziText(context, title),
              style: Hz.display.copyWith(fontSize: size, letterSpacing: -0.25),
            ),
          ),
          if (note.isNotEmpty)
            onNote == null
                ? noteText
                : GestureDetector(key: noteKey, onTap: onNote, child: noteText),
        ],
      ),
    );
  }
}

/// "working" → "Working", "self_employed" → "Self employed". Text that
/// already has a capital letter is kept.
String hzBkLabel(String raw) {
  final clean = raw.trim().replaceAll('_', ' ');
  if (clean.isEmpty || clean != clean.toLowerCase()) {
    return clean;
  }
  return '${clean[0].toUpperCase()}${clean.substring(1)}';
}
