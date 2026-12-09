import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:homizi/core/theme/homizi_theme.dart';
import 'package:homizi/core/widgets/homizi_back.dart';
import 'package:homizi/features/tenant_flow/tenant_flow_screen.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  Future<void> pumpFlow(WidgetTester tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(
      ProviderScope(
        child: MaterialApp(
          debugShowCheckedModeBanner: false,
          theme: HomiziTheme.light(),
          home: const TenantFlowScreen(),
        ),
      ),
    );
    await tester.pump();
  }

  Future<void> goNext(WidgetTester tester) async {
    final button = find.byKey(const Key('tenant-flow-next'));
    await tester.ensureVisible(button);
    await tester.tap(button);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));
  }

  testWidgets('tenant flow walks explainers, match, chat, and visit booked', (
    tester,
  ) async {
    await pumpFlow(tester);
    expect(find.byKey(const Key('tenant-flow-intro')), findsOneWidget);
    expect(find.byType(HomiziBackButton), findsOneWidget);
    expect(find.text('Smart Matching'), findsOneWidget);
    expect(find.text('for Better Living'), findsOneWidget);

    await goNext(tester);
    expect(
      find.byKey(const Key('tenant-flow-priorities-explain')),
      findsOneWidget,
    );
    expect(find.text('1/6'), findsOneWidget);
    expect(find.text('Preferred Location'), findsWidgets);
    expect(find.byType(HomiziBackButton), findsOneWidget);

    await goNext(tester);
    expect(find.byKey(const Key('tenant-flow-host-explain')), findsOneWidget);
    expect(find.text('2/6'), findsOneWidget);
    expect(find.text('Working Professional'), findsOneWidget);

    await goNext(tester);
    expect(find.byKey(const Key('tenant-flow-how')), findsOneWidget);
    expect(find.text('3/6'), findsOneWidget);

    await goNext(tester);
    expect(find.byKey(const Key('tenant-flow-results')), findsOneWidget);
    expect(find.text('4/6'), findsOneWidget);
    expect(find.text('Properties'), findsOneWidget);
    await tester.tap(find.byKey(const Key('tenant-tab-roomies')));
    // The match rings animate in and keep the frame busy: pump a bounded
    // time instead of settling.
    for (var i = 0; i < 12; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    expect(find.text('Ananya Iyer'), findsWidgets);

    await goNext(tester);
    expect(find.byKey(const Key('tenant-flow-score')), findsOneWidget);
    expect(find.text('5/6'), findsOneWidget);
    // More factor bars now push the total below the fold at 390x844.
    await tester.scrollUntilVisible(
      find.textContaining('Total Compatibility Score'),
      200,
    );
    expect(find.textContaining('Total Compatibility Score'), findsOneWidget);

    await goNext(tester);
    expect(find.byKey(const Key('tenant-flow-colour')), findsOneWidget);
    expect(find.text('6/6'), findsOneWidget);
    expect(find.text('70–100%'), findsOneWidget);
    expect(find.text('40–69%'), findsOneWidget);
    expect(find.text('0–39%'), findsOneWidget);

    await goNext(tester);
    expect(find.byKey(const Key('tenant-flow-happier')), findsOneWidget);
    expect(find.text('Happier People'), findsOneWidget);

    await goNext(tester);
    expect(find.byKey(const Key('tenant-flow-journey')), findsOneWidget);
    expect(find.text('Simple. Smart. Social.'), findsOneWidget);
    await tester.scrollUntilVisible(find.text('Your Best Matches First'), 400);
    expect(find.text('Mandatory Photo Sequence'), findsOneWidget);

    await goNext(tester);
    expect(find.byKey(const Key('tenant-flow-rank')), findsOneWidget);
    expect(find.text('Budget'), findsOneWidget);
    await tester.tap(find.byKey(const Key('tenant-side-host')));
    await tester.pump();
    expect(find.text('Non-Smoker'), findsOneWidget);
    await tester.tap(find.byKey(const Key('tenant-side-tenant')));
    await tester.pump();

    await goNext(tester);
    expect(find.byKey(const Key('tenant-flow-browse')), findsOneWidget);
    expect(find.byKey(const Key('tenant-browse-list')), findsOneWidget);

    await goNext(tester);
    expect(find.byKey(const Key('tenant-flow-swipe')), findsOneWidget);
    await goNext(tester);
    expect(find.byKey(const Key('tenant-flow-detail')), findsOneWidget);
    expect(find.textContaining('Room (Main Photo)'), findsOneWidget);
    await tester.tap(find.byType(HomiziBackButton));
    await tester.pump();
    await tester.tap(find.byType(HomiziBackButton));
    await tester.pump();
    expect(find.byKey(const Key('tenant-flow-browse')), findsOneWidget);

    final interested = find.byKey(
      const Key('tenant-interested-lst_match_bandra'),
    );
    // The browse cards are taller now, so the first card's Interested button
    // sits just under the 844 px fold after ensureVisible. Scroll it fully in.
    await tester.ensureVisible(interested);
    await Scrollable.ensureVisible(tester.element(interested), alignment: 0.5);
    await tester.pump();
    await tester.tap(interested);
    await tester.pump();
    expect(find.byKey(const Key('tenant-flow-match')), findsOneWidget);
    expect(find.text("It's a Match!"), findsOneWidget);

    // Since #136, "Start Chat" opens the real profile chat (openProfileChat),
    // so the in-flow chat page is no longer reached from here. Contact and
    // visit are offered straight on the match page.
    expect(find.text('Start Chat'), findsOneWidget);

    final contact = find.byKey(const Key('tenant-view-contact'));
    await tester.ensureVisible(contact);
    await tester.tap(contact);
    await tester.pump();
    expect(find.byKey(const Key('tenant-flow-contact')), findsOneWidget);
    expect(find.textContaining('phone number stays off'), findsOneWidget);
    await tester.tap(find.byType(HomiziBackButton));
    await tester.pump();
    expect(find.byKey(const Key('tenant-flow-match')), findsOneWidget);

    final visit = find.byKey(const Key('tenant-book-visit'));
    await tester.ensureVisible(visit);
    await tester.tap(visit);
    await tester.pump();
    expect(find.byKey(const Key('tenant-flow-visit')), findsOneWidget);
    await tester.tap(find.text('Saturday 11:00 AM'));
    await tester.pump();
    expect(find.byKey(const Key('tenant-flow-booked')), findsOneWidget);
    expect(find.text('Visit booked'), findsWidgets);
    expect(find.text('Saturday 11:00 AM'), findsOneWidget);
    expect(find.byType(HomiziBackButton), findsOneWidget);
  });
}
