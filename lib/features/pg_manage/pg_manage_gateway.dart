import 'package:homizi/core/supabase/missing_relation.dart';
import 'package:homizi/features/pg_manage/pg_manage_models.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// Rooms, beds, residents, rent and issues of one PG the owner hosts.
abstract class PgManageGateway {
  Future<List<PgRoom>> rooms(String propertyId);

  Future<void> addRoom(
    String propertyId, {
    required String label,
    required int sharing,
    required int rentPerBedInr,
    int? floor,
    List<String> amenities = const [],
  });

  Future<void> allocate(
    String bedId, {
    required String name,
    required DateTime moveInOn,
    required int depositInr,
    String? userId,
  });

  /// New rent for one bed, per room id.
  Future<void> updateRents(Map<String, int> rentByRoomId);

  Future<void> vacate(
    PgBed bed, {
    required DateTime moveOutOn,
    required int refundInr,
  });

  Future<List<PgRentRow>> rent(List<PgRoom> rooms, DateTime month);

  Future<void> markPaid(PgRentRow row, DateTime month, DateTime paidOn);

  Future<List<PgIssue>> issues(String propertyId);

  Future<void> setIssueStatus(String issueId, String status);
}

/// Live gateway on the PG tables.
class SupabasePgManageGateway implements PgManageGateway {
  SupabasePgManageGateway(this._client);

  final SupabaseClient _client;

  static const _notReady =
      'Rooms and beds are not switched on for this account yet. Try again later.';

  Future<T> _guard<T>(Future<T> Function() call) async {
    try {
      return await call();
    } on PostgrestException catch (error) {
      if (isMissingRelation(error)) {
        throw const PgManageFailure(_notReady);
      }
      if (error.code == '23505') {
        throw const PgManageFailure('Someone already lives in that bed.');
      }
      if (error.code == '42501') {
        throw const PgManageFailure('Only the PG owner can change this.');
      }
      throw const PgManageFailure('That did not save. Try again.');
    } on PgManageFailure {
      rethrow;
    } on Object {
      throw const PgManageFailure('Check the connection and try again.');
    }
  }

  @override
  Future<List<PgRoom>> rooms(String propertyId) => _guard(() async {
    final rows = await _client
        .from('pg_rooms')
        .select(
          'id, label, sharing, rent_per_bed_inr, floor, amenities, '
          'pg_beds(id, label, status, pg_tenancies(id, tenant_name, '
          'tenant_user_id, move_in_on, move_out_on, deposit_inr))',
        )
        .eq('property_id', propertyId)
        .order('label');
    return [for (final row in rows) _room(row)];
  });

  static PgRoom _room(Map<String, dynamic> row) {
    final beds = [
      for (final bed in (row['pg_beds'] as List<dynamic>? ?? const []))
        _bed(bed as Map<String, dynamic>),
    ]..sort((a, b) => a.label.compareTo(b.label));
    return PgRoom(
      id: row['id'] as String,
      label: row['label'] as String? ?? '',
      sharing: (row['sharing'] as num?)?.toInt() ?? beds.length,
      rentPerBedInr: (row['rent_per_bed_inr'] as num?)?.toInt() ?? 0,
      floor: (row['floor'] as num?)?.toInt(),
      amenities: [
        for (final item in (row['amenities'] as List<dynamic>? ?? const []))
          '$item',
      ],
      beds: beds,
    );
  }

  static PgBed _bed(Map<String, dynamic> row) {
    PgResident? resident;
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    for (final t in (row['pg_tenancies'] as List<dynamic>? ?? const [])) {
      final tenancy = t as Map<String, dynamic>;
      // A move-out day still ahead means they gave notice and still live
      // here; on or before today they have left.
      final out = DateTime.tryParse(tenancy['move_out_on'] as String? ?? '');
      if (tenancy['move_out_on'] != null &&
          (out == null || !out.isAfter(today))) {
        continue;
      }
      resident = PgResident(
        tenancyId: tenancy['id'] as String,
        name: tenancy['tenant_name'] as String? ?? '',
        moveInOn:
            DateTime.tryParse(tenancy['move_in_on'] as String? ?? '') ??
            DateTime(2000),
        depositInr: (tenancy['deposit_inr'] as num?)?.toInt() ?? 0,
        userId: tenancy['tenant_user_id'] as String?,
        moveOutOn: out,
      );
    }
    return PgBed(
      id: row['id'] as String,
      label: row['label'] as String? ?? '',
      status: row['status'] as String? ?? 'open',
      resident: resident,
    );
  }

