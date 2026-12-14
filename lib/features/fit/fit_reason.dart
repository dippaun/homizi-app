import 'package:homizi/core/format/inr.dart';
import 'package:homizi/features/fit/fit_result.dart';

/// Plain-English reasons for one rules-engine factor.
///
/// Every line is a template filled with values the engine already returned
/// (the ₹ gap, the locality, the minutes, the habit itself). Nothing is
/// scored, guessed or invented here: the percent, band and weights all come
/// from flat_fit / flatmate_fit. A line is null when the engine had no values
/// to compare (a "gap" row), and the caller shows [gapReason] instead.
String? friendlyReason(FitFactor f) {
  if (f.state == 'gap') {
    return null;
  }
  return f.flatmate ? _flatmateReason(f) : _homeReason(f);
}

/// Why a factor is not in the score. Used for gap rows.
String gapReason(
  FitFactor f, {
  required bool mineMissing,
  required bool theirsMissing,
}) {
  final mine = f.rawMine;
  if (f.key == 'commute') {
    return "Left out: couldn't work out the commute";
  }
  if (f.key == 'verified') {
    return 'Left out: not one of your priorities';
  }
  if (f.key == 'parking' && mine == 'none') {
    return "Left out: you don't need parking";
  }
  if (f.key == 'household' &&
      !theirsMissing &&
      (f.rawTheirs is! List || _list(f.rawTheirs).contains('any'))) {
    return 'Left out: this home takes any household';
  }
  if (mine is String && mine.trim() == 'any') {
    return 'Left out: you said any works';
  }
  if (mineMissing && !theirsMissing) {
    return "Left out: you haven't answered this";
  }
  if (theirsMissing && !mineMissing) {
    return f.flatmate
        ? "Left out: they haven't answered this"
        : "Left out: this home doesn't say";
  }
  if (mineMissing && theirsMissing) {
    return f.flatmate
        ? 'Left out: neither of you has answered'
        : 'Left out: no answer on either side';
  }
  return 'Left out of the score for now';
}

/// The short "why" after "Misses a must-have:", for example "no pets allowed".
/// Null unless this factor is a must-have the engine scored under half.
String? mustMissPhrase(FitFactor f) {
  final credit = f.credit;
  if (!f.must || credit == null || credit >= 0.5 || f.state == 'gap') {
    return null;
  }
  return f.flatmate ? _flatmateMustMiss(f) : _homeMustMiss(f);
}

// ---------------------------------------------------------------- homes

