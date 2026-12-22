/// Virtual Homi House: a flat drawn as a plan, with a pin on every bed.
/// Everything comes from the database (`20261215040000_homi_house.sql`).
library;

class HomiOccupant {
  const HomiOccupant({
    required this.userId,
    required this.name,
    this.avatarPath,
  });

  factory HomiOccupant.fromJson(Map<String, dynamic> json) => HomiOccupant(
    userId: json['user_id']?.toString() ?? '',
    name: (json['name']?.toString() ?? '').trim(),
    avatarPath: (json['avatar_path']?.toString() ?? '').trim().isEmpty
        ? null
        : json['avatar_path'].toString().trim(),
  );

  final String userId;
  final String name;
  final String? avatarPath;

  String get firstName {
    final parts = name.trim().split(RegExp(r'\s+'));
    return parts.isEmpty || parts.first.isEmpty ? 'Member' : parts.first;
  }
}

class HomiBed {
  const HomiBed({required this.id, required this.position, this.occupant});

  factory HomiBed.fromJson(Map<String, dynamic> json) {
    final who = json['occupant'];
    return HomiBed(
      id: json['id']?.toString() ?? '',
      position: _int(json['position']),
      occupant: who is Map
          ? HomiOccupant.fromJson(Map<String, dynamic>.from(who))
          : null,
    );
  }

  final String id;
  final int position;
  final HomiOccupant? occupant;

  bool get open => occupant == null;
}

class HomiRoom {
  const HomiRoom({
    required this.id,
    required this.kind,
    required this.label,
    required this.position,
    required this.x,
    required this.y,
    required this.w,
    required this.h,
    this.beds = const [],
  });

  factory HomiRoom.fromJson(Map<String, dynamic> json) => HomiRoom(
    id: json['id']?.toString() ?? '',
    kind: json['kind']?.toString() ?? 'bedroom',
    label: json['label']?.toString() ?? '',
    position: _int(json['position']),
    x: _int(json['x']),
    y: _int(json['y']),
    w: _int(json['w'], 10),
    h: _int(json['h'], 10),
    beds: [
      for (final bed in (json['beds'] as List? ?? const []))
        if (bed is Map) HomiBed.fromJson(Map<String, dynamic>.from(bed)),
    ],
  );

  final String id;

  /// bedroom, hall, kitchen, bathroom or balcony.
  final String kind;
  final String label;
  final int position;

  /// Place on the plan, in percent of its width and height.
  final int x;
  final int y;
  final int w;
  final int h;
  final List<HomiBed> beds;

  bool get takesBeds => kind == 'bedroom' || kind == 'hall';
}

class HomiHouse {
  const HomiHouse({
    required this.id,
    required this.name,
    required this.layout,
    required this.city,
    required this.ownerUserId,
    required this.rooms,
    this.locality,
    this.rentPerBedInr,
    this.joinCode,
    this.listed = true,
    this.memberIds = const [],
    this.invites = const [],
    this.rentDueDay,
    this.rentRemind = false,
    this.houseRules = const [],
  });

  factory HomiHouse.fromJson(Map<String, dynamic> json) => HomiHouse(
    id: json['id']?.toString() ?? '',
    name: json['name']?.toString() ?? '',
    layout: json['layout']?.toString() ?? '2bhk',
    city: json['city']?.toString() ?? '',
    locality: (json['locality']?.toString() ?? '').trim().isEmpty
        ? null
        : json['locality'].toString(),
    rentPerBedInr: json['rent_per_bed_inr'] is num
        ? (json['rent_per_bed_inr'] as num).round()
        : null,
    ownerUserId: json['owner_user_id']?.toString() ?? '',
    joinCode: (json['join_code']?.toString() ?? '').isEmpty
        ? null
        : json['join_code'].toString(),
    // Hidden unless the server says it is shown.
    listed: json['is_listed'] == true,
    rooms: [
      for (final room in (json['rooms'] as List? ?? const []))
        if (room is Map) HomiRoom.fromJson(Map<String, dynamic>.from(room)),
    ]..sort((a, b) => a.position.compareTo(b.position)),
    memberIds: [
      for (final m in (json['members'] as List? ?? const []))
        if (m is Map && m['user_id'] != null) m['user_id'].toString(),
    ],
    invites: [
      for (final i in (json['invites'] as List? ?? const []))
        if (i is Map) HomiInvite.fromJson(Map<String, dynamic>.from(i)),
    ],
    // Empty until the house's maker saves them (20261223020000).
    rentDueDay: json['rent_due_day'] is num
        ? (json['rent_due_day'] as num).round()
        : null,
    rentRemind: json['rent_remind'] == true,
    houseRules: [
      for (final rule in (json['house_rules'] as List? ?? const []))
        if ('$rule'.trim().isNotEmpty) '$rule'.trim(),
    ],
  );

  final String id;
  final String name;
  final String layout;
  final String city;
  final String? locality;
  final int? rentPerBedInr;
  final String ownerUserId;

