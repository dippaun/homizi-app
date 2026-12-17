import 'package:flutter_test/flutter_test.dart';
import 'package:homizi/features/notifications/domain/notice_category.dart';
import 'package:homizi/features/notifications/live_tenant_notices.dart';

void main() {
  test('every live alert belongs to an inbox tab, so Matches is not empty', () {
    final byTitle = {
      for (final notice in demoTenantNotices()) notice.title: notice.category,
    };
    expect(byTitle['New roommate with a good match'], NoticeCategory.matches);
    expect(byTitle['New interest'], NoticeCategory.matches);
    expect(byTitle['New posting in your area'], NoticeCategory.listings);
    expect(byTitle['New message'], NoticeCategory.chat);
  });

  test('a roommate is called a good match only from 70%', () {
    expect(goodRoommateMatch, 70);
  });
}
