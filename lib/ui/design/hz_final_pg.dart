import 'package:flutter/material.dart';
import 'package:homizi/core/l10n/translate.dart';
import 'package:homizi/ui/design/hz.dart';
import 'package:homizi/ui/kit/homizi_refresh_indicator.dart';

/// `.hdr`: back button, a bold title with an italic orange word, a small
/// grey line and an optional picture on the right.
class PgHeader extends StatelessWidget {
  const PgHeader({
    required this.plain,
    required this.italic,
    this.subtitle = '',
    this.onBack,
    this.art,
    super.key,
  });

  final String plain;
  final String italic;
  final String subtitle;
  final VoidCallback? onBack;
  final String? art;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 0),
      child: Row(
        children: [
          if (onBack != null) ...[
            HzBackButton(onPressed: onBack!),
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
                          text: '${homiziText(context, plain)} ',
                          style: Hz.display.copyWith(fontSize: 21, height: 1.2),
                        ),
                      TextSpan(
                        text: homiziText(context, italic),
                        style: Hz.serif.copyWith(fontSize: 22, height: 1.2),
                      ),
                    ],
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                if (subtitle.isNotEmpty)
                  Text(
                    homiziText(context, subtitle),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 12.5, color: Hz.muted),
                  ),
              ],
            ),
          ),
          if (art != null) HzArt(art!, size: 64),
        ],
      ),
    );
  }
}

/// `.box`: a white card with a thin warm line and a soft shadow.
class PgBox extends StatelessWidget {
  const PgBox({
    required this.child,
    this.padding = const EdgeInsets.all(14),
    super.key,
  });

  final Widget child;
  final EdgeInsets padding;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: padding,
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: const Color(0xFFEFE4DA)),
        boxShadow: const [
          BoxShadow(
            color: Color(0x0D172033),
            blurRadius: 24,
            offset: Offset(0, 10),
          ),
        ],
      ),
      child: child,
    );
  }
}

/// `.col`: the orange gradient card.
class PgOrange extends StatelessWidget {
  const PgOrange({
    required this.child,
    this.padding = const EdgeInsets.all(16),
    super.key,
  });

  final Widget child;
  final EdgeInsets padding;

  @override
  Widget build(BuildContext context) {
    const radius = BorderRadius.all(Radius.circular(24));
    return Container(
      decoration: const BoxDecoration(
        borderRadius: radius,
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFFE04A1A), Color(0xFFD63E12), Color(0xFFA82F0C)],
          stops: [0, 0.45, 1],
        ),
        boxShadow: [
          BoxShadow(
            color: Color(0x42D63E12),
            blurRadius: 30,
            offset: Offset(0, 14),
          ),
        ],
      ),
      child: DecoratedBox(
        decoration: const BoxDecoration(
          borderRadius: radius,
          gradient: RadialGradient(
            center: Alignment.topLeft,
            radius: 1.2,
            colors: [Color(0x73FFB79C), Color(0x00FFB79C)],
            stops: [0, 0.55],
          ),
        ),
        child: Padding(padding: padding, child: child),
      ),
    );
  }
}

/// White label over the orange card, like "RENT" or "PREVIEW".
class PgOrangeLabel extends StatelessWidget {
  const PgOrangeLabel(this.text, {super.key});

  final String text;

  @override
  Widget build(BuildContext context) {
    return Text(
      homiziText(context, text).toUpperCase(),
      style: const TextStyle(
        fontSize: 11,
        fontWeight: FontWeight.w700,
        letterSpacing: 1.1,
        color: Color(0xD9FFFFFF),
      ),
    );
  }
}

/// The 38px round − and + of a stepper.
class PgRoundButton extends StatelessWidget {
  const PgRoundButton({
    required this.plus,
    required this.onTap,
    this.size = 38,
    this.buttonKey,
    super.key,
  });

