import 'dart:ui' show ImageFilter;

import 'package:flutter/material.dart';
import 'package:homizi/core/theme/homizi_colors.dart';
import 'package:homizi/ui/kit/choice_photo_files.dart';

/// Studio photos for choices (BHK sizes, food, smoking, cooking and so on),
/// in the same style as the Home category tiles.
///
/// A choice gets a photo when [choicePhotoSlug] names one and its file is
/// bundled (see [choicePhotoFiles]). Until then the tile keeps its icon, so
/// a photo can be added later by dropping in `assets/images/choice/<slug>.webp`
/// and listing it in `choice_photo_files.dart`.
///
/// Time, money, number and city choices keep their icons on purpose.

/// Home category pictures reused for choices that mean the same thing.
const Map<String, String> _categoryPhotos = {
  'home_flat': 'assets/images/category/flats.webp',
  'home_villa': 'assets/images/category/villas.webp',
  'home_room': 'assets/images/category/rooms.webp',
  'home_pg': 'assets/images/category/pgs.webp',
  'home_flatmate': 'assets/images/category/flatmates.webp',
};

/// Every photo a choice can ask for. Keep in step with
/// `tool/images/choice_photos.json`, which holds what each one shows.
const List<String> choicePhotoSlugs = [
  // Home type and size
  'home_flat', 'home_villa', 'home_room', 'home_pg', 'home_flatmate',
  'home_shared_room', 'home_house', 'home_master_room',
  'bhk_1rk', 'bhk_1', 'bhk_2', 'bhk_3', 'bhk_4',
  // Beds per room
  'share_single', 'share_double', 'share_triple', 'share_four', 'share_dorm',
  // Furnishing
  'furnished', 'semi_furnished', 'unfurnished',
  // Bathroom
  'bath_attached', 'bath_shared',
  // Food
  'food_veg', 'food_non_veg', 'food_egg', 'food_vegan', 'food_both',
  // Meals in a PG
  'meal_breakfast', 'meal_two', 'meal_three', 'meal_none',
  // Smoking and drinking
  'smoke_no', 'smoke_occasional', 'smoke_yes',
  'drink_no', 'drink_occasional', 'drink_yes',
  // Habits
  'sleep_early', 'sleep_night', 'sleep_flexible',
  'work_home', 'work_hybrid', 'work_office',
  'social_quiet', 'social_balanced', 'social_outgoing',
  'guests_rare', 'guests_sometimes', 'guests_often',
  'cook_myself', 'cook_shared', 'cook_hired', 'cook_rarely',
  'clean_myself', 'clean_shared', 'clean_help',
  'tidy_relaxed', 'tidy_average', 'tidy_very',
  'party_ok',
  // Pets
  'pets_none', 'pets_dog', 'pets_cat', 'pets_other', 'pets_ok',
  // Vehicle and parking
  'park_none', 'park_bike', 'park_car', 'park_both',
  // Who is moving in, and what they do
  'who_single', 'who_couple', 'who_family', 'who_friends',
  'job_student', 'job_working', 'job_business', 'job_freelance',
  'job_homemaker', 'job_retired',
  // Amenities and services
  'am_lift', 'am_wifi', 'am_ac', 'am_washing', 'am_fridge', 'am_gym',
  'am_power', 'am_security', 'am_gas', 'am_balcony', 'am_tv', 'am_fan',
  'am_geyser', 'am_ro', 'am_biometric', 'am_warden', 'am_cook', 'am_maid',
  // Hobbies
  'hob_music', 'hob_fitness', 'hob_reading', 'hob_gaming', 'hob_cooking',
  'hob_travel', 'hob_movies', 'hob_sports', 'hob_art', 'hob_yoga',
  'hob_running',
  // Broker sign-up: how you work, how you charge, who pays
  'broker_individual', 'broker_agency',
  'fee_none', 'fee_fixed', 'fee_percent', 'fee_days', 'fee_one_month',
  'paid_tenant', 'paid_owner', 'paid_both',
  // Languages you speak
  'lang_english', 'lang_hindi', 'lang_marathi', 'lang_tamil', 'lang_bengali',
  // PG gate time and visitors
  'curfew_none', 'curfew_10', 'curfew_11', 'curfew_12',
  'visit_no', 'visit_common', 'visit_yes',
  // Who you live with
  'live_any', 'live_women', 'live_men',
  // Flatmate deal-breakers
  'db_loud', 'db_overnight', 'db_bills',
  // Splash cards only
  'splash_homes', 'splash_flatmates',
  // Splash background only
  'hero_glass_city', 'hero_flatmates_roof',
  // Listing Nearby places only
  'near_metro',
  'near_hospital',
  'near_mall',
  'near_supermarket',
  'near_school',
  'near_gym',
  'near_park',
  'near_atm',
  // Splash belt only
  'glass_1bhk', 'glass_2bhk', 'glass_3bhk', 'glass_room', 'glass_pg',
  'glass_flatmates',
  'glass_flatmates_men', 'glass_flatmates_women',
  // Splash scene pieces only
  'scene_verified', 'scene_chat',
  // Role page only
  'role_home', 'role_flatmate', 'role_owner', 'role_pg', 'role_broker',
  // Sign-up next steps
  'step_photo', 'step_rules', 'step_areas',
  // Not saying
  'prefer_not',
];

