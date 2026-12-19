import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:homizi/core/theme/homizi_colors.dart';

/// Small drawn pictures for nearby places (metro, hospital, mall and so on),
/// in HOMIZI orange and ink. Drawn in code, so they need no image file.
class NearbyArt extends StatelessWidget {
  const NearbyArt({required this.kind, this.size = 40, super.key});

  /// A nearby kind such as `metro`, `hospital` or `mall`.
  final String kind;
  final double size;

  /// Kinds that have their own picture. Others get a map pin.
  static const kinds = {
    'metro',
    'train',
    'bus',
    'airport',
    'hospital',
    'mall',
    'supermarket',
    'school',
    'gym',
    'park',
    'atm',
    'bank',
    'movie',
  };

  @override
  Widget build(BuildContext context) {
    return ExcludeSemantics(
      child: CustomPaint(
        key: Key('nearby-art-$kind'),
        size: Size.square(size),
        painter: _NearbyArtPainter(kind),
      ),
    );
  }
}

const _o = HomiziColors.logoOrange;
const _i = Color(0xFF172033);
const _p = Color(0xFFFFB59A);
const _w = HomiziColors.white;

class _NearbyArtPainter extends CustomPainter {
  _NearbyArtPainter(this.kind);

  final String kind;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.scale(size.width / 40, size.height / 40);
    switch (kind) {
      case 'metro':
        _metro(canvas);
      case 'train':
        _train(canvas);
      case 'bus':
        _bus(canvas);
      case 'airport':
        _airport(canvas);
      case 'hospital':
        _hospital(canvas);
      case 'mall':
        _mall(canvas);
      case 'supermarket':
        _grocery(canvas);
      case 'school':
        _school(canvas);
      case 'gym':
        _gym(canvas);
      case 'park':
        _park(canvas);
      case 'atm' || 'bank':
        _atm(canvas);
      case 'movie':
        _movie(canvas);
      default:
        _pin(canvas);
    }
  }

  Paint _fill(Color c) => Paint()..color = c;

  Paint _line(Color c, double w) => Paint()
    ..color = c
    ..style = PaintingStyle.stroke
    ..strokeWidth = w
    ..strokeCap = StrokeCap.round
    ..strokeJoin = StrokeJoin.round;

  void _rr(
    Canvas c,
    double x,
    double y,
    double w,
    double h,
    double r,
    Color k,
  ) {
    c.drawRRect(
      RRect.fromRectAndRadius(Rect.fromLTWH(x, y, w, h), Radius.circular(r)),
      _fill(k),
    );
  }

  void _metro(Canvas c) {
    _rr(c, 9, 6, 22, 24, 6, _o);
    _rr(c, 12, 10, 16, 8, 2, _i);
    c.drawCircle(const Offset(14.5, 24), 2, _fill(_w));
    c.drawCircle(const Offset(25.5, 24), 2, _fill(_w));
    final rails = _line(_i, 2);
    c.drawLine(const Offset(13, 30), const Offset(9, 35), rails);
    c.drawLine(const Offset(27, 30), const Offset(31, 35), rails);
    c.drawLine(const Offset(10, 34), const Offset(30, 34), rails);
  }

  void _train(Canvas c) {
    _rr(c, 10, 5, 20, 25, 5, _i);
    _rr(c, 13, 9, 14, 8, 2, _p);
    c.drawCircle(const Offset(15, 24), 2, _fill(_o));
    c.drawCircle(const Offset(25, 24), 2, _fill(_o));
    final rails = _line(_o, 2);
    c.drawLine(const Offset(12, 30), const Offset(8, 36), rails);
    c.drawLine(const Offset(28, 30), const Offset(32, 36), rails);
    c.drawLine(const Offset(9, 34), const Offset(31, 34), rails);
  }

  void _bus(Canvas c) {
    _rr(c, 7, 7, 26, 23, 5, _o);
    _rr(c, 10, 11, 20, 9, 2, _w);
    c.drawCircle(const Offset(13, 25), 2, _fill(_i));
    c.drawCircle(const Offset(27, 25), 2, _fill(_i));
    _rr(c, 10, 30, 5, 5, 1.5, _i);
    _rr(c, 25, 30, 5, 5, 1.5, _i);
  }

  void _airport(Canvas c) {
    final plane = Path()
      ..moveTo(20, 4)
      ..quadraticBezierTo(23, 4, 23, 8)
      ..lineTo(23, 16)
      ..lineTo(34, 23)
      ..lineTo(34, 26)
      ..lineTo(23, 23)
      ..lineTo(23, 30)
      ..lineTo(27, 33)
      ..lineTo(27, 36)
      ..lineTo(20, 34)
      ..lineTo(13, 36)
      ..lineTo(13, 33)
      ..lineTo(17, 30)
      ..lineTo(17, 23)
      ..lineTo(6, 26)
      ..lineTo(6, 23)
      ..lineTo(17, 16)
      ..lineTo(17, 8)
      ..quadraticBezierTo(17, 4, 20, 4)
      ..close();
    c.drawPath(plane, _fill(_o));
  }

  void _hospital(Canvas c) {
    _rr(c, 7, 12, 26, 22, 3, _w);
    c.drawRRect(
      RRect.fromRectAndRadius(
        const Rect.fromLTWH(7, 12, 26, 22),
        const Radius.circular(3),
      ),
      _line(_i, 2),
    );
    _rr(c, 14, 5, 12, 9, 2, _o);
    final cross = _line(_w, 2);
    c.drawLine(const Offset(20, 6.5), const Offset(20, 12.5), cross);
    c.drawLine(const Offset(17, 9.5), const Offset(23, 9.5), cross);
    _rr(c, 11, 17, 5, 4, 1, _p);
    _rr(c, 24, 17, 5, 4, 1, _p);
    _rr(c, 17, 25, 6, 9, 1, _i);
  }

  void _mall(Canvas c) {
    final bag = Path()
      ..moveTo(9, 13)
      ..lineTo(31, 13)
      ..lineTo(29, 34)
      ..lineTo(11, 34)
      ..close();
    c.drawPath(bag, _fill(_o));
    c.drawArc(
      const Rect.fromLTWH(15, 6, 10, 10),
      math.pi,
      math.pi,
      false,
      _line(_i, 2.2),
    );
    final handles = _line(_i, 2.2);
    c.drawLine(const Offset(15, 11), const Offset(15, 15), handles);
    c.drawLine(const Offset(25, 11), const Offset(25, 15), handles);
    c.drawLine(
      const Offset(14, 22),
      const Offset(26, 22),
      _line(_w.withValues(alpha: 0.8), 2),
    );
  }

  void _grocery(Canvas c) {
    final cart = Path()
      ..moveTo(5, 9)
      ..lineTo(9, 9)
      ..lineTo(13, 25)
      ..lineTo(29, 25)
      ..lineTo(32, 14)
      ..lineTo(11, 14);
    c.drawPath(cart, _line(_i, 2.2));
    _rr(c, 14, 11, 6, 8, 1.5, _o);
    c.drawCircle(const Offset(24, 14), 3.5, _fill(_p));
    c.drawCircle(const Offset(15, 30), 2.5, _fill(_i));
    c.drawCircle(const Offset(27, 30), 2.5, _fill(_i));
  }

  void _school(Canvas c) {
    final cap = Path()
      ..moveTo(5, 15)
      ..lineTo(20, 7)
      ..lineTo(35, 15)
      ..lineTo(20, 23)
      ..close();
    c.drawPath(cap, _fill(_i));
    final band = Path()
      ..moveTo(11, 19)
      ..lineTo(11, 27)
      ..quadraticBezierTo(20, 36, 29, 27)
      ..lineTo(29, 19)
      ..lineTo(20, 24)
      ..close();
    c.drawPath(band, _fill(_o));
    c.drawLine(const Offset(33, 16), const Offset(33, 25), _line(_o, 2));
    c.drawCircle(const Offset(33, 26), 1.8, _fill(_o));
  }

  void _gym(Canvas c) {
    _rr(c, 4, 15, 5, 10, 1.5, _i);
    _rr(c, 31, 15, 5, 10, 1.5, _i);
    _rr(c, 8, 11, 5, 18, 1.5, _o);
    _rr(c, 27, 11, 5, 18, 1.5, _o);
    _rr(c, 13, 18.5, 14, 3, 1.5, _i);
  }

  void _park(Canvas c) {
    c.drawCircle(const Offset(20, 14), 9, _fill(_o));
    c.drawCircle(const Offset(13, 19), 6, _fill(_p));
    c.drawCircle(const Offset(27, 19), 6, _fill(_p));
    _rr(c, 18.5, 20, 3, 12, 1, _i);
    c.drawLine(const Offset(8, 33), const Offset(32, 33), _line(_i, 2));
  }

  void _atm(Canvas c) {
    _rr(c, 8, 6, 24, 28, 4, _i);
    _rr(c, 12, 10, 16, 9, 1.5, _p);
    final rupee = TextPainter(
      text: const TextSpan(
        text: '₹',
        style: TextStyle(fontSize: 7, fontWeight: FontWeight.w800, color: _i),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    rupee.paint(c, Offset(20 - rupee.width / 2, 14.5 - rupee.height / 2));
    rupee.dispose();
    _rr(c, 13, 23, 14, 3, 1.5, _o);
    _rr(c, 15, 27, 10, 5, 1, _w);
  }

  void _movie(Canvas c) {
    _rr(c, 6, 13, 28, 20, 3, _i);
    final clap = Path()
      ..moveTo(6, 13)
      ..lineTo(9, 6)
      ..lineTo(35, 5)
      ..lineTo(34, 13)
      ..close();
    c.drawPath(clap, _fill(_o));
    final stripes = _line(_w, 2);
    c.drawLine(const Offset(13, 6), const Offset(11, 13), stripes);
    c.drawLine(const Offset(21, 6), const Offset(19, 13), stripes);
    c.drawLine(const Offset(29, 5), const Offset(27, 13), stripes);
    final play = Path()
      ..moveTo(17, 19)
      ..lineTo(17, 28)
      ..lineTo(25, 23.5)
      ..close();
    c.drawPath(play, _fill(_p));
  }

  void _pin(Canvas c) {
    final pin = Path()
      ..moveTo(20, 36)
      ..quadraticBezierTo(8, 22, 8, 16)
      ..arcToPoint(const Offset(32, 16), radius: const Radius.circular(12))
      ..quadraticBezierTo(32, 22, 20, 36)
      ..close();
    c.drawPath(pin, _fill(_o));
    c.drawCircle(const Offset(20, 16), 4.5, _fill(_w));
  }

  @override
  bool shouldRepaint(_NearbyArtPainter old) => old.kind != kind;
}
