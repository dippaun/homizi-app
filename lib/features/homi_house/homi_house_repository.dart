import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:homizi/features/homi_house/homi_house_models.dart';
import 'package:homizi/features/session/session_controller.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// A sentence the person can act on. Thrown by every Homi House call.
class HomiHouseFailure implements Exception {
  const HomiHouseFailure(this.message);

  final String message;

  @override
  String toString() => message;
}

const homiNotReadyMessage =
    'Homi House is being set up on the server. Try again in a little while.';

const homiInviteLimitMessage =
    'You have sent 10 house invites today. You can send more tomorrow.';

/// The sentence to show for a Homi House server error.
String homiErrorText({required String? code, required String message}) {
  // The server allows 10 house invites a day.
  if (message == 'daily_limit') {
    return homiInviteLimitMessage;
  }
  if (code == 'PGRST202' ||
      message.contains('Could not find the function') ||
      message.contains('does not exist')) {
    return homiNotReadyMessage;
  }
  if (code == '23514' || code == '22P02') {
    return 'Check the name, city and rent, then try again.';
  }
  // Our own functions raise plain sentences.
  return message.isEmpty ? 'That did not work. Try again.' : message;
}

/// Reads and changes Homi Houses through the database functions. Without a
/// Supabase project (the sample build) it keeps one sample house in memory.
class HomiHouseRepository {
  HomiHouseRepository([SupabaseClient? client]) : _given = client;

  final SupabaseClient? _given;

  SupabaseClient? get _client {
    if (_given != null) {
      return _given;
    }
    try {
      return Supabase.instance.client;
    } on Object {
      return null;
    }
  }

  bool get _sample => _client == null;
  static HomiHouse? _sampleMine;

  Future<HomiHouse?> _call(String fn, [Map<String, dynamic>? params]) async {
    final client = _client!;
    try {
      final raw = await client.rpc<dynamic>(fn, params: params);
      if (raw is Map) {
        return HomiHouse.fromJson(Map<String, dynamic>.from(raw));
      }
      return null;
    } on PostgrestException catch (error) {
      throw HomiHouseFailure(_say(error));
    }
  }

  String _say(PostgrestException error) =>
      homiErrorText(code: error.code, message: error.message);

  Future<HomiHouse?> mine() async {
    if (_sample) {
      return _sampleMine;
    }
    if (_client!.auth.currentUser == null) {
      return null;
    }
    try {
      return await _call('my_homi_house');
    } on HomiHouseFailure catch (error) {
      // No house yet, or the server part is not set up: show create / join
      // instead of retrying forever.
      debugPrint('my_homi_house: ${error.message}');
      return null;
    }
  }

  Future<HomiHouse?> view(String houseId) async {
    if (_sample) {
      return sampleOpenHouses().where((h) => h.id == houseId).firstOrNull ??
          (_sampleMine?.id == houseId ? _sampleMine : null);
    }
    return _call('homi_house_view', {'p_house': houseId});
  }

  Future<List<HomiHouse>> openIn(String city) async {
    if (_sample) {
      return sampleOpenHouses();
    }
    if (city.trim().isEmpty || _client!.auth.currentUser == null) {
      return const [];
    }
    try {
      final raw = await _client!.rpc<dynamic>(
        'list_open_homi_houses',
        params: {'p_city': city.trim(), 'p_limit': 20},
      );
      return [
        if (raw is List)
          for (final row in raw)
            if (row is Map) HomiHouse.fromJson(Map<String, dynamic>.from(row)),
      ];
    } on Object catch (error) {
      debugPrint('list_open_homi_houses: $error');
      return const [];
    }
  }