/// Bundled asset for a choice, or null when there is no photo yet.
String? choicePhotoAsset(String label, {String? group}) {
  final slug = choicePhotoSlug(label, group: group);
  if (slug == null) {
    return null;
  }
  final category = _categoryPhotos[slug];
  if (category != null) {
    return category;
  }
  if (!choicePhotoFiles.contains(slug)) {
    return null;
  }
  return 'assets/images/choice/$slug.webp';
}

/// The photo a choice stands for, whether or not its file exists yet.
///
/// [group] is the question (Smoking, Cooking, Pets ...) so a bare Yes, No
/// or Occasional picks the right picture.
String? choicePhotoSlug(String raw, {String? group}) {
  final text = raw.toLowerCase().trim();
  if (text.isEmpty) {
    return null;
  }
  final topic = (group ?? '').toLowerCase();
  final grouped = _forGroup(topic, text);
  if (grouped != null) {
    return grouped.isEmpty ? null : grouped;
  }
  return _forLabel(text);
}

bool _has(String text, List<String> words) => words.any(text.contains);

bool _preferNot(String text) =>
    _has(text, ['prefer not to say', 'undisclosed', 'rather not say']);

bool _isNo(String text) =>
    text == 'no' ||
    text.startsWith('no ') ||
    text.startsWith('non-smok') ||
    text.contains('never') ||
    text.contains('not allowed');

bool _isYes(String text) =>
    text == 'yes' ||
    text.startsWith('yes') ||
    text.contains('regular') ||
    text.contains('allowed');

bool _isSometimes(String text) =>
    _has(text, ['occasional', 'sometimes', 'socially']);

