import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:homizi/features/notifications/domain/inbox_notice.dart';
import 'package:homizi/features/notifications/domain/notice_category.dart';
import 'package:homizi/features/notifications/notice_done_screen.dart';
import 'package:homizi/ui/design/hz.dart';
import 'package:homizi/features/notifications/upkeep_actions.dart';
import 'package:homizi/features/push/domain/push_rules.dart';

void main() {
  test('loop notices read plainly and sit in the right tab', () {
    expect(
      noticeSentence('listing_expired'),
      'Your listing expired. Renew it to keep it live.',
    );
    expect(
      noticeSentence('match_reminder'),
      'A match closes in 24 hours. Say hello or extend it.',
    );
    expect(
      noticeSentence('saved_search_digest'),
      'New homes match your saved search.',
    );
    expect(categoryForType('listing_expired'), NoticeCategory.listings);
    expect(categoryForType('match_reminder'), NoticeCategory.matches);
    expect(categoryForType('saved_search_digest'), NoticeCategory.listings);
    expect(pushCategoryForType('match_reminder'), 'matches');
    expect(pushCategoryForType('listing_expired'), 'listings');
  });

  test('a Homi House invite reads plainly and is pushed under matches', () {
    expect(
      noticeSentence('homi_invite'),
      'You are invited to a bed in a Homi House. Accept or decline on Home.',
    );
    expect(categoryForType('homi_invite'), NoticeCategory.matches);
    expect(pushCategoryForType('homi_invite'), 'matches');
    expect(
      pushTitleForType('homi_invite'),
      'You are invited to a bed in a Homi House',
    );
    expect(pushBodyForType('homi_invite'), 'Accept or decline on your Home.');
  });

  test('an accepted Homi House invite tells the inviter under matches', () {
    expect(
      noticeSentence('homi_invite_accepted'),
      'Someone took the bed you offered in your Homi House. See them on the plan.',
    );
    expect(categoryForType('homi_invite_accepted'), NoticeCategory.matches);
    expect(pushCategoryForType('homi_invite_accepted'), 'matches');
    expect(
      pushTitleForType('homi_invite_accepted'),
      'Someone joined your Homi House',
    );
    expect(
      pushBodyForType('homi_invite_accepted'),
      'They took the bed you offered. See them on the plan.',
    );
  });

  test('a digest notice keeps only the saved search id', () {
    final notice = noticeFromRow({
      'id': 'n-1',
      'type': 'saved_search_digest',
      'payload_minimal': {
        'saved_search_id': '3f2b8c1a-4d5e-4f60-8a71-9b0c1d2e3f40',
      },
      'created_at': '2026-12-14T04:30:00Z',
    });
    expect(notice!.savedSearchId, '3f2b8c1a-4d5e-4f60-8a71-9b0c1d2e3f40');
    expect(notice.propertyId, isNull);
  });

  test('extend answers map to plain copy', () {
    expect(extendMatchOk({'ok': true}), isTrue);
    expect(extendMatchMessage({'ok': true}), 'Extended by 3 days.');
    expect(
      extendMatchMessage({'ok': false, 'error': 'already_extended'}),
      'This match was already extended once.',
    );
    expect(
      extendMatchMessage({'ok': false, 'error': 'closed'}),
      'This match has already closed.',
    );
    expect(extendMatchMessage(null), 'That match is not available.');
  });

  testWidgets('the confirmation returns to where the flow started', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) => Scaffold(
            body: Center(
              child: TextButton(
                key: const Key('start'),
                onPressed: () => NoticeDoneScreen.open(
                  context,
                  title: 'Your listing is live again',
                  detail: 'It stays in the feed for 30 more days.',
                ),
                child: const Text('Notifications'),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.byKey(const Key('start')));
    await tester.pumpAndSettle();
    expect(find.text('Your listing is live again'), findsOneWidget);
    expect(find.byType(HzBackButton), findsOneWidget);
    await tester.tap(find.byKey(const Key('notice-done-back')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('start')), findsOneWidget);
    expect(find.byKey(const Key('notice-done-screen')), findsNothing);
  });
}