  /// Only members get the code.
  final String? joinCode;
  final bool listed;
  final List<HomiRoom> rooms;
  final List<String> memberIds;

  /// Pending invites (members only): who was asked for which bed.
  final List<HomiInvite> invites;

  /// Day of the month rent is due (1 to 28). Null when not set.
  final int? rentDueDay;

  /// Remind everyone two days before [rentDueDay].
  final bool rentRemind;

  /// House rules the maker saved. Everyone in the house sees them.
  final List<String> houseRules;

  HomiInvite? inviteFor(String bedId) {
    for (final i in invites) {
      if (i.bedId == bedId) {
        return i;
      }
    }
    return null;
  }

  List<HomiBed> get beds => [for (final r in rooms) ...r.beds];
  int get bedsTotal => beds.length;
  int get bedsOpen => beds.where((b) => b.open).length;
  List<HomiOccupant> get occupants => [
    for (final b in beds)
      if (b.occupant != null) b.occupant!,
  ];

  String get layoutLabel => homiLayoutLabel(layout);

  bool isOwner(String? userId) => userId != null && userId == ownerUserId;
  bool isMember(String? userId) => userId != null && memberIds.contains(userId);
  HomiBed? bedOf(String? userId) {
    for (final b in beds) {
      if (b.occupant?.userId == userId) {
        return b;
      }
    }
    return null;
  }
}

/// Someone a member asked to take a bed. Not in the house yet.
class HomiInvite {
  const HomiInvite({
    required this.id,
    required this.bedId,
    required this.userId,
    required this.name,
    this.avatarPath,
  });

  factory HomiInvite.fromJson(Map<String, dynamic> json) => HomiInvite(
    id: json['id']?.toString() ?? '',
    bedId: json['bed_id']?.toString() ?? '',
    userId: json['user_id']?.toString() ?? '',
    name: (json['name']?.toString() ?? '').trim(),
    avatarPath: (json['avatar_path']?.toString() ?? '').trim().isEmpty
        ? null
        : json['avatar_path'].toString().trim(),
  );

  final String id;
  final String bedId;
  final String userId;
  final String name;
  final String? avatarPath;

  String get firstName => name.split(RegExp(r'\s+')).first;
}

/// An invite waiting for the signed-in person.
class HomiIncomingInvite {
  const HomiIncomingInvite({
    required this.id,
    required this.house,
    required this.fromName,
    this.room,
    this.fromAvatarPath,
  });

  factory HomiIncomingInvite.fromJson(Map<String, dynamic> json) =>
      HomiIncomingInvite(
        id: json['id']?.toString() ?? '',
        room: json['room']?.toString(),
        fromName: json['from_name']?.toString() ?? 'A HOMIZI member',
        fromAvatarPath: json['from_avatar_path']?.toString(),
        house: HomiHouse.fromJson(
          Map<String, dynamic>.from(json['house'] as Map? ?? const {}),
        ),
      );

  final String id;
  final String? room;
  final String fromName;
  final String? fromAvatarPath;
  final HomiHouse house;
}

/// A HOMIZI person found by name, to invite.
class HomiPerson {
  const HomiPerson({
    required this.userId,
    required this.name,
    this.avatarPath,
    this.city,
  });

  factory HomiPerson.fromJson(Map<String, dynamic> json) => HomiPerson(
    userId: json['user_id']?.toString() ?? '',
    name: (json['name']?.toString() ?? '').trim(),
    avatarPath: json['avatar_path']?.toString(),
    city: json['city']?.toString(),
  );

  final String userId;
  final String name;
  final String? avatarPath;
  final String? city;
}

const homiLayouts = ['1rk', '1bhk', '2bhk', '3bhk', '4bhk'];

String homiLayoutLabel(String layout) => switch (layout) {
  '1rk' => '1 RK',
  '1bhk' => '1 BHK',
  '2bhk' => '2 BHK',
  '3bhk' => '3 BHK',
  '4bhk' => '4 BHK',
  _ => layout.toUpperCase(),
};

int _int(Object? value, [int fallback = 0]) =>
    value is num ? value.round() : int.tryParse('$value') ?? fallback;

/// One message in a Homi House chat.
class HomiHouseMessage {
  const HomiHouseMessage({
    required this.id,
    required this.senderId,
    required this.name,
    required this.body,
    required this.sentAt,
    this.avatarPath,
  });

  factory HomiHouseMessage.fromJson(Map<String, dynamic> json) =>
      HomiHouseMessage(
        id: json['id']?.toString() ?? '',
        senderId: json['sender_user_id']?.toString() ?? '',
        name: json['name']?.toString() ?? '',
        body: json['body']?.toString() ?? '',
        sentAt:
            DateTime.tryParse(json['created_at']?.toString() ?? '') ??
            DateTime.fromMillisecondsSinceEpoch(0),
        avatarPath: (json['avatar_path']?.toString() ?? '').isEmpty
            ? null
            : json['avatar_path'].toString(),
      );

  final String id;
  final String senderId;
  final String name;
  final String body;
  final DateTime sentAt;
  final String? avatarPath;
}