/// Returns '' for "no photo for this one" (e.g. "No preference").
String? _forGroup(String topic, String text) {
  if (topic.isEmpty) {
    return null;
  }
  final noPref = text == 'any' || text.contains('no preference');
  final broker = _broker(topic, text);
  if (broker != null) {
    return broker;
  }
  if (topic.contains('service')) {
    if (noPref || _isNo(text)) return '';
    if (topic.contains('cook')) return 'am_cook';
    if (topic.contains('maid') || topic.contains('clean')) return 'am_maid';
    return null;
  }
  if (topic.contains('tidy') || topic.contains('cleanliness')) {
    if (noPref || _preferNot(text)) return '';
    if (_has(text, ['relaxed', '1', '2'])) return 'tidy_relaxed';
    if (_has(text, ['average', '3'])) return 'tidy_average';
    return 'tidy_very';
  }
  if (topic.contains('smok')) {
    if (noPref) return '';
    if (_preferNot(text)) return 'prefer_not';
    if (_isNo(text)) return 'smoke_no';
    if (_isSometimes(text)) return 'smoke_occasional';
    if (_isYes(text)) return 'smoke_yes';
    return null;
  }
  if (topic.contains('drink') || topic.contains('alcohol')) {
    if (noPref) return '';
    if (_preferNot(text)) return 'prefer_not';
    if (_isNo(text)) return 'drink_no';
    if (_isSometimes(text)) return 'drink_occasional';
    if (_isYes(text)) return 'drink_yes';
    return null;
  }
  if (topic.contains('food') || topic.contains('diet')) {
    if (noPref) return '';
    if (_preferNot(text)) return 'prefer_not';
    return _food(text) ?? (text.contains('both') ? 'food_both' : null);
  }
  if (topic.contains('cook')) {
    if (noPref) return '';
    if (_has(text, ['hire', 'cook service', 'prefer not', 'prefer to'])) {
      return 'cook_hired';
    }
    if (text.contains('shared') || text.contains('together')) {
      return 'cook_shared';
    }
    if (text.contains('rarely')) return 'cook_rarely';
    return 'cook_myself';
  }
  if (topic.contains('clean')) {
    if (noPref) return '';
    if (_has(text, ['hire', 'help', 'maid'])) return 'clean_help';
    if (text.contains('shared') || text.contains('share')) {
      return 'clean_shared';
    }
    return 'clean_myself';
  }
  if (topic.contains('pet')) {
    if (noPref) return '';
    if (_preferNot(text)) return 'prefer_not';
    if (text == 'none' || _isNo(text)) return 'pets_none';
    if (text.contains('dog')) return 'pets_dog';
    if (text.contains('cat')) return 'pets_cat';
    if (text == 'other') return 'pets_other';
    if (text.contains('i have')) return 'pets_dog';
    return 'pets_ok';
  }
  if (topic.contains('visitor') && !topic.contains('guest')) {
    if (noPref) return '';
    if (text.contains('common')) return 'visit_common';
    if (_isNo(text)) return 'visit_no';
    if (_isYes(text)) return 'visit_yes';
  }
  if (_has(topic, ['curfew', 'gate close', 'gate time'])) {
    if (noPref || _has(text, ['no curfew', 'any time', 'anytime', 'none'])) {
      return 'curfew_none';
    }
    if (_has(text, ['midnight', '12'])) return 'curfew_12';
    if (text.contains('11')) return 'curfew_11';
    if (_has(text, ['10', '9'])) return 'curfew_10';
    return null;
  }
  if (topic.contains('language')) {
    return switch (text) {
      'english' => 'lang_english',
      'hindi' => 'lang_hindi',
      'marathi' => 'lang_marathi',
      'tamil' => 'lang_tamil',
      'bengali' || 'bangla' => 'lang_bengali',
      _ => '',
    };
  }
  if (_has(topic, ['pg for', 'live with', 'gender pref', 'preferred gender'])) {
    if (_has(text, ['women', 'female', 'girls', 'ladies'])) {
      return 'live_women';
    }
    if (_has(text, ['men', 'male', 'boys', 'gents'])) return 'live_men';
    return 'live_any';
  }
  if (topic.contains('guest') || topic.contains('visitor')) {
    if (noPref) return '';
    if (_has(text, ['rare', 'no overnight', 'not allowed'])) {
      return 'guests_rare';
    }
    if (_has(text, ['often', 'frequent', 'welcome', 'allowed'])) {
      return 'guests_often';
    }
    return 'guests_sometimes';
  }
  if (topic.contains('sleep') || topic.contains('schedule')) {
    if (noPref || _preferNot(text)) return '';
    if (text.contains('early')) return 'sleep_early';
    if (text.contains('night')) return 'sleep_night';
    return 'sleep_flexible';
  }
  if (topic.contains('work from home') || topic.contains('work style')) {
    if (noPref || _preferNot(text)) return '';
    if (text == 'always' || text.contains('home')) return 'work_home';
    if (text.contains('hybrid')) return 'work_hybrid';
    return 'work_office';
  }
  if (topic.contains('at home you are') || topic.contains('home style')) {
    if (_has(text, ['introvert', 'quiet'])) return 'social_quiet';
    if (_has(text, ['extrovert', 'social'])) return 'social_outgoing';
    return 'social_balanced';
  }
  if (topic.contains('meal') && !text.contains('veg')) {
    if (text == 'none' || text == 'no') return 'meal_none';
    if (text.contains('breakfast')) return 'meal_breakfast';
    if (text.contains('two')) return 'meal_two';
    if (text.contains('three') || text == 'yes') return 'meal_three';
    return null;
  }
  if (topic.contains('parking') || topic.contains('vehicle')) {
    if (text == 'none' || text.contains('no parking')) return 'park_none';
    if (text.contains('both') || text.contains(' or ')) return 'park_both';
    if (_has(text, ['two', 'bike', 'scooter'])) return 'park_bike';
    if (_has(text, ['four', 'car'])) return 'park_car';
    return null;
  }
  if (topic.contains('sharing') || topic.contains('beds')) {
    return _sharing(text);
  }
  if (topic.contains('party')) {
    return _isNo(text) ? 'guests_rare' : 'party_ok';
  }
  if (topic.contains('gender')) {
    // Your own gender keeps its icon.
    return '';
  }
  return null;
}

