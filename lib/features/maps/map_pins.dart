import 'package:flutter/material.dart';
import 'package:homizi/core/format/inr.dart';
import 'package:homizi/core/theme/homizi_colors.dart';

/// A price tag on the map, as the canvas draws its map tags (`.lm-tag`):
/// a white rounded tag with a soft shadow and the rent in bold orange. A
/// cluster is a solid orange tag with the number of homes in white.
class PricePin extends StatelessWidget {
  const PricePin({required this.rentInr, this.onTap, this.count, super.key});

  final int rentInr;
  final VoidCallback? onTap;
  final int? count;

  @override
  Widget build(BuildContext context) {
    final clustered = count != null && count! > 1;
    final label = clustered ? '$count' : formatInr(rentInr);
    return Semantics(
      button: onTap != null,
      child: GestureDetector(
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
          decoration: BoxDecoration(
            color: clustered ? HomiziColors.accent : HomiziColors.white,
            borderRadius: BorderRadius.circular(12),
            boxShadow: const [
              BoxShadow(
                color: Color(0x24172033),
                blurRadius: 18,
                offset: Offset(0, 8),
              ),
            ],
          ),
          child: Text(
            label,
            style: TextStyle(
              fontFamily: 'Inter',
              fontSize: 12,
              fontWeight: FontWeight.w800,
              color: clustered ? HomiziColors.white : HomiziColors.accent,
            ),
          ),
        ),
      ),
    );
  }
}

class MapAttribution extends StatelessWidget {
  const MapAttribution({super.key});

  @override
  Widget build(BuildContext context) {
    return Align(
      alignment: Alignment.bottomLeft,
      child: Container(
        margin: const EdgeInsets.all(8),
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
        decoration: BoxDecoration(
          color: HomiziColors.whiteVeil,
          borderRadius: BorderRadius.circular(8),
        ),
        child: const Text(
          '© OpenStreetMap contributors',
          key: Key('osm-attribution'),
          style: TextStyle(
            fontFamily: 'Inter',
            fontSize: 11,
            fontWeight: FontWeight.w500,
            color: HomiziColors.ink,
          ),
        ),
      ),
    );
  }
}
