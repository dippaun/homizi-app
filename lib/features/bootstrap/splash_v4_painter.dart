import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:homizi/core/brand/homizi_mark.dart';
import 'package:homizi/core/theme/homizi_colors.dart';
import 'package:homizi/features/bootstrap/splash_v4_math.dart';

/// Full-bleed v4 field: orange opening, five-band wave, dusk skyline, sheet.
///
/// The logo, wordmark, cards, and buttons are real widgets painted above this
/// so type stays sharp and the buttons stay on the existing auth path.
class SplashV4Painter extends CustomPainter {
  const SplashV4Painter({required this.t, required this.ambient});

  /// Choreography clock. Holds at [SplashV4Timing.hold] until the exit morph.
  final double t;

  /// Keeps stars, clouds, windows, and the elevator moving after the hold.
  final double ambient;

  static const _waveColors = <Color>[
    HomiziColors.brandDarkRed,
    HomiziColors.brandDeepRed,
    HomiziColors.primary,
    HomiziColors.brandOrange,
    HomiziColors.brandGolden,
  ];

  static const _back = <_BackTower>[
    _BackTower(x: 300, w: 78, top: 330),
    _BackTower(x: 392, w: 64, top: 262, delay: 0.06),
    _BackTower(x: 506, w: 92, top: 150, delay: 0.03),
    _BackTower(x: 684, w: 68, top: 236, delay: 0.10),
    _BackTower(x: 806, w: 84, top: 176, delay: 0.05),
    _BackTower(x: 986, w: 72, top: 270, delay: 0.12),
  ];

