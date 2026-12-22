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
import 'package:homizi/ui/design/hz.dart';
import 'package:homizi/ui/design/hz_owner.dart';
import 'package:homizi/ui/design/hz_social.dart';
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
    final paid = _rent.where((row) => row.paid).length;
    final due = _rent.fold<int>(0, (sum, row) => sum + row.amountInr);
    final collected = _rent
        .where((row) => row.paid)
        .fold<int>(0, (sum, row) => sum + row.amountInr);
    return Scaffold(
      key: const Key('pg-manage'),
      backgroundColor: Colors.white,
      body: SafeArea(
        bottom: false,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            HzTitleBar(
              plain: 'Rooms &',
              italic: 'beds',
              subtitle: widget.title,
              onBack: () {
                if (context.canPop()) {
                  context.pop();
                }
              },
            ),
            Expanded(
              child: RefreshIndicator(
                onRefresh: _load,
                child: SingleChildScrollView(
                  physics: const AlwaysScrollableScrollPhysics(),
                  padding: const EdgeInsets.fromLTRB(20, 8, 20, 110),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      if (_error != null)
                        HzEmptyLine(
                          _error!,
                          key: const Key('pg-manage-error'),
                          art: 'home_pg',
                          title: 'Rooms did not load',
                        )
                      else if (rooms == null)
                        const Padding(
                          padding: EdgeInsets.symmetric(vertical: 40),
                          child: Center(child: CircularProgressIndicator()),
                        )
                      else ...[
                        _Summary(occupancy: PgOccupancy.of(rooms)),
                        const SizedBox(height: 20),
                        const _Heading('Rooms and beds'),
                        if (rooms.isEmpty)
                          const HzEmptyLine(
                            'No rooms yet. Add each room with how many share it and the rent for one bed.',
                            key: Key('pg-manage-no-rooms'),
                            art: 'share_double',
                          )
                        else
                          Container(
                            padding: const EdgeInsets.fromLTRB(14, 6, 14, 6),
                            decoration: Hz.card(),
                            child: Column(
                              children: [
                                for (var i = 0; i < rooms.length; i++) ...[
                                  if (i > 0)
                                    const Divider(height: 1, color: Hz.line),
                                  _RoomCard(
                                    room: rooms[i],
                                    onBed: (bed) => _openBed(rooms[i], bed),
                                  ),
                                ],
                              ],
                            ),
                          ),
                        const SizedBox(height: 14),
                        HzCta(
                          buttonKey: const Key('pg-manage-add-room'),
                          label: _busy ? 'Saving…' : 'Add a room',
                          onPressed: _busy ? () {} : _addRoom,
                        ),
                        const SizedBox(height: 26),
                        _Heading(
                          'Rent for ${_monthNames[_today.month - 1]} ${_today.year}',
                        ),
                        if (_rent.isEmpty)
                          const HzEmptyLine(
                            'Rent shows here once a bed has someone living in it.',
                            key: Key('pg-manage-no-rent'),
                            art: 'fee_fixed',
                          )
                        else ...[
                          _RentBanner(
                            paid: paid,
                            total: _rent.length,
                            collected: collected,
                            due: due,
                          ),
                          const SizedBox(height: 12),
                          HzCardList(
                            children: [
                              for (final row in _rent)
                                _RentTile(
                                  row: row,
                                  onPaid: _busy
                                      ? null
                                      : () => _run(
                                          () => _gateway.markPaid(
                                            row,
                                            _today,
                                            _today,
                                          ),
                                          'Marked paid',
                                        ),
                                ),
                            ],
                          ),
                        ],
                        const SizedBox(height: 26),
                        const _Heading('Issues'),
                        if (_issues.isEmpty)
                          const HzEmptyLine(
                            'No issues raised. Residents report problems here.',
                            key: Key('pg-manage-no-issues'),
                            art: 'scene_verified',
                          )
                        else
                          HzCardList(
                            children: [
                              for (final issue in _issues)
                                _IssueTile(
                                  issue: issue,
                                  onNext: _busy || issue.status == 'resolved'
                                      ? null
                                      : () => _run(
                                          () => _gateway.setIssueStatus(
                                            issue.id,
                                            issue.status == 'open'
                                                ? 'in_progress'
                                                : 'resolved',
                                          ),
                                          'Issue updated',
                                        ),
                                ),
                            ],
                          ),
                      ],
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

String _initials(String name) {
  final parts = name.trim().split(RegExp(r'\s+'));
  final letters = [
    for (final part in parts.take(2))
      if (part.isNotEmpty) part[0].toUpperCase(),
  ];
  return letters.isEmpty ? '?' : letters.join();
}

const _orange = LinearGradient(
  begin: Alignment.topLeft,
  end: Alignment.bottomRight,
  colors: [Color(0xFFE85A26), Color(0xFFD63E12), Color(0xFFB8350D)],
);

class _Summary extends StatelessWidget {
  const _Summary({required this.occupancy});

  final PgOccupancy occupancy;

  @override
  Widget build(BuildContext context) {
    return Container(
      key: const Key('pg-manage-summary'),
      padding: const EdgeInsets.all(16),
      decoration: Hz.card(),
      child: Row(
        children: [
          HomiziWaterScore(
            percent: occupancy.percent,
            size: 84,
            caption: 'full',
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '${occupancy.occupied} of ${occupancy.beds} beds full',
                  style: Hz.display.copyWith(fontSize: 20),
                ),
                const SizedBox(height: 4),
                Text(
                  homiziText(
                    context,
                    occupancy.open == 1
                        ? '1 bed open'
                        : '${occupancy.open} beds open',
                  ),
                  style: const TextStyle(color: Hz.muted),
                ),
              ],
            ),
          ),
          const HzArt('share_double', size: 56),
        ],
      ),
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
        style: Hz.display.copyWith(fontSize: 19),
      ),
    );
  }
}

class _RentBanner extends StatelessWidget {
  const _RentBanner({
    required this.paid,
    required this.total,
    required this.collected,
    required this.due,
  });

  final int paid;
  final int total;
  final int collected;
  final int due;

  @override
  Widget build(BuildContext context) {
    final percent = due == 0 ? 0 : (collected * 100 / due).round();
    return Container(
      padding: const EdgeInsets.fromLTRB(18, 16, 10, 16),
      decoration: BoxDecoration(
        gradient: _orange,
        borderRadius: BorderRadius.circular(22),
      ),
      child: Row(
        children: [
          Column(
            children: [
              Text(
                '$percent%',
                style: Hz.display.copyWith(fontSize: 26, color: Colors.white),
              ),
              Text(
                homiziText(context, 'collected'),
                style: const TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                  color: Colors.white,
                ),
              ),
            ],
          ),
          const SizedBox(width: 18),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  formatInr(collected),
                  style: Hz.display.copyWith(fontSize: 22, color: Colors.white),
                ),
                Text(
                  homiziText(
                    context,
                    'of ${formatInr(due)} · $paid of $total paid',
                  ),
                  style: const TextStyle(
                    fontSize: 12.5,
                    color: Color(0xE6FFFFFF),
                  ),
                ),
              ],
            ),
          ),
          const HzArt('fee_days', size: 64),
        ],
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
    final sharing = switch (room.sharing) {
      1 => 'Single',
      2 => 'Double',
      3 => 'Triple',
      final n => '$n sharing',
    };
    return Padding(
      key: Key('pg-room-${room.id}'),
      padding: const EdgeInsets.symmetric(vertical: 10),
      child: Row(
        children: [
          SizedBox(
            width: 72,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  room.label,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: Hz.display.copyWith(fontSize: 14.5, letterSpacing: 0),
                ),
                Text(
                  homiziText(context, sharing),
                  style: const TextStyle(fontSize: 12, color: Hz.muted),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final bed in room.beds)
                  _BedChip(bed: bed, onTap: () => onBed(bed)),
              ],
            ),
          ),
          Text(
            formatInr(room.rentPerBedInr),
            style: Hz.display.copyWith(fontSize: 14.5, letterSpacing: 0),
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
    return Semantics(
      button: true,
      label: homiziText(context, label),
      child: Material(
        color: resident == null ? const Color(0xFFEAF7EF) : Hz.ink,
        borderRadius: BorderRadius.circular(12),
        child: InkWell(
          key: Key('pg-bed-${bed.id}'),
          borderRadius: BorderRadius.circular(12),
          onTap: onTap,
          child: Container(
            width: 40,
            height: 40,
            alignment: Alignment.center,
            decoration: resident == null
                ? BoxDecoration(
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: const Color(0xFF4CAF73)),
                  )
                : null,
            child: resident == null
                ? const Icon(Icons.add, size: 20, color: Color(0xFF1E7A43))
                : Text(
                    _initials(resident.name),
                    style: const TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w800,
                      color: Colors.white,
                    ),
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
    return Padding(
      key: Key('pg-rent-${row.tenancyId}'),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      child: Row(
        children: [
          HzRing(photo: '', name: row.residentName, size: 40),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  row.residentName,
                  style: Hz.display.copyWith(fontSize: 14.5, letterSpacing: 0),
                ),
                Text(
                  '${row.roomLabel} · ${formatInr(row.amountInr)}',
                  style: const TextStyle(fontSize: 12.5, color: Hz.accent),
                ),
              ],
            ),
          ),
          if (row.paid)
            Text(
              homiziText(context, 'Paid'),
              style: const TextStyle(
                color: Color(0xFF1E7A43),
                fontWeight: FontWeight.w800,
              ),
            )
          else
            _DarkPill(
              pillKey: Key('pg-rent-paid-${row.tenancyId}'),
              label: 'Mark paid',
              onTap: onPaid,
            ),
        ],
      ),
    );
  }
}

