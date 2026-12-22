import 'package:flutter_test/flutter_test.dart';
import 'package:homizi/core/format/feed_time.dart';
import 'package:homizi/features/explore/recent_view_times.dart';

void main() {
  test('my_recently_viewed rows keep the time, the day and the opens', () {
    final views = recentViewsFromRpc([
      {
        'property_id': 'a',
        'last_viewed_at': '2026-12-22T05:12:00Z',
        'last_viewed_on': '2026-12-22',
        'views': 3,
      },
      {
        'property_id': 'b',
        'last_viewed_at': null,
        'last_viewed_on': '2026-12-19',
        'views': 1,
      },
      {'property_id': 'c'},
    ]);
    expect(views.keys, ['a', 'b']);
    expect(views['a']!.at, isNotNull);
    expect(views['a']!.views, 3);
    expect(views['b']!.at, isNull);
    expect(views['b']!.when, DateTime(2026, 12, 19));
  });

  test('listing_views rows give the day only, newest kept', () {
    final views = recentViewsFromRows([
      {'property_id': 'a', 'viewed_on': '2026-12-22'},
      {'property_id': 'a', 'viewed_on': '2026-12-20'},
    ]);
    expect(views['a']!.day, DateTime(2026, 12, 22));
    expect(views['a']!.at, isNull);
    expect(views['a']!.views, isNull);
  });

  test('day words and groups follow the canvas', () {
    final now = DateTime(2026, 12, 22, 18);
    expect(dayLabel(DateTime(2026, 12, 22, 9), now), 'Today');
    expect(dayLabel(DateTime(2026, 12, 21), now), 'Yesterday');
    expect(dayLabel(DateTime(2026, 12, 16), now), 'Wed');
    expect(dayLabel(DateTime(2026, 12, 2), now), '2 Dec');
    expect(clockLabel(DateTime(2026, 12, 22, 9, 5)), '09:05');
    expect(viewedGroup(DateTime(2026, 12, 22, 1), now), ViewedGroup.today);
    expect(viewedGroup(DateTime(2026, 12, 18), now), ViewedGroup.thisWeek);
    expect(viewedGroup(DateTime(2026, 12, 10), now), ViewedGroup.earlier);
  });
}
