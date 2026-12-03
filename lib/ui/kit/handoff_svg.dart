import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:homizi/core/theme/homizi_colors.dart';
import 'package:homizi/ui/kit/handoff_icons.dart';
import 'package:homizi/ui/kit/real_life_icons.dart';

/// Paints an inline SVG from the handoff HTML.
///
/// The path data, viewBox, and shape attributes are the HTML source. The
/// design-tool primary `#D63E12` is drawn as [HomiziColors.accent] (`#F47B0B`).
/// Pass [color] to recolour a mono icon (white glyphs on a gradient tile).
class HandoffSvg extends StatelessWidget {
  const HandoffSvg(
    this.svg, {
    this.size,
    this.width,
    this.height,
    this.color,
    this.label,
    super.key,
  });

  final String svg;
  final double? size;
  final double? width;
  final double? height;

  /// Recolours every painted stroke and fill. Leave null to keep the SVG colours.
  final Color? color;
  final String? label;

  @override
  Widget build(BuildContext context) {
    final box = _viewBox(svg);
    final w = width ?? size ?? box.width;
    final h = height ?? size ?? box.height;
    final painter = _SvgPainter(svg: svg, tint: color);
    final child = CustomPaint(size: Size(w, h), painter: painter);
    if (label == null) {
      return Semantics(
        excludeSemantics: true,
        child: SizedBox(width: w, height: h, child: child),
      );
    }
    return Semantics(
      label: label,
      child: SizedBox(width: w, height: h, child: child),
    );
  }
}

Rect _viewBox(String svg) {
  final match = RegExp('viewBox="([^"]+)"').firstMatch(svg);
  if (match == null) {
    return const Rect.fromLTWH(0, 0, 24, 24);
  }
  final parts = match
      .group(1)!
      .split(RegExp(r'[\s,]+'))
      .where((part) => part.isNotEmpty)
      .map(double.parse)
      .toList();
  if (parts.length != 4) {
    return const Rect.fromLTWH(0, 0, 24, 24);
  }
  return Rect.fromLTWH(parts[0], parts[1], parts[2], parts[3]);
}

class _SvgPainter extends CustomPainter {
  const _SvgPainter({required this.svg, required this.tint});

  final String svg;
  final Color? tint;

  @override
  void paint(Canvas canvas, Size size) {
    final box = _viewBox(svg);
    if (box.width == 0 || box.height == 0) {
      return;
    }
    canvas.save();
    canvas.scale(size.width / box.width, size.height / box.height);
    canvas.translate(-box.left, -box.top);
    final root = _parse(svg);
    final base = const _Style(
      fill: HomiziColors.ink,
      stroke: null,
      strokeWidth: 1,
      fillEnabled: true,
    ).merge(root.attrs, tint);
    for (final child in root.children) {
      _paintElement(canvas, child, base, tint);
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _SvgPainter oldDelegate) {
    return oldDelegate.svg != svg || oldDelegate.tint != tint;
  }
}

class _Style {
  const _Style({
    required this.fill,
    required this.stroke,
    required this.strokeWidth,
    required this.fillEnabled,
    this.lineCap = StrokeCap.butt,
    this.lineJoin = StrokeJoin.miter,
    this.fillOpacity = 1,
    this.strokeOpacity = 1,
  });

  final Color fill;
  final Color? stroke;
  final double strokeWidth;
  final bool fillEnabled;
  final StrokeCap lineCap;
  final StrokeJoin lineJoin;
  final double fillOpacity;
  final double strokeOpacity;

