import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:homizi/core/config/app_config.dart';
import 'package:homizi/core/theme/homizi_colors.dart';
import 'package:homizi/features/account/auth_contact.dart';

/// True only on the staging build for a fresh-tester mailbox
/// (`qa+…@homizi.in` or `test<N>@homizi.in`). Production and dev never show
/// the test photo, and real people on staging never see it either.
bool offersTestPhoto(AppConfig config, String? email) {
  if (config.environment != AppEnvironment.staging) {
    return false;
  }
  final e = email?.trim() ?? '';
  return e.isNotEmpty && isStagingFreshTesterEmail(e);
}

/// A plain 256 px PNG in HOMIZI colours (orange ground, ink shoulders, a
/// light head), so automated and cloud-browser tests can finish the photo
/// step where a file picker cannot open. It goes through the same upload as
/// a picked photo, so the avatar is still stored in the database.
Future<Uint8List> testProfilePhotoPng() async {
  const size = 256.0;
  final recorder = ui.PictureRecorder();
  final canvas = ui.Canvas(recorder);
  canvas
    ..drawRect(
      const ui.Rect.fromLTWH(0, 0, size, size),
      ui.Paint()..color = HomiziColors.primary,
    )
    ..drawOval(
      ui.Rect.fromCenter(
        center: const ui.Offset(size / 2, size * 0.92),
        width: size * 0.62,
        height: size * 0.6,
      ),
      ui.Paint()..color = HomiziColors.ink,
    )
    ..drawCircle(
      const ui.Offset(size / 2, size * 0.38),
      size * 0.17,
      ui.Paint()..color = const ui.Color(0xFFFFE0C2),
    );
  final image = await recorder.endRecording().toImage(
    size.toInt(),
    size.toInt(),
  );
  final data = await image.toByteData(format: ui.ImageByteFormat.png);
  image.dispose();
  return data!.buffer.asUint8List();
}
