import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:homizi/core/theme/homizi_colors.dart';
import 'package:homizi/core/widgets/listing_widgets.dart';
import 'package:homizi/features/homi_house/homi_house_models.dart';
import 'package:homizi/features/homi_house/homi_house_webgl.dart';
import 'package:homizi/features/homi_house/homi_house_webgl_view.dart';

/// The flat, with a pin on every bed. On the web this is a cutaway 3D
/// house (orbit, walk through, overhead). Lists stay on the tilted plan,
/// and so does any browser without WebGL.
class HomiHousePlan extends StatelessWidget {
  const HomiHousePlan({
    required this.house,
    this.onBed,
    this.onAddBed,
    this.editing = false,
    this.compact = false,
    this.highlightUserId,
    super.key,
  });

  final HomiHouse house;

  /// Tap on a bed's pin.
  final ValueChanged<HomiBed>? onBed;

  /// Tap on a room's "+ Bed" button (shown while [editing]).
  final ValueChanged<HomiRoom>? onAddBed;
  final bool editing;

  /// A small preview for lists: no labels under the pins, and no 3D view.
  final bool compact;

  /// The viewer's own pin gets an orange ring.
  final String? highlightUserId;

  @override
  Widget build(BuildContext context) {
    final flat = HomiHouseFlatPlan(
      house: house,
      onBed: onBed,
      onAddBed: onAddBed,
      editing: editing,
      compact: compact,
      highlightUserId: highlightUserId,
    );
    if (compact || !kIsWeb || !homiHouseWebglHost) {
      return flat;
    }
    return HomiHouseWebglView(
      house: house,
      onBed: onBed,
      onAddBed: onAddBed,
      editing: editing,
      highlightUserId: highlightUserId,
      fallback: flat,
    );
  }
}

/// The flat seen from above at a slight tilt. Rooms, beds and people come
/// from the house. A taken bed's pin is the person's face; an open bed says
/// "Open". This is also the WebGL fallback.
class HomiHouseFlatPlan extends StatelessWidget {
  const HomiHouseFlatPlan({
    required this.house,
    this.onBed,
    this.onAddBed,
    this.editing = false,
    this.compact = false,
    this.highlightUserId,
    super.key,
  });

  final HomiHouse house;
  final ValueChanged<HomiBed>? onBed;
  final ValueChanged<HomiRoom>? onAddBed;
  final bool editing;
  final bool compact;
  final String? highlightUserId;

  static const _tilt = 0.62;