  @override
  Future<void> addRoom(
    String propertyId, {
    required String label,
    required int sharing,
    required int rentPerBedInr,
    int? floor,
    List<String> amenities = const [],
  }) => _guard(() async {
    final room = await _client
        .from('pg_rooms')
        .insert({
          'property_id': propertyId,
          'label': label,
          'sharing': sharing,
          'rent_per_bed_inr': rentPerBedInr,
          'floor': ?floor,
          'amenities': amenities,
        })
        .select('id')
        .single();
    await _client.from('pg_beds').insert([
      for (final bed in pgBedLabels(sharing))
        {'room_id': room['id'], 'label': bed},
    ]);
  });

  @override
  Future<void> allocate(
    String bedId, {
    required String name,
    required DateTime moveInOn,
    required int depositInr,
    String? userId,
  }) => _guard(() async {
    await _client.from('pg_tenancies').insert({
      'bed_id': bedId,
      'tenant_name': name,
      'move_in_on': pgDate(moveInOn),
      'deposit_inr': depositInr,
      'tenant_user_id': ?userId,
    });
    await _client
        .from('pg_beds')
        .update({'status': 'occupied'})
        .eq('id', bedId);
  });

  @override
  Future<void> vacate(
    PgBed bed, {
    required DateTime moveOutOn,
    required int refundInr,
  }) => _guard(() async {
    final resident = bed.resident;
    if (resident == null) {
      return;
    }
    await _client
        .from('pg_tenancies')
        .update({
          'move_out_on': pgDate(moveOutOn),
          'deposit_refund_inr': refundInr,
        })
        .eq('id', resident.tenancyId);
    // A move-out still ahead keeps the bed taken until that day.
    if (!pgIsAfterToday(moveOutOn)) {
      await _client
          .from('pg_beds')
          .update({'status': 'open'})
          .eq('id', bed.id);
    }
  });

  @override
  Future<void> updateRents(Map<String, int> rentByRoomId) => _guard(() async {
    for (final entry in rentByRoomId.entries) {
      await _client
          .from('pg_rooms')
          .update({'rent_per_bed_inr': entry.value})
          .eq('id', entry.key);
    }
  });

  @override
  Future<List<PgRentRow>> rent(List<PgRoom> rooms, DateTime month) =>
      _guard(() async {
        final living = <String, (PgRoom, PgResident)>{
          for (final room in rooms)
            for (final bed in room.beds)
              if (bed.resident != null)
                bed.resident!.tenancyId: (room, bed.resident!),
        };
        if (living.isEmpty) {
          return const <PgRentRow>[];
        }
        final rows = await _client
            .from('pg_rent_ledger')
            .select('tenancy_id, amount_inr, paid_on')
            .inFilter('tenancy_id', living.keys.toList())
            .eq('month', pgDate(pgMonthOf(month)));
        final byTenancy = {
          for (final row in rows) row['tenancy_id'] as String: row,
        };
        return [
          for (final entry in living.entries)
            PgRentRow(
              tenancyId: entry.key,
              residentName: entry.value.$2.name,
              roomLabel: entry.value.$1.label,
              amountInr:
                  (byTenancy[entry.key]?['amount_inr'] as num?)?.toInt() ??
                  entry.value.$1.rentPerBedInr,
              paidOn: DateTime.tryParse(
                byTenancy[entry.key]?['paid_on'] as String? ?? '',
              ),
            ),
        ];
      });

  @override
  Future<void> markPaid(PgRentRow row, DateTime month, DateTime paidOn) =>
      _guard(() async {
        await _client.from('pg_rent_ledger').upsert({
          'tenancy_id': row.tenancyId,
          'month': pgDate(pgMonthOf(month)),
          'amount_inr': row.amountInr,
          'paid_on': pgDate(paidOn),
        }, onConflict: 'tenancy_id,month');
      });

  @override
  Future<List<PgIssue>> issues(String propertyId) => _guard(() async {
    final rows = await _client
        .from('pg_issues')
        .select('id, title, details, status, created_at')
        .eq('property_id', propertyId)
        .order('created_at', ascending: false);
    return [
      for (final row in rows)
        PgIssue(
          id: row['id'] as String,
          title: row['title'] as String? ?? '',
          details: row['details'] as String?,
          status: row['status'] as String? ?? 'open',
          createdAt:
              DateTime.tryParse(row['created_at'] as String? ?? '') ??
              DateTime(2000),
        ),
    ];
  });

  @override
  Future<void> setIssueStatus(String issueId, String status) =>
      _guard(() async {
        await _client
            .from('pg_issues')
            .update({'status': status})
            .eq('id', issueId);
      });
}

/// Rooms kept on this device, for builds without the database.
class LocalPgManageGateway implements PgManageGateway {
  final _rooms = <String, List<PgRoom>>{};
  final _paid = <String, DateTime>{};
  final _issues = <String, List<PgIssue>>{};
  var _next = 0;

  String _id(String kind) => '$kind-${_next++}';

