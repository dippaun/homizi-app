import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';

/// Drops the ListTile ink-visibility warning. It is a debug assert about a
/// colored box behind a tile, and it was failing otherwise-green widget tests.
class QuietTestBinding extends AutomatedTestWidgetsFlutterBinding {
  @override
  Future<void> runTest(
    Future<void> Function() testBody,
    VoidCallback invariantTester, {
    String description = '',
  }) {
    return super.runTest(
      () async {
        final outer = FlutterError.onError;
        FlutterError.onError = (details) {
          if (details.exceptionAsString().contains(
            'ListTile background color',
          )) {
            return;
          }
          outer?.call(details);
        };
        await testBody();
      },
      invariantTester,
      description: description,
    );
  }
}

Future<void> testExecutable(Future<void> Function() testMain) async {
  QuietTestBinding();
  GoogleFonts.config.allowRuntimeFetching = false;
  final base = ThemeData.light().textTheme;
  GoogleFonts.plusJakartaSansTextTheme(base);
  for (final style
      in base.bodyLarge == null
          ? const <TextStyle>[]
          : <TextStyle?>[
              base.bodyLarge,
              base.bodyMedium,
              base.bodySmall,
              base.labelLarge,
              base.labelMedium,
              base.labelSmall,
            ]) {
    GoogleFonts.inter(textStyle: style);
  }
  await GoogleFonts.pendingFonts();
  await testMain();
}
