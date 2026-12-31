import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:homizi/core/theme/homizi_theme.dart';
import 'package:homizi/features/homi_house/homi_house_repository.dart';
import 'package:homizi/features/roommates/finder/finder_controller.dart';
import 'package:homizi/features/roommates/roommate_home.dart';

class _Finder extends FinderController {
  @override
  FinderSnapshot build() =>
      FinderSnapshot.loading().copyWith(loading: false, city: 'Pune');
}

void main() {
  testWidgets('roommate Home with no house: the canvas empty page only', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(390, 1400));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          finderProvider.overrideWith(_Finder.new),
          myHomiHouseProvider.overrideWith((ref) async => null),
          openHomiHousesProvider.overrideWith(
            (ref, city) async => sampleOpenHouses(),
          ),
        ],
        child: MaterialApp(
          theme: HomiziTheme.light(),
          home: const Scaffold(body: RoommateHome()),
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));
    expect(find.byKey(const Key('roommate-home-create-house')), findsOneWidget);
    // The canvas empty Home: only the empty page, no extra sections.
    expect(find.byKey(const Key('roommate-home-join-house')), findsNothing);
    expect(find.text('Build your HOMI house'), findsOneWidget);
    expect(find.text('Houses looking for you'), findsNothing);
    expect(find.text('No HOMI house yet'), findsOneWidget);
    expect(find.text('Roommates for you'), findsNothing);
    // Roommate things only: no flat categories or home search.
    expect(find.byKey(const Key('home-kit-kind-flats')), findsNothing);
    expect(find.text('Top matches for you'), findsNothing);
  });
}