  @override
  Future<List<PgRoom>> rooms(String propertyId) async =>
      List.unmodifiable(_rooms[propertyId] ?? const <PgRoom>[]);

  @override
  Future<void> addRoom(
    String propertyId, {
    required String label,
    required int sharing,
    required int rentPerBedInr,
    int? floor,
    List<String> amenities = const [],
  }) async {
    final room = PgRoom(
      id: _id('room'),
      label: label,
      sharing: sharing,
      rentPerBedInr: rentPerBedInr,
      floor: floor,
      amenities: amenities,
      beds: [
        for (final bed in pgBedLabels(sharing))
          PgBed(id: _id('bed'), label: bed, status: 'open'),
      ],
    );
    (_rooms[propertyId] ??= []).add(room);
  }

  void _replaceBed(String bedId, PgBed Function(PgBed bed) change) {
    for (final rooms in _rooms.values) {
      for (var r = 0; r < rooms.length; r++) {
        final room = rooms[r];
        final beds = [
          for (final bed in room.beds) bed.id == bedId ? change(bed) : bed,
        ];
        rooms[r] = PgRoom(
          id: room.id,
          label: room.label,
          sharing: room.sharing,
          rentPerBedInr: room.rentPerBedInr,
          floor: room.floor,
          amenities: room.amenities,
          beds: beds,
        );
      }
    }
  }

  @override
  Future<void> allocate(
    String bedId, {
    required String name,
    required DateTime moveInOn,
    required int depositInr,
    String? userId,
  }) async {
    _replaceBed(bedId, (bed) {
      if (bed.isOccupied) {
        throw const PgManageFailure('Someone already lives in that bed.');
      }
      return PgBed(
        id: bed.id,
        label: bed.label,
        status: 'occupied',
        resident: PgResident(
          tenancyId: _id('tenancy'),
          name: name,
          moveInOn: moveInOn,
          depositInr: depositInr,
          userId: userId,
        ),
      );
    });
  }

  @override
  Future<void> vacate(
    PgBed bed, {
    required DateTime moveOutOn,
    required int refundInr,
  }) async {
    _replaceBed(bed.id, (old) {
      final resident = old.resident;
      if (pgIsAfterToday(moveOutOn) && resident != null) {
        return PgBed(
          id: old.id,
          label: old.label,
          status: old.status,
          resident: PgResident(
            tenancyId: resident.tenancyId,
            name: resident.name,
            moveInOn: resident.moveInOn,
            depositInr: resident.depositInr,
            userId: resident.userId,
            moveOutOn: moveOutOn,
          ),
        );
      }
      return PgBed(id: old.id, label: old.label, status: 'open');
    });
  }

  @override
  Future<void> updateRents(Map<String, int> rentByRoomId) async {
    for (final rooms in _rooms.values) {
      for (var r = 0; r < rooms.length; r++) {
        final room = rooms[r];
        final rent = rentByRoomId[room.id];
        if (rent == null) {
          continue;
        }
        rooms[r] = PgRoom(
          id: room.id,
          label: room.label,
          sharing: room.sharing,
          rentPerBedInr: rent,
          floor: room.floor,
          amenities: room.amenities,
          beds: room.beds,
        );
      }
    }
  }

  @override
  Future<List<PgRentRow>> rent(List<PgRoom> rooms, DateTime month) async {
    final key = pgDate(pgMonthOf(month));
    return [
      for (final room in rooms)
        for (final bed in room.beds)
          if (bed.resident != null)
            PgRentRow(
              tenancyId: bed.resident!.tenancyId,
              residentName: bed.resident!.name,
              roomLabel: room.label,
              amountInr: room.rentPerBedInr,
              paidOn: _paid['${bed.resident!.tenancyId}|$key'],
            ),
    ];
  }

  @override
  Future<void> markPaid(PgRentRow row, DateTime month, DateTime paidOn) async {
    _paid['${row.tenancyId}|${pgDate(pgMonthOf(month))}'] = paidOn;
  }

  @override
  Future<List<PgIssue>> issues(String propertyId) async =>
      List.unmodifiable(_issues[propertyId] ?? const <PgIssue>[]);

  /// Adds an issue, for tests and the offline build.
  void addIssue(String propertyId, PgIssue issue) {
    (_issues[propertyId] ??= []).add(issue);
  }

  @override
  Future<void> setIssueStatus(String issueId, String status) async {
    for (final list in _issues.values) {
      for (var i = 0; i < list.length; i++) {
        final issue = list[i];
        if (issue.id == issueId) {
          list[i] = PgIssue(
            id: issue.id,
            title: issue.title,
            details: issue.details,
            status: status,
            createdAt: issue.createdAt,
          );
        }
      }
    }
  }
}
