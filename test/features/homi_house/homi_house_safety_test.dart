import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:homizi/core/theme/homizi_theme.dart';
import 'package:homizi/core/widgets/current_user_avatar.dart';
import 'package:homizi/features/homi_house/homi_house_forms.dart';
import 'package:homizi/features/homi_house/homi_house_models.dart';
import 'package:homizi/features/homi_house/homi_house_repository.dart';
import 'package:homizi/features/homi_house/homi_house_screen.dart';

Map<String, dynamic> _house({Object? listed = _missing}) => {
  'id': 'h1',
  'name': 'Kothrud flat',
  'layout': '1rk',
  'city': 'Pune',
  'owner_user_id': 'u1',
  'rooms': const <Object>[],
  if (!identical(listed, _missing)) 'is_listed': listed,
};

const _missing = Object();

Future<void> _pumpCreate(WidgetTester tester, String city) async {
  await tester.binding.setSurfaceSize(const Size(390, 1400));
  addTearDown(() => tester.binding.setSurfaceSize(null));
  await tester.pumpWidget(
    ProviderScope(
      overrides: [ownCityProvider.overrideWith((ref) async => city)],
      child: MaterialApp(
        theme: HomiziTheme.light(),
        home: const HomiHouseCreateScreen(),
      ),
    ),
  );
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 50));
}

void main() {
  test('a house is shown only when the server says so', () {
    expect(HomiHouse.fromJson(_house()).listed, isFalse);
    expect(HomiHouse.fromJson(_house(listed: false)).listed, isFalse);
    expect(HomiHouse.fromJson(_house(listed: null)).listed, isFalse);
    expect(HomiHouse.fromJson(_house(listed: true)).listed, isTrue);
  });

  test('a new sample house starts hidden, like on the server', () {
    final mine = sampleHouse(
      id: 'm',
      name: 'Mine',
      layout: '2bhk',
      city: 'Pune',
      mine: true,
    );
    expect(mine.listed, isFalse);
    expect(sampleOpenHouses().every((h) => h.listed), isTrue);
  });

  test('the daily invite limit reads as a plain sentence', () {
    expect(
      homiErrorText(code: 'P0001', message: 'daily_limit'),
      homiInviteLimitMessage,
    );
    expect(homiInviteLimitMessage, isNot(contains('—')));
    expect(
      homiErrorText(code: '42501', message: 'You cannot invite this person.'),
      'You cannot invite this person.',
    );
  });

  test('the invite search says who it finds and how others join', () {
    for (final text in [homiInviteSearchHint, homiInviteSearchEmpty]) {
      expect(text, contains('matched, liked or chatted'));
      expect(text, contains('house code'));
      expect(text, isNot(contains('—')));
    }
  });

  testWidgets('the create form shows the profile city and does not edit it', (
    tester,
  ) async {
    await _pumpCreate(tester, 'Pune');
    final field = tester.widget<TextField>(find.byKey(const Key('homi-city')));
    expect(field.readOnly, isTrue);
    expect(field.controller?.text, 'Pune');
    expect(
      find.text('From your profile. Change it in your profile.'),
      findsOneWidget,
    );
  });

  testWidgets('without a profile city the city can be typed', (tester) async {
    await _pumpCreate(tester, '');
    final field = tester.widget<TextField>(find.byKey(const Key('homi-city')));
    expect(field.readOnly, isFalse);
  });

  testWidgets('the invite sheet explains the search and its empty result', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(390, 900));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(
      ProviderScope(
        child: MaterialApp(
          theme: HomiziTheme.light(),
          home: const Scaffold(body: HomiInviteSearchSheet()),
        ),
      ),
    );
    await tester.pump();
    expect(find.text(homiInviteSearchHint), findsOneWidget);
    // The build with no server searches sample people; nobody is called Zz.
    await tester.enterText(find.byKey(const Key('homi-invite-search')), 'Zz');
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pump();
    expect(find.text(homiInviteSearchEmpty), findsOneWidget);
  });
}