String? _homeReason(FitFactor f) {
  final mine = f.rawMine;
  final theirs = f.rawTheirs;
  switch (f.key) {
    case 'budget':
      final max = _lastInt(mine);
      final total = _int(theirs);
      if (max == null || total == null) {
        return null;
      }
      final spare = max - total;
      if (spare >= 0) {
        if (spare == 0) {
          return 'Right on your budget';
        }
        return spare * 10 >= max
            ? 'Fits your budget with ${formatInr(spare)} to spare'
            : 'Just within your budget';
      }
      final over = formatInr(-spare);
      return f.state == 'partial'
          ? 'Just $over over your budget'
          : '$over over your budget';
    case 'location':
      final place = _text(theirs);
      if (place.isEmpty) {
        return null;
      }
      return switch (f.state) {
        'full' => 'Right in $place, one of your picks',
        'partial' => 'In $place, not one of your picks',
        _ => 'In $place, outside your search city',
      };
    case 'commute':
      final limit = _int(mine);
      final away = _int(theirs);
      if (limit == null || away == null) {
        return null;
      }
      final over = away - limit;
      if (over <= 0) {
        return 'About $away min from your office';
      }
      return f.state == 'partial'
          ? 'Just $over min over your commute limit'
          : '$over min over your commute limit';
    case 'move_in':
      final want = _date(mine);
      final ready = _date(theirs);
      if (want == null || ready == null) {
        return null;
      }
      final days = ready.difference(want).inDays;
      if (days <= 0) {
        return 'Ready in time for your move-in';
      }
      final d = _days(days);
      return switch (f.state) {
        'full' => 'Ready $d after your move-in date',
        'partial' => 'A bit late: ready $d after your date',
        _ => 'Too late: ready $d after your date',
      };
    case 'property_type':
      final noun = _homeNoun(theirs);
      if (noun == null) {
        return null;
      }
      final cap = _cap(noun);
      return f.state == 'full'
          ? "$cap, just what you're after"
          : "$cap, not what you're after";
    case 'bhk':
      final size = _bhkOf(theirs);
      if (size == null) {
        return null;
      }
      if (f.state == 'full') {
        return '$size, the size you asked for';
      }
      if (f.state == 'partial') {
        return (f.credit ?? 0) >= 0.6
            ? '$size, a room bigger than you asked'
            : '$size, a room smaller than you asked';
      }
      final wanted = _list(mine).map(_bhkWord).join(' or ');
      return wanted.isEmpty
          ? '$size, not the size you asked for'
          : '$size, you asked for $wanted';
    case 'furnishing':
      final have = _furnish(theirs);
      if (have == null) {
        return null;
      }
      final wanted = _list(mine);
      if (f.state == 'full') {
        return wanted.contains(_text(theirs))
            ? '${_cap(have)}, just as you asked'
            : 'Comes $have, more than you asked for';
      }
      if (f.state == 'partial') {
        return (f.credit ?? 0) >= 0.6
            ? 'Comes $have, though you wanted unfurnished'
            : 'Only $have, a step below what you asked';
      }
      final names = wanted.map((w) => _furnish(w) ?? w).join(' or ');
      return '${_cap(have)}, you wanted $names';
    case 'food':
      if (f.state == 'miss') {
        return 'No non-veg allowed here';
      }
      return _text(mine) == 'non_veg'
          ? 'Non-veg is allowed here'
          : 'No food rules in your way';
    case 'pets':
      final own = _text(mine);
      if (f.state == 'miss') {
        return 'No pets allowed, and you have ${_petNoun(own)}';
      }
      return own == 'none' || own.isEmpty
          ? 'No pet rules in your way'
          : 'Your ${_petWord(own)} is welcome here';
    case 'household':
      final groups = _list(theirs).where((g) => g != 'any').toList();
      if (groups.isEmpty) {
        return null;
      }
      if (f.state == 'full') {
        final match = groups.firstWhere(
          (g) => _householdFits(g, _text(mine)),
          orElse: () => groups.first,
        );
        return 'Welcomes ${_groupWord(match)}, like you';
      }
      final who = _joinAnd(groups.map(_groupWord).toList());
      return "Prefers $who, and you're ${_household(_text(mine))}";
    case 'amenities':
      final wanted = _list(mine);
      final n = wanted.length;
      if (n == 0) {
        return null;
      }
      final got = ((f.credit ?? 0) * n).round();
      if (f.state == 'full') {
        return n == 1
            ? 'Has the ${_amenity(wanted.first)} you want'
            : 'Has all $n amenities you want';
      }
      if (f.state == 'partial') {
        return 'Has $got of the $n amenities you want';
      }
      return n == 1
          ? 'No ${_amenity(wanted.first)}, which you wanted'
          : 'None of the $n amenities you want';
    case 'parking':
      final want = _parking(_text(mine));
      final have = _text(theirs);
      if (want.isEmpty) {
        return null;
      }
      if (f.state == 'full') {
        return 'Parking for your $want';
      }
      return have.isEmpty || have == 'none'
          ? 'No parking, you wanted $want'
          : 'Only ${_parking(have)} parking, you wanted $want';
    case 'verified':
      return f.state == 'full' ? 'Verified listing' : 'Not verified yet';
  }
  return null;
}

String? _homeMustMiss(FitFactor f) {
  switch (f.key) {
    case 'budget':
      final spare = (_lastInt(f.rawMine) ?? 0) - (_int(f.rawTheirs) ?? 0);
      return spare < 0 ? '${formatInr(-spare)} over budget' : 'over budget';
    case 'location':
      return 'not in your picked areas';
    case 'commute':
      final over = (_int(f.rawTheirs) ?? 0) - (_int(f.rawMine) ?? 0);
      return over > 0 ? '$over min too far' : 'too far to commute';
    case 'move_in':
      return 'ready too late';
    case 'property_type':
      return 'not the type you want';
    case 'bhk':
      return 'not the size you want';
    case 'furnishing':
      return 'not the furnishing you want';
    case 'food':
      return 'no non-veg allowed';
    case 'pets':
      return 'no pets allowed';
    case 'household':
      final groups = _list(f.rawTheirs).where((g) => g != 'any').toList();
      return groups.isEmpty
          ? 'house rule'
          : 'prefers ${_joinAnd(groups.map(_groupWord).toList())}';
    case 'amenities':
      return 'missing amenities you want';
    case 'verified':
      return 'not verified';
  }
  return null;
}

// ------------------------------------------------------------ flatmates

