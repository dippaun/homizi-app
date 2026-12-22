import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:homizi/core/format/inr.dart';
import 'package:homizi/core/l10n/translate.dart';
import 'package:homizi/core/theme/homizi_colors.dart';
import 'package:homizi/core/widgets/water_score.dart';
import 'package:homizi/features/pg_manage/pg_manage_gateway.dart';
import 'package:homizi/features/pg_manage/pg_manage_models.dart';
import 'package:homizi/features/pg_manage/pg_manage_providers.dart';
import 'package:homizi/ui/kit/kit.dart';

const _monthNames = [
  'January',
  'February',
  'March',
  'April',
  'May',
  'June',
  'July',
  'August',
  'September',
  'October',
  'November',
  'December',
];

/// Rooms, beds, residents, this month's rent and issues of one PG.
class PgManageScreen extends ConsumerStatefulWidget {
  const PgManageScreen({
    required this.propertyId,
    required this.title,
    this.today,
    super.key,
  });

  final String propertyId;
  final String title;

  /// Fixed date for tests. Null means the phone's date.
  final DateTime? today;

  @override
  ConsumerState<PgManageScreen> createState() => _PgManageScreenState();
}

class _PgManageScreenState extends ConsumerState<PgManageScreen> {
  List<PgRoom>? _rooms;
  List<PgRentRow> _rent = const [];
  List<PgIssue> _issues = const [];
  String? _error;
  var _busy = false;

  DateTime get _today => widget.today ?? DateTime.now();

  PgManageGateway get _gateway => ref.read(pgManageGatewayProvider);

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final rooms = await _gateway.rooms(widget.propertyId);
      final rent = await _gateway.rent(rooms, _today);
      final issues = await _gateway.issues(widget.propertyId);
      if (!mounted) {
        return;
      }
      setState(() {
        _rooms = rooms;
        _rent = rent;
        _issues = issues;
        _error = null;
      });
    } on PgManageFailure catch (error) {
      if (mounted) {
        setState(() => _error = error.message);
      }
    }
  }

  Future<void> _run(Future<void> Function() call, String done) async {
    setState(() => _busy = true);
    try {
      await call();
      await _load();
      _say(done);
    } on PgManageFailure catch (error) {
      _say(error.message);
    } finally {
      if (mounted) {
        setState(() => _busy = false);
      }
    }
  }

  void _say(String message) {
    if (!mounted) {
      return;
    }
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(homiziText(context, message))));
  }

  Future<void> _addRoom() async {
    final room = await showHomiziSheet<_NewRoom>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (context) => const _AddRoomSheet(),
    );
    if (room == null) {
      return;
    }
    await _run(
      () => _gateway.addRoom(
        widget.propertyId,
        label: room.label,
        sharing: room.sharing,
        rentPerBedInr: room.rentInr,
      ),
      'Room added',
    );
  }

  Future<void> _openBed(PgRoom room, PgBed bed) async {
    if (bed.resident != null) {
      final refund = await showHomiziSheet<int>(
        context: context,
        isScrollControlled: true,
        showDragHandle: true,
        builder: (context) => _ResidentSheet(room: room, bed: bed),
      );
      if (refund == null) {
        return;
      }
      await _run(
        () => _gateway.vacate(bed, moveOutOn: _today, refundInr: refund),
        'Bed is free again',
      );
      return;
    }
    final resident = await showHomiziSheet<_NewResident>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (context) => _AllocateSheet(room: room, bed: bed),
    );
    if (resident == null) {
      return;
    }
    await _run(
      () => _gateway.allocate(
        bed.id,
        name: resident.name,
        moveInOn: _today,
        depositInr: resident.depositInr,
      ),
      'Bed allocated',
    );
  }

  @override
  Widget build(BuildContext context) {
    final rooms = _rooms;
    return HandoffScaffold(
      scaffoldKey: const Key('pg-manage'),
      bar: HandoffBar(
        title: widget.title,
        onBack: () {
          if (context.canPop()) {
            context.pop();
          }
        },
      ),
      body: RefreshIndicator(
        onRefresh: _load,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 32),
          children: [
            if (_error != null)
              _Note(noteKey: const Key('pg-manage-error'), text: _error!)
            else if (rooms == null)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 40),
                child: Center(child: CircularProgressIndicator()),
              )
            else ...[
              _Summary(occupancy: PgOccupancy.of(rooms)),
              const SizedBox(height: 18),
              const _Heading('Rooms and beds'),
              if (rooms.isEmpty)
                const _Note(
                  noteKey: Key('pg-manage-no-rooms'),
                  text:
                      'No rooms yet. Add each room with how many share it and the rent for one bed.',
                ),
              for (final room in rooms) ...[
                _RoomCard(
                  room: room,
                  onBed: (bed) => _openBed(room, bed),
                ),
                const SizedBox(height: 10),
              ],
              HandoffCta(
                buttonKey: const Key('pg-manage-add-room'),
                label: 'Add a room',
                icon: Icons.add,
                busy: _busy,
                onPressed: _addRoom,
              ),
              const SizedBox(height: 22),
              _Heading(
                'Rent for ${_monthNames[_today.month - 1]} ${_today.year}',
              ),
              if (_rent.isEmpty)
                const _Note(
                  noteKey: Key('pg-manage-no-rent'),
                  text: 'Rent shows here once a bed has someone living in it.',
                ),
              for (final row in _rent)
                _RentTile(
                  row: row,
                  onPaid: _busy
                      ? null
                      : () => _run(
                          () => _gateway.markPaid(row, _today, _today),
                          'Marked paid',
                        ),
                ),
              const SizedBox(height: 22),
              const _Heading('Issues'),
              if (_issues.isEmpty)
                const _Note(
                  noteKey: Key('pg-manage-no-issues'),
                  text: 'No issues raised. Residents report problems here.',
                ),
              for (final issue in _issues)
                _IssueTile(
                  issue: issue,
                  onNext: _busy || issue.status == 'resolved'
                      ? null
                      : () => _run(
                          () => _gateway.setIssueStatus(
                            issue.id,
                            issue.status == 'open' ? 'in_progress' : 'resolved',
                          ),
                          'Issue updated',
                        ),
                ),
            ],
          ],
        ),
      ),
    );
  }
}