  @override
  Widget build(BuildContext context) {
    return AspectRatio(
      aspectRatio: compact ? 1.45 : 1.3,
      child: LayoutBuilder(
        builder: (context, box) {
          final side = math.min(box.maxWidth, box.maxHeight / 0.78);
          final planW = side * 0.9;
          final planH = planW * 0.78;
          return Center(
            child: Transform(
              alignment: Alignment.center,
              transform: Matrix4.identity()
                ..setEntry(3, 2, 0.0012)
                ..rotateX(_tilt),
              child: SizedBox(
                width: planW,
                height: planH,
                child: Stack(
                  clipBehavior: Clip.none,
                  children: [
                    // Floor slab and its edge, so the flat reads as a block.
                    Positioned.fill(
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          color: const Color(0xFFEDE7DF),
                          borderRadius: BorderRadius.circular(6),
                          boxShadow: const [
                            BoxShadow(
                              color: Color(0x33172033),
                              offset: Offset(0, 14),
                              blurRadius: 18,
                            ),
                            BoxShadow(
                              color: Color(0xFFD9CFC3),
                              offset: Offset(0, 7),
                            ),
                          ],
                        ),
                      ),
                    ),
                    for (final room in house.rooms)
                      _room(context, room, planW, planH),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _room(BuildContext context, HomiRoom room, double pw, double ph) {
    final left = pw * room.x / 100;
    final top = ph * room.y / 100;
    final w = pw * room.w / 100;
    final h = ph * room.h / 100;
    return Positioned(
      left: left,
      top: top,
      width: w,
      height: h,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Positioned.fill(
            child: Container(
              margin: const EdgeInsets.all(1.5),
              decoration: BoxDecoration(
                color: _floor(room.kind),
                border: Border.all(color: const Color(0xFF8A7F73), width: 2.4),
                borderRadius: BorderRadius.circular(3),
              ),
              child: CustomPaint(painter: _FloorPainter(room.kind)),
            ),
          ),
          Positioned(
            left: 6,
            bottom: 4,
            right: 4,
            child: Text(
              room.label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: compact ? 7 : 9.5,
                fontWeight: FontWeight.w700,
                color: const Color(0xFF6B6157),
              ),
            ),
          ),
          if (room.kind == 'kitchen') _fixture(Icons.kitchen_outlined, w, h),
          if (room.kind == 'bathroom') _fixture(Icons.shower_outlined, w, h),
          if (room.kind == 'hall' && room.beds.isEmpty)
            _fixture(Icons.weekend_outlined, w, h),
          for (var i = 0; i < room.beds.length; i++)
            ..._bed(context, room, room.beds[i], i, w, h),
          if (editing && room.takesBeds && room.beds.length < 6)
            Positioned(
              right: 4,
              top: 4,
              child: _AddBedChip(
                key: Key('homi-add-bed-${room.position}'),
                onTap: onAddBed == null ? null : () => onAddBed!(room),
              ),
            ),
        ],
      ),
    );
  }

  Widget _fixture(IconData icon, double w, double h) => Positioned(
    left: w * 0.5 - 10,
    top: h * 0.32,
    child: Icon(icon, size: compact ? 14 : 20, color: const Color(0xFF9C9086)),
  );

  List<Widget> _bed(
    BuildContext context,
    HomiRoom room,
    HomiBed bed,
    int index,
    double w,
    double h,
  ) {
    final n = room.beds.length;
    final slot = w / n;
    final bedW = math.min(slot * 0.62, w * 0.4);
    final bedH = math.min(h * 0.42, bedW * 1.45);
    final cx = slot * (index + 0.5);
    final top = h * 0.14;
    final pin = compact ? 22.0 : 34.0;
    return [
      Positioned(
        left: cx - bedW / 2,
        top: top,
        width: bedW,
        height: bedH,
        child: _BedShape(taken: !bed.open),
      ),
      // The pin stands up off the plan (it is turned back by the tilt).
      Positioned(
        left: cx - pin / 2 - 6,
        top: top + bedH * 0.35 - pin * 1.7,
        width: pin + 12,
        child: Transform(
          alignment: Alignment.bottomCenter,
          transform: Matrix4.identity()..rotateX(-_tilt),
          child: _Pin(
            key: Key('homi-pin-${bed.id}'),
            bed: bed,
            invite: bed.open ? house.inviteFor(bed.id) : null,
            size: pin,
            compact: compact,
            mine:
                highlightUserId != null &&
                bed.occupant?.userId == highlightUserId,
            onTap: onBed == null ? null : () => onBed!(bed),
          ),
        ),
      ),
    ];
  }

  static Color _floor(String kind) => switch (kind) {
    'bedroom' => const Color(0xFFF6EFE6),
    'hall' => const Color(0xFFF3ECE3),
    'kitchen' => const Color(0xFFEFF1F1),
    'bathroom' => const Color(0xFFEAF1F4),
    _ => const Color(0xFFF4F1EC),
  };
}

class _FloorPainter extends CustomPainter {
  _FloorPainter(this.kind);

  final String kind;

  @override
  void paint(Canvas canvas, Size size) {
    final line = Paint()
      ..color = const Color(0x14172033)
      ..strokeWidth = 0.8;
    if (kind == 'kitchen' || kind == 'bathroom') {
      // Tiles.
      const step = 10.0;
      for (var x = step; x < size.width; x += step) {
        canvas.drawLine(Offset(x, 0), Offset(x, size.height), line);
      }
      for (var y = step; y < size.height; y += step) {
        canvas.drawLine(Offset(0, y), Offset(size.width, y), line);
      }
    } else {
      // Wooden planks.
      const step = 7.0;
      for (var y = step; y < size.height; y += step) {
        canvas.drawLine(Offset(0, y), Offset(size.width, y), line);
      }
    }
  }

  @override
  bool shouldRepaint(_FloorPainter oldDelegate) => oldDelegate.kind != kind;
}

class _BedShape extends StatelessWidget {
  const _BedShape({required this.taken});

  final bool taken;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        color: const Color(0xFFB98B5E),
        borderRadius: BorderRadius.circular(3),
        boxShadow: const [
          BoxShadow(
            color: Color(0x40172033),
            offset: Offset(0, 3),
            blurRadius: 3,
          ),
        ],
      ),
      child: Padding(
        padding: const EdgeInsets.all(2),
        child: Column(
          children: [
            // Pillow.
            Expanded(
              flex: 2,
              child: Container(
                margin: const EdgeInsets.symmetric(horizontal: 2, vertical: 1),
                decoration: BoxDecoration(
                  color: HomiziColors.white,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
            // Blanket.
            Expanded(
              flex: 5,
              child: Container(
                decoration: BoxDecoration(
                  color: taken
                      ? const Color(0xFF8E98A8)
                      : const Color(0xFFE3E6EA),
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Pin extends StatelessWidget {
  const _Pin({
    required this.bed,
    this.invite,
    required this.size,
    required this.compact,
    required this.mine,
    this.onTap,
    super.key,
  });

  final HomiBed bed;

  /// Someone asked to take this open bed (members see it).
  final HomiInvite? invite;
  final double size;
  final bool compact;
  final bool mine;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final who = bed.occupant;
    final ring = mine
        ? HomiziColors.primary
        : who == null
        ? HomiziColors.primary
        : HomiziColors.white;
    final head = Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: who == null ? HomiziColors.white : HomiziColors.accentWash,
        border: Border.all(color: ring, width: compact ? 1.6 : 2.4),
        boxShadow: const [
          BoxShadow(
            color: Color(0x40172033),
            blurRadius: 6,
            offset: Offset(0, 3),
          ),
        ],
      ),
      child: who == null && invite != null
          ? Opacity(
              opacity: 0.6,
              child: Padding(
                padding: const EdgeInsets.all(1),
                child: PersonPhoto(
                  name: invite!.name,
                  photoRef: invite!.avatarPath,
                  diameter: size - 2,
                ),
              ),
            )
          : who == null
          ? Icon(Icons.add, size: size * 0.55, color: HomiziColors.primary)
          : Padding(
              padding: const EdgeInsets.all(1),
              child: PersonPhoto(
                name: who.name,
                photoRef: who.avatarPath,
                diameter: size - 2,
              ),
            ),
    );
    final pin = Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        head,
        CustomPaint(
          size: Size(size * 0.36, size * 0.3),
          painter: _PinTip(ring),
        ),
        if (!compact)
          Container(
            margin: const EdgeInsets.only(top: 1),
            padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
            decoration: BoxDecoration(
              color: who == null ? HomiziColors.primary : HomiziColors.ink,
              borderRadius: BorderRadius.circular(6),
            ),
            child: Text(
              who == null
                  ? (invite != null ? 'Invited' : 'Open')
                  : (mine ? 'You' : who.firstName),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                fontSize: 8.5,
                fontWeight: FontWeight.w800,
                color: HomiziColors.white,
              ),
            ),
          ),
      ],
    );
    return Semantics(
      button: onTap != null,
      label: who == null
          ? (invite != null ? '${invite!.name} invited, bed' : 'Open bed')
          : '${who.name}, bed',
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: pin,
      ),
    );
  }
}

class _PinTip extends CustomPainter {
  _PinTip(this.color);

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final path = Path()
      ..moveTo(0, 0)
      ..lineTo(size.width, 0)
      ..lineTo(size.width / 2, size.height)
      ..close();
    canvas.drawPath(path, Paint()..color = color);
  }

  @override
  bool shouldRepaint(_PinTip oldDelegate) => oldDelegate.color != color;
}

class _AddBedChip extends StatelessWidget {
  const _AddBedChip({this.onTap, super.key});

  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: HomiziColors.primary,
      borderRadius: BorderRadius.circular(10),
      child: InkWell(
        borderRadius: BorderRadius.circular(10),
        onTap: onTap,
        child: const Padding(
          padding: EdgeInsets.symmetric(horizontal: 6, vertical: 3),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.add, size: 11, color: HomiziColors.white),
              Text(
                'Bed',
                style: TextStyle(
                  fontSize: 9,
                  fontWeight: FontWeight.w800,
                  color: HomiziColors.white,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
