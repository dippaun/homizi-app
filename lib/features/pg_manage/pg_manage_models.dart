/// A person living in one bed of a PG.
class PgResident {
  const PgResident({
    required this.tenancyId,
    required this.name,
    required this.moveInOn,
    required this.depositInr,
    this.userId,
    this.moveOutOn,
  });

  final String tenancyId;
  final String name;
  final DateTime moveInOn;
  final int depositInr;

  /// Set when they gave notice: the day they leave, still ahead.
  final DateTime? moveOutOn;

  bool get leaving => moveOutOn != null;

  /// Their HOMIZI account, when the owner picked one.
  final String? userId;
}

/// One bed. [resident] is set while someone lives in it.
class PgBed {
  const PgBed({
    required this.id,
    required this.label,
    required this.status,
    this.resident,
  });

  final String id;
  final String label;

  /// open, held, occupied or blocked.
  final String status;
  final PgResident? resident;

  bool get isOccupied => resident != null;

  /// Kept for someone who has not moved in yet.
  bool get isHeld => resident == null && status == 'held';
}

/// One room of a PG with its beds.
class PgRoom {
  const PgRoom({
    required this.id,
    required this.label,
    required this.sharing,
    required this.rentPerBedInr,
    required this.beds,
    this.floor,
    this.amenities = const [],
  });

  final String id;
  final String label;
  final int sharing;
  final int rentPerBedInr;
  final int? floor;
  final List<PgBed> beds;

  /// What the room has: attached_bath, ac, balcony, furnished, geyser, wifi.
  final List<String> amenities;
}

/// Rent for one resident in one month.
class PgRentRow {
  const PgRentRow({
    required this.tenancyId,
    required this.residentName,
    required this.roomLabel,
    required this.amountInr,
    this.paidOn,
  });

  final String tenancyId;
  final String residentName;
  final String roomLabel;
  final int amountInr;
  final DateTime? paidOn;

  bool get paid => paidOn != null;
}

/// Something a resident or the owner reported in the PG.
class PgIssue {
  const PgIssue({
    required this.id,
    required this.title,
    required this.status,
    required this.createdAt,
    this.details,
  });

  final String id;
  final String title;

  /// open, in_progress or resolved.
  final String status;
  final DateTime createdAt;
  final String? details;
}

/// A sentence the owner can act on. Thrown by every PG management call.
class PgManageFailure implements Exception {
  const PgManageFailure(this.message);

  final String message;

  @override
  String toString() => message;
}

/// Beds and occupancy across [rooms].
class PgOccupancy {
  const PgOccupancy({
    required this.beds,
    required this.occupied,
    this.held = 0,
    this.leaving = 0,
  });

  factory PgOccupancy.of(List<PgRoom> rooms) {
    var beds = 0;
    var occupied = 0;
    var held = 0;
    var leaving = 0;
    for (final room in rooms) {
      for (final bed in room.beds) {
        beds += 1;
        if (bed.isOccupied) {
          occupied += 1;
          if (bed.resident!.leaving) {
            leaving += 1;
          }
        } else if (bed.isHeld) {
          held += 1;
        }
      }
    }
    return PgOccupancy(
      beds: beds,
      occupied: occupied,
      held: held,
      leaving: leaving,
    );
  }

  final int beds;
  final int occupied;

  /// Empty beds kept for someone (status held).
  final int held;

  /// Residents who gave notice and leave on a day still ahead.
  final int leaving;

  int get open => beds - occupied;

  /// Empty beds nobody holds.
  int get free => beds - occupied - held;

  /// 0 to 100. Null when the PG has no beds yet.
  int? get percent => beds == 0 ? null : (occupied * 100 / beds).round();
}

/// Bed names for a room that sleeps [sharing]: A, B, C…
List<String> pgBedLabels(int sharing) => [
  for (var i = 0; i < sharing; i++) String.fromCharCode(65 + i),
];

/// The first day of the month [day] falls in.
DateTime pgMonthOf(DateTime day) => DateTime(day.year, day.month);

/// yyyy-mm-dd, as Postgres reads a date.
String pgDate(DateTime day) {
  final m = day.month.toString().padLeft(2, '0');
  final d = day.day.toString().padLeft(2, '0');
  return '${day.year}-$m-$d';
}

/// True when [day] is after today on this phone.
bool pgIsAfterToday(DateTime day) {
  final now = DateTime.now();
  return DateTime(
    day.year,
    day.month,
    day.day,
  ).isAfter(DateTime(now.year, now.month, now.day));
}
