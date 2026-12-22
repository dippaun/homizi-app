import 'package:flutter/material.dart';
import 'package:homizi/core/l10n/translate.dart';
import 'package:homizi/features/roommates/domain/roommate_traits.dart';
import 'package:homizi/ui/design/hz.dart';

/// The warm peach glow behind the match and Maybe moments (`.mbg`).
class HzMomentBackground extends StatelessWidget {
  const HzMomentBackground({super.key});

  @override
  Widget build(BuildContext context) {
    return const DecoratedBox(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xFFFFF8F3), Colors.white],
          stops: [0, 0.75],
        ),
      ),
      child: DecoratedBox(
        decoration: BoxDecoration(
          gradient: RadialGradient(
            center: Alignment(0, -0.35),
            radius: 0.9,
            colors: [Color(0xFFFFE3D3), Color(0x00FFE3D3)],
            stops: [0, 0.7],
          ),
        ),
        child: SizedBox.expand(),
      ),
    );
  }
}

/// The small orange capitals above a moment title (`.mk`).
class HzKicker extends StatelessWidget {
  const HzKicker(this.text, {super.key});

  final String text;

  @override
  Widget build(BuildContext context) {
    return Text(
      homiziText(context, text).toUpperCase(),
      textAlign: TextAlign.center,
      style: const TextStyle(
        fontSize: 11,
        fontWeight: FontWeight.w700,
        letterSpacing: 1.5,
        color: Color(0xFFB3330F),
      ),
    );
  }
}

/// A display title with one italic orange part: "Vibe *matched!*".
class HzMomentTitle extends StatelessWidget {
  const HzMomentTitle({
    required this.plain,
    required this.italic,
    this.size = 40,
    super.key,
  });

  final String plain;
  final String italic;
  final double size;

  @override
  Widget build(BuildContext context) {
    return Text.rich(
      TextSpan(
        children: [
          TextSpan(text: '${homiziText(context, plain)} '),
          TextSpan(
            text: homiziText(context, italic),
            style: Hz.serif.copyWith(fontSize: size * 1.08),
          ),
        ],
      ),
      textAlign: TextAlign.center,
      style: Hz.display.copyWith(fontSize: size, height: 1.1),
    );
  }
}

/// The white outlined 54px button under the main one (`.btn.sec`).
class HzSecondaryButton extends StatelessWidget {
  const HzSecondaryButton({
    required this.label,
    required this.onPressed,
    this.buttonKey,
    super.key,
  });

  final String label;
  final VoidCallback onPressed;
  final Key? buttonKey;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      child: GestureDetector(
        key: buttonKey,
        onTap: onPressed,
        child: Container(
          height: 54,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: const Color(0xFFE2D6CC), width: 1.5),
          ),
          child: Text(
            homiziText(context, label),
            style: const TextStyle(
              fontFamily: 'PlusJakartaSans',
              fontSize: 17,
              fontWeight: FontWeight.w700,
              color: Hz.ink,
            ),
          ),
        ),
      ),
    );
  }
}

/// A white pill with a HOMIZI picture and a word (`.why-r span`).
class HzArtPill extends StatelessWidget {
  const HzArtPill({required this.label, required this.art, super.key});

  final String label;
  final String art;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 36,
      padding: const EdgeInsets.fromLTRB(6, 0, 12, 0),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(99),
        border: Border.all(color: const Color(0xFFF1E3D8)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          HzArt(art, size: 26),
          const SizedBox(width: 6),
          Text(
            homiziText(context, label),
            style: const TextStyle(
              fontSize: 12.5,
              fontWeight: FontWeight.w600,
              color: Hz.ink,
            ),
          ),
        ],
      ),
    );
  }
}

/// Lifestyle words with their HOMIZI pictures, from saved answers only.
List<(String, String)> hzTraitPills(RoommateTraits traits) {
  final food = switch (traits.food) {
    'veg' => ('Veg', 'food_veg'),
    'eggetarian' => ('Eggetarian', 'food_egg'),
    'non_veg' => ('Non-veg', 'food_non_veg'),
    _ => null,
  };
  final smoke = switch (traits.smoking) {
    'never' => ('Non-smoker', 'smoke_no'),
    'sometimes' => ('Smokes sometimes', 'smoke_occasional'),
    'regularly' => ('Smokes', 'smoke_yes'),
    _ => null,
  };
  final sleep = switch (traits.sleep) {
    'early' => ('Early riser', 'sleep_early'),
    'night' => ('Night owl', 'sleep_night'),
    'flexible' => ('Flexible sleep', 'sleep_flexible'),
    _ => null,
  };
  final work = switch (traits.wfh) {
    'office' => ('Office work', 'work_office'),
    'hybrid' => ('Hybrid work', 'work_hybrid'),
    'home' => ('Works from home', 'work_home'),
    _ => null,
  };
  return [?food, ?smoke, ?sleep, ?work];
}

/// The HOMIZI picture for a match factor's label.
String hzFactorArt(String label) {
  final l = label.toLowerCase();
  if (l.contains('budget') || l.contains('rent') || l.contains('price')) {
    return 'fee_fixed';
  }
  if (l.contains('deposit')) {
    return 'fee_one_month';
  }
  if (l.contains('commute') || l.contains('work') || l.contains('office')) {
    return 'work_office';
  }
  if (l.contains('food') || l.contains('kitchen') || l.contains('diet')) {
    return 'food_veg';
  }
  if (l.contains('smok')) {
    return 'smoke_no';
  }
  if (l.contains('drink')) {
    return 'drink_no';
  }
  if (l.contains('pet')) {
    return 'pets_ok';
  }
  if (l.contains('furnish')) {
    return 'furnished';
  }
  if (l.contains('size') || l.contains('bhk') || l.contains('room')) {
    return 'bhk_2';
  }
  if (l.contains('area') || l.contains('locat') || l.contains('city')) {
    return 'step_areas';
  }
  if (l.contains('sleep')) {
    return 'sleep_early';
  }
  if (l.contains('parking')) {
    return 'park_both';
  }
  if (l.contains('bath')) {
    return 'bath_attached';
  }
  if (l.contains('gender') ||
      l.contains('tenant') ||
      l.contains('who') ||
      l.contains('household')) {
    return 'live_any';
  }
  if (l.contains('amenit') || l.contains('wifi')) {
    return 'am_wifi';
  }
  if (l.contains('verif')) {
    return 'scene_verified';
  }
  if (l.contains('move') || l.contains('available') || l.contains('rule')) {
    return 'step_rules';
  }
  return 'home_flat';
}