  static const _front = <_FrontTower>[
    _FrontTower(
      x: 340,
      w: 116,
      top: 392,
      floors: 4,
      side: 24,
      dz: 11,
      delay: 0.24,
    ),
    _FrontTower(
      x: 462,
      w: 136,
      top: 318,
      floors: 5,
      side: 28,
      dz: 13,
      roof: _Roof.pergola,
    ),
    _FrontTower(
      x: 604,
      w: 170,
      top: 196,
      floors: 7,
      side: 34,
      dz: 15,
      delay: 0.08,
      roof: _Roof.tank,
      lift: true,
    ),
    _FrontTower(
      x: 780,
      w: 116,
      top: 372,
      floors: 4,
      side: 24,
      dz: 11,
      delay: 0.20,
      roof: _Roof.trees,
    ),
    _FrontTower(
      x: 900,
      w: 156,
      top: 262,
      floors: 6,
      side: 32,
      dz: 14,
      delay: 0.04,
      roof: _Roof.step,
    ),
  ];

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) {
      return;
    }
    final map = SplashMap(size);
    canvas.drawRect(
      Offset.zero & size,
      Paint()..color = HomiziColors.logoOrange,
    );
    _glow(canvas, map);
    if (t >= SplashV4Timing.sceneStart) {
      _waves(canvas, map);
    }
    final sheet = _sheetEdge();
    if (t >= SplashV4Timing.skyStart) {
      canvas.save();
      if (sheet != null) {
        canvas.clipPath(_above(map, sheet));
      }
      canvas.translate(map.stageLeft, 0);
      canvas.scale(map.scale, map.bgSy);
      _skyline(canvas, map.scale / map.bgSy);
      canvas.restore();
    }
    if (sheet != null) {
      _fillSheet(canvas, map, sheet);
    }
  }

  void _glow(Canvas canvas, SplashMap map) {
    final amount = splashEaseCss(splashProg(t, 0.25, 0.45));
    if (amount <= 0) {
      return;
    }
    final center = Offset(map.x(540), map.y(1920 * 0.46));
    final shader = ui.Gradient.radial(
      center,
      map.u(1100),
      [
        Color.fromRGBO(255, 150, 70, 0.22 * amount),
        const Color(0x00F75620),
        Color.fromRGBO(190, 50, 12, 0.20 * amount),
      ],
      [0, 0.55, 1],
    );
    canvas.drawRect(Offset.zero & map.size, Paint()..shader = shader);
  }

  void _waves(Canvas canvas, SplashMap map) {
    final morph = splashSheetMorph(t);
    for (var i = splashWaveLayers.length - 1; i >= 0; i--) {
      final layer = splashWaveLayers[i];
      final start = SplashV4Timing.sceneStart + i * 0.07;
      final reveal = splashEaseOut(splashProg(t, start, start + 0.95));
      if (reveal <= 0) {
        continue;
      }
      final drift =
          math.sin(ambient * 1.3 + i * 0.9) * 10 +
          math.sin(ambient * 0.7 + i * 2.1) * 6;
      final shape = <double>[
        for (var j = 0; j < 4; j++)
          splashLerp(layer.shape[j], layer.alt[j], morph),
      ];
      final baseShift = splashLerp(0, (i.isOdd ? -34 : 28) - morph * 10, morph);
      final edge = splashWaveEdge(
        base: layer.base + baseShift + drift,
        amplitude: layer.amplitude * (1 + 0.12 * math.sin(ambient * 1.1 + i)),
        phase: ambient * 1.25 + i * 1.3,
        shape: shape,
      );
      final off = -(1 - reveal) * (layer.base + layer.amplitude + 260);
      canvas.drawPath(
        _above(map, [for (final y in edge) y + off]),
        Paint()..color = _waveColors[i],
      );
    }
  }

  List<double>? _sheetEdge() {
    final rise = splashEaseSheet(
      splashProg(t, SplashV4Timing.sheetStart, SplashV4Timing.sceneEnd),
    );
    if (rise <= 0) {
      return null;
    }
    final morph = splashSheetMorph(t);
    final drift = math.sin(ambient * 1.15) * 7;
    final base =
        splashLerp(splashSheetA.base, splashSheetB.base, morph) + drift;
    final edge = <double>[
      for (var j = 0; j < 4; j++)
        base + splashLerp(splashSheetA.pts[j], splashSheetB.pts[j], morph),
    ];
    edge[1] += math.sin(ambient * 1.4) * 6;
    edge[2] += math.sin(ambient * 1.2 + 1) * 6;
    final off = (1 - rise) * (SplashMap.designH + 200);
    return [for (final y in edge) y + off];
  }

  Path _above(SplashMap map, List<double> edge) {
    return Path()
      ..moveTo(0, -10)
      ..lineTo(map.size.width, -10)
      ..lineTo(map.bx(SplashMap.designW), map.by(edge[3]))
      ..cubicTo(
        map.bx(SplashMap.designW * 0.66),
        map.by(edge[2]),
        map.bx(SplashMap.designW * 0.33),
        map.by(edge[1]),
        map.bx(0),
        map.by(edge[0]),
      )
      ..close();
  }

  void _fillSheet(Canvas canvas, SplashMap map, List<double> edge) {
    final path = Path()
      ..moveTo(map.bx(0), map.by(edge[0]))
      ..cubicTo(
        map.bx(SplashMap.designW * 0.33),
        map.by(edge[1]),
        map.bx(SplashMap.designW * 0.66),
        map.by(edge[2]),
        map.bx(SplashMap.designW),
        map.by(edge[3]),
      )
      ..lineTo(map.size.width, map.size.height + 12)
      ..lineTo(0, map.size.height + 12)
      ..close();
    canvas.drawPath(
      path,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 28
        ..color = const Color(0x385A1905)
        ..maskFilter = const ui.MaskFilter.blur(ui.BlurStyle.normal, 16),
    );
    canvas.drawPath(path, Paint()..color = HomiziColors.white);
  }

  void _skyline(Canvas canvas, double roundFix) {
    final appear = splashEaseCss(
      splashProg(t, SplashV4Timing.skyStart, SplashV4Timing.skyStart + 0.6),
    );
    final morph = splashSheetMorph(t);
    canvas.save();
    canvas.translate(0, -10 * morph);
    _stars(canvas, appear, roundFix);
    _clouds(canvas, appear, roundFix);
    canvas.restore();
    canvas.save();
    canvas.translate(0, -14 * morph);
    for (var i = 0; i < _back.length; i++) {
      _backTower(canvas, _back[i], i);
    }
    canvas.restore();
    canvas.save();
    canvas.translate(0, -28 * morph);
    final glow = ui.Gradient.radial(const Offset(700, 830), 440, [
      Color.fromRGBO(255, 190, 90, 0.34 * appear),
      const Color(0x00FFBE5A),
    ]);
    canvas.drawRect(
      const Rect.fromLTWH(240, 620, 840, 210),
      Paint()..shader = glow,
    );
    for (var i = 0; i < _front.length; i++) {
      _frontTower(canvas, _front[i], i, roundFix);
    }
    canvas.restore();
  }

  void _stars(Canvas canvas, double alpha, double roundFix) {
    if (alpha <= 0) {
      return;
    }
    for (var i = 0; i < 26; i++) {
      final x = 40 + splashRnd(i * 3 + 1) * 1000;
      final y = 18 + splashRnd(i * 5 + 2) * 170;
      final twinkle = 0.35 + 0.65 * math.sin(ambient * 1.3 + i * 1.7).abs();
      final radius = 1.4 + splashRnd(i * 7 + 3) * 1.8;
      _round(
        canvas,
        Offset(x, y),
        radius,
        roundFix,
        Paint()
          ..color =
              (i % 4 == 0 ? const Color(0xFFFFF6DC) : const Color(0xFFFFE7B0))
                  .withValues(alpha: alpha * twinkle * 0.85),
      );
    }
  }

  void _clouds(Canvas canvas, double alpha, double roundFix) {
    if (alpha <= 0) {
      return;
    }
    final drift = ((ambient - 2.4) * 22) % 1400;
    _cloud(canvas, 300 + drift, 120, 1.25, alpha * 0.16, roundFix);
    _cloud(canvas, 820 + drift * 0.7, 80, 0.95, alpha * 0.13, roundFix);
    _cloud(canvas, -250 + drift * 0.85, 190, 1.1, alpha * 0.12, roundFix);
    _cloud(canvas, 1150 + drift * 0.6, 160, 1.0, alpha * 0.12, roundFix);
  }

  void _cloud(
    Canvas canvas,
    double cx,
    double cy,
    double s,
    double alpha,
    double roundFix,
  ) {
    canvas.save();
    canvas.translate(cx, cy);
    canvas.scale(1, roundFix);
    final paint = Paint()
      ..color = const Color(0xFFFFD9B8).withValues(alpha: alpha);
    canvas.drawOval(
      Rect.fromCenter(center: Offset.zero, width: 140 * s, height: 40 * s),
      paint,
    );
    canvas.drawOval(
      Rect.fromCenter(
        center: Offset(-38 * s, 4 * s),
        width: 80 * s,
        height: 30 * s,
      ),
      paint,
    );
    canvas.drawOval(
      Rect.fromCenter(
        center: Offset(42 * s, 5 * s),
        width: 88 * s,
        height: 28 * s,
      ),
      paint,
    );
    canvas.drawOval(
      Rect.fromCenter(
        center: Offset(-8 * s, -14 * s),
        width: 72 * s,
        height: 36 * s,
      ),
      paint,
    );
    canvas.restore();
  }

  void _backTower(Canvas canvas, _BackTower tower, int index) {
    final rise = splashEaseIO(
      splashProg(
        t,
        SplashV4Timing.skyStart + 0.02 + tower.delay,
        SplashV4Timing.skyStart + 0.92 + tower.delay,
      ),
    );
    if (rise <= 0) {
      return;
    }
    const bottom = 820.0;
    canvas.save();
    canvas.translate(0, (1 - rise) * 420);
    final x = tower.x;
    final w = tower.w;
    final top = tower.top;
    final side = w * 0.2;
    final frontWidth = w - side;
    final roof = Path()
      ..moveTo(x, top + 10)
      ..lineTo(x + 8, top + 2)
      ..lineTo(x + w + 8, top + 2)
      ..lineTo(x + w, top + 10)
      ..lineTo(x + w * 0.7, top + 10)
      ..lineTo(x + w * 0.7, top)
      ..lineTo(x + w * 0.3, top)
      ..lineTo(x + w * 0.3, top + 10)
      ..close();
    canvas.drawPath(roof, Paint()..color = const Color(0x4C962C14));
    final front = ui.Gradient.linear(Offset(0, top), const Offset(0, bottom), [
      const Color(0x75842210),
      const Color(0x29842210),
    ]);
    canvas.drawRect(
      Rect.fromLTWH(x, top + 10, frontWidth, bottom - top - 10),
      Paint()..shader = front,
    );
    final shade = ui.Gradient.linear(Offset(0, top), const Offset(0, bottom), [
      const Color(0x80460E08),
      const Color(0x2E460E08),
    ]);
    canvas.drawRect(
      Rect.fromLTWH(x + frontWidth, top + 10, side, bottom - top - 10),
      Paint()..shader = shade,
    );
    final cols = w > 76 ? 3 : 2;
    const windowW = 11.0;
    const windowH = 15.0;
    final gap = (frontWidth - cols * windowW) / (cols + 1);
    for (var row = 0; row < 12; row++) {
      final wy = top + 30 + row * 32;
      if (wy > bottom - 20) {
        break;
      }
      for (var col = 0; col < cols; col++) {
        final seed = 200 + index * 23 + row * 5 + col;
        final on = splashRnd(seed) > 0.45;
        final twinkle = 0.7 + 0.3 * math.sin(ambient * 1.4 + seed);
        canvas.drawRect(
          Rect.fromLTWH(x + gap + col * (windowW + gap), wy, windowW, windowH),
          Paint()
            ..color = on
                ? Color.fromRGBO(255, 214, 140, 0.42 * twinkle * rise)
                : const Color(0x12FFFFFF).withValues(alpha: rise),
        );
      }
    }
    canvas.restore();
  }

  void _frontTower(
    Canvas canvas,
    _FrontTower tower,
    int index,
    double roundFix,
  ) {
    final rise = splashEaseIO(
      splashProg(
        t,
        SplashV4Timing.skyStart + 0.08 + tower.delay,
        SplashV4Timing.skyStart + 1.02 + tower.delay,
      ),
    );
    if (rise <= 0) {
      return;
    }
    const bottom = 820.0;
    canvas.save();
    canvas.translate(0, (1 - rise) * 470);
    final x = tower.x;
    final w = tower.w;
    final top = tower.top;
    final side = tower.side;
    final dz = tower.dz;
    final bodyTop = tower.roof == _Roof.step ? top + 32 : top;
    final frontRight = x + w - side;
    final frontWidth = w - side;

    final roof = Path()
      ..moveTo(x, bodyTop)
      ..lineTo(x + dz, bodyTop - dz)
      ..lineTo(x + w + dz, bodyTop - dz)
      ..lineTo(x + w, bodyTop)
      ..close();
    canvas.drawPath(roof, Paint()..color = const Color(0xFFD9713C));
    final front = ui.Gradient.linear(
      Offset(0, bodyTop),
      const Offset(0, bottom),
      [
        const Color(0xFFC4552A),
        const Color(0xFFAE4420),
        const Color(0xFF983818),
      ],
      [0, 0.5, 1],
    );
    canvas.drawRect(
      Rect.fromLTWH(x, bodyTop, frontWidth, bottom - bodyTop),
      Paint()..shader = front,
    );
    final shade = ui.Gradient.linear(Offset(frontRight, 0), Offset(x + w, 0), [
      const Color(0xFF4A1409),
      const Color(0xFF2E0B05),
    ]);
    canvas.drawRect(
      Rect.fromLTWH(frontRight, bodyTop, side, bottom - bodyTop),
      Paint()..shader = shade,
    );
    canvas.drawRect(
      Rect.fromLTWH(x, bodyTop, 4, bottom - bodyTop),
      Paint()..color = const Color(0x59FFC48C),
    );

    if (tower.roof == _Roof.step) {
      canvas.drawRect(
        Rect.fromLTWH(x + w * 0.2, top, w * 0.56, 32),
        Paint()..color = const Color(0xFFB84A24),
      );
      canvas.drawRect(
        Rect.fromLTWH(x + w * 0.76, top, w * 0.24, 32),
        Paint()..color = const Color(0xFF45130A),
      );
    }
    canvas.drawRect(
      Rect.fromLTWH(x - 3, bodyTop - 11, frontWidth + 3, 11),
      Paint()..color = const Color(0xFFD9663A),
    );
    canvas.drawRect(
      Rect.fromLTWH(frontRight, bodyTop - 11, side + 3, 11),
      Paint()..color = const Color(0xFF5A1A0B),
    );
    _roofFeature(canvas, tower, bodyTop, frontRight, side);

    const lobbyH = 52.0;
    final floorsTop = bodyTop + 14;
    const floorsBottom = bottom - lobbyH;
    final floorH = (floorsBottom - floorsTop) / tower.floors;
    final liftW = tower.lift ? 30.0 : 0.0;
    final areaX = x + 12;
    final areaW = frontWidth - 24 - (liftW == 0 ? 0 : liftW + 9);
    const cols = 2;
    const gapX = 10.0;
    final windowW = (areaW - gapX * (cols - 1)) / cols;

    for (var row = 0; row < tower.floors; row++) {
      final fy = floorsTop + row * floorH;
      final slabY = fy + floorH - 9;
      final recessTop = fy + 2;
      canvas.drawRect(
        Rect.fromLTWH(x + 6, recessTop, frontWidth - 12, slabY - recessTop),
        Paint()..color = const Color(0x8C3A0C05),
      );
      for (var col = 0; col < cols; col++) {
        final wx = areaX + col * (windowW + gapX);
        final seed = index * 41 + row * 7 + col * 3;
        final wy = recessTop + 6;
        final wh = math.max(14.0, slabY - 12 - wy);
        final rect = RRect.fromRectAndRadius(
          Rect.fromLTWH(wx, wy, windowW, wh),
          const Radius.circular(2),
        );
        canvas.drawRRect(rect, Paint()..color = const Color(0xD92E0A06));
        final pair = index * 41 + row * 7 + (col ~/ 2) * 3;
        final litAt = SplashV4Timing.skyStart + 0.35 + splashRnd(pair) * 1.25;
        final lit = splashEaseCss(splashProg(t, litAt, litAt + 0.45));
        final staysOff = splashRnd(seed + 11) < 0.16;
        final breathe = 0.88 + 0.12 * math.sin(ambient * 1.5 + seed * 1.3);
        if (lit > 0 && !staysOff) {
          const tones = [
            Color(0xFFFFE082),
            Color(0xFFFFF6DC),
            Color(0xFFFFCC80),
          ];
          final tone = tones[(splashRnd(seed + 5) * tones.length).floor()];
          final glowCenter = Offset(wx + windowW / 2, wy + wh * 0.6);
          _round(
            canvas,
            glowCenter,
            windowW * 1.05,
            roundFix,
            Paint()
              ..shader = ui.Gradient.radial(
                glowCenter,
                windowW * 1.05,
                [
                  Color.fromRGBO(255, 196, 96, 0.42 * lit * breathe),
                  Color.fromRGBO(255, 180, 80, 0.16 * lit * breathe),
                  const Color(0x00FFAA46),
                ],
                [0, 0.55, 1],
              ),
          );
          canvas.drawRRect(
            rect,
            Paint()..color = tone.withValues(alpha: lit * breathe),
          );
          canvas.drawRect(
            Rect.fromLTWH(wx + windowW / 2 - 0.9, wy, 1.8, wh),
            Paint()..color = const Color(0x66783210).withValues(alpha: lit),
          );
        }
        canvas.drawRRect(
          rect,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 1.3
            ..color = const Color(0x991E0603),
        );
      }
      final railTop = slabY - 13;
      canvas.drawRect(
        Rect.fromLTWH(x + 6, railTop, frontWidth - 12, 13),
        Paint()..color = const Color(0x21FFD6AA),
      );
      canvas.drawLine(
        Offset(x + 6, railTop),
        Offset(x + frontWidth - 6, railTop),
        Paint()
          ..color = const Color(0xB3FFE2BE)
          ..strokeWidth = 2,
      );
      canvas.drawRect(
        Rect.fromLTWH(x - 4, slabY, frontWidth + 5, 4),
        Paint()..color = const Color(0xFFF0A46E),
      );
      canvas.drawRect(
        Rect.fromLTWH(x - 4, slabY + 4, frontWidth + 5, 3.5),
        Paint()..color = const Color(0xB3460E06),
      );
      final sideOn = splashRnd(500 + index * 13 + row) > 0.5
          ? splashEaseCss(
              splashProg(
                t,
                SplashV4Timing.skyStart + 0.6,
                SplashV4Timing.skyStart + 1.4,
              ),
            )
          : 0.0;
      final sw = side * 0.42;
      final sx = frontRight + side * 0.29;
      final sideRect = Rect.fromLTWH(
        sx,
        recessTop + 8,
        sw,
        math.max(10, slabY - recessTop - 20),
      );
      canvas.drawRect(sideRect, Paint()..color = const Color(0x99140402));
      if (sideOn > 0) {
        canvas.drawRect(
          sideRect,
          Paint()..color = const Color(0xB3FFC86E).withValues(alpha: sideOn),
        );
      }
    }

    if (tower.lift) {
      _elevator(
        canvas,
        shaft: Rect.fromLTWH(
          areaX + areaW + 9,
          bodyTop + 4,
          liftW,
          floorsBottom - 4 - (bodyTop + 4),
        ),
        floors: tower.floors,
        floorsTop: floorsTop,
        floorH: floorH,
        roundFix: roundFix,
      );
    }

    const lobbyTop = bottom - lobbyH + 8;
    final lobby = RRect.fromRectAndRadius(
      Rect.fromLTWH(x + 14, lobbyTop, frontWidth - 28, lobbyH),
      const Radius.circular(4),
    );
    canvas.drawRRect(
      lobby,
      Paint()
        ..shader = ui.Gradient.linear(
          const Offset(0, lobbyTop),
          const Offset(0, bottom),
          [const Color(0xFFFFD98A), const Color(0xFFF5A93E)],
        ),
    );
    canvas.drawRect(
      Rect.fromLTWH(x + frontWidth / 2 - 10, bottom - 28, 20, 28),
      Paint()..color = const Color(0xB35A1E0A),
    );
    canvas.restore();
  }

  void _roofFeature(
    Canvas canvas,
    _FrontTower tower,
    double bodyTop,
    double frontRight,
    double side,
  ) {
    switch (tower.roof) {
      case _Roof.pergola:
        final paint = Paint()
          ..color = const Color(0xD9FFDEBA)
          ..strokeWidth = 3.5
          ..style = PaintingStyle.stroke;
        canvas.drawLine(
          Offset(tower.x + 18, bodyTop - 11),
          Offset(tower.x + 18, bodyTop - 46),
          paint,
        );
        canvas.drawLine(
          Offset(frontRight - 12, bodyTop - 11),
          Offset(frontRight - 12, bodyTop - 46),
          paint,
        );
        canvas.drawLine(
          Offset(tower.x + 11, bodyTop - 46),
          Offset(frontRight - 5, bodyTop - 46),
          paint..strokeWidth = 4.5,
        );
        _tree(canvas, frontRight + side * 0.5, bodyTop - 11, 0.9);
      case _Roof.trees:
        _tree(canvas, tower.x + 26, bodyTop - 11, 1.05);
        _tree(canvas, tower.x + 68, bodyTop - 11, 0.85);
      case _Roof.tank:
        final blink = 0.5 + 0.5 * math.sin(ambient * 4);
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            Rect.fromLTWH(tower.x + tower.w * 0.52, bodyTop - 40, 44, 30),
            const Radius.circular(6),
          ),
          Paint()..color = const Color(0xFF9A3C1C),
        );
        _round(
          canvas,
          Offset(tower.x + tower.w * 0.18, bodyTop - 74),
          3,
          1,
          Paint()..color = Color.fromRGBO(255, 90, 60, 0.35 + 0.6 * blink),
        );
      case _Roof.step:
        _tree(canvas, tower.x + tower.w * 0.1, bodyTop - 11, 0.8);
      case _Roof.flat:
        break;
    }
  }

  void _tree(Canvas canvas, double cx, double baseY, double s) {
    canvas.drawRect(
      Rect.fromLTWH(cx - 1.8 * s, baseY - 13 * s, 3.6 * s, 13 * s),
      Paint()..color = const Color(0xBF321008),
    );
    final leaf = Paint()..color = const Color(0xFF244A2A);
    canvas.drawCircle(Offset(cx, baseY - 21 * s), 12 * s, leaf);
    canvas.drawCircle(Offset(cx - 8 * s, baseY - 15 * s), 7.5 * s, leaf);
    canvas.drawCircle(Offset(cx + 8 * s, baseY - 16 * s), 8 * s, leaf);
    canvas.drawCircle(
      Offset(cx - 3 * s, baseY - 25 * s),
      6.5 * s,
      Paint()..color = const Color(0xFF3A6B3C),
    );
  }

  void _elevator(
    Canvas canvas, {
    required Rect shaft,
    required int floors,
    required double floorsTop,
    required double floorH,
    required double roundFix,
  }) {
    canvas.drawRect(shaft, Paint()..color = const Color(0xEB160604));
    canvas.drawRect(
      shaft,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2
        ..color = const Color(0xA6FFDEBA),
    );
    const carH = 38.0;
    final travel = shaft.height - carH - 6;
    final phase = 0.5 - 0.5 * math.cos((ambient - 2.6) * 0.95);
    final carTop = shaft.top + 3 + travel * (1 - phase);
    final center = Offset(shaft.center.dx, carTop + carH / 2);
    _round(
      canvas,
      center,
      64,
      roundFix,
      Paint()
        ..shader = ui.Gradient.radial(center, 64, [
          const Color(0x8CFFD23C),
          const Color(0x00FFD23C),
        ]),
    );
    final car = RRect.fromRectAndRadius(
      Rect.fromLTWH(shaft.left + 4, carTop, shaft.width - 8, carH),
      const Radius.circular(4),
    );
    canvas.drawRRect(
      car,
      Paint()
        ..shader = ui.Gradient.linear(
          Offset(0, carTop),
          Offset(0, carTop + carH),
          [const Color(0xFFFFF3B8), const Color(0xFFFFC928)],
        ),
    );
    for (var row = 1; row < floors; row++) {
      final y = floorsTop + row * floorH - 9;
      canvas.drawLine(
        Offset(shaft.left, y),
        Offset(shaft.right, y),
        Paint()
          ..color = const Color(0x2EFFDEBA)
          ..strokeWidth = 1,
      );
    }
  }

  void _round(
    Canvas canvas,
    Offset center,
    double radius,
    double roundFix,
    Paint paint,
  ) {
    canvas.save();
    canvas.translate(center.dx, center.dy);
    canvas.scale(1, roundFix);
    canvas.drawCircle(Offset.zero, radius, paint);
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant SplashV4Painter oldDelegate) {
    return oldDelegate.t != t || oldDelegate.ambient != ambient;
  }
}