  Future<HomiHouse> create({
    required String name,
    required String layout,
    required String city,
    String? locality,
    int? rentPerBed,
  }) async {
    if (_sample) {
      return _sampleMine = sampleHouse(
        id: 'sample-mine',
        name: name,
        layout: layout,
        city: city,
        locality: locality,
        rent: rentPerBed,
        code: 'K7P2QX',
        mine: true,
      );
    }
    final house = await _call('create_homi_house', {
      'p_name': name,
      'p_layout': layout,
      'p_city': city,
      'p_locality': locality,
      'p_rent_per_bed_inr': rentPerBed,
    });
    if (house == null) {
      throw const HomiHouseFailure('The house was not made. Try again.');
    }
    return house;
  }

  Future<HomiHouse> join(String code) async {
    if (_sample) {
      return _sampleMine = sampleOpenHouses().first;
    }
    final house = await _call('join_homi_house', {'p_code': code});
    if (house == null) {
      throw const HomiHouseFailure(
        'That code did not match a Homi House. Check the 6 letters and numbers.',
      );
    }
    return house;
  }

  Future<HomiHouse?> addBed(String roomId) =>
      _sample ? _sampleEdit() : _call('homi_add_bed', {'p_room': roomId});
  Future<HomiHouse?> removeBed(String bedId) =>
      _sample ? _sampleEdit() : _call('homi_remove_bed', {'p_bed': bedId});
  Future<HomiHouse?> takeBed(String bedId) =>
      _sample ? _sampleEdit() : _call('homi_take_bed', {'p_bed': bedId});
  Future<HomiHouse?> leaveBed(String houseId) =>
      _sample ? _sampleEdit() : _call('homi_leave_bed', {'p_house': houseId});
  Future<HomiHouse?> setListed(String houseId, bool listed) => _sample
      ? _sampleEdit()
      : _call('homi_set_listed', {'p_house': houseId, 'p_listed': listed});

  Future<void> leave(String houseId) async {
    if (_sample) {
      _sampleMine = null;
      return;
    }
    try {
      await _client!.rpc<dynamic>(
        'leave_homi_house',
        params: {'p_house': houseId},
      );
    } on PostgrestException catch (error) {
      throw HomiHouseFailure(_say(error));
    }
  }

  Future<HomiHouse?> _sampleEdit() async => _sampleMine;

  /// Rent day (1 to 28, or null), the reminder and the house rules. Only the
  /// house's maker can save them.
  Future<HomiHouse?> setDetails(
    String houseId, {
    required int? rentDueDay,
    required bool remind,
    required List<String> rules,
  }) => _sample
      ? _sampleEdit()
      : _call('homi_set_house_details', {
          'p_house': houseId,
          'p_rent_due_day': rentDueDay,
          'p_rent_remind': remind,
          'p_rules': rules,
        });

  /// The house chat, oldest first. Empty in the sample build or before the
  /// database has the chat (never sample messages).
  Future<List<HomiHouseMessage>> chat(String houseId) async {
    if (_sample) {
      return const [];
    }
    try {
      final raw = await _client!.rpc<dynamic>(
        'homi_house_chat',
        params: {'p_house': houseId},
      );
      return [
        for (final row in (raw is List ? raw : const []))
          if (row is Map)
            HomiHouseMessage.fromJson(Map<String, dynamic>.from(row)),
      ];
    } on PostgrestException catch (error) {
      if (error.code == '42883' || error.code == 'PGRST202') {
        return const [];
      }
      throw HomiHouseFailure(_say(error));
    }
  }

  /// Sends [body] to everyone in the house.
  Future<void> sendMessage(String houseId, String body) async {
    if (_sample) {
      return;
    }
    try {
      await _client!.rpc<dynamic>(
        'homi_send_house_message',
        params: {'p_house': houseId, 'p_body': body},
      );
    } on PostgrestException catch (error) {
      throw HomiHouseFailure(_say(error));
    }
  }

