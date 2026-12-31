import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:homizi/core/theme/homizi_theme.dart';
import 'package:homizi/features/auth/login_screen.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets(
    'sign in keeps the contact field focused while typing a phone or email',
    (tester) async {
      await _pump(tester);
      expect(find.text('Send code'), findsOneWidget);
      expect(find.text('New to HOMIZI? Create account'), findsOneWidget);
      expect(find.byKey(const Key('continue-google')), findsNothing);
      expect(find.text('Continue with Google'), findsNothing);
      expect(find.text('Continue with Google · soon'), findsNothing);
      expect(find.text('OR'), findsNothing);
      await _type(tester, '9979099873');
      expect(find.byKey(const Key('auth-phone-prefix')), findsOneWidget);
      expect(find.text('+91'), findsOneWidget);

      await _replace(tester, '+919979099873');
      expect(_text(tester), '+919979099873');
      expect(find.byKey(const Key('auth-phone-prefix')), findsOneWidget);

      await _replace(tester, 'meera.nair@homizi.in');
      expect(_text(tester), 'meera.nair@homizi.in');
      expect(find.byKey(const Key('auth-phone-prefix')), findsNothing);
      expect(find.text('+91'), findsNothing);

      await _replace(tester, '997');
      await _type(tester, 'a', append: true);
      expect(_text(tester), '997a');
      expect(find.byKey(const Key('auth-phone-prefix')), findsOneWidget);
      expect(find.text('+91'), findsOneWidget);
    },
  );

  testWidgets('create account keeps the contact field focused while typing', (
    tester,
  ) async {
    await _pump(tester);
    await tester.tap(find.byKey(const Key('auth-open-signup')));
    await tester.pumpAndSettle();
    expect(find.text('Create account'), findsOneWidget);
    expect(find.text('Send code'), findsOneWidget);
    expect(find.text('Already on HOMIZI? Sign in'), findsOneWidget);
    expect(find.byKey(const Key('continue-google')), findsNothing);
    expect(find.text('Continue with Google'), findsNothing);
    expect(find.text('Continue with Google · soon'), findsNothing);
    expect(find.text('OR'), findsNothing);

    await _type(tester, '9979099873');
    expect(find.byKey(const Key('auth-phone-prefix')), findsOneWidget);
    expect(find.text('+91'), findsOneWidget);

    await _replace(tester, 'ada@homizi.in');
    expect(_text(tester), 'ada@homizi.in');
    expect(find.text('+91'), findsNothing);
  });
}

Future<void> _pump(WidgetTester tester) async {
  tester.view.physicalSize = const Size(390, 844);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  await tester.pumpWidget(
    ProviderScope(
      child: MaterialApp(theme: HomiziTheme.light(), home: const LoginScreen()),
    ),
  );
  await tester.pump();
}

Future<void> _type(
  WidgetTester tester,
  String chars, {
  bool append = false,
}) async {
  final field = find.byKey(const Key('contact-field'));
  await tester.showKeyboard(field);
  await tester.pump();
  final node = tester.widget<TextField>(field).focusNode!;
  final element = tester.element(field);
  expect(node.hasFocus, isTrue);
  var text = append ? _text(tester) : '';
  for (final char in chars.split('')) {
    text += char;
    tester.testTextInput.enterText(text);
    await tester.pump();
    await tester.pump();
    expect(tester.element(field), same(element), reason: 'rebuilt at $text');
    expect(tester.widget<TextField>(field).focusNode, same(node));
    expect(node.hasFocus, isTrue, reason: 'focus dropped at $text');
    expect(_text(tester), text);
    expect(
      tester.widget<TextField>(field).controller!.selection.extentOffset,
      text.length,
    );
    expect(
      tester.widget<TextField>(field).keyboardType,
      TextInputType.emailAddress,
    );
  }
}

Future<void> _replace(WidgetTester tester, String text) async {
  final field = find.byKey(const Key('contact-field'));
  await tester.showKeyboard(field);
  final node = tester.widget<TextField>(field).focusNode!;
  final element = tester.element(field);
  tester.testTextInput.enterText(text);
  await tester.pump();
  await tester.pump();
  expect(tester.element(field), same(element));
  expect(tester.widget<TextField>(field).focusNode, same(node));
  expect(node.hasFocus, isTrue);
  expect(_text(tester), text);
  expect(
    tester.widget<TextField>(field).controller!.selection.extentOffset,
    text.length,
  );
}

String _text(WidgetTester tester) {
  return tester
      .widget<TextField>(find.byKey(const Key('contact-field')))
      .controller!
      .text;
}
