import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:homizi/core/l10n/translate.dart';
import 'package:homizi/core/routing/route_paths.dart';
import 'package:homizi/ui/design/hz.dart';
import 'package:homizi/ui/design/hz_social.dart';

const _weekdays = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
const _months = [
  'January',
  'February',
  'March',
  'April',
  'May',
  'June',
  'July',
  'August',
  'September',
  'October',
  'November',
  'December',
];

/// The start hours a tenant can pick, by part of the day.
const visitHours = [
  [10, 11, 12],
  [14, 15, 16],
  [17, 18, 19],
];

String visitHourLabel(int hour) {
  final h = hour > 12 ? hour - 12 : hour;
  return '$h:00 ${hour >= 12 ? 'PM' : 'AM'}';
}

String visitDayLabel(DateTime day) =>
    '${_weekdays[day.weekday - 1]}, ${day.day} ${_months[day.month - 1].substring(0, 3)}';

/// Canvas "Book a visit": the tenant picks a day and one to three start
/// times. Pops with the chosen times, or null when they go back.
class VisitBookingScreen extends StatefulWidget {
  const VisitBookingScreen({this.name, this.title, this.avatar, super.key});

  final String? name;
  final String? title;
  final String? avatar;

  static Future<List<DateTime>?> pick(
    BuildContext context, {
    String? name,
    String? title,
    String? avatar,
  }) {
    return Navigator.of(context).push<List<DateTime>>(
      MaterialPageRoute(
        builder: (_) =>
            VisitBookingScreen(name: name, title: title, avatar: avatar),
      ),
    );
  }

  @override
  State<VisitBookingScreen> createState() => _VisitBookingScreenState();
}

class _VisitBookingScreenState extends State<VisitBookingScreen> {
  late final List<DateTime> _days;
  int _day = 0;
  int _part = 0;
  final Set<int> _hours = {11};

  @override
  void initState() {
    super.initState();
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    _days = [for (var i = 1; i <= 7; i++) today.add(Duration(days: i))];
  }

  List<DateTime> get _slots {
    final day = _days[_day];
    final hours = _hours.toList()..sort();
    return [for (final h in hours) day.add(Duration(hours: h))];
  }