class _Summary extends StatelessWidget {
  const _Summary({required this.occupancy});

  final PgOccupancy occupancy;

  @override
  Widget build(BuildContext context) {
    return Row(
      key: const Key('pg-manage-summary'),
      children: [
        HomiziWaterScore(percent: occupancy.percent, size: 84, caption: 'full'),
        const SizedBox(width: 16),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                '${occupancy.occupied} of ${occupancy.beds} beds full',
                style: const TextStyle(
                  fontFamily: 'PlusJakartaSans',
                  fontSize: 20,
                  fontWeight: FontWeight.w800,
                  color: HomiziColors.ink,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                homiziText(
                  context,
                  occupancy.open == 1
                      ? '1 bed open'
                      : '${occupancy.open} beds open',
                ),
                style: const TextStyle(color: HomiziColors.inkSoft),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _Heading extends StatelessWidget {
  const _Heading(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Text(
        homiziText(context, text),
        style: const TextStyle(
          fontFamily: 'PlusJakartaSans',
          fontSize: 18,
          fontWeight: FontWeight.w800,
          color: HomiziColors.ink,
        ),
      ),
    );
  }
}

class _Note extends StatelessWidget {
  const _Note({required this.noteKey, required this.text});

  final Key noteKey;
  final String text;

  @override
  Widget build(BuildContext context) {
    return Container(
      key: noteKey,
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: HomiziColors.soft,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Text(
        homiziText(context, text),
        style: const TextStyle(color: HomiziColors.inkSoft, height: 1.35),
      ),
    );
  }
}

class _RoomCard extends StatelessWidget {
  const _RoomCard({required this.room, required this.onBed});

  final PgRoom room;
  final ValueChanged<PgBed> onBed;

  @override
  Widget build(BuildContext context) {
    return Container(
      key: Key('pg-room-${room.id}'),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: HomiziColors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: HomiziColors.line),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  room.label,
                  style: const TextStyle(
                    fontWeight: FontWeight.w800,
                    color: HomiziColors.ink,
                  ),
                ),
              ),
              Text(
                '${formatInr(room.rentPerBedInr)} a bed',
                style: const TextStyle(color: HomiziColors.inkSoft),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final bed in room.beds)
                _BedChip(bed: bed, onTap: () => onBed(bed)),
            ],
          ),
        ],
      ),
    );
  }
}

