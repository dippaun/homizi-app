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
  if (f.host) {
    return _hostReason(f);
  }
  return f.flatmate ? _flatmateReason(f) : _homeReason(f);
}

/// Why a factor is not in the score. Used for gap rows.
String gapReason(
  FitFactor f, {
  required bool mineMissing,
  required bool theirsMissing,
}) {
  if (f.host) {
    return _hostGapReason(f);
  }
  final mine = f.rawMine;
  if (f.key == 'commute') {
    return "We couldn't work out the commute yet";
  }
  if (f.key == 'verified') {
    return "You didn't mark this as a priority";
  }
  if (f.key == 'parking' && mine == 'none') {
    return "You don't need parking";
  }
  if (f.key == 'household' &&
      !theirsMissing &&
      (f.rawTheirs is! List || _list(f.rawTheirs).contains('any'))) {
    return 'This home welcomes any household';
  }
  if (mine is String && mine.trim() == 'any') {
    return 'You said anything works';
  }
  if (mineMissing && !theirsMissing) {
    return "You haven't told us this yet";
  }
  if (theirsMissing && !mineMissing) {
    return f.flatmate ? "They haven't said yet" : "The owner hasn't said yet";
  }
  if (mineMissing && theirsMissing) {
    return f.flatmate
        ? 'Neither of you has said yet'
        : 'Neither side has said yet';
  }
  return 'Not counted yet';
}

/// The short "why" after "Doesn't meet a must-have:", for example "no pets allowed".
/// Null unless this factor is a must-have the engine scored under half.
String? mustMissPhrase(FitFactor f) {
  final credit = f.credit;
  if (!f.must || credit == null || credit >= 0.5 || f.state == 'gap') {
    return null;
  }
  if (f.host) {
    return hostRuleMissPhrase(f);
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
        'partial' => 'In $place, a little outside your chosen areas',
        _ => "In $place, outside the city you're searching",
      };
    case 'commute':
      final limit = _int(mine);
      final away = _int(theirs);
      if (limit == null || away == null) {
        return null;
      }
      final over = away - limit;
      if (over <= 0) {
        return 'About ${_mins(away)} from your office';
      }
      return f.state == 'partial'
          ? 'Just ${_mins(over)} more than your commute limit'
          : "${_mins(over)} more than you'd like to travel";
    case 'move_in':
      final want = _date(mine);
      final ready = _date(theirs);
      if (want == null || ready == null) {
        return null;
      }
      final days = ready.difference(want).inDays;
      if (days <= 0) {
        return 'Ready when you want to move in';
      }
      final d = _days(days);
      return switch (f.state) {
        'full' => 'Ready $d after your move-in date',
        'partial' => 'Ready $d after your date, a little late for you',
        _ => 'Ready $d after your date, too late for you',
      };
    case 'property_type':
      final noun = _homeNoun(theirs);
      if (noun == null) {
        return null;
      }
      final cap = _cap(noun);
      return f.state == 'full'
          ? "$cap, just what you're after"
          : "$cap, but you're after something different";
    case 'bhk':
      final size = _bhkOf(theirs);
      if (size == null) {
        return null;
      }
      if (f.state == 'full') {
        return '$size, just the size you wanted';
      }
      if (f.state == 'partial') {
        return (f.credit ?? 0) >= 0.6
            ? '$size, one room bigger than you wanted'
            : '$size, one room smaller than you wanted';
      }
      final wanted = _list(mine).map(_bhkWord).join(' or ');
      return wanted.isEmpty
          ? '$size, not the size you wanted'
          : '$size, and you wanted $wanted';
    case 'furnishing':
      final have = _furnish(theirs);
      if (have == null) {
        return null;
      }
      final wanted = _list(mine);
      if (f.state == 'full') {
        return wanted.contains(_text(theirs))
            ? '${_cap(have)}, just as you wanted'
            : 'Comes $have, a nice extra';
      }
      if (f.state == 'partial') {
        return (f.credit ?? 0) >= 0.6
            ? 'Comes $have, though you wanted unfurnished'
            : 'Only $have, a step below what you wanted';
      }
      final names = wanted.map((w) => _furnish(w) ?? w).join(' or ');
      return '${_cap(have)}, and you wanted $names';
    case 'food':
      if (f.state == 'miss') {
        return "This home doesn't allow non-veg";
      }
      return _text(mine) == 'non_veg'
          ? 'Non-veg is welcome here'
          : 'No food rules to worry about';
    case 'pets':
      final own = _text(mine);
      if (f.state == 'miss') {
        return "This home doesn't allow pets, and you have ${_petNoun(own)}";
      }
      return own == 'none' || own.isEmpty
          ? 'No pet rules to worry about'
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
      return "The owner prefers $who, and you're ${_household(_text(mine))}";
    case 'amenities':
      final wanted = _list(mine);
      final n = wanted.length;
      if (n == 0) {
        return null;
      }
      final got = ((f.credit ?? 0) * n).round();
      if (f.state == 'full') {
        return n == 1
            ? "Has the ${_amenity(wanted.first)} you're after"
            : "Has all $n amenities you're after";
      }
      if (f.state == 'partial') {
        return "Has $got of the $n amenities you're after";
      }
      return n == 1
          ? 'No ${_amenity(wanted.first)}, and you wanted one'
          : "None of the $n amenities you're after";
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
          ? 'No parking, and you wanted a $want spot'
          : 'Only ${_parking(have)} parking, and you wanted a $want spot';
    case 'verified':
      return f.state == 'full' ? 'Verified listing' : 'Not verified yet';
  }
  return null;
}

