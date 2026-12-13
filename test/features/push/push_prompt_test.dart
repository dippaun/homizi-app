import 'package:flutter_test/flutter_test.dart';
import 'package:homizi/features/notifications/domain/inbox_notice.dart';
import 'package:homizi/features/notifications/domain/notice_category.dart';
import 'package:homizi/features/push/domain/push_rules.dart';
import 'package:homizi/features/push/push_gateway.dart';
import 'package:homizi/features/push/push_prompt.dart';

void main() {
  tearDown(PushPrompt.reset);

  test('opening the app does not ask for notification permission', () {
    var asks = 0;
    PushPrompt.install(() async => asks++);
    expect(asks, 0);
    expect(PushPrompt.asked, isFalse);
  });

  test('the first like or match asks once, later likes do not', () async {
    var asks = 0;
    PushPrompt.install(() async => asks++);
    PushPrompt.afterFirstLikeOrMatch();
    PushPrompt.afterFirstLikeOrMatch();
    PushPrompt.afterFirstLikeOrMatch();
    await Future<void>.delayed(Duration.zero);
    expect(asks, 1);
    expect(PushPrompt.asked, isTrue);
  });

  test('a failed prompt does not throw into the like', () async {
    PushPrompt.install(() async => throw StateError('denied'));
    expect(PushPrompt.afterFirstLikeOrMatch, returnsNormally);
    await Future<void>.delayed(Duration.zero);
  });

  test('without push configured nothing is asked', () {
    expect(PushPrompt.afterFirstLikeOrMatch, returnsNormally);
    expect(PushPrompt.asked, isFalse);
  });

  test('inert gateway resumes without a prompt', () async {
    final gateway = InertPushGateway();
    await gateway.resume();
    expect(gateway.configured, isFalse);
  });

  test('likes on a person are pushed under match alerts', () {
    expect(pushCategoryForType('like'), 'matches');
    expect(pushCategoryForType('listing_interest'), 'listings');
    expect(pushCategoryForType('saved_search_match'), isNull);
    expect(categoryForType('like'), NoticeCategory.matches);
    expect(noticeSentence('like'), 'Someone liked your profile.');
  });

  test('push copy never names a phone number', () {
    for (final type in ['like', 'match', 'message', 'listing_interest']) {
      final text = '${pushTitleForType(type)} ${pushBodyForType(type)}';
      expect(RegExp(r'\d{6,}').hasMatch(text), isFalse, reason: type);
    }
  });
}
