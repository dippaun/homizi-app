import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:homizi/features/activity/activity_chip.dart';
import 'package:homizi/features/activity/activity_ping.dart';
import 'package:homizi/features/ranking/deck_rank.dart';

const _priya = '5d7a0c1e-3b8f-4a52-9c61-0e4f2b9a7d11';
const _kabir = '8e21f4a9-6c3d-4b70-8a15-2f9d0c6e5b22';
const _ananya = '1c9b7e3f-2a64-4d58-b0e7-9a3c5f1d8e33';

void main() {
  tearDown(ActivityPing.reset);

  test('touch_activity is sent at most once per 5 minutes', () async {
    var calls = 0;
    var now = DateTime(2026, 12, 14, 10);
    ActivityPing.install(() async => calls++);
    ActivityPing.clock = () => now;
    expect(ActivityPing.ping(), isTrue);
    now = now.add(const Duration(minutes: 2));
    expect(ActivityPing.ping(), isFalse);
    now = now.add(const Duration(minutes: 4));
    expect(ActivityPing.ping(), isTrue);
    await Future<void>.delayed(Duration.zero);
    expect(calls, 2);
  });

  test('a new sign-in stamps right away', () {
    ActivityPing.install(() async {});
    expect(ActivityPing.ping(), isTrue);
    expect(ActivityPing.ping(), isFalse);
    ActivityPing.forget();
    expect(ActivityPing.ping(), isTrue);
  });

  test('no touch without a server', () {
    expect(ActivityPing.ping(), isFalse);
  });

  test('deck_rank rows parse and bad rows are dropped', () {
    final rows = deckRanksFromRpc([
      {'id': _priya, 'rank_key': 910, 'visible': true, 'active': 'today'},
      {'id': _ananya, 'rank_key': 400, 'visible': false, 'active': null},
      {'id': 42, 'rank_key': 'x'},
    ]);
    expect(rows.keys, [_priya, _ananya]);
    expect(rows[_priya]!.active, 'today');
    expect(rows[_ananya]!.visible, isFalse);
    expect(deckRanksFromRpc(null), isEmpty);
  });

  test('server order wins, ties keep the incoming order, hidden leave', () {
    final people = ['Priya', 'Kabir', 'Ananya', 'Rohan'];
    final ids = {
      'Priya': _priya,
      'Kabir': _kabir,
      'Ananya': _ananya,
      'Rohan': 'demo-rohan',
    };
    final ordered = applyDeckOrder(
      people,
      (name) => ids[name]!,
      {_priya: 700, _kabir: 930},
      hidden: {_ananya},
    );
    expect(ordered, ['Kabir', 'Priya', 'Rohan']);
    expect(applyDeckOrder(people, (n) => ids[n]!, const {}), people);
  });

  test('one deck query per set of ids, demo ids left out', () {
    final a = deckRankQuery('flatmate', [_kabir, _priya, 'demo-1']);
    final b = deckRankQuery('flatmate', [_priya, _kabir]);
    expect(a, b);
    expect(a.ids.split(','), [_kabir, _priya]..sort());
  });

  test('activity labels read Active today / Active this week only', () {
    expect(activityText('today'), 'Active today');
    expect(activityText('week'), 'Active this week');
    expect(activityText(null), isNull);
    expect(activityText('month'), isNull);
  });

  testWidgets('the chip shows the label and hides when there is none', (
    tester,
  ) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: Column(
            children: [
              ActivityChip(label: 'today'),
              ActivityChip(label: 'week'),
              ActivityChip(label: null),
            ],
          ),
        ),
      ),
    );
    expect(find.text('Active today'), findsOneWidget);
    expect(find.text('Active this week'), findsOneWidget);
  });
}
