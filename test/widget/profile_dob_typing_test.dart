import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:homizi/core/config/app_config.dart';
import 'package:homizi/core/config/app_config_provider.dart';
import 'package:homizi/core/routing/route_paths.dart';
import 'package:homizi/core/theme/homizi_theme.dart';
import 'package:homizi/core/widgets/homizi_date_field.dart';
import 'package:homizi/features/account/account_providers.dart';
import 'package:homizi/features/account/demo_account_gateway.dart';
import 'package:homizi/features/profile_create/profile_create_draft.dart';
import 'package:homizi/features/profile_create/profile_create_screen.dart';
import 'package:homizi/features/profile_create/profile_create_store.dart';
import 'package:homizi/ui/kit/option_tile.dart';

void main() {
  testWidgets('typing a date of birth fills the same boxes the calendar uses', (
    tester,
  ) async {
    final store = await _open(
      tester,
      const ProfileCreateDraft(step: profileStepBasic),
    );

    expect(_text(tester, 'profile-create-dob-day'), isEmpty);
    expect(_text(tester, 'profile-create-dob-month'), isEmpty);
    expect(_text(tester, 'profile-create-dob-year'), isEmpty);

    await tester.enterText(
      find.byKey(const Key('profile-create-dob-day')),
      'ab',
    );
    await tester.pump();
    expect(_text(tester, 'profile-create-dob-day'), isEmpty);

    await tester.enterText(
      find.byKey(const Key('profile-create-dob-day')),
      '15',
    );
    await tester.pump();
    expect(_text(tester, 'profile-create-dob-day'), '15');
    expect(_focused(tester, 'profile-create-dob-month'), isTrue);

    await tester.sendKeyEvent(LogicalKeyboardKey.backspace);
    await tester.pump();
    expect(_focused(tester, 'profile-create-dob-day'), isTrue);

    await tester.enterText(
      find.byKey(const Key('profile-create-dob-day')),
      '15',
    );
    await tester.pump();
    await tester.enterText(
      find.byKey(const Key('profile-create-dob-month')),
      '06',
    );
    await tester.pump();
    expect(_focused(tester, 'profile-create-dob-year'), isTrue);
    await tester.enterText(
      find.byKey(const Key('profile-create-dob-year')),
      '2000',
    );
    await tester.pump();

    await _names(tester);
    await tester.tap(find.byKey(const Key('profile-create-gender-Woman')));
    await tester.pump();
    await tester.ensureVisible(find.byKey(const Key('occupation-Student')));
    await tester.tap(find.byKey(const Key('occupation-Student')));
    await tester.pump();
    await tester.ensureVisible(find.byKey(const Key('profile-create-city')));
    await tester.enterText(
      find.byKey(const Key('profile-create-city')),
      'Ahmedabad',
    );
    await _continue(tester);

    expect(find.text('Your office'), findsOneWidget);
    expect(store.draft.birthDay, 15);
    expect(store.draft.birthMonth, 6);
    expect(store.draft.birthYear, 2000);
    expect(store.draft.occupation, 'Student');
    final saved = profileCreateColumns(store.draft);
    expect(saved.age, DateTime.now().year - 2000);
  });

  testWidgets('an impossible date shows the inline date error', (tester) async {
    await _open(tester, const ProfileCreateDraft(step: profileStepBasic));
    await tester.enterText(
      find.byKey(const Key('profile-create-dob-day')),
      '31',
    );
    await tester.enterText(
      find.byKey(const Key('profile-create-dob-month')),
      '02',
    );
    await tester.enterText(
      find.byKey(const Key('profile-create-dob-year')),
      '2001',
    );
    await _names(tester);
    await tester.tap(find.byKey(const Key('profile-create-gender-Woman')));
    await tester.pump();
    await tester.ensureVisible(find.byKey(const Key('occupation-Student')));
    await tester.tap(find.byKey(const Key('occupation-Student')));
    await tester.pump();
    await tester.ensureVisible(find.byKey(const Key('profile-create-city')));
    await tester.enterText(
      find.byKey(const Key('profile-create-city')),
      'Ahmedabad',
    );
    await _continue(tester);

    expect(find.text('Enter a valid date of birth.'), findsWidgets);
    await tester.tap(find.byKey(const Key('profile-create-alert-ok')));
    await tester.pumpAndSettle();
    expect(find.text('Enter a valid date of birth.'), findsOneWidget);
    expect(find.text('Basic Information'), findsOneWidget);
  });

  testWidgets('the calendar still fills the three date boxes', (tester) async {
    await _open(tester, const ProfileCreateDraft(step: profileStepBasic));
    await tester.ensureVisible(
      find.byKey(const Key('profile-create-dob-pick')),
    );
    await tester.tap(find.byKey(const Key('profile-create-dob-pick')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('OK'));
    await tester.pumpAndSettle();

    final year = DateTime.now().year - 26;
    expect(_text(tester, 'profile-create-dob-day'), '01');
    expect(_text(tester, 'profile-create-dob-month'), '01');
    expect(_text(tester, 'profile-create-dob-year'), '$year');
  });

  testWidgets('Other asks for the occupation and saves the typed words', (
    tester,
  ) async {
    final store = await _open(
      tester,
      const ProfileCreateDraft(step: profileStepBasic),
    );
    expect(find.byKey(const Key('profile-occupation-other')), findsNothing);

    await tester.ensureVisible(find.byKey(const Key('occupation-Other')));
    await tester.tap(find.byKey(const Key('occupation-Other')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('profile-occupation-other')), findsOneWidget);
    expect(find.text('Your occupation'), findsWidgets);

    await _names(tester);
    await tester.enterText(
      find.byKey(const Key('profile-create-dob-day')),
      '15',
    );
    await tester.enterText(
      find.byKey(const Key('profile-create-dob-month')),
      '06',
    );
    await tester.enterText(
      find.byKey(const Key('profile-create-dob-year')),
      '2000',
    );
    await tester.tap(find.byKey(const Key('profile-create-gender-Woman')));
    await tester.pump();
    await tester.ensureVisible(find.byKey(const Key('profile-create-city')));
    await tester.enterText(
      find.byKey(const Key('profile-create-city')),
      'Ahmedabad',
    );
    await _continue(tester);
    expect(find.text('Enter your occupation.'), findsWidgets);
    await tester.tap(find.byKey(const Key('profile-create-alert-ok')));
    await tester.pumpAndSettle();

    await tester.ensureVisible(
      find.byKey(const Key('profile-occupation-other')),
    );
    await tester.enterText(
      find.byKey(const Key('profile-occupation-other')),
      'Illustrator',
    );
    await tester.pump();
    await _continue(tester);

    expect(find.text('Your office'), findsOneWidget);
    expect(store.draft.occupation, 'Illustrator');
    expect(profileCreateColumns(store.draft).occupation, 'Illustrator');
  });

  testWidgets('a saved custom occupation prefills Other without a default', (
    tester,
  ) async {
    await _open(
      tester,
      const ProfileCreateDraft(
        step: profileStepBasic,
        occupation: 'Illustrator',
      ),
    );
    expect(
      tester
          .widget<OptionTile>(find.byKey(const Key('occupation-Other')))
          .selected,
      isTrue,
    );
    expect(
      tester
          .widget<OptionTile>(find.byKey(const Key('occupation-Student')))
          .selected,
      isFalse,
    );
    expect(_text(tester, 'profile-occupation-other'), 'Illustrator');
  });

  testWidgets('move-in opens the calendar and keeps the same date label', (
    tester,
  ) async {
    final store = await _open(
      tester,
      const ProfileCreateDraft(step: profileStepBudget, roles: ['tenant']),
    );
    expect(find.text('Budget and move-in'), findsOneWidget);
    expect(find.text('How flexible is that date?'), findsOneWidget);

    final field = tester.widget<TextField>(
      find.byKey(const Key('profile-move-in')),
    );
    expect(field.readOnly, isTrue);
    expect(_text(tester, 'profile-move-in'), isEmpty);

    await tester.ensureVisible(find.byKey(const Key('profile-move-in')));
    await tester.tap(find.byKey(const Key('profile-move-in')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('OK'));
    await tester.pumpAndSettle();

    final today = DateTime.now();
    final label = formatHomiziDay(DateTime(today.year, today.month, today.day));
    expect(_text(tester, 'profile-move-in'), label);
    expect(find.text('How flexible is that date?'), findsNothing);

    final icon = find.descendant(
      of: find.byKey(const Key('profile-move-in')),
      matching: find.byIcon(Icons.event_outlined),
    );
    await tester.tap(icon);
    await tester.pumpAndSettle();
    expect(find.text('OK'), findsOneWidget);
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    expect(_text(tester, 'profile-move-in'), label);

    await tester.tap(find.byKey(const Key('profile-bhk-1bhk')));
    await tester.tap(find.byKey(const Key('profile-stay-1-2')));
    await tester.tap(find.byKey(const Key('profile-household-alone')));
    await tester.pump();
    await _continue(tester);

    expect(find.text('Terms & Completion'), findsOneWidget);
    expect(store.draft.moveInLabel, label);
  });
}

Future<ProfileCreateStore> _open(
  WidgetTester tester,
  ProfileCreateDraft draft,
) async {
  tester.view.physicalSize = const Size(500, 2400);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);

  final store = ProfileCreateStore(DemoAccountGateway())..draft = draft;
  final router = GoRouter(
    initialLocation: RoutePaths.profileCreate,
    routes: [
      GoRoute(
        path: RoutePaths.profileCreate,
        builder: (context, state) => const ProfileCreateScreen(),
      ),
    ],
  );
  addTearDown(router.dispose);

  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        appConfigProvider.overrideWithValue(
          const AppConfig(
            environment: AppEnvironment.dev,
            supabaseUrl: '',
            supabaseAnonKey: '',
            policyVersion: '2026-10-11-draft',
            demoSkipLogin: true,
          ),
        ),
        accountGatewayProvider.overrideWith((ref) => DemoAccountGateway()),
        profileCreateStoreProvider.overrideWith((ref) => store),
      ],
      child: MaterialApp.router(
        theme: HomiziTheme.light(),
        routerConfig: router,
      ),
    ),
  );
  await tester.pumpAndSettle();
  return store;
}

Future<void> _names(WidgetTester tester) async {
  await tester.enterText(
    find.byKey(const Key('profile-create-full-name')),
    'Priya Shah',
  );
  await tester.enterText(
    find.byKey(const Key('profile-create-nickname')),
    'Asha',
  );
  await tester.enterText(
    find.byKey(const Key('profile-create-surname')),
    'Mehta',
  );
}

Future<void> _continue(WidgetTester tester) async {
  FocusManager.instance.primaryFocus?.unfocus();
  await tester.pump();
  await tester.ensureVisible(find.byKey(const Key('profile-create-continue')));
  await tester.tap(find.byKey(const Key('profile-create-continue')));
  await tester.pumpAndSettle();
}

String _text(WidgetTester tester, String key) {
  return tester.widget<TextField>(find.byKey(Key(key))).controller!.text;
}

bool _focused(WidgetTester tester, String key) {
  return tester.widget<TextField>(find.byKey(Key(key))).focusNode!.hasFocus;
}
