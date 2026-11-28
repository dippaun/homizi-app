import 'package:flutter/material.dart';
import 'package:homizi/core/backend/registration_codec.dart';
import 'package:homizi/core/l10n/translate.dart';
import 'package:homizi/core/theme/homizi_colors.dart';
import 'package:homizi/features/roommates/finder/finder_models.dart';

/// Strongest quality first. A right-to-left row paints that icon on the right.
List<(IconData, String)> roommateQualitySymbols(FinderPerson person) {
  final traits = person.traits;
  final symbols = <(IconData, String)>[];
  if ((traits.cleanliness ?? 0) >= 4) {
    symbols.add((Icons.cleaning_services_outlined, 'Clean'));
  }
  if (RegistrationCodec.smoke(traits.smoking) == 'no') {
    symbols.add((Icons.smoke_free, 'Non-smoker'));
  }
  if (RegistrationCodec.food(traits.food) == 'veg' ||
      RegistrationCodec.food(traits.food) == 'vegan') {
    symbols.add((Icons.eco_outlined, 'Vegetarian'));
  } else if (RegistrationCodec.food(traits.food) == 'non_veg') {
    symbols.add((Icons.restaurant_outlined, 'Non-veg'));
  }
  final pets = traits.pets ?? '';
  if (pets == 'ok' || pets == 'has') {
    symbols.add((Icons.pets, 'Pets'));
  }
  if (RegistrationCodec.workFromHome(traits.wfh) == 'always') {
    symbols.add((Icons.laptop_mac, 'Works from home'));
  }
  if (RegistrationCodec.sleep(traits.sleep) == 'early_riser') {
    symbols.add((Icons.wb_sunny_outlined, 'Early sleeper'));
  }
  if (RegistrationCodec.smoke(person.drinking) == 'no') {
    symbols.add((Icons.no_drinks, 'Does not drink'));
  }
  if (RegistrationCodec.guests(traits.guests) == 'rarely') {
    symbols.add((Icons.group_off_outlined, 'Few guests'));
  }
  return symbols;
}

/// Icon symbols for a roommate row, strongest on the right.
class RoommateQualityIcons extends StatelessWidget {
  const RoommateQualityIcons({required this.person, this.size = 16, super.key});

  final FinderPerson person;
  final double size;

  @override
  Widget build(BuildContext context) {
    final symbols = roommateQualitySymbols(person).take(4).toList();
    if (symbols.isEmpty) {
      return const SizedBox.shrink();
    }
    return Row(
      mainAxisSize: MainAxisSize.min,
      textDirection: TextDirection.rtl,
      children: [
        for (final symbol in symbols)
          Padding(
            padding: const EdgeInsetsDirectional.only(start: 4),
            child: Tooltip(
              message: homiziText(context, symbol.$2),
              child: Icon(
                symbol.$1,
                size: size,
                color: HomiziColors.logoOrange,
              ),
            ),
          ),
      ],
    );
  }
}