String? _flatmateReason(FitFactor f) {
  final mine = f.rawMine;
  final theirs = f.rawTheirs;
  final own = f.inferred;
  switch (f.key) {
    case 'budget':
      final myMin = _firstInt(mine) ?? 0;
      final theirMin = _firstInt(theirs) ?? 0;
      final myMax = _lastInt(mine);
      final theirMax = _lastInt(theirs);
      if (myMax == null || theirMax == null) {
        return null;
      }
      final low = myMin > theirMin ? myMin : theirMin;
      final high = myMax < theirMax ? myMax : theirMax;
      if (low <= high) {
        return low > 0
            ? 'Budgets overlap at ${formatInr(low)}–${formatInr(high)}'
            : 'You can both go up to ${formatInr(high)}';
      }
      return 'Budgets ${formatInr(low - high)} apart';
    case 'location':
      final credit = f.credit ?? 0;
      if (credit >= 0.999) {
        final mineSet = _list(mine).map((e) => e.toLowerCase()).toSet();
        final shared = [
          for (final place in _list(theirs))
            if (mineSet.contains(place.toLowerCase())) place,
        ];
        return shared.isEmpty
            ? 'You want the same areas'
            : 'You both want ${_joinAnd(shared)}';
      }
      if (credit >= 0.7) {
        return 'Same city, areas not compared yet';
      }
      if (credit > 0) {
        return 'Same city, different areas';
      }
      return 'Searching in different cities';
    case 'move_in':
      final a = _date(mine);
      final b = _date(theirs);
      if (a == null || b == null) {
        return null;
      }
      final days = b.difference(a).inDays.abs();
      if (f.state == 'full') {
        return days == 0
            ? 'Same move-in date'
            : 'Move-ins just ${_days(days)} apart';
      }
      return 'Move-ins ${_days(days)} apart';
    case 'flatmate_gender':
      final want = _text(mine);
      if (f.state == 'full') {
        return switch (want) {
          'women' => 'A woman, as you wanted',
          'men' => 'A man, as you wanted',
          _ => 'Same gender, as you wanted',
        };
      }
      return "They're ${_genderNoun(_text(theirs))}, you wanted ${_genderWanted(want)}";
    case 'age':
      final age = _int(theirs);
      final range = _ageRange(mine);
      if (age == null || range == null) {
        return null;
      }
      return switch (f.state) {
        'full' => 'Age $age, inside your $range',
        'partial' => 'Age $age, just outside your $range',
        _ => 'Age $age, outside your $range',
      };
    case 'food':
      final want = _text(mine);
      final diet = _text(theirs);
      if (f.state == 'full') {
        if (want == 'any' || want.isEmpty) {
          return "Food habits won't clash";
        }
        return '${_cap(_diet(diet))} diet, as you wanted';
      }
      return '${_eats(diet)}, you wanted ${_dietWanted(want)}';
    case 'smoking':
      final they = _text(theirs);
      if (f.state == 'full') {
        return "Doesn't smoke";
      }
      final verb = they == 'occasional' ? 'Smokes occasionally' : 'Smokes';
      return '$verb, ${_smokeWanted(_text(mine))}';
    case 'drinking':
      final they = _text(theirs);
      if (f.state == 'full') {
        return they == 'no' ? "Doesn't drink" : 'Drinking suits you';
      }
      final verb = they == 'occasional' ? 'Drinks occasionally' : 'Drinks';
      return '$verb, ${_drinkWanted(_text(mine))}';
    case 'pets':
      final they = _text(theirs);
      if (f.state == 'full') {
        return they == 'has'
            ? "Has a pet, which you're fine with"
            : 'No pets, as you wanted';
      }
      return 'Has a pet, you wanted none';
    case 'sleep':
      final want = _text(mine);
      final they = _text(theirs);
      if (f.state == 'full') {
        return own
            ? "You're both ${_sleeper(want, plural: true)}"
            : '${_cap(_sleeper(they))}, as you wanted';
      }
      return '${_cap(_sleeper(they))}, you wanted ${_sleeper(want)}';
    case 'guests':
      final want = _text(mine);
      final they = _text(theirs);
      if (f.state == 'full') {
        if (want == they) {
          return own
              ? 'You both have guests ${_guestAdverb(they)}'
              : 'Has guests ${_guestAdverb(they)}, as you wanted';
        }
        return '${_guestSentence(they)}, which suits you';
      }
      return '${_guestSentence(they)}, you wanted ${_guestWanted(want)}';
    case 'cleanliness':
      final bar = _int(mine);
      final tidy = _int(theirs);
      if (bar == null || tidy == null) {
        return null;
      }
      if (own) {
        return f.state == 'full'
            ? 'Tidiness $tidy/5, in line with your own'
            : 'Tidiness $tidy/5, below your own habits';
      }
      return switch (f.state) {
        'full' => 'Tidiness $tidy/5, meets your $bar/5 bar',
        'partial' => 'Tidiness $tidy/5, just under your $bar/5 bar',
        _ => 'Tidiness $tidy/5, under your $bar/5 bar',
      };
    case 'work_style':
      final want = _text(mine);
      final they = _workPhrase(_text(theirs));
      if (f.state == 'full') {
        return own
            ? 'You both work ${_workBoth(want)}'
            : '${_cap(they)}, as you wanted';
      }
      return '${_cap(they)}, you wanted ${_workWanted(want)}';
    case 'cooking':
      return f.state == 'full'
          ? "Cooking styles don't clash"
          : "They'd rather not cook together";
    case 'language':
      if (f.state == 'full') {
        final mineSet = _list(mine).map((e) => e.toLowerCase()).toSet();
        final shared = [
          for (final l in _list(theirs))
            if (mineSet.contains(l.toLowerCase())) _cap(l),
        ];
        return shared.isEmpty
            ? 'You share a language'
            : 'You both speak ${_joinAnd(shared.take(2).toList())}';
      }
      return 'No shared language listed';
  }
  return null;
}