String? _food(String text) {
  if (_has(text, ['non-veg', 'non veg', 'nonveg', 'non_veg'])) {
    return 'food_non_veg';
  }
  if (text.contains('egg')) return 'food_egg';
  if (text.contains('vegan')) return 'food_vegan';
  if (text.contains('veg')) return 'food_veg';
  return null;
}

String? _sharing(String text) {
  if (text.contains('dorm')) return 'share_dorm';
  if (_has(text, ['four', '4'])) return 'share_four';
  if (_has(text, ['triple', 'three', '3'])) return 'share_triple';
  if (_has(text, ['double', 'two', '2'])) return 'share_double';
  if (_has(text, ['single', 'one', '1'])) return 'share_single';
  return null;
}

String? _bhk(String text) {
  final compact = text.replaceAll(RegExp('[^a-z0-9+]'), '');
  if (compact == '1rk' || compact.startsWith('1rk')) return 'bhk_1rk';
  if (compact.contains('studio')) return 'bhk_1rk';
  final match = RegExp(r'^(\d)\+?bhk').firstMatch(compact);
  if (match != null) {
    final n = int.parse(match.group(1)!);
    return n >= 4 ? 'bhk_4' : 'bhk_$n';
  }
  return null;
}

String? _forLabel(String text) {
  if (_preferNot(text)) return 'prefer_not';
  final bhk = _bhk(text);
  if (bhk != null) return bhk;
  final food = _food(text);
  if (food != null && !text.contains('allowed')) return food;
  if (text.contains('non-veg') || text.contains('non-vegetarian')) {
    return 'food_non_veg';
  }
  if (_has(text, ['non-smoker', 'no smok', 'smoke free'])) return 'smoke_no';
  if (text.contains('smok')) return 'smoke_yes';
  if (_has(text, ['no drink', 'no alcohol', 'teetotal'])) return 'drink_no';
  if (text.contains('drink') || text.contains('alcohol')) return 'drink_yes';
  if (text.contains('party') || text.contains('partying')) return 'party_ok';
  if (text.contains('unfurnished') || text.contains('non-furnished')) {
    return 'unfurnished';
  }
  if (text.contains('semi')) return 'semi_furnished';
  if (text.contains('furnished')) return 'furnished';
  if (text.contains('master room')) return 'home_master_room';
  if (_has(text, ['attached bath', 'private bath', 'separate private bath'])) {
    return 'bath_attached';
  }
  if (text.contains('shared bath')) return 'bath_shared';
  if (text == 'separate') return 'bath_attached';
  if (_has(text, ['dormitory', 'triple', 'double occupancy'])) {
    return _sharing(text);
  }
  if (_has(text, ['villa'])) return 'home_villa';
  if (_has(text, [
    'individual house',
    'independent house',
    'row house',
    'tenement',
    'full house',
  ])) {
    return 'home_house';
  }
  if (_has(text, ['paying guest', '(pg)']) || text == 'pg' || text == 'a pg') {
    return 'home_pg';
  }
  if (_has(text, ['pgs'])) return 'home_pg';
  if (_has(text, ['flatmate', 'roommate', 'roomie', 'home-sharer'])) {
    return 'home_flatmate';
  }
  if (_has(text, ['shared room', 'shared bedroom', 'shared occupancy'])) {
    return 'home_shared_room';
  }
  if (_has(text, [
    'private room',
    'private bedroom',
    'separate room',
    'a room',
    'single occupancy',
  ])) {
    return 'home_room';
  }
  if (_has(text, [
    'whole home',
    'entire home',
    'whole flat',
    'apartment',
    'flat / bhk',
    'fully vacant',
    'entire property',
  ])) {
    return 'home_flat';
  }
  if (text == 'pets ok' ||
      text == 'pets are fine' ||
      text.contains('pet friendly') ||
      text.contains('pets allowed')) {
    return 'pets_ok';
  }
  if (text == 'no pets') return 'pets_none';
  if (text.contains('i have a pet') || text.contains('i have pets')) {
    return 'pets_dog';
  }
  if (text.contains('early riser') || text.contains('early sleeper')) {
    return 'sleep_early';
  }
  if (text.contains('night owl')) return 'sleep_night';
  if (text.contains('work from home') || text.contains('works from home')) {
    return 'work_home';
  }
  if (text.contains('guests')) {
    return text.contains('no ') ? 'guests_rare' : 'guests_often';
  }
  if (text == 'cook' || text.contains('cook service')) return 'am_cook';
  if (text.contains('maid') || text.contains('housekeeping')) return 'am_maid';
  if (text.contains('hire a cook')) return 'cook_hired';
  if (text.contains('cook myself')) return 'cook_myself';
  if (text.contains('shared cooking')) return 'cook_shared';
  if (text.contains('house help')) return 'clean_help';
  if (text.contains('shared cleaning')) return 'clean_shared';
  // Who is moving in.
  if (text == 'single' || text == 'just me') return 'who_single';
  if (text.startsWith('couple') || text == 'married') return 'who_couple';
  if (text.startsWith('famil')) return 'who_family';
  if (_has(text, ['friends', 'group', 'bachelors'])) return 'who_friends';
  // Occupation.
  if (text.startsWith('student')) return 'job_student';
  if (_has(text, ['working', 'salaried', 'professional'])) {
    return 'job_working';
  }
  if (_has(text, ['self employed', 'self-employed', 'business'])) {
    return 'job_business';
  }
  if (text.contains('freelanc')) return 'job_freelance';
  if (text.contains('homemaker')) return 'job_homemaker';
  if (text.contains('retired')) return 'job_retired';
  // Parking and vehicles.
  if (text.contains('no parking')) return 'park_none';
  if (_has(text, ['two-wheeler', 'two wheeler', 'bike'])) {
    return text.contains('car') ? 'park_both' : 'park_bike';
  }
  if (text == 'car' || text.contains('four wheeler')) return 'park_car';
  if (text == 'parking') return 'park_car';
  return _amenity(text) ?? _hobby(text);
}