  final bool plus;
  final VoidCallback? onTap;
  final double size;
  final Key? buttonKey;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: homiziText(context, plus ? 'More' : 'Less'),
      child: Material(
        color: Colors.white,
        shape: const CircleBorder(
          side: BorderSide(color: Color(0xFFE7DCD3), width: 1.5),
        ),
        child: InkWell(
          key: buttonKey,
          customBorder: const CircleBorder(),
          onTap: onTap,
          child: SizedBox(
            width: size,
            height: size,
            child: Icon(
              plus ? Icons.add : Icons.remove,
              size: 18,
              color: onTap == null ? Hz.muted : Hz.ink,
            ),
          ),
        ),
      ),
    );
  }
}

/// `.tgl`: picture, bold line, small line and a green switch.
class PgSwitchRow extends StatelessWidget {
  const PgSwitchRow({
    required this.art,
    required this.title,
    required this.value,
    required this.onChanged,
    this.subtitle = '',
    this.first = false,
    this.rowKey,
    super.key,
  });

  final String art;
  final String title;
  final String subtitle;
  final bool value;
  final ValueChanged<bool> onChanged;
  final bool first;
  final Key? rowKey;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      key: rowKey,
      onTap: () => onChanged(!value),
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 12),
        decoration: BoxDecoration(
          border: first
              ? null
              : const Border(top: BorderSide(color: Color(0xFFF3ECE6))),
        ),
        child: Row(
          children: [
            SizedBox(width: 40, height: 36, child: HzArt(art, size: 36)),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    homiziText(context, title),
                    style: Hz.display.copyWith(fontSize: 14, letterSpacing: 0),
                  ),
                  if (subtitle.isNotEmpty)
                    Text(
                      homiziText(context, subtitle),
                      style: const TextStyle(fontSize: 12, color: Hz.muted),
                    ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            PgSwitch(value: value),
          ],
        ),
      ),
    );
  }
}

/// `.sw`: a 46 by 28 switch, green when on.
class PgSwitch extends StatelessWidget {
  const PgSwitch({required this.value, super.key});

  final bool value;

  @override
  Widget build(BuildContext context) {
    return AnimatedContainer(
      duration: const Duration(milliseconds: 300),
      width: 46,
      height: 28,
      padding: const EdgeInsets.all(3),
      alignment: value ? Alignment.centerRight : Alignment.centerLeft,
      decoration: BoxDecoration(
        color: value ? const Color(0xFF1E9E55) : const Color(0xFFE2DCD6),
        borderRadius: BorderRadius.circular(99),
      ),
      child: Container(
        width: 22,
        height: 22,
        decoration: const BoxDecoration(
          color: Colors.white,
          shape: BoxShape.circle,
          boxShadow: [BoxShadow(color: Color(0x33000000), blurRadius: 4)],
        ),
      ),
    );
  }
}

/// A row with a leading picture or face, two lines and a round tick.
class PgPickRow extends StatelessWidget {
  const PgPickRow({
    required this.leading,
    required this.title,
    required this.selected,
    required this.onTap,
    this.subtitle = '',
    this.first = false,
    this.rowKey,
    super.key,
  });