String? _flatmateMustMiss(FitFactor f) {
  switch (f.key) {
    case 'flatmate_gender':
      return 'you wanted ${_genderWanted(_text(f.rawMine))}';
    case 'budget':
      return 'budgets too far apart';
    case 'location':
      return 'different area';
    case 'move_in':
      return 'move-in dates too far apart';
    case 'age':
      return 'outside your age range';
    case 'food':
      return 'food habits differ';
    case 'smoking':
      return 'they smoke';
    case 'drinking':
      return 'they drink';
    case 'pets':
      return 'they have a pet';
    case 'sleep':
      return 'different sleep schedule';
    case 'guests':
      return 'more guests than you want';
    case 'cleanliness':
      return 'less tidy than you want';
    case 'work_style':
      return 'different work style';
    case 'cooking':
      return 'cooking style';
    case 'language':
      return 'no shared language';
  }
  return null;
}

// ------------------------------------------------------------- helpers

String _text(Object? v) => v is String ? v.trim() : (v == null ? '' : '$v');

int? _int(Object? v) {
  if (v is int) {
    return v;
  }
  if (v is num) {
    return v.round();
  }
  if (v is String) {
    return int.tryParse(v.trim());
  }
  return null;
}

int? _firstInt(Object? v) => v is List && v.isNotEmpty ? _int(v.first) : null;

int? _lastInt(Object? v) => v is List && v.isNotEmpty ? _int(v.last) : _int(v);

List<String> _list(Object? v) => v is List
    ? [
        for (final e in v)
          if (_text(e).isNotEmpty) _text(e),
      ]
    : const [];

DateTime? _date(Object? v) {
  final d = DateTime.tryParse(_text(v));
  return d == null ? null : DateTime(d.year, d.month, d.day);
}

String _days(int n) => n == 1 ? '1 day' : '$n days';

String _cap(String s) => s.isEmpty ? s : s[0].toUpperCase() + s.substring(1);

String _joinAnd(List<String> items) {
  if (items.length <= 1) {
    return items.join();
  }
  return '${items.sublist(0, items.length - 1).join(', ')} and ${items.last}';
}

String? _homeNoun(Object? v) {
  return switch (_text(v)) {
    'apartment' => 'a flat',
    'independent_house' => 'an independent house',
    'villa' => 'a villa',
    'studio' => 'a studio',
    'private_room' => 'a private room',
    'shared_room' => 'a shared room',
    'pg' => 'a PG',
    'room_in_2bhk' => 'a room in a 2 BHK',
    'room_in_3bhk' => 'a room in a 3 BHK',
    'room_in_4bhk' => 'a room in a 4 BHK',
    'Private bedroom' => 'a private bedroom',
    'Shared bedroom' => 'a shared bedroom',
    _ => null,
  };
}

String? _bhkOf(Object? v) {
  final n = _int(v);
  if (n == null) {
    return null;
  }
  return n == 0 ? 'Studio' : '$n BHK';
}

String _bhkWord(String v) => switch (v) {
  '1rk' => '1 RK',
  '1bhk' => '1 BHK',
  '2bhk' => '2 BHK',
  '3bhk' => '3 BHK',
  '4bhk' => '4+ BHK',
  _ => v,
};