String? _amenity(String text) {
  if (text == 'lift' || text.contains('elevator')) return 'am_lift';
  if (text.contains('wifi') || text.contains('wi-fi')) return 'am_wifi';
  if (text == 'ac' || text.contains('air condition')) return 'am_ac';
  if (text.contains('washing') || text == 'laundry') return 'am_washing';
  if (text.contains('fridge') || text.contains('refrigerator')) {
    return 'am_fridge';
  }
  if (text == 'gym') return 'am_gym';
  if (text.contains('power backup')) return 'am_power';
  if (text.contains('security') || text == 'cctv') return 'am_security';
  if (text.contains('gas')) return 'am_gas';
  if (text == 'balcony') return 'am_balcony';
  if (text == 'tv') return 'am_tv';
  if (text == 'fans' || text == 'fan') return 'am_fan';
  if (text.contains('hot water') || text.contains('geyser')) return 'am_geyser';
  if (text.contains('ro water') || text.contains('purifier')) return 'am_ro';
  if (text.contains('biometric')) return 'am_biometric';
  if (text.contains('warden')) return 'am_warden';
  return null;
}

String? _hobby(String text) {
  return switch (text) {
    'music' => 'hob_music',
    'fitness' => 'hob_fitness',
    'reading' => 'hob_reading',
    'gaming' => 'hob_gaming',
    'cooking' => 'hob_cooking',
    'travel' => 'hob_travel',
    'movies' => 'hob_movies',
    'sports' || 'cricket' => 'hob_sports',
    'art' => 'hob_art',
    'yoga' => 'hob_yoga',
    'running' => 'hob_running',
    _ => null,
  };
}

/// The photo for a choice, sized to sit in a tile. Falls back to [fallback]
/// if the file cannot be loaded.
class ChoicePhoto extends StatelessWidget {
  const ChoicePhoto({
    required this.asset,
    required this.fallback,
    this.size = 64,
    this.selected = false,
    super.key,
  });