  final Widget leading;
  final String title;
  final String subtitle;
  final bool selected;
  final VoidCallback onTap;
  final bool first;
  final Key? rowKey;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      selected: selected,
      child: InkWell(
        key: rowKey,
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 11),
          decoration: BoxDecoration(
            border: first
                ? null
                : const Border(top: BorderSide(color: Color(0xFFF1ECE7))),
          ),
          child: Row(
            children: [
              leading,
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: Hz.display.copyWith(
                        fontSize: 14.5,
                        letterSpacing: 0,
                      ),
                    ),
                    if (subtitle.isNotEmpty)
                      Text(
                        subtitle,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontSize: 12, color: Hz.muted),
                      ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              AnimatedContainer(
                duration: const Duration(milliseconds: 250),
                width: 24,
                height: 24,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: selected ? Hz.orange : Colors.white,
                  border: Border.all(
                    color: selected ? Hz.orange : const Color(0xFFD8D1CA),
                    width: 2,
                  ),
                ),
                child: selected
                    ? const Icon(Icons.check, size: 14, color: Colors.white)
                    : null,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// `.av` / `.av2`: a round face, or blue initials when there is no photo.
class PgAvatar extends StatelessWidget {
  const PgAvatar({
    required this.name,
    this.photo = '',
    this.size = 40,
    super.key,
  });

  final String name;
  final String photo;
  final double size;

  @override
  Widget build(BuildContext context) {
    final initials = pgInitials(name);
    return Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      clipBehavior: Clip.antiAlias,
      decoration: const BoxDecoration(
        color: Color(0xFFE8EEF9),
        shape: BoxShape.circle,
      ),
      child: photo.isEmpty
          ? Text(
              initials,
              style: Hz.display.copyWith(
                fontSize: size * 0.32,
                letterSpacing: 0,
                color: const Color(0xFF24408E),
              ),
            )
          : Image.network(
              photo,
              width: size,
              height: size,
              fit: BoxFit.cover,
              errorBuilder: (_, _, _) => Text(
                initials,
                style: Hz.display.copyWith(
                  fontSize: size * 0.32,
                  letterSpacing: 0,
                  color: const Color(0xFF24408E),
                ),
              ),
            ),
    );
  }
}

/// Two capital letters of a name. "?" when there is none.
String pgInitials(String name) {
  final parts = name.trim().split(RegExp(r'\s+'));
  final letters = [
    for (final part in parts.take(2))
      if (part.isNotEmpty) part[0].toUpperCase(),
  ];
  return letters.isEmpty ? '?' : letters.join();
}

/// `.chip`: a 34px white pill button with a line; peach when [soft].
class PgChipButton extends StatelessWidget {
  const PgChipButton({
    required this.label,
    required this.onTap,
    this.soft = false,
    this.dark = false,
    this.buttonKey,
    super.key,
  });

  final String label;
  final VoidCallback? onTap;
  final bool soft;

  /// The dark "Mark paid" pill.
  final bool dark;
  final Key? buttonKey;

  @override
  Widget build(BuildContext context) {
    final Color background;
    final Color border;
    final Color text;
    if (dark) {
      background = onTap == null ? Hz.muted : Hz.ink;
      border = background;
      text = Colors.white;
    } else if (soft) {
      background = const Color(0xFFFFF1EB);
      border = const Color(0xFFF2B79F);
      text = const Color(0xFFB3330F);
    } else {
      background = Colors.white;
      border = const Color(0xFFE2DCD6);
      text = Hz.ink;
    }
    return Material(
      color: background,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(dark ? 10 : 999),
        side: BorderSide(color: border),
      ),
      child: InkWell(
        key: buttonKey,
        borderRadius: BorderRadius.circular(dark ? 10 : 999),
        onTap: onTap,
        child: Container(
          height: dark ? 32 : 34,
          padding: const EdgeInsets.symmetric(horizontal: 13),
          alignment: Alignment.center,
          child: Text(
            homiziText(context, label),
            style: TextStyle(
              fontSize: 12.5,
              fontWeight: FontWeight.w700,
              color: text,
            ),
          ),
        ),
      ),
    );
  }
}

/// `.pill`: a small status tag. [tone] is ok, warn, info or grey.
class PgPill extends StatelessWidget {
  const PgPill(this.label, {this.tone = 'grey', this.dot = false, super.key});

  final String label;
  final String tone;
  final bool dot;

  @override
  Widget build(BuildContext context) {
    final (background, color) = switch (tone) {
      'ok' => (const Color(0xFFE7F5EC), const Color(0xFF1E6B3A)),
      'warn' => (const Color(0xFFFFF1EB), const Color(0xFFB3330F)),
      'info' => (const Color(0xFFE8EEF9), const Color(0xFF24408E)),
      _ => (const Color(0xFFF0EBE6), const Color(0xFF4A5262)),
    };
    return Container(
      height: 24,
      padding: const EdgeInsets.symmetric(horizontal: 9),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (dot) ...[
            Container(
              width: 6,
              height: 6,
              decoration: BoxDecoration(color: color, shape: BoxShape.circle),
            ),
            const SizedBox(width: 5),
          ],
          Text(
            homiziText(context, label),
            style: TextStyle(
              fontSize: 11.5,
              fontWeight: FontWeight.w700,
              color: color,
            ),
          ),
        ],
      ),
    );
  }
}