class _BedChip extends StatelessWidget {
  const _BedChip({required this.bed, required this.onTap});

  final PgBed bed;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final resident = bed.resident;
    final label = resident == null
        ? 'Bed ${bed.label} · Open'
        : 'Bed ${bed.label} · ${resident.name}';
    return Material(
      color: resident == null
          ? HomiziColors.successWash
          : HomiziColors.primaryTint,
      borderRadius: BorderRadius.circular(12),
      child: InkWell(
        key: Key('pg-bed-${bed.id}'),
        borderRadius: BorderRadius.circular(12),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          child: Text(
            homiziText(context, label),
            style: TextStyle(
              fontWeight: FontWeight.w700,
              color: resident == null
                  ? HomiziColors.success
                  : HomiziColors.caution,
            ),
          ),
        ),
      ),
    );
  }
}

class _RentTile extends StatelessWidget {
  const _RentTile({required this.row, required this.onPaid});

  final PgRentRow row;
  final VoidCallback? onPaid;

  @override
  Widget build(BuildContext context) {
    return ListTile(
      key: Key('pg-rent-${row.tenancyId}'),
      contentPadding: EdgeInsets.zero,
      title: Text(
        row.residentName,
        style: const TextStyle(fontWeight: FontWeight.w700),
      ),
      subtitle: Text('${row.roomLabel} · ${formatInr(row.amountInr)}'),
      trailing: row.paid
          ? Text(
              homiziText(context, 'Paid'),
              style: const TextStyle(
                color: HomiziColors.success,
                fontWeight: FontWeight.w800,
              ),
            )
          : TextButton(
              key: Key('pg-rent-paid-${row.tenancyId}'),
              onPressed: onPaid,
              child: Text(homiziText(context, 'Mark paid')),
            ),
    );
  }
}

class _IssueTile extends StatelessWidget {
  const _IssueTile({required this.issue, required this.onNext});

  final PgIssue issue;
  final VoidCallback? onNext;

  @override
  Widget build(BuildContext context) {
    final state = switch (issue.status) {
      'in_progress' => 'Being fixed',
      'resolved' => 'Fixed',
      _ => 'Open',
    };
    return ListTile(
      key: Key('pg-issue-${issue.id}'),
      contentPadding: EdgeInsets.zero,
      title: Text(
        issue.title,
        style: const TextStyle(fontWeight: FontWeight.w700),
      ),
      subtitle: Text(homiziText(context, state)),
      trailing: onNext == null
          ? null
          : TextButton(
              key: Key('pg-issue-next-${issue.id}'),
              onPressed: onNext,
              child: Text(
                homiziText(
                  context,
                  issue.status == 'open' ? 'Start fixing' : 'Mark fixed',
                ),
              ),
            ),
    );
  }
}

class _NewRoom {
  const _NewRoom(this.label, this.sharing, this.rentInr);

  final String label;
  final int sharing;
  final int rentInr;
}

class _AddRoomSheet extends StatefulWidget {
  const _AddRoomSheet();

  @override
  State<_AddRoomSheet> createState() => _AddRoomSheetState();
}

class _AddRoomSheetState extends State<_AddRoomSheet> {
  final _label = TextEditingController();
  final _rent = TextEditingController();
  var _sharing = 2;
  String? _problem;

  @override
  void dispose() {
    _label.dispose();
    _rent.dispose();
    super.dispose();
  }

