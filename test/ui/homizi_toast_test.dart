import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:homizi/core/theme/homizi_colors.dart';
import 'package:homizi/ui/kit/homizi_toast.dart';

void main() {
  test('the words pick the canvas toast look', () {
    expect(homiziToastKindFor("Couldn't send"), HomiziToastKind.error);
    expect(
      homiziToastKindFor('That did not save. Try again.'),
      HomiziToastKind.error,
    );
    expect(homiziToastKindFor('Saved to Likes'), HomiziToastKind.saved);
    expect(homiziToastKindFor('Uploading 3 photos'), HomiziToastKind.progress);
    expect(
      homiziToastKindFor('Add 2 photos to publish your home'),
      HomiziToastKind.tip,
    );
    expect(homiziToastKindFor('Visit requested'), HomiziToastKind.done);
    expect(
      homiziToastArtFor('Visit requested', HomiziToastKind.done),
      'visit_yes',
    );
  });

  testWidgets('a toast is a light card from the top that leaves on its own', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) => Scaffold(
            body: Center(
              child: TextButton(
                onPressed: () => showHomiziToast(context, 'Visit requested'),
                child: const Text('go'),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('go'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));

    expect(find.byKey(const ValueKey('homizi-toast-card')), findsOneWidget);
    expect(find.text('Visit requested'), findsOneWidget);
    expect(find.byType(SnackBar), findsNothing);
    // Slides down from the top, never a bar at the bottom.
    expect(tester.getTopLeft(find.text('Visit requested')).dy, lessThan(120));
    final card = tester.widget<Container>(
      find
          .descendant(
            of: find.byKey(const ValueKey('homizi-toast-card')),
            matching: find.byType(Container),
          )
          .first,
    );
    final box = card.decoration! as BoxDecoration;
    expect(box.color, HomiziColors.white);
    expect(box.border, isNull);

    await tester.pump(const Duration(seconds: 4));
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.text('Visit requested'), findsNothing);
  });

  testWidgets('the app host keeps a fresh toast when the page changes', (
    tester,
  ) async {
    final navigator = GlobalKey<NavigatorState>();
    await tester.pumpWidget(
      MaterialApp(
        navigatorKey: navigator,
        navigatorObservers: [_Clears()],
        builder: (context, child) => HomiziToastHost(child: child!),
        home: Builder(
          builder: (context) => Scaffold(
            body: TextButton(
              onPressed: () {
                showHomiziToast(context, 'Published');
                navigator.currentState!.push(
                  MaterialPageRoute<void>(
                    builder: (_) => const Scaffold(body: Text('next page')),
                  ),
                );
              },
              child: const Text('go'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('go'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 600));

    expect(find.text('next page'), findsOneWidget);
    expect(find.text('Published'), findsOneWidget);
  });
}

class _Clears extends NavigatorObserver {
  @override
  void didPush(Route<dynamic> route, Route<dynamic>? previousRoute) {
    HomiziToast.clearStale();
  }
}