String? _homeMustMiss(FitFactor f) {
  switch (f.key) {
    case 'budget':
      final spare = (_lastInt(f.rawMine) ?? 0) - (_int(f.rawTheirs) ?? 0);
      return spare < 0
          ? '${formatInr(-spare)} over your budget'
          : 'over your budget';
    case 'location':
      return 'outside your chosen areas';
    case 'commute':
      final over = (_int(f.rawTheirs) ?? 0) - (_int(f.rawMine) ?? 0);
      return over > 0 ? '${_mins(over)} too far' : 'too far to commute';
    case 'move_in':
      return 'ready too late for you';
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
          ? "the owner's house rule"
          : 'the owner prefers ${_joinAnd(groups.map(_groupWord).toList())}';
    case 'amenities':
      return 'missing amenities you want';
    case 'verified':
      return 'not verified yet';
  }
  return null;
}

// --------------------------------------------------------------- owners

/// The short "why" after "Doesn't meet one of your rules:", for example
/// "no pets". Only the owner's own rules count: household, and pets or
/// non-veg when the owner explicitly said no. Null for everything else, so a
/// seeker's own must-haves are never named to an owner.
String? hostRuleMissPhrase(FitFactor f) {
  if (!f.host || !f.hostRule || f.state != 'miss') {
    return null;
  }
  switch (f.key) {
    case 'pets':
      return 'no pets';
    case 'food':
      return 'no non-veg';
    case 'household':
      final groups = _list(f.rawTheirs).where((g) => g != 'any').toList();
      return groups.isEmpty
          ? 'your house rule'
          : 'you prefer ${_joinAnd(groups.map(_groupWord).toList())}';
  }
  return null;
}

/// Owner-facing lines for one seeker, built only from the states and values
/// seeker_fit_reasons_for_host returned. [fits] are the full matches;
/// [concerns] are the owner's own rule misses first, then partial and missed
/// factors. Rows the engine left out are not here: the "why" sheet shows them.
({List<String> fits, List<String> concerns}) hostReasonLines(
  List<FitFactor> factors,
) {
  final fits = <String>[];
  final rules = <String>[];
  final concerns = <String>[];
  for (final f in factors) {
    if (!f.host || f.state == 'gap') {
      continue;
    }
    final line = _hostReason(f);
    if (line == null) {
      continue;
    }
    if (f.state == 'full') {
      fits.add(line);
    } else if (hostRuleMissPhrase(f) != null) {
      rules.add(line);
    } else {
      concerns.add(line);
    }
  }
  return (fits: fits, concerns: [...rules, ...concerns]);
}

String _hostGapReason(FitFactor f) {
  if (f.key == 'commute') {
    return "We couldn't work this out yet";
  }
  if (f.key == 'household' && f.gapSide == 'rule') {
    return 'Your home welcomes any household';
  }
  if (f.key == 'parking' && f.gapSide == 'rule') {
    return "They don't need parking";
  }
  return switch (f.gapSide) {
    'seeker' => 'Not shared yet',
    'home' => 'Not on your listing yet',
    'both' => 'Not shared by either of you yet',
    _ => 'Not counted yet',
  };
}