class _DarkPill extends StatelessWidget {
  const _DarkPill({required this.label, required this.onTap, this.pillKey});

  final String label;
  final VoidCallback? onTap;
  final Key? pillKey;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: onTap == null ? Hz.muted : Hz.ink,
      borderRadius: BorderRadius.circular(10),
      child: InkWell(
        key: pillKey,
        borderRadius: BorderRadius.circular(10),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          child: Text(
            homiziText(context, label),
            style: const TextStyle(
              fontSize: 12.5,
              fontWeight: FontWeight.w700,
              color: Colors.white,
            ),
          ),
        ),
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
    return Padding(
      key: Key('pg-issue-${issue.id}'),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      child: Row(
        children: [
          const HzArt('step_rules', size: 40),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  issue.title,
                  style: Hz.display.copyWith(fontSize: 14.5, letterSpacing: 0),
                ),
                Text(
                  homiziText(context, state),
                  style: const TextStyle(fontSize: 12.5, color: Hz.muted),
                ),
              ],
            ),
          ),
          if (onNext != null)
            HzCardButton(
              buttonKey: Key('pg-issue-next-${issue.id}'),
              label: issue.status == 'open' ? 'Start fixing' : 'Mark fixed',
              onPressed: onNext,
            ),
        ],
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
    return SingleChildScrollView(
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
    return SingleChildScrollView(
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