  _Style merge(Map<String, String> attrs, Color? tint) {
    var fill = this.fill;
    var stroke = this.stroke;
    var strokeWidth = this.strokeWidth;
    var fillEnabled = this.fillEnabled;
    var lineCap = this.lineCap;
    var lineJoin = this.lineJoin;
    var fillOpacity = this.fillOpacity;
    var strokeOpacity = this.strokeOpacity;
    final fillAttr = attrs['fill'];
    if (fillAttr != null) {
      if (fillAttr == 'none') {
        fillEnabled = false;
      } else if (fillAttr == 'currentColor') {
        fill = tint ?? HomiziColors.ink;
        fillEnabled = true;
      } else {
        fill = _paintColor(fillAttr, tint);
        fillEnabled = true;
      }
    }
    final strokeAttr = attrs['stroke'];
    if (strokeAttr != null) {
      if (strokeAttr == 'none') {
        stroke = null;
      } else if (strokeAttr == 'currentColor') {
        stroke = tint ?? HomiziColors.ink;
      } else {
        stroke = _paintColor(strokeAttr, tint);
      }
    }
    final width = attrs['stroke-width'];
    if (width != null) {
      strokeWidth = double.tryParse(width) ?? strokeWidth;
    }
    final cap = attrs['stroke-linecap'];
    if (cap == 'round') {
      lineCap = StrokeCap.round;
    } else if (cap == 'square') {
      lineCap = StrokeCap.square;
    } else if (cap == 'butt') {
      lineCap = StrokeCap.butt;
    }
    final join = attrs['stroke-linejoin'];
    if (join == 'round') {
      lineJoin = StrokeJoin.round;
    } else if (join == 'bevel') {
      lineJoin = StrokeJoin.bevel;
    } else if (join == 'miter') {
      lineJoin = StrokeJoin.miter;
    }
    final fillAlpha = attrs['fill-opacity'];
    if (fillAlpha != null) {
      fillOpacity = double.tryParse(fillAlpha) ?? fillOpacity;
    }
    final strokeAlpha = attrs['stroke-opacity'];
    if (strokeAlpha != null) {
      strokeOpacity = double.tryParse(strokeAlpha) ?? strokeOpacity;
    }
    if (tint != null && (fillAttr == null || fillAttr != 'none')) {
      if (fillEnabled && fillAttr != 'none') {
        fill = tint;
      }
    }
    if (tint != null && strokeAttr != null && strokeAttr != 'none') {
      stroke = tint;
    }
    return _Style(
      fill: fill,
      stroke: stroke,
      strokeWidth: strokeWidth,
      fillEnabled: fillEnabled,
      lineCap: lineCap,
      lineJoin: lineJoin,
      fillOpacity: fillOpacity,
      strokeOpacity: strokeOpacity,
    );
  }
}

Color _paintColor(String raw, Color? tint) {
  final value = raw.trim().toLowerCase();
  if (value == '#d63e12') {
    return tint ?? HomiziColors.accent;
  }
  return _hex(value);
}

Color _hex(String value) {
  var hex = value.startsWith('#') ? value.substring(1) : value;
  if (hex.length == 3) {
    hex = '${hex[0]}${hex[0]}${hex[1]}${hex[1]}${hex[2]}${hex[2]}';
  }
  final rgb = int.parse(hex.substring(0, 6), radix: 16);
  return Color(0xFF000000 | rgb);
}

void _paintElement(Canvas canvas, _El el, _Style style, Color? tint) {
  final next = style.merge(el.attrs, tint);
  final transform = el.attrs['transform'];
  if (transform != null) {
    canvas.save();
    _applyTransform(canvas, transform);
  }
  switch (el.name) {
    case 'g':
      for (final child in el.children) {
        _paintElement(canvas, child, next, tint);
      }
    case 'path':
      final data = el.attrs['d'];
      if (data != null && data.trim().isNotEmpty) {
        _drawPath(canvas, parseSvgPath(data), next);
      }
    case 'circle':
      final cx = double.tryParse(el.attrs['cx'] ?? '') ?? 0;
      final cy = double.tryParse(el.attrs['cy'] ?? '') ?? 0;
      final r = double.tryParse(el.attrs['r'] ?? '') ?? 0;
      _drawPath(
        canvas,
        Path()..addOval(Rect.fromCircle(center: Offset(cx, cy), radius: r)),
        next,
      );
    case 'rect':
      final x = double.tryParse(el.attrs['x'] ?? '') ?? 0;
      final y = double.tryParse(el.attrs['y'] ?? '') ?? 0;
      final w = double.tryParse(el.attrs['width'] ?? '') ?? 0;
      final h = double.tryParse(el.attrs['height'] ?? '') ?? 0;
      final rx = double.tryParse(el.attrs['rx'] ?? '') ?? 0;
      final rect = RRect.fromRectAndRadius(
        Rect.fromLTWH(x, y, w, h),
        Radius.circular(rx),
      );
      _drawPath(canvas, Path()..addRRect(rect), next);
    case 'text':
      _drawText(canvas, el, next);
    default:
      for (final child in el.children) {
        _paintElement(canvas, child, next, tint);
      }
  }
  if (transform != null) {
    canvas.restore();
  }
}

void _drawPath(Canvas canvas, Path path, _Style style) {
  if (style.fillEnabled) {
    canvas.drawPath(
      path,
      Paint()
        ..style = PaintingStyle.fill
        ..color = style.fill.withValues(alpha: style.fillOpacity),
    );
  }
  final stroke = style.stroke;
  if (stroke != null && style.strokeWidth > 0) {
    canvas.drawPath(
      path,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = style.strokeWidth
        ..strokeCap = style.lineCap
        ..strokeJoin = style.lineJoin
        ..color = stroke.withValues(alpha: style.strokeOpacity),
    );
  }
}

void _drawText(Canvas canvas, _El el, _Style style) {
  final content = el.text?.trim() ?? '';
  if (content.isEmpty) {
    return;
  }
  final size = double.tryParse(el.attrs['font-size'] ?? '') ?? 12;
  final weight = el.attrs['font-weight'] == '700'
      ? FontWeight.w700
      : FontWeight.w500;
  final painter = TextPainter(
    text: TextSpan(
      text: content,
      style: TextStyle(
        fontFamily: 'Inter',
        fontSize: size,
        fontWeight: weight,
        color: style.fill.withValues(alpha: style.fillOpacity),
      ),
    ),
    textDirection: TextDirection.ltr,
  )..layout();
  final x = double.tryParse(el.attrs['x'] ?? '') ?? 0;
  final y = double.tryParse(el.attrs['y'] ?? '') ?? 0;
  var dx = x;
  if (el.attrs['text-anchor'] == 'middle') {
    dx -= painter.width / 2;
  } else if (el.attrs['text-anchor'] == 'end') {
    dx -= painter.width;
  }
  painter.paint(canvas, Offset(dx, y - size));
}

void _applyTransform(Canvas canvas, String raw) {
  final rotate = RegExp(
    r'rotate\(\s*([-\d.]+)(?:\s+([-\d.]+)\s+([-\d.]+))?\s*\)',
  ).firstMatch(raw);
  if (rotate == null) {
    return;
  }
  final degrees = double.parse(rotate.group(1)!);
  final cx = double.tryParse(rotate.group(2) ?? '') ?? 0;
  final cy = double.tryParse(rotate.group(3) ?? '') ?? 0;
  canvas.translate(cx, cy);
  canvas.rotate(degrees * math.pi / 180);
  canvas.translate(-cx, -cy);
}

class _El {
  _El(this.name, this.attrs, this.children, this.text);