  /// HOMIZI people whose name matches [query] (2 letters or more).
  Future<List<HomiPerson>> searchPeople(String query) async {
    final q = query.trim();
    if (q.length < 2) {
      return const [];
    }
    if (_sample) {
      return [
        for (final (id, name) in const [
          ('s-aditi', 'Aditi Rao'),
          ('s-kabir', 'Kabir Shah'),
          ('s-meera', 'Meera Iyer'),
        ])
          if (name.toLowerCase().contains(q.toLowerCase()))
            HomiPerson(userId: id, name: name, city: 'Pune'),
      ];
    }
    try {
      final raw = await _client!.rpc<dynamic>(
        'search_homi_people',
        params: {'p_query': q, 'p_limit': 20},
      );
      return [
        if (raw is List)
          for (final row in raw)
            if (row is Map) HomiPerson.fromJson(Map<String, dynamic>.from(row)),
      ];
    } on PostgrestException catch (error) {
      throw HomiHouseFailure(_say(error));
    }
  }

  Future<HomiHouse?> invite(String bedId, String userId) => _sample
      ? _sampleEdit()
      : _call('homi_invite', {'p_bed': bedId, 'p_user': userId});

  Future<HomiHouse?> cancelInvite(String inviteId) => _sample
      ? _sampleEdit()
      : _call('homi_cancel_invite', {'p_invite': inviteId});

  /// Invites waiting for the signed-in person.
  Future<List<HomiIncomingInvite>> myInvites() async {
    if (_sample || _client!.auth.currentUser == null) {
      return const [];
    }
    try {
      final raw = await _client!.rpc<dynamic>('my_homi_invites');
      return [
        if (raw is List)
          for (final row in raw)
            if (row is Map)
              HomiIncomingInvite.fromJson(Map<String, dynamic>.from(row)),
      ];
    } on Object catch (error) {
      debugPrint('my_homi_invites: $error');
      return const [];
    }
  }

  /// Accept (join and take the bed) or decline an invite.
  Future<HomiHouse?> respond(String inviteId, {required bool accept}) async {
    if (_sample) {
      return null;
    }
    try {
      final raw = await _client!.rpc<dynamic>(
        'respond_homi_invite',
        params: {'p_invite': inviteId, 'p_accept': accept},
      );
      return raw is Map
          ? HomiHouse.fromJson(Map<String, dynamic>.from(raw))
          : null;
    } on PostgrestException catch (error) {
      throw HomiHouseFailure(_say(error));
    }
  }
}

/// Homi House invites waiting for the signed-in person.
final myHomiInvitesProvider =
    FutureProvider.autoDispose<List<HomiIncomingInvite>>((ref) {
      ref.watch(sessionProvider.select((s) => s.userId));
      return ref.watch(homiHouseRepositoryProvider).myInvites();
    });

final homiHouseRepositoryProvider = Provider<HomiHouseRepository>(
  (ref) => HomiHouseRepository(),
);

/// The signed-in person's own house. Null when they have none yet.
final myHomiHouseProvider = FutureProvider.autoDispose<HomiHouse?>((ref) {
  ref.watch(sessionProvider.select((s) => s.userId));
  return ref.watch(homiHouseRepositoryProvider).mine();
});

/// Listed houses with an open bed in [city].
final openHomiHousesProvider = FutureProvider.autoDispose
    .family<List<HomiHouse>, String>((ref, city) {
      ref.watch(sessionProvider.select((s) => s.userId));
      return ref.watch(homiHouseRepositoryProvider).openIn(city);
    });

/// One house by id, for the house page.
final homiHouseProvider = FutureProvider.autoDispose.family<HomiHouse?, String>(
  (ref, id) => ref.watch(homiHouseRepositoryProvider).view(id),
  // A missing or hidden house is an answer, not a reason to keep retrying.
  retry: (_, _) => null,
);

/// Sample houses for the build with no server. Fictional people.
List<HomiHouse> sampleOpenHouses() => [
  sampleHouse(
    id: 'sample-kothrud',
    name: 'Kothrud 2 BHK',
    layout: '2bhk',
    city: 'Pune',
    locality: 'Kothrud',
    rent: 9500,
    people: const [
      ('s-rohan', 'Rohan Kulkarni'),
      ('s-aditya', 'Aditya Joshi'),
      ('s-neha', 'Neha Deshpande'),
    ],
    bedsPerBedroom: 2,
  ),
  sampleHouse(
    id: 'sample-baner',
    name: 'Baner 3 BHK',
    layout: '3bhk',
    city: 'Pune',
    locality: 'Baner',
    rent: 11000,
    people: const [('s-priya', 'Priya Nair'), ('s-sana', 'Sana Shaikh')],
  ),
];