String? _furnish(Object? v) => switch (_text(v)) {
  'furnished' => 'furnished',
  'semi_furnished' => 'semi-furnished',
  'unfurnished' => 'unfurnished',
  _ => null,
};

String _petNoun(String v) => switch (v) {
  'dog' => 'a dog',
  'cat' => 'a cat',
  _ => 'a pet',
};

String _petWord(String v) => switch (v) {
  'dog' => 'dog',
  'cat' => 'cat',
  _ => 'pet',
};

bool _householdFits(String group, String household) => switch (group) {
  'family' => household == 'couple' || household == 'family',
  'bachelors' => household == 'single' || household == 'friends_group',
  'female' => household == 'single' || household == 'friends_group',
  _ => false,
};

String _groupWord(String g) => switch (g) {
  'family' => 'families',
  'bachelors' => 'bachelors',
  'female' => 'women',
  _ => g,
};

String _household(String h) => switch (h) {
  'single' => 'single',
  'couple' => 'a couple',
  'family' => 'a family',
  'friends_group' => 'a group of friends',
  _ => 'not in that group',
};

String _amenity(String a) => switch (a.toLowerCase()) {
  'wifi' => 'Wi-Fi',
  'ac' => 'AC',
  'tv' => 'TV',
  _ => a.replaceAll('_', ' ').toLowerCase(),
};

String _parking(String p) => p == 'both' ? 'car and bike' : p;

String _genderNoun(String g) => switch (g) {
  'woman' => 'a woman',
  'man' => 'a man',
  _ => 'a different gender',
};

String _genderWanted(String w) => switch (w) {
  'women' => 'women',
  'men' => 'men',
  _ => 'the same gender',
};

String? _ageRange(Object? v) {
  final lo = _firstInt(v);
  final hi = _lastInt(v);
  if (lo != null && hi != null) {
    return '$lo–$hi range';
  }
  if (lo != null) {
    return '$lo+ range';
  }
  if (hi != null) {
    return 'range up to $hi';
  }
  return null;
}

String _diet(String d) => switch (d) {
  'veg' => 'veg',
  'vegan' => 'vegan',
  'eggetarian' => 'egg-eating',
  'non_veg' => 'non-veg',
  'both' => 'veg and non-veg',
  _ => d.replaceAll('_', ' '),
};

String _eats(String d) => switch (d) {
  'eggetarian' => 'Eats eggs',
  'non_veg' => 'Eats non-veg',
  'both' => 'Eats veg and non-veg',
  _ => 'Eats ${_diet(d)}',
};

String _dietWanted(String w) => switch (w) {
  'veg_only' => 'veg only',
  'eggetarian_ok' => 'veg or eggs',
  _ => w.replaceAll('_', ' '),
};

String _smokeWanted(String w) => switch (w) {
  'never' => 'you wanted none',
  'outside_only' => 'you wanted outside only',
  _ => 'not what you wanted',
};

String _drinkWanted(String w) => switch (w) {
  'never' => 'you wanted none',
  'occasional_ok' => 'you wanted just occasional',
  _ => 'not what you wanted',
};

String _sleeper(String s, {bool plural = false}) => switch (s) {
  'early_riser' => plural ? 'early risers' : 'an early riser',
  'night_owl' => plural ? 'night owls' : 'a night owl',
  'flexible' => plural ? 'flexible sleepers' : 'a flexible sleeper',
  _ => s.replaceAll('_', ' '),
};

String _guestAdverb(String g) => switch (g) {
  'rarely' => 'rarely',
  'occasionally' => 'now and then',
  _ => 'often',
};

String _guestSentence(String g) => switch (g) {
  'rarely' => 'Rarely has guests',
  'occasionally' => 'Has guests now and then',
  _ => 'Often has guests',
};

String _guestWanted(String g) => switch (g) {
  'rarely' => 'rarely',
  'occasionally' => 'now and then',
  _ => 'fewer',
};

String _workPhrase(String w) => switch (w) {
  'never' => 'works from the office',
  'always' => 'works from home',
  'hybrid' => 'works hybrid',
  _ => 'works ${w.replaceAll('_', ' ')}',
};

String _workBoth(String w) => switch (w) {
  'office' => 'from the office',
  'home' => 'from home',
  _ => 'hybrid',
};

String _workWanted(String w) => switch (w) {
  'office' => 'the office',
  'home' => 'home',
  _ => 'hybrid',
};