  final String name;
  final Map<String, String> attrs;
  final List<_El> children;
  final String? text;
}

_El _parse(String svg) {
  final root = _El('svg', _attrs(svg), <_El>[], null);
  final stack = <_El>[root];
  final pattern = RegExp(r'<(/?)([a-zA-Z]+)([^>]*?)(/?)>|([^<]+)');
  for (final match in pattern.allMatches(svg)) {
    final text = match.group(5);
    if (text != null) {
      final trimmed = text.trim();
      if (trimmed.isNotEmpty && stack.length > 1) {
        final parent = stack.last;
        stack[stack.length - 1] = _El(
          parent.name,
          parent.attrs,
          parent.children,
          trimmed,
        );
      }
      continue;
    }
    final closing = match.group(1) == '/';
    final name = match.group(2)!;
    if (name == 'svg') {
      continue;
    }
    if (closing) {
      if (stack.length > 1) {
        final done = stack.removeLast();
        stack.last.children.add(done);
      }
      continue;
    }
    final el = _El(name, _attrMap(match.group(3) ?? ''), <_El>[], null);
    if (match.group(4) == '/') {
      stack.last.children.add(el);
    } else {
      stack.add(el);
    }
  }
  return root;
}

Map<String, String> _attrs(String svg) {
  final open = RegExp(r'<svg\b([^>]*)>').firstMatch(svg);
  return _attrMap(open?.group(1) ?? '');
}

Map<String, String> _attrMap(String raw) {
  final attrs = <String, String>{};
  for (final match in RegExp(r'([\w:-]+)="([^"]*)"').allMatches(raw)) {
    attrs[match.group(1)!] = match.group(2)!;
  }
  return attrs;
}

/// Parses an SVG path `d` attribute into a Flutter [Path].
Path parseSvgPath(String data) {
  final tokens = _tokenize(data);
  final path = Path();
  var index = 0;
  var command = '';
  var current = Offset.zero;
  var subpath = Offset.zero;
  Offset? cubic;
  Offset? quad;

  double read() {
    final token = tokens[index];
    if (token is! double) {
      throw FormatException('Expected number in SVG path at $index');
    }
    index += 1;
    return token;
  }

  bool numberAhead() {
    return index < tokens.length && tokens[index] is double;
  }

  while (index < tokens.length) {
    final token = tokens[index];
    if (token is String) {
      command = token;
      index += 1;
    }
    switch (command) {
      case 'M':
      case 'm':
        final relative = command == 'm';
        final x = read();
        final y = read();
        current = relative ? current + Offset(x, y) : Offset(x, y);
        subpath = current;
        path.moveTo(current.dx, current.dy);
        command = relative ? 'l' : 'L';
        cubic = null;
        quad = null;
      case 'L':
      case 'l':
        final relative = command == 'l';
        final x = read();
        final y = read();
        current = relative ? current + Offset(x, y) : Offset(x, y);
        path.lineTo(current.dx, current.dy);
        cubic = null;
        quad = null;
      case 'H':
      case 'h':
        final x = read();
        current = command == 'h'
            ? Offset(current.dx + x, current.dy)
            : Offset(x, current.dy);
        path.lineTo(current.dx, current.dy);
        cubic = null;
        quad = null;
      case 'V':
      case 'v':
        final y = read();
        current = command == 'v'
            ? Offset(current.dx, current.dy + y)
            : Offset(current.dx, y);
        path.lineTo(current.dx, current.dy);
        cubic = null;
        quad = null;
      case 'C':
      case 'c':
        final relative = command == 'c';
        final c1 = _offset(read(), read(), current, relative);
        final c2 = _offset(read(), read(), current, relative);
        final end = _offset(read(), read(), current, relative);
        path.cubicTo(c1.dx, c1.dy, c2.dx, c2.dy, end.dx, end.dy);
        current = end;
        cubic = c2;
        quad = null;
      case 'S':
      case 's':
        final relative = command == 's';
        final reflected = cubic == null
            ? current
            : Offset(2 * current.dx - cubic.dx, 2 * current.dy - cubic.dy);
        final c2 = _offset(read(), read(), current, relative);
        final end = _offset(read(), read(), current, relative);
        path.cubicTo(reflected.dx, reflected.dy, c2.dx, c2.dy, end.dx, end.dy);
        current = end;
        cubic = c2;
        quad = null;
      case 'Q':
      case 'q':
        final relative = command == 'q';
        final control = _offset(read(), read(), current, relative);
        final end = _offset(read(), read(), current, relative);
        path.quadraticBezierTo(control.dx, control.dy, end.dx, end.dy);
        current = end;
        quad = control;
        cubic = null;
      case 'T':
      case 't':
        final relative = command == 't';
        final reflected = quad == null
            ? current
            : Offset(2 * current.dx - quad.dx, 2 * current.dy - quad.dy);
        final end = _offset(read(), read(), current, relative);
        path.quadraticBezierTo(reflected.dx, reflected.dy, end.dx, end.dy);
        current = end;
        quad = reflected;
        cubic = null;
      case 'A':
      case 'a':
        final relative = command == 'a';
        final rx = read().abs();
        final ry = read().abs();
        final rotation = read();
        final large = read() != 0;
        final sweep = read() != 0;
        final end = _offset(read(), read(), current, relative);
        if (rx == 0 || ry == 0 || end == current) {
          path.lineTo(end.dx, end.dy);
        } else {
          path.arcToPoint(
            end,
            radius: Radius.elliptical(rx, ry),
            rotation: rotation * math.pi / 180,
            largeArc: large,
            clockwise: sweep,
          );
        }
        current = end;
        cubic = null;
        quad = null;
      case 'Z':
      case 'z':
        path.close();
        current = subpath;
        cubic = null;
        quad = null;
      default:
        if (command.isEmpty) {
          break;
        }
        throw FormatException('Unknown SVG command $command');
    }
    if (!numberAhead() && command != 'Z' && command != 'z') {
      // Next token is a new command, or the path ended.
    }
  }
  return path;
}

Offset _offset(double x, double y, Offset current, bool relative) {
  final point = Offset(x, y);
  return relative ? current + point : point;
}

List<Object> _tokenize(String data) {
  final tokens = <Object>[];
  var index = 0;
  while (index < data.length) {
    final char = data[index];
    if ('MmLlHhVvCcSsQqTtAaZz'.contains(char)) {
      tokens.add(char);
      index += 1;
      continue;
    }
    if (char == ',' ||
        char == ' ' ||
        char == '\n' ||
        char == '\r' ||
        char == '\t') {
      index += 1;
      continue;
    }
    final start = index;
    if (char == '+' || char == '-') {
      index += 1;
    }
    var dot = false;
    var exponent = false;
    while (index < data.length) {
      final next = data[index];
      final code = next.codeUnitAt(0);
      if (code >= 48 && code <= 57) {
        index += 1;
        continue;
      }
      if (next == '.' && !dot && !exponent) {
        dot = true;
        index += 1;
        continue;
      }
      if ((next == 'e' || next == 'E') && !exponent) {
        exponent = true;
        index += 1;
        if (index < data.length && (data[index] == '+' || data[index] == '-')) {
          index += 1;
        }
        continue;
      }
      break;
    }
    if (index == start) {
      index += 1;
      continue;
    }
    tokens.add(double.parse(data.substring(start, index)));
  }
  return tokens;
}

/// The handoff glyph for a Material icon, tinted when [color] is set.
/// Icons with no twin in the HTML stay on the Material glyph.
Widget handoffGlyph(IconData icon, {double size = 20, Color? color}) {
  final svg = _glyphSvg(icon);
  if (svg == null) {
    return Icon(icon, size: size, color: color ?? HomiziColors.ink);
  }
  return HandoffSvg(svg, size: size, color: color);
}

/// Bottom-nav glyph. Selected tabs use the filled HTML mark, with the
/// design primary drawn as [HomiziColors.accent].
Widget handoffNavIcon(IconData icon, {required bool selected}) {
  final svg = selected ? _navOn(icon) : _navOff(icon);
  if (svg != null) {
    return HandoffSvg(svg, size: 24);
  }
  return handoffGlyph(
    icon,
    size: 24,
    color: selected ? HomiziColors.accent : HomiziColors.muted,
  );
}

String? _navOn(IconData icon) {
  if (icon == Icons.home || icon == Icons.home_outlined) {
    return HandoffIcons.mark17;
  }
  if (icon == Icons.search) {
    return HandoffIcons.search;
  }
  if (icon == Icons.groups || icon == Icons.groups_outlined) {
    return HandoffIcons.mark16;
  }
  if (icon == Icons.chat_bubble || icon == Icons.chat_bubble_outline) {
    return HandoffIcons.mark19;
  }
  if (icon == Icons.person || icon == Icons.person_outline) {
    return HandoffIcons.mark25;
  }
  if (icon == Icons.favorite || icon == Icons.favorite_border) {
    return HandoffIcons.heart;
  }
  return null;
}

String? _navOff(IconData icon) {
  if (icon == Icons.home || icon == Icons.home_outlined) {
    return HandoffIcons.homeDoor;
  }
  if (icon == Icons.search) {
    return HandoffIcons.mark15;
  }
  if (icon == Icons.groups || icon == Icons.groups_outlined) {
    return HandoffIcons.overlap;
  }
  if (icon == Icons.chat_bubble || icon == Icons.chat_bubble_outline) {
    return HandoffIcons.mark11;
  }
  if (icon == Icons.person || icon == Icons.person_outline) {
    return HandoffIcons.person;
  }
  if (icon == Icons.favorite || icon == Icons.favorite_border) {
    return HandoffIcons.heart;
  }
  return _glyphSvg(icon);
}

String? _glyphSvg(IconData icon) {
  if (icon == Icons.home_outlined ||
      icon == Icons.home ||
      icon == RealLifeIcons.house) {
    return HandoffIcons.home;
  }
  if (icon == Icons.search) {
    return HandoffIcons.mark15;
  }
  if (icon == Icons.groups_outlined ||
      icon == Icons.groups ||
      icon == Icons.group_outlined ||
      icon == RealLifeIcons.sharedRoom ||
      icon == RealLifeIcons.guests) {
    return HandoffIcons.people;
  }
  if (icon == Icons.chat_bubble_outline ||
      icon == Icons.chat_bubble ||
      icon == Icons.forum_outlined ||
      icon == RealLifeIcons.chat) {
    return HandoffIcons.chat;
  }
  if (icon == Icons.person_outline ||
      icon == Icons.person ||
      icon == RealLifeIcons.person) {
    return HandoffIcons.person;
  }
  if (icon == Icons.favorite_border ||
      icon == Icons.favorite ||
      icon == Icons.favorite_outline ||
      icon == RealLifeIcons.couple ||
      icon == RealLifeIcons.lifestyle) {
    return HandoffIcons.heart;
  }
  if (icon == Icons.notifications_none ||
      icon == Icons.notifications_outlined ||
      icon == Icons.notifications) {
    return HandoffIcons.bell;
  }
  if (icon == Icons.place_outlined ||
      icon == Icons.location_on_outlined ||
      icon == Icons.location_city_outlined ||
      icon == RealLifeIcons.pin ||
      icon == RealLifeIcons.locality) {
    return HandoffIcons.pin;
  }
  if (icon == Icons.calendar_month_outlined ||
      icon == Icons.event ||
      icon == Icons.today ||
      icon == Icons.date_range ||
      icon == Icons.edit_calendar_outlined ||
      icon == RealLifeIcons.calendar) {
    return HandoffIcons.calendar;
  }
  if (icon == Icons.schedule ||
      icon == Icons.access_time ||
      icon == RealLifeIcons.flexible) {
    return HandoffIcons.clock;
  }
  if (icon == Icons.shield_outlined ||
      icon == Icons.verified_outlined ||
      icon == Icons.verified ||
      icon == Icons.verified_user_outlined ||
      icon == Icons.security ||
      icon == RealLifeIcons.shield ||
      icon == RealLifeIcons.security) {
    return HandoffIcons.shield;
  }
  if (icon == Icons.description_outlined ||
      icon == Icons.article_outlined ||
      icon == RealLifeIcons.document) {
    return HandoffIcons.doc;
  }
  if (icon == Icons.receipt_long_outlined ||
      icon == Icons.currency_rupee ||
      icon == Icons.payments_outlined ||
      icon == Icons.account_balance_wallet_outlined ||
      icon == RealLifeIcons.wallet) {
    return HandoffIcons.rupee;
  }
  if (icon == Icons.credit_card || icon == Icons.credit_card_outlined) {
    return HandoffIcons.card;
  }
  if (icon == Icons.bed_outlined ||
      icon == Icons.king_bed ||
      icon == RealLifeIcons.privateRoom ||
      icon == RealLifeIcons.masterRoom) {
    return HandoffIcons.door;
  }
  if (icon == Icons.apartment ||
      icon == Icons.business ||
      icon == RealLifeIcons.office) {
    return HandoffIcons.mark9;
  }
  if (icon == Icons.mail_outline || icon == RealLifeIcons.mail) {
    return HandoffIcons.mail;
  }
  if (icon == Icons.smartphone_outlined ||
      icon == Icons.phone_outlined ||
      icon == RealLifeIcons.phone) {
    return HandoffIcons.phone;
  }
  if (icon == Icons.wifi || icon == RealLifeIcons.wifi) {
    return HandoffIcons.mark21;
  }
  if (icon == Icons.ac_unit || icon == RealLifeIcons.ac) {
    return HandoffIcons.ac;
  }
  if (icon == Icons.kitchen || icon == RealLifeIcons.fridge) {
    return HandoffIcons.fridge;
  }
  if (icon == Icons.smoke_free || icon == RealLifeIcons.noSmoking) {
    return HandoffIcons.noSmoking;
  }
  if (icon == Icons.smoking_rooms ||
      icon == Icons.vaping_rooms ||
      icon == RealLifeIcons.smoking ||
      icon == RealLifeIcons.occasionalSmoke) {
    return HandoffIcons.smoke;
  }
  if (icon == Icons.egg_alt || icon == RealLifeIcons.egg) {
    return HandoffIcons.egg;
  }
  if (icon == Icons.restaurant_outlined ||
      icon == Icons.restaurant_menu ||
      icon == RealLifeIcons.nonVeg ||
      icon == RealLifeIcons.cook) {
    return HandoffIcons.chicken;
  }
  if (icon == Icons.eco_outlined || icon == RealLifeIcons.veg) {
    return HandoffIcons.vegan;
  }
  if (icon == Icons.directions_car_outlined || icon == RealLifeIcons.car) {
    return HandoffIcons.car;
  }
  if (icon == Icons.family_restroom || icon == RealLifeIcons.family) {
    return HandoffIcons.family;
  }
  if (icon == Icons.translate ||
      icon == Icons.language ||
      icon == RealLifeIcons.language) {
    return HandoffIcons.language;
  }
  if (icon == Icons.chevron_right || icon == Icons.arrow_forward_ios) {
    return HandoffIcons.mark3;
  }
  if (icon == Icons.arrow_back || icon == Icons.arrow_back_ios_new) {
    return HandoffIcons.chevronBack;
  }
  if (icon == Icons.check || icon == Icons.check_circle_outline) {
    return HandoffIcons.check;
  }
  if (icon == Icons.check_circle) {
    return HandoffIcons.mark36;
  }
  if (icon == Icons.night_shelter_outlined || icon == RealLifeIcons.pg) {
    return HandoffIcons.pg;
  }
  if (icon == Icons.bathtub_outlined || icon == RealLifeIcons.bathroom) {
    return HandoffIcons.bath;
  }
  if (icon == Icons.delete_outline || icon == Icons.delete) {
    return HandoffIcons.trash;
  }
  if (icon == Icons.add) {
    return HandoffIcons.plus;
  }
  if (icon == Icons.visibility_outlined) {
    return HandoffIcons.mark8;
  }
  if (icon == Icons.school_outlined || icon == RealLifeIcons.school) {
    return HandoffIcons.mark18;
  }
  if (icon == Icons.vpn_key_outlined || icon == Icons.key_outlined) {
    return HandoffIcons.key;
  }
  if (icon == Icons.local_hospital_outlined || icon == RealLifeIcons.hospital) {
    return HandoffIcons.home;
  }
  return null;
}