HomiHouse sampleHouse({
  required String id,
  required String name,
  required String layout,
  required String city,
  String? locality,
  int? rent,
  String? code,
  bool mine = false,
  List<(String, String)> people = const [],
  int bedsPerBedroom = 1,
}) {
  const plans = {
    '1rk': [
      ('bedroom', 'Room', 0, 0, 100, 60),
      ('kitchen', 'Kitchen', 0, 60, 60, 40),
      ('bathroom', 'Bathroom', 60, 60, 40, 40),
    ],
    '1bhk': [
      ('bedroom', 'Bedroom 1', 0, 0, 50, 55),
      ('hall', 'Hall', 50, 0, 50, 55),
      ('kitchen', 'Kitchen', 0, 55, 60, 45),
      ('bathroom', 'Bathroom', 60, 55, 40, 45),
    ],
    '2bhk': [
      ('bedroom', 'Bedroom 1', 0, 0, 50, 45),
      ('bedroom', 'Bedroom 2', 50, 0, 50, 45),
      ('hall', 'Hall', 0, 45, 60, 55),
      ('kitchen', 'Kitchen', 60, 45, 40, 30),
      ('bathroom', 'Bathroom', 60, 75, 40, 25),
    ],
    '3bhk': [
      ('bedroom', 'Bedroom 1', 0, 0, 34, 45),
      ('bedroom', 'Bedroom 2', 34, 0, 33, 45),
      ('bedroom', 'Bedroom 3', 67, 0, 33, 45),
      ('hall', 'Hall', 0, 45, 60, 55),
      ('kitchen', 'Kitchen', 60, 45, 40, 30),
      ('bathroom', 'Bathroom', 60, 75, 40, 25),
    ],
    '4bhk': [
      ('bedroom', 'Bedroom 1', 0, 0, 25, 45),
      ('bedroom', 'Bedroom 2', 25, 0, 25, 45),
      ('bedroom', 'Bedroom 3', 50, 0, 25, 45),
      ('bedroom', 'Bedroom 4', 75, 0, 25, 45),
      ('hall', 'Hall', 0, 45, 60, 55),
      ('kitchen', 'Kitchen', 60, 45, 40, 30),
      ('bathroom', 'Bathroom', 60, 75, 40, 25),
    ],
  };
  final who = [...people];
  if (mine) {
    who.insert(0, ('me', 'You'));
  }
  var p = 0;
  final rooms = <HomiRoom>[];
  for (final (kind, label, x, y, w, h) in plans[layout] ?? plans['2bhk']!) {
    p++;
    final beds = <HomiBed>[
      if (kind == 'bedroom')
        for (var b = 1; b <= bedsPerBedroom; b++)
          HomiBed(
            id: '$id-$p-$b',
            position: b,
            occupant: who.isEmpty
                ? null
                : (() {
                    final (uid, n) = who.removeAt(0);
                    return HomiOccupant(userId: uid, name: n);
                  })(),
          ),
    ];
    rooms.add(
      HomiRoom(
        id: '$id-r$p',
        kind: kind,
        label: label,
        position: p,
        x: x,
        y: y,
        w: w,
        h: h,
        beds: beds,
      ),
    );
  }
  return HomiHouse(
    id: id,
    name: name,
    layout: layout,
    city: city,
    locality: locality,
    rentPerBedInr: rent,
    ownerUserId: mine ? 'me' : (people.isEmpty ? '' : people.first.$1),
    joinCode: code,
    // New houses start hidden; the server decides, the sample copies it.
    listed: !mine,
    rooms: rooms,
    memberIds: [if (mine) 'me', for (final person in people) person.$1],
  );
}