/// `.bd`: one bed square. Free shows +, held shows a note, taken shows the
/// resident's initials, with an orange dot when they are leaving.
class PgBedSquare extends StatelessWidget {
  const PgBedSquare({
    required this.kind,
    this.initials = '',
    this.leaving = false,
    this.onTap,
    this.squareKey,
    this.label = '',
    this.soft = false,
    this.selected = false,
    super.key,
  });

  /// free, held or taken.
  final String kind;

  /// Taken beds in pale blue, as on the allocate page.
  final bool soft;

  /// A free bed picked to allocate: solid green with a tick.
  final bool selected;
  final String initials;
  final bool leaving;
  final VoidCallback? onTap;
  final Key? squareKey;
  final String label;

  @override
  Widget build(BuildContext context) {
    final Color background;
    final Border? border;
    Widget child;
    switch (kind) {
      case 'free':
        background = selected
            ? const Color(0xFF14632F)
            : const Color(0xFFE8F5EC);
        border = Border.all(color: const Color(0xFF14632F), width: 1.5);
        child = Icon(
          selected ? Icons.check : Icons.add,
          size: 18,
          color: selected ? Colors.white : const Color(0xFF14632F),
        );
      case 'held':
        background = const Color(0xFFFFF1EB);
        border = Border.all(color: const Color(0xFFCC3015), width: 1.5);
        child = const HzArt('step_rules', size: 22);
      default:
        background = soft ? const Color(0xFFE8EEF9) : Hz.ink;
        border = null;
        child = Text(
          initials,
          style: Hz.display.copyWith(
            fontSize: 11.5,
            letterSpacing: 0,
            color: soft ? const Color(0xFF24408E) : Colors.white,
          ),
        );
    }
    return Semantics(
      button: onTap != null,
      label: label.isEmpty ? null : homiziText(context, label),
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Material(
            color: background,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(11),
              side: border == null
                  ? BorderSide.none
                  : BorderSide(color: border.top.color, width: 1.5),
            ),
            child: InkWell(
              key: squareKey,
              borderRadius: BorderRadius.circular(11),
              onTap: onTap,
              child: SizedBox(
                width: 36,
                height: 36,
                child: Center(child: child),
              ),
            ),
          ),
          if (leaving)
            Positioned(
              top: -3,
              right: -3,
              child: IgnorePointer(
                child: Container(
                  width: 10,
                  height: 10,
                  decoration: BoxDecoration(
                    color: Hz.orange,
                    shape: BoxShape.circle,
                    border: Border.all(color: Colors.white, width: 2),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// The 54px gradient button with no arrow. Faded and inert when [onPressed]
/// is null.
class PgCtaButton extends StatelessWidget {
  const PgCtaButton({
    required this.label,
    required this.onPressed,
    this.buttonKey,
    super.key,
  });

  final String label;
  final VoidCallback? onPressed;
  final Key? buttonKey;

  @override
  Widget build(BuildContext context) {
    const radius = BorderRadius.all(Radius.circular(16));
    return Semantics(
      button: true,
      enabled: onPressed != null,
      child: Opacity(
        opacity: onPressed == null ? 0.45 : 1,
        child: GestureDetector(
          key: buttonKey,
          onTap: onPressed,
          child: Container(
            height: 54,
            decoration: const BoxDecoration(
              borderRadius: radius,
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [
                  Color(0xFFE04A1A),
                  Color(0xFFD63E12),
                  Color(0xFFA82F0C),
                ],
                stops: [0, 0.45, 1],
              ),
              boxShadow: [
                BoxShadow(
                  color: Color(0x47D63E12),
                  blurRadius: 18,
                  offset: Offset(0, 8),
                ),
              ],
            ),
            alignment: Alignment.center,
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Text(
              homiziText(context, label),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: Hz.display.copyWith(
                fontSize: 16,
                letterSpacing: 0,
                fontWeight: FontWeight.w700,
                color: Colors.white,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// `.cta`: the main button pinned to the bottom over a white fade.
class PgBottomBar extends StatelessWidget {
  const PgBottomBar({required this.child, super.key});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 30),
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0x00FFFFFF), Colors.white],
          stops: [0, 0.28],
        ),
      ),
      child: child,
    );
  }
}

/// The page frame of a PG tool: header, scrolling body and a pinned button.
class PgPage extends StatelessWidget {
  const PgPage({
    required this.header,
    required this.children,
    this.bottom,
    this.pageKey,
    this.onRefresh,
    super.key,
  });

  final Widget header;
  final List<Widget> children;
  final Widget? bottom;
  final Key? pageKey;
  final Future<void> Function()? onRefresh;

  @override
  Widget build(BuildContext context) {
    Widget list = ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: EdgeInsets.fromLTRB(20, 16, 20, bottom == null ? 110 : 130),
      children: children,
    );
    if (onRefresh != null) {
      list = HomiziRefreshIndicator(onRefresh: onRefresh!, child: list);
    }
    return Scaffold(
      key: pageKey,
      backgroundColor: Colors.white,
      body: SafeArea(
        bottom: false,
        child: Stack(
          children: [
            Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                header,
                Expanded(child: list),
              ],
            ),
            if (bottom != null)
              Positioned(
                left: 0,
                right: 0,
                bottom: 0,
                child: PgBottomBar(child: bottom!),
              ),
          ],
        ),
      ),
    );
  }
}

/// `.tabs`: equal tabs on a clear bar; the chosen one sits on a white pill.
/// A count, when given, shows in a small grey badge after the label.
class PgTabs extends StatelessWidget {
  const PgTabs({
    required this.labels,
    required this.selected,
    required this.onSelected,
    this.counts,
    this.keyPrefix = 'pg-tab',
    super.key,
  });

  final List<String> labels;
  final List<int>? counts;
  final int selected;
  final ValueChanged<int> onSelected;
  final String keyPrefix;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.all(4),
      child: Row(
        children: [
          for (var i = 0; i < labels.length; i++)
            Expanded(
              child: Semantics(
                button: true,
                selected: i == selected,
                child: GestureDetector(
                  key: Key('$keyPrefix-$i'),
                  behavior: HitTestBehavior.opaque,
                  onTap: () => onSelected(i),
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 300),
                    height: 40,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: i == selected ? Colors.white : Colors.transparent,
                      borderRadius: BorderRadius.circular(11),
                      boxShadow: i == selected
                          ? const [
                              BoxShadow(
                                color: Color(0x1A172033),
                                blurRadius: 8,
                                offset: Offset(0, 2),
                              ),
                            ]
                          : null,
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          homiziText(context, labels[i]),
                          style: TextStyle(
                            fontSize: 13.5,
                            fontWeight: FontWeight.w700,
                            color: i == selected ? Hz.ink : Hz.muted,
                          ),
                        ),
                        if (counts != null && i < counts!.length) ...[
                          const SizedBox(width: 6),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 7,
                              vertical: 1,
                            ),
                            decoration: BoxDecoration(
                              color: const Color(0xFFF0EBE6),
                              borderRadius: BorderRadius.circular(99),
                            ),
                            child: Text(
                              '${counts![i]}',
                              style: const TextStyle(
                                fontSize: 11.5,
                                fontWeight: FontWeight.w700,
                                color: Color(0xFF4A5262),
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// Room picture for how many share it.
String pgShareArt(int sharing) => switch (sharing) {
  1 => 'share_single',
  2 => 'share_double',
  3 => 'share_triple',
  _ => 'share_four',
};

/// Single, Double, Triple, or "4 sharing".
String pgShareName(int sharing) => switch (sharing) {
  1 => 'Single',
  2 => 'Double',
  3 => 'Triple',
  4 => 'Four',
  final n => '$n sharing',
};

const _pgMonths = [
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

/// "2 Jan".
String pgDay(DateTime day) => '${day.day} ${_pgMonths[day.month - 1]}';

/// "Jan".
String pgMonthShort(DateTime day) => _pgMonths[day.month - 1];
