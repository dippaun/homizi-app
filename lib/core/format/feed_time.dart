/// Short day words for feed lists (Likes, Recently viewed): Today,
/// Yesterday, the weekday inside the last week, else "12 Dec".
String dayLabel(DateTime when, DateTime now) {
  final day = DateTime(when.year, when.month, when.day);
  final today = DateTime(now.year, now.month, now.day);
  final gap = today.difference(day).inDays;
  if (gap <= 0) {
    return 'Today';
  }
  if (gap == 1) {
    return 'Yesterday';
  }
  if (gap < 7) {
    return _weekdays[when.weekday - 1];
  }
  return '${when.day} ${_months[when.month - 1]}';
}

/// "10:42" in 24-hour time, as the canvas shows view times.
String clockLabel(DateTime when) {
  String two(int value) => value.toString().padLeft(2, '0');
  return '${two(when.hour)}:${two(when.minute)}';
}

/// Which Recently viewed group a view falls in.
enum ViewedGroup { today, thisWeek, earlier }

ViewedGroup viewedGroup(DateTime when, DateTime now) {
  final day = DateTime(when.year, when.month, when.day);
  final today = DateTime(now.year, now.month, now.day);
  final gap = today.difference(day).inDays;
  if (gap <= 0) {
    return ViewedGroup.today;
  }
  return gap < 7 ? ViewedGroup.thisWeek : ViewedGroup.earlier;
}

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
