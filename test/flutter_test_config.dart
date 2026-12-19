import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:homizi/ui/kit/homizi_animation.dart';
import 'package:homizi/ui/kit/homizi_page_dots.dart';

Future<void> testExecutable(Future<void> Function() testMain) async {
  TestWidgetsFlutterBinding.ensureInitialized();
  // Screens keep today's views in tests; the animation tests use their own
  // bundles (test/ui/homizi_animation*_test.dart).
  HomiziAnimations.readAppBundle = false;
  HomiziStoryBars.autoplay = false;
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
