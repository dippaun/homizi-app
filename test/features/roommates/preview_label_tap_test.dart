import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:homizi/features/roommates/finder/finder_widgets.dart';

void main() {
  testWidgets('tapping the "I\'m Interested" label records interest', (
    tester,
  ) async {
    var interested = 0;
    var maybe = 0;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Center(
            child: RoommateActionBar(
              keyPrefix: 'roommate-preview',
              interestedLabel: "I'm Interested",
              onSkip: () {},
              onMaybe: () => maybe++,
              onInterested: () => interested++,
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text("I'm Interested"));
    await tester.pump();
    expect(interested, 1);
    expect(maybe, 0);

    await tester.tap(find.byKey(const Key('roommate-preview-interested')));
    await tester.pump();
    expect(interested, 2);

    await tester.tap(find.text('Maybe'));
    await tester.pump();
    expect(maybe, 1);
    expect(interested, 2);
  });
}
