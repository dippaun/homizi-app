import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:homizi/core/theme/homizi_colors.dart';
import 'package:homizi/core/theme/homizi_theme.dart';
import 'package:homizi/features/activity/activity_chip.dart';
import 'package:homizi/features/roommates/finder/finder_catalog.dart';
import 'package:homizi/features/roommates/finder/roommate_deck_card.dart';

import 'hom68_capture.dart';

void main() {
  for (final (name, label) in const [
    ('p2-01-active-today', 'today'),
    ('p2-02-active-this-week', 'week'),
  ]) {
    testWidgets('person card $name at 390x844', (tester) async {
      final dir = hom68ShotDir();
      if (dir == null) {
        return;
      }
      await tester.runAsync(loadHom68Fonts);
      sizeHom68Phone(tester);
      final person = finderPeople[label == 'today' ? 0 : 1];
      await tester.pumpWidget(
        MaterialApp(
          debugShowCheckedModeBanner: false,
          theme: HomiziTheme.light(),
          home: RepaintBoundary(
            key: const Key('hom68-shot'),
            child: Scaffold(
              backgroundColor: HomiziColors.white,
              appBar: AppBar(title: const Text('Find Roomie')),
              body: Padding(
                padding: const EdgeInsets.fromLTRB(12, 8, 12, 12),
                child: RoommateDeckCard(
                  person: person,
                  percent: label == 'today' ? 86 : 72,
                  reasons: const [],
                  viewerCity: 'Pune',
                  activity: ActivityChip(label: label),
                  onOpen: () {},
                  onSkip: () {},
                  onInterested: () {},
                ),
              ),
            ),
          ),
        ),
      );
      final context = tester.element(find.byType(RoommateDeckCard));
      await tester.runAsync(() async {
        for (final photo in person.gallery) {
          await precacheImage(AssetImage(photo), context);
        }
      });
      await tester.pumpAndSettle();
      await shootHom68(tester, dir, name);
    });
  }
}