  void _save() {
    final label = _label.text.trim();
    final rent = int.tryParse(_rent.text.trim()) ?? 0;
    if (label.isEmpty) {
      setState(() => _problem = 'Give the room a name, like Room 101.');
      return;
    }
    if (rent < 500) {
      setState(() => _problem = 'Rent for one bed is ₹500 or more.');
      return;
    }
    Navigator.of(context).pop(_NewRoom(label, _sharing, rent));
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.fromLTRB(
        20,
        4,
        20,
        20 + MediaQuery.viewInsetsOf(context).bottom,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const _Heading('Add a room'),
          TextField(
            key: const Key('pg-room-label'),
            controller: _label,
            textCapitalization: TextCapitalization.sentences,
            decoration: InputDecoration(
              labelText: homiziText(context, 'Room name'),
              hintText: homiziText(context, 'Room 101'),
            ),
          ),
          const SizedBox(height: 14),
          Text(homiziText(context, 'People in this room')),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            children: [
              for (final n in const [1, 2, 3, 4])
                ChoiceChip(
                  key: Key('pg-room-sharing-$n'),
                  label: Text(homiziText(context, n == 1 ? 'Single' : '$n')),
                  selected: _sharing == n,
                  onSelected: (_) => setState(() => _sharing = n),
                ),
            ],
          ),
          const SizedBox(height: 14),
          TextField(
            key: const Key('pg-room-rent'),
            controller: _rent,
            keyboardType: TextInputType.number,
            inputFormatters: [FilteringTextInputFormatter.digitsOnly],
            decoration: InputDecoration(
              labelText: homiziText(context, 'Rent for one bed (₹ a month)'),
            ),
          ),
          if (_problem != null) ...[
            const SizedBox(height: 10),
            Text(
              homiziText(context, _problem!),
              style: const TextStyle(color: HomiziColors.error),
            ),
          ],
          const SizedBox(height: 18),
          HandoffCta(
            buttonKey: const Key('pg-room-save'),
            label: 'Save room',
            onPressed: _save,
          ),
        ],
      ),
    );
  }
}

class _NewResident {
  const _NewResident(this.name, this.depositInr);

  final String name;
  final int depositInr;
}

class _AllocateSheet extends StatefulWidget {
  const _AllocateSheet({required this.room, required this.bed});

  final PgRoom room;
  final PgBed bed;

  @override
  State<_AllocateSheet> createState() => _AllocateSheetState();
}

class _AllocateSheetState extends State<_AllocateSheet> {
  final _name = TextEditingController();
  final _deposit = TextEditingController();
  String? _problem;

  @override
  void dispose() {
    _name.dispose();
    _deposit.dispose();
    super.dispose();
  }

  void _save() {
    final name = _name.text.trim();
    if (name.isEmpty) {
      setState(() => _problem = 'Add the name of the person moving in.');
      return;
    }
    final deposit = int.tryParse(_deposit.text.trim()) ?? 0;
    Navigator.of(context).pop(_NewResident(name, deposit));
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.fromLTRB(
        20,
        4,
        20,
        20 + MediaQuery.viewInsetsOf(context).bottom,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _Heading('${widget.room.label} · Bed ${widget.bed.label}'),
          TextField(
            key: const Key('pg-allocate-name'),
            controller: _name,
            textCapitalization: TextCapitalization.words,
            decoration: InputDecoration(
              labelText: homiziText(context, 'Name of the person moving in'),
            ),
          ),
          const SizedBox(height: 14),
          TextField(
            key: const Key('pg-allocate-deposit'),
            controller: _deposit,
            keyboardType: TextInputType.number,
            inputFormatters: [FilteringTextInputFormatter.digitsOnly],
            decoration: InputDecoration(
              labelText: homiziText(context, 'Deposit taken (₹)'),
            ),
          ),
          if (_problem != null) ...[
            const SizedBox(height: 10),
            Text(
              homiziText(context, _problem!),
              style: const TextStyle(color: HomiziColors.error),
            ),
          ],
          const SizedBox(height: 18),
          HandoffCta(
            buttonKey: const Key('pg-allocate-save'),
            label: 'Move in today',
            onPressed: _save,
          ),
        ],
      ),
    );
  }
}

class _ResidentSheet extends StatelessWidget {
  const _ResidentSheet({required this.room, required this.bed});

  final PgRoom room;
  final PgBed bed;

  @override
  Widget build(BuildContext context) {
    final resident = bed.resident!;
    final moved = resident.moveInOn;
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 4, 20, 20),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _Heading('${room.label} · Bed ${bed.label}'),
          Text(
            resident.name,
            style: const TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.w800,
              color: HomiziColors.ink,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            'Since ${moved.day} ${_monthNames[moved.month - 1]} ${moved.year}'
            ' · Deposit ${formatInr(resident.depositInr)}',
            style: const TextStyle(color: HomiziColors.inkSoft),
          ),
          const SizedBox(height: 18),
          HandoffSecondaryCta(
            buttonKey: const Key('pg-vacate'),
            label: homiziText(context, 'Move out today, refund deposit'),
            onPressed: () => Navigator.of(context).pop(resident.depositInr),
          ),
        ],
      ),
    );
  }
}