  void _toggle(int hour) {
    setState(() {
      if (_hours.contains(hour)) {
        _hours.remove(hour);
      } else if (_hours.length < 3) {
        _hours.add(hour);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final name = widget.name?.trim() ?? '';
    final title = widget.title?.trim() ?? '';
    final avatar = widget.avatar?.trim() ?? '';
    final slots = _slots;
    return Scaffold(
      key: const Key('visit-booking-screen'),
      backgroundColor: Colors.white,
      body: SafeArea(
        bottom: false,
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 12, 20, 6),
              child: Row(
                children: [
                  HzBackButton(
                    onPressed: () => Navigator.of(context).maybePop(),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        if (name.isNotEmpty)
                          Text(
                            name.toUpperCase(),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: Hz.label,
                          ),
                        Text.rich(
                          TextSpan(
                            children: [
                              TextSpan(
                                text: '${homiziText(context, 'Book a')} ',
                                style: Hz.display.copyWith(fontSize: 22),
                              ),
                              TextSpan(
                                text: homiziText(context, 'visit'),
                                style: Hz.serif.copyWith(fontSize: 24),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(20, 8, 20, 40),
                children: [
                  if (title.isNotEmpty || name.isNotEmpty) ...[
                    Row(
                      children: [
                        const HzArt('glass_2bhk', size: 72),
                        const SizedBox(width: 14),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              if (title.isNotEmpty)
                                Text(
                                  title,
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                  style: Hz.display.copyWith(fontSize: 16),
                                ),
                              if (name.isNotEmpty) ...[
                                const SizedBox(height: 6),
                                Row(
                                  children: [
                                    if (avatar.isNotEmpty) ...[
                                      CircleAvatar(
                                        radius: 10,
                                        backgroundImage: NetworkImage(avatar),
                                      ),
                                      const SizedBox(width: 6),
                                    ],
                                    Expanded(
                                      child: Text(
                                        '${homiziText(context, 'With')} $name',
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: const TextStyle(
                                          fontSize: 12.5,
                                          fontWeight: FontWeight.w600,
                                          color: Color(0xFF1E6B3A),
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ],
                            ],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 16),
                    const Divider(height: 1, color: Color(0xFFF0EBE6)),
                    const SizedBox(height: 18),
                  ],
                  _Step(
                    number: '01',
                    title: 'Day',
                    trailing:
                        '${_months[_days[_day].month - 1]} ${_days[_day].year}',
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      for (var i = 0; i < _days.length; i++) ...[
                        if (i > 0) const SizedBox(width: 6),
                        Expanded(
                          child: _DayCell(
                            key: Key('visit-day-$i'),
                            day: _days[i],
                            selected: i == _day,
                            onTap: () => setState(() => _day = i),
                          ),
                        ),
                      ],
                    ],
                  ),
                  const SizedBox(height: 24),
                  const _Step(number: '02', title: 'Time', trailing: 'Up to 3'),
                  const SizedBox(height: 12),
                  HzSegments(
                    labels: [
                      homiziText(context, 'Morning'),
                      homiziText(context, 'Afternoon'),
                      homiziText(context, 'Evening'),
                    ],
                    selected: _part,
                    keyPrefix: 'visit-part',
                    onSelected: (i) => setState(() => _part = i),
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      for (final hour in visitHours[_part]) ...[
                        if (hour != visitHours[_part].first)
                          const SizedBox(width: 8),
                        Expanded(
                          child: _TimeCell(
                            key: Key('visit-hour-$hour'),
                            label: visitHourLabel(hour),
                            selected: _hours.contains(hour),
                            onTap: () => _toggle(hour),
                          ),
                        ),
                      ],
                    ],
                  ),
                  const SizedBox(height: 24),
                  _Ticket(
                    day: visitDayLabel(_days[_day]),
                    times: [
                      for (final slot in slots) visitHourLabel(slot.hour),
                    ],
                  ),
                  const SizedBox(height: 28),
                  Opacity(
                    opacity: slots.isEmpty ? 0.5 : 1,
                    child: HzCta(
                      buttonKey: const Key('visit-booking-request'),
                      label: 'Request',
                      onPressed: () {
                        if (slots.isEmpty) {
                          return;
                        }
                        Navigator.of(context).pop(slots);
                      },
                    ),
                  ),
                  const SizedBox(height: 10),
                  Text(
                    homiziText(
                      context,
                      name.isEmpty
                          ? 'Free to book. The owner confirms one of your times.'
                          : 'Free to book. $name confirms one of your times.',
                    ),
                    textAlign: TextAlign.center,
                    style: const TextStyle(fontSize: 12, color: Hz.muted),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Step extends StatelessWidget {
  const _Step({required this.number, required this.title, this.trailing});

  final String number;
  final String title;
  final String? trailing;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.baseline,
      textBaseline: TextBaseline.alphabetic,
      children: [
        Text(
          number,
          style: const TextStyle(
            fontSize: 11.5,
            fontWeight: FontWeight.w700,
            color: Hz.accent,
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            homiziText(context, title),
            style: Hz.display.copyWith(fontSize: 17),
          ),
        ),
        if (trailing != null)
          Text(
            homiziText(context, trailing!),
            style: const TextStyle(
              fontSize: 12.5,
              fontWeight: FontWeight.w600,
              color: Hz.muted,
            ),
          ),
      ],
    );
  }
}

class _DayCell extends StatelessWidget {
  const _DayCell({
    required this.day,
    required this.selected,
    required this.onTap,
    super.key,
  });

  final DateTime day;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      selected: selected,
      child: GestureDetector(
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          height: 70,
          decoration: BoxDecoration(
            color: selected ? Hz.ink : Colors.white,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: selected ? Hz.ink : Hz.line),
          ),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Text(
                homiziText(context, _weekdays[day.weekday - 1]),
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: selected ? Colors.white70 : Hz.muted,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                '${day.day}',
                style: Hz.display.copyWith(
                  fontSize: 18,
                  color: selected ? Colors.white : Hz.ink,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _TimeCell extends StatelessWidget {
  const _TimeCell({
    required this.label,
    required this.selected,
    required this.onTap,
    super.key,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      selected: selected,
      child: GestureDetector(
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          height: 46,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: selected ? Hz.wash : Colors.white,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
              color: selected ? Hz.accent : Hz.line,
              width: selected ? 1.5 : 1,
            ),
          ),
          child: Text(
            label,
            style: TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w700,
              color: selected ? Hz.accent : Hz.ink,
            ),
          ),
        ),
      ),
    );
  }
}

class _Ticket extends StatelessWidget {
  const _Ticket({required this.day, required this.times});

  final String day;
  final List<String> times;

  @override
  Widget build(BuildContext context) {
    return Container(
      key: const Key('visit-booking-ticket'),
      padding: const EdgeInsets.fromLTRB(18, 16, 14, 16),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [Color(0xFFFFF1EB), Colors.white],
        ),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: const Color(0xFFF6D9CC)),
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  homiziText(context, 'YOUR VISIT'),
                  style: Hz.label.copyWith(color: Hz.accent),
                ),
                const SizedBox(height: 6),
                Text(day, style: Hz.display.copyWith(fontSize: 17)),
                const SizedBox(height: 2),
                Text(
                  times.isEmpty
                      ? homiziText(context, 'Pick a time')
                      : times.join(' · '),
                  style: const TextStyle(fontSize: 13, color: Hz.muted),
                ),
              ],
            ),
          ),
          const HzArt('visit_yes', size: 56),
        ],
      ),
    );
  }
}

/// Canvas "Visit requested": what was sent, the next steps, and the way
/// into the match chat where the owner answers.
class VisitDoneScreen extends StatelessWidget {
  const VisitDoneScreen({
    required this.slots,
    required this.onChat,
    this.name,
    this.title,
    super.key,
  });

  /// Empty when a request was already open; the chat holds its times.
  final List<DateTime> slots;
  final String? name;
  final String? title;
  final VoidCallback onChat;

  @override
  Widget build(BuildContext context) {
    final name = this.name?.trim() ?? '';
    final title = this.title?.trim() ?? '';
    final first = slots.isEmpty ? null : slots.first;
    final more = slots.length > 1 ? ' +${slots.length - 1}' : '';
    return Scaffold(
      key: const Key('visit-done-screen'),
      backgroundColor: Colors.white,
      body: SafeArea(
        bottom: false,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 110),
          children: [
            Row(
              children: [
                HzBackButton(onPressed: () => Navigator.of(context).maybePop()),
                const Spacer(),
                Container(
                  height: 32,
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(99),
                    boxShadow: const [
                      BoxShadow(color: Color(0x1A172033), blurRadius: 12),
                    ],
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Container(
                        width: 8,
                        height: 8,
                        decoration: const BoxDecoration(
                          color: Hz.orange,
                          shape: BoxShape.circle,
                        ),
                      ),
                      const SizedBox(width: 6),
                      Text(
                        name.isEmpty
                            ? homiziText(context, 'Awaiting owner')
                            : '${homiziText(context, 'Awaiting')} $name',
                        style: const TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w700,
                          color: Hz.ink,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            if (title.isNotEmpty) ...[
              const SizedBox(height: 18),
              Text(title, style: Hz.display.copyWith(fontSize: 20)),
            ],
            const SizedBox(height: 18),
            Row(
              children: [
                const HzArt('visit_yes', size: 52),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text.rich(
                        TextSpan(
                          children: [
                            TextSpan(
                              text: '${homiziText(context, 'Visit')} ',
                              style: Hz.display.copyWith(fontSize: 24),
                            ),
                            TextSpan(
                              text: homiziText(context, 'requested'),
                              style: Hz.serif.copyWith(fontSize: 24),
                            ),
                          ],
                        ),
                      ),
                      Text(
                        name.isEmpty
                            ? homiziText(
                                context,
                                "We'll tell you the moment the owner confirms.",
                              )
                            : homiziText(
                                context,
                                "We'll tell you the moment $name confirms.",
                              ),
                        style: const TextStyle(fontSize: 13, color: Hz.muted),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            if (first != null) ...[
              const SizedBox(height: 18),
              Container(
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: Hz.line),
                ),
                child: IntrinsicHeight(
                  child: Row(
                    children: [
                      _Fact(
                        label: 'DAY',
                        value: visitDayLabel(first.toLocal()),
                      ),
                      const VerticalDivider(width: 1, color: Hz.line),
                      _Fact(
                        label: 'TIME',
                        value: '${visitHourLabel(first.toLocal().hour)}$more',
                      ),
                      if (name.isNotEmpty) ...[
                        const VerticalDivider(width: 1, color: Hz.line),
                        _Fact(label: 'WITH', value: name),
                      ],
                    ],
                  ),
                ),
              ),
            ],
            const SizedBox(height: 22),
            Row(
              children: [
                const _Dot(label: 'Requested', state: 2),
                const Expanded(child: _Bar(on: true)),
                _Dot(
                  label: name.isEmpty ? 'Owner confirms' : '$name confirms',
                  state: 1,
                ),
                const Expanded(child: _Bar(on: false)),
                const _Dot(label: 'Visit day', state: 0),
              ],
            ),
            const SizedBox(height: 32),
            HzCta(
              buttonKey: const Key('visit-done-chat'),
              label: 'Go to chat',
              onPressed: onChat,
            ),
            const SizedBox(height: 8),
            TextButton(
              key: const Key('visit-done-back'),
              onPressed: () {
                final router = GoRouter.maybeOf(context);
                if (router == null) {
                  Navigator.of(context).maybePop();
                  return;
                }
                router.go(RoutePaths.home);
              },
              child: Text(
                homiziText(context, 'Back to home'),
                style: const TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w700,
                  color: Hz.ink,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Fact extends StatelessWidget {
  const _Fact({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(14, 12, 10, 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(homiziText(context, label), style: Hz.label),
            const SizedBox(height: 4),
            Text(
              value,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: Hz.display.copyWith(fontSize: 15),
            ),
          ],
        ),
      ),
    );
  }
}

class _Dot extends StatelessWidget {
  const _Dot({required this.label, required this.state});

  final String label;

  /// 2 done, 1 current, 0 later.
  final int state;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 84,
      child: Column(
        children: [
          Container(
            width: 24,
            height: 24,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: state == 2 ? Hz.orange : Colors.white,
              border: Border.all(
                color: state == 0 ? Hz.line : Hz.orange,
                width: 2,
              ),
            ),
            child: state == 2
                ? const Icon(Icons.check_rounded, size: 15, color: Colors.white)
                : null,
          ),
          const SizedBox(height: 6),
          Text(
            homiziText(context, label),
            textAlign: TextAlign.center,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 11.5,
              fontWeight: FontWeight.w700,
              color: state == 0 ? Hz.muted : Hz.ink,
            ),
          ),
        ],
      ),
    );
  }
}

class _Bar extends StatelessWidget {
  const _Bar({required this.on});

  final bool on;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 30),
      child: Container(height: 3, color: on ? Hz.orange : Hz.line),
    );
  }
}