  final String asset;
  final Widget fallback;
  final double size;

  /// Draws an orange outline around the picture's own shape.
  final bool selected;

  @override
  Widget build(BuildContext context) {
    return SilhouetteOutline(
      enabled: selected,
      child: Image.asset(
        asset,
        width: size,
        height: size,
        fit: BoxFit.contain,
        alignment: Alignment.bottomCenter,
        excludeFromSemantics: true,
        errorBuilder: (context, error, stack) => fallback,
      ),
    );
  }
}

/// Picked state for a studio picture with no box (Deep, 19 Dec 2026): the
/// picture springs up and grows a little, and a soft orange glow made from
/// its own shape sits under it. Unpicking eases it back down.
class SilhouetteOutline extends StatelessWidget {
  const SilhouetteOutline({
    required this.child,
    this.enabled = true,
    this.color = HomiziColors.logoOrange,
    super.key,
  });

  final Widget child;
  final bool enabled;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final reduce = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    final duration = reduce ? Duration.zero : const Duration(milliseconds: 450);
    return AnimatedSlide(
      offset: enabled ? const Offset(0, -0.06) : Offset.zero,
      duration: duration,
      curve: Curves.easeOutBack,
      child: AnimatedScale(
        scale: enabled ? 1.1 : 1,
        duration: duration,
        curve: Curves.easeOutBack,
        child: Stack(
          clipBehavior: Clip.none,
          children: [
            Positioned.fill(
              child: IgnorePointer(
                child: AnimatedOpacity(
                  opacity: enabled ? 0.45 : 0,
                  duration: duration,
                  child: Transform.translate(
                    offset: const Offset(0, 8),
                    child: ImageFiltered(
                      imageFilter: ImageFilter.blur(sigmaX: 7, sigmaY: 7),
                      child: ExcludeSemantics(
                        child: ColorFiltered(
                          colorFilter: ColorFilter.mode(color, BlendMode.srcIn),
                          child: child,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
            child,
          ],
        ),
      ),
    );
  }
}

/// A short orange line that grows in under a picked picture's name.
class PickedUnderline extends StatelessWidget {
  const PickedUnderline({required this.selected, super.key});

  final bool selected;

  @override
  Widget build(BuildContext context) {
    final reduce = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    return AnimatedContainer(
      duration: reduce ? Duration.zero : const Duration(milliseconds: 350),
      // No overshoot here: a width below zero is not allowed.
      curve: Curves.easeOutCubic,
      margin: const EdgeInsets.only(top: 4),
      width: selected ? 22 : 0,
      height: 3,
      decoration: BoxDecoration(
        color: HomiziColors.logoOrange,
        borderRadius: BorderRadius.circular(3),
      ),
    );
  }
}

/// Broker sign-up questions: how you work, what you deal in, how you charge
/// and who pays the fee.
String? _broker(String topic, String text) {
  if (topic.contains('work as') || topic.contains('broker type')) {
    if (text.contains('agency')) return 'broker_agency';
    if (text.contains('individual') || text.contains('independent')) {
      return 'broker_individual';
    }
    return null;
  }
  if (topic.contains('fee is paid by') ||
      topic.contains('fee paid by') ||
      topic.contains('commission charged to')) {
    if (text.contains('tenant')) return 'paid_tenant';
    if (text.contains('owner')) return 'paid_owner';
    if (text.contains('both') || text.contains('split')) return 'paid_both';
    return null;
  }
  if (topic.contains('how you charge') || topic.contains('commission model')) {
    if (text.contains('no fee') || text == 'free') return 'fee_none';
    if (text.contains('percent') || text.contains('%')) return 'fee_percent';
    if (text.contains('month')) return 'fee_one_month';
    if (text.contains('day')) return 'fee_days';
    if (text.contains('fixed')) return 'fee_fixed';
    return null;
  }
  if (topic.contains('deal in') || topic.contains('deals in')) {
    if (text.contains('residential')) return 'home_flat';
    if (text == 'pg' || text.contains('pg ')) return 'home_pg';
    if (text.contains('flatmate')) return 'home_flatmate';
    if (text.contains('resale') || text.contains('buy')) return 'home_house';
    return '';
  }
  return null;
}
