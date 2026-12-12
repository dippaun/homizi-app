import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:homizi/features/roles/flatmate_mode.dart';
import 'package:homizi/features/roles/role_provider.dart';
import 'package:homizi/features/roommates/also_search_flats.dart';
import 'package:homizi/features/session/sign_in_source.dart';

Future<void> _show(
  WidgetTester tester, {
  required List<String>? saved,
  bool signedIn = true,
  HomiziRole? role = HomiziRole.tenant,
}) {
  return tester.pumpWidget(
    ProviderScope(
      overrides: [
        signedInProvider.overrideWithValue(signedIn),
        currentRoleProvider.overrideWithValue(role),
        ownLookingForProvider.overrideWith((ref) async => saved),
      ],
      child: const MaterialApp(home: Scaffold(body: AlsoSearchFlatsCard())),
    ),
  );
}

void main() {
  testWidgets('a flatmate-only person sees the option', (tester) async {
    await _show(tester, saved: ['flatmate']);
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('also-search-flats-card')), findsOneWidget);
    expect(find.text('Search for flats too'), findsOneWidget);
    // No switch: tapping it asks first.
    expect(find.byType(Switch), findsNothing);
  });

  testWidgets('it is hidden for anyone who is not flatmate-only', (
    tester,
  ) async {
    for (final saved in [
      ['flatmate', 'entire_home'],
      ['entire_home'],
      <String>['pg'],
      null,
    ]) {
      await _show(tester, saved: saved);
      await tester.pumpAndSettle();
      expect(
        find.byKey(const Key('also-search-flats-card')),
        findsNothing,
        reason: '$saved',
      );
    }
    await _show(tester, saved: ['flatmate'], signedIn: false);
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('also-search-flats-card')), findsNothing);
    await _show(tester, saved: ['flatmate'], role: HomiziRole.host);
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('also-search-flats-card')), findsNothing);
  });

  testWidgets('tapping asks Yes or No, and No closes with nothing changed', (
    tester,
  ) async {
    await _show(tester, saved: ['flatmate']);
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('also-search-flats-open')));
    await tester.pumpAndSettle();
    expect(find.text('Do you want to search for flats too?'), findsOneWidget);
    expect(find.text('Yes'), findsOneWidget);
    expect(find.text('No'), findsOneWidget);
    await tester.tap(find.byKey(const Key('also-search-flats-no')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('also-search-flats-dialog')), findsNothing);
    expect(find.byKey(const Key('also-search-flats-confirm')), findsNothing);
    expect(find.byKey(const Key('also-search-flats-card')), findsOneWidget);
  });

  testWidgets('Yes asks for the home type, with nothing picked', (
    tester,
  ) async {
    await _show(tester, saved: ['flatmate']);
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('also-search-flats-open')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('also-search-flats-yes')));
    await tester.pumpAndSettle();
    for (final type in ['entire_home', 'private_room', 'shared_room', 'pg']) {
      expect(find.byKey(Key('flat-search-type-$type')), findsOneWidget);
    }
    final button = tester.widget<FilledButton>(
      find.byKey(const Key('also-search-flats-confirm')),
    );
    expect(button.onPressed, isNull);
    await tester.tap(find.byKey(const Key('flat-search-type-pg')));
    await tester.pumpAndSettle();
    final enabled = tester.widget<FilledButton>(
      find.byKey(const Key('also-search-flats-confirm')),
    );
    expect(enabled.onPressed, isNotNull);
  });

  test('flat search also overrides the Roommate role for the nav mode', () {
    final container = ProviderContainer(
      overrides: [
        signedInProvider.overrideWithValue(true),
        currentRoleProvider.overrideWithValue(HomiziRole.roommate),
        ownLookingForProvider.overrideWith(
          (ref) async => ['flatmate', 'entire_home'],
        ),
      ],
    );
    addTearDown(container.dispose);
    return container.read(ownLookingForProvider.future).then((_) {
      expect(container.read(flatsAlsoProvider), isTrue);
      expect(container.read(flatmateModeProvider), isFalse);
    });
  });
}