String? _hostReason(FitFactor f) {
  final mine = f.rawMine;
  final theirs = f.rawTheirs;
  if (hostRuleMissPhrase(f) case final why?) {
    return "Doesn't meet one of your rules: $why";
  }
  switch (f.key) {
    case 'budget':
      return switch (f.state) {
        'full' => 'Comfortably within your rent',
        'partial' =>
          (f.credit ?? 0) >= 0.4
              ? 'Their budget is a little short of your rent'
              : 'Their budget falls short of your rent',
        _ => 'Their budget is well short of your rent',
      };
    case 'location':
      final place = _text(theirs);
      return switch (f.state) {
        'full' when place.isNotEmpty => 'Looking in $place, where your home is',
        'partial' when place.isNotEmpty =>
          'Looking in this city, but not in $place',
        'full' => 'Looking in the area where your home is',
        'partial' => 'Looking in this city, but in other areas',
        _ => 'Searching in another city',
      };
    case 'commute':
      return switch (f.state) {
        'full' => 'Close enough to their work',
        'partial' => "A little farther from work than they'd like",
        _ => "Farther from work than they'd like",
      };
    case 'move_in':
      final when = _monthYear(mine);
      if (when == null) {
        return null;
      }
      return switch (f.state) {
        'full' => 'Plans to move in $when, right when your home is free',
        'partial' =>
          'Plans to move in $when, a little before your home is free',
        _ => 'Plans to move in $when, well before your home is free',
      };
    case 'property_type':
      if (f.state == 'full') {
        return 'Looking for a home like yours';
      }
      final noun = _homeNoun(theirs);
      return noun == null
          ? 'Looking for something different from your home'
          : 'Looking for something other than $noun';
    case 'bhk':
      final size = _bhkOf(theirs);
      if (f.state == 'full') {
        return size == null
            ? 'Wants a size like your home'
            : 'Wants a $size, just like yours';
      }
      if (f.state == 'partial') {
        return (f.credit ?? 0) >= 0.6
            ? 'Your home is a little bigger than they asked for'
            : 'Your home is a little smaller than they asked for';
      }
      return 'Wants a different size from your home';
    case 'furnishing':
      final have = _furnish(theirs);
      final wanted = _list(mine);
      if (have == null) {
        return null;
      }
      if (f.state == 'full') {
        return wanted.contains(_text(theirs))
            ? 'Wants it $have, just like yours'
            : 'Your home comes $have, more than they asked for';
      }
      if (f.state == 'partial') {
        return (f.credit ?? 0) >= 0.6
            ? 'Your home comes $have, though they wanted it unfurnished'
            : "Your home is less furnished than they'd like";
      }
      final names = wanted.map((w) => _furnish(w) ?? w).join(' or ');
      return names.isEmpty
          ? 'Wants a different setup from your home'
          : 'Wants it $names, but yours is $have';
    case 'food':
      final diet = _text(mine);
      if (f.state == 'full') {
        if (diet == 'non_veg') {
          return 'Eats non-veg, which your home allows';
        }
        final label = switch (diet) {
          'veg' => 'Vegetarian',
          'vegan' => 'Vegan',
          'jain' => 'Jain',
          _ => null,
        };
        if (label == null) {
          return diet == 'eggetarian'
              ? 'Eats eggs, and that works at your home'
              : null;
        }
        return theirs == false
            ? '$label, just as you prefer'
            : '$label, so no clash at your home';
      }
      return "Eats non-veg, and your listing doesn't say it's allowed";
    case 'pets':
      final own = _text(mine);
      if (f.state == 'full') {
        return own == 'none' || own.isEmpty
            ? 'No pets to worry about'
            : 'Has ${_petNoun(own)}, and your home welcomes pets';
      }
      return "Has ${_petNoun(own)}, and your listing doesn't say pets are welcome";
    case 'household':
      if (f.state == 'full') {
        final who = switch (_text(mine)) {
          'single' => 'Single',
          'couple' => 'A couple',
          'family' => 'A family',
          'friends_group' => 'A group of friends',
          _ => null,
        };
        return who == null
            ? 'Just the kind of household you prefer'
            : '$who, just the kind of household you prefer';
      }
      return null;
    case 'amenities':
      final n = _int(mine);
      if (n == null || n <= 0) {
        return null;
      }
      final got = ((f.credit ?? 0) * n).round();
      if (f.state == 'full') {
        return n == 1
            ? "Your home has the amenity they're after"
            : "Your home has all $n amenities they're after";
      }
      if (f.state == 'partial') {
        return "Your home has $got of the $n amenities they're after";
      }
      return n == 1
          ? "Your home doesn't have the amenity they're after"
          : "Your home has none of the $n amenities they're after";
    case 'parking':
      final want = _parking(_text(mine));
      final have = _text(theirs);
      if (want.isEmpty) {
        return null;
      }
      if (f.state == 'full') {
        return 'Your parking suits their $want';
      }
      return have.isEmpty || have == 'none'
          ? "They'd like $want parking, and your home has none"
          : "They'd like $want parking, and your home has ${_parking(have)} parking only";
  }
  return null;
}

/// "2027-01" becomes "Jan 2027". Null for anything else.
String? _monthYear(Object? v) {
  final m = RegExp(r'^(\d{4})-(\d{2})').firstMatch(_text(v));
  if (m == null) {
    return null;
  }
  final month = int.parse(m.group(2)!);
  if (month < 1 || month > 12) {
    return null;
  }
  const names = [
    'Jan',
    'Feb',
    'Mar',
    'Apr',
    'May',
    'Jun',
    'Jul',
    'Aug',
    'Sep',
    'Oct',
    'Nov',
    'Dec',
  ];
  return '${names[month - 1]} ${m.group(1)}';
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

String _mins(int n) => n == 1 ? '1 minute' : '$n minutes';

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