enum _Roof { flat, pergola, tank, trees, step }

class _BackTower {
  const _BackTower({
    required this.x,
    required this.w,
    required this.top,
    this.delay = 0,
  });

  final double x;
  final double w;
  final double top;
  final double delay;
}

class _FrontTower {
  const _FrontTower({
    required this.x,
    required this.w,
    required this.top,
    required this.floors,
    required this.side,
    required this.dz,
    this.delay = 0,
    this.roof = _Roof.flat,
    this.lift = false,
  });

  final double x;
  final double w;
  final double top;
  final int floors;
  final double side;
  final double dz;
  final double delay;
  final _Roof roof;
  final bool lift;
}

/// White ring and 2×2 mark. An orange disc keeps the wordmark behind the wheel
/// until the lockup sits on the dark waves.
class SplashWheelPainter extends CustomPainter {
  const SplashWheelPainter({required this.backingAlpha});

  final double backingAlpha;

  @override
  void paint(Canvas canvas, Size size) {
    final side = size.shortestSide;
    final center = Offset(size.width / 2, size.height / 2);
    canvas.translate(center.dx, center.dy);
    if (backingAlpha > 0) {
      canvas.drawCircle(
        Offset.zero,
        side * HomiziLogoGeometry.ringOuter + 0.5,
        Paint()
          ..color = HomiziColors.logoOrange.withValues(alpha: backingAlpha),
      );
    }
    final outer = side * HomiziLogoGeometry.ringOuter;
    final inner = side * HomiziLogoGeometry.ringInner;
    canvas.drawCircle(
      Offset.zero,
      (outer + inner) / 2,
      Paint()
        ..color = HomiziColors.white
        ..style = PaintingStyle.stroke
        ..strokeWidth = outer - inner,
    );
    final cell = side * HomiziLogoGeometry.cell;
    final gap = side * HomiziLogoGeometry.cellGap;
    final span = cell * 2 + gap;
    final left = -span / 2;
    final top = -span / 2;
    final corner = Radius.circular(cell * HomiziLogoGeometry.cellCorner);
    final dot = side * HomiziLogoGeometry.dot / 2;
    final white = Paint()..color = HomiziColors.white;
    final hole = Paint()..color = HomiziColors.logoOrange;
    for (var row = 0; row < 2; row++) {
      for (var col = 0; col < 2; col++) {
        final rect = RRect.fromRectAndRadius(
          Rect.fromLTWH(
            left + col * (cell + gap),
            top + row * (cell + gap),
            cell,
            cell,
          ),
          corner,
        );
        canvas.drawRRect(rect, white);
        canvas.drawCircle(rect.center, dot, hole);
      }
    }
  }

  @override
  bool shouldRepaint(covariant SplashWheelPainter oldDelegate) {
    return oldDelegate.backingAlpha != backingAlpha;
  }
}
