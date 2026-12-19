import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:homizi/core/theme/homizi_theme.dart';
import 'package:homizi/features/post_property/owner_extras.dart';

void main() {
  testWidgets('the last post step asks for no ID or ownership document', (
    tester,
  ) async {
    var saved = false;
    await tester.pumpWidget(
      ProviderScope(
        child: MaterialApp(
          theme: HomiziTheme.light(),
          home: Scaffold(
            body: SingleChildScrollView(
              child: OwnerVerifyPanel(onVerifyLater: () => saved = true),
            ),
          ),
        ),
      ),
    );
    await tester.pump();

    expect(find.byKey(const Key('post-owner-pan')), findsNothing);
    expect(find.byKey(const Key('post-owner-ownership')), findsNothing);
    expect(find.text('ID document (PAN)'), findsNothing);
    expect(find.text('Proof of ownership'), findsNothing);
    expect(
      find.text(
        'No ID or ownership document is needed. Tap Publish listing to go live.',
      ),
      findsOneWidget,
    );

    await tester.ensureVisible(find.byKey(const Key('post-verify-later')));
    await tester.tap(find.byKey(const Key('post-verify-later')));
    expect(saved, isTrue);
  });
}
