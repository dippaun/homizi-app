import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:homizi/core/format/inr.dart';
import 'package:homizi/core/l10n/translate.dart';
import 'package:homizi/core/routing/route_paths.dart';
import 'package:homizi/features/host/host_leads_screen.dart';
import 'package:homizi/features/owner/owner_providers.dart';
import 'package:homizi/features/pg_manage/pg_manage_models.dart';
import 'package:homizi/features/pg_manage/pg_manage_providers.dart';
import 'package:homizi/ui/design/hz.dart';
import 'package:homizi/ui/design/hz_final_pg.dart';
import 'package:homizi/ui/design/hz_final_pgadd.dart';
import 'package:homizi/ui/design/hz_social.dart';
import 'package:homizi/ui/kit/kit.dart';

/// Rooms, this month's rent and the issues of one PG.
class PgBook {
  const PgBook({required this.rooms, required this.rent, required this.issues});

  final List<PgRoom> rooms;
  final List<PgRentRow> rent;
  final List<PgIssue> issues;

  PgOccupancy get occupancy => PgOccupancy.of(rooms);

  int get residents => occupancy.occupied;
}

/// The PG's rooms, rent for this month and issues, from the PG tables.
final pgBookProvider = FutureProvider.autoDispose.family<PgBook, String>((
  ref,
  propertyId,
) async {
  final gateway = ref.watch(pgManageGatewayProvider);
  final rooms = await gateway.rooms(propertyId);
  final rent = await gateway.rent(rooms, DateTime.now());
  final issues = await gateway.issues(propertyId);
  return PgBook(rooms: rooms, rent: rent, issues: issues);
});

/// Rent rows of one PG for one month: (property id, year, month).
final pgMonthRentProvider = FutureProvider.autoDispose
    .family<List<PgRentRow>, (String, int, int)>((ref, key) async {
      final book = await ref.watch(pgBookProvider(key.$1).future);
      return ref
          .watch(pgManageGatewayProvider)
          .rent(book.rooms, DateTime(key.$2, key.$3));
    });

/// Enquiries (owner leads) on this PG, newest first. Empty when they can't
/// load, so a tool page never shows someone who did not ask.
final pgLeadsProvider = FutureProvider.autoDispose
    .family<List<HostLeadRow>, String>((ref, propertyId) async {
      try {
        final rows = await loadHostLeadRows(ref.watch(ownerGatewayProvider));
        return [
          for (final row in rows)
            if (row.lead.propertyId == propertyId) row,
        ];
      } on Object {
        return const [];
      }
    });

/// A PG tool page address: `?id=<property>&title=<PG name>[&bed=<bed id>]`.
String pgToolUri(String path, String propertyId, String title, {String? bed}) {
  return Uri(
    path: path,
    queryParameters: {
      'id': propertyId,
      'title': title,
      if (bed != null && bed.isNotEmpty) 'bed': bed,
    },
  ).toString();
}

void _say(BuildContext context, String message) {
  ScaffoldMessenger.of(
    context,
  ).showSnackBar(SnackBar(content: Text(homiziText(context, message))));
}

void _leave(BuildContext context) {
  if (context.canPop()) {
    context.pop();
  } else {
    context.go(RoutePaths.postPg);
  }
}

/// Loading and error for a PG tool page.
class _BookGate extends ConsumerWidget {
  const _BookGate({
    required this.propertyId,
    required this.header,
    required this.builder,
  });

  final String propertyId;
  final Widget header;
  final Widget Function(PgBook book) builder;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final book = ref.watch(pgBookProvider(propertyId));
    return book.when(
      data: builder,
      loading: () => PgPage(
        header: header,
        children: const [RowListSkeleton(padding: EdgeInsets.zero)],
      ),
      error: (error, stack) => PgPage(
        header: header,
        children: [
          HzEmptyLine(
            error is PgManageFailure
                ? error.message
                : 'Check the connection and try again.',
            key: const Key('pg-manage-error'),
            art: 'home_pg',
            title: 'Rooms did not load',
          ),
          const SizedBox(height: 12),
          HzCta(
            label: 'Try again',
            onPressed: () => ref.invalidate(pgBookProvider(propertyId)),
          ),
        ],
      ),
    );
  }
}

const _gap = SizedBox(height: 16);

// ---------------------------------------------------------------- Add a room

/// Canvas "Add a room": sharing, rent per bed, what the room has and the
/// floor. The room is named Room N in order.
class PgAddRoomPage extends ConsumerStatefulWidget {
  const PgAddRoomPage({
    required this.propertyId,
    required this.title,
    super.key,
  });

  final String propertyId;
  final String title;

  @override
  ConsumerState<PgAddRoomPage> createState() => _PgAddRoomPageState();
}

class _PgAddRoomPageState extends ConsumerState<PgAddRoomPage> {
  final _rent = TextEditingController();
  var _sharing = 2;
  int? _floor;
  final _amenities = <String>{};
  var _busy = false;

  @override
  void dispose() {
    _rent.dispose();
    super.dispose();
  }

  void _step(int by) {
    final now = int.tryParse(_rent.text.trim()) ?? 0;
    setState(() => _rent.text = '${(now + by).clamp(0, 500000)}');
  }

  static String _nextLabel(List<PgRoom> rooms) {
    final taken = {for (final room in rooms) room.label.trim().toLowerCase()};
    var n = rooms.length + 1;
    while (taken.contains('room $n')) {
      n += 1;
    }
    return 'Room $n';
  }

  Future<void> _save(String label) async {
    final rent = int.tryParse(_rent.text.trim()) ?? 0;
    if (rent < 500) {
      _say(context, 'Rent for one bed is ₹500 or more.');
      return;
    }
    setState(() => _busy = true);
    try {
      await ref
          .read(pgManageGatewayProvider)
          .addRoom(
            widget.propertyId,
            label: label,
            sharing: _sharing,
            rentPerBedInr: rent,
            floor: _floor,
            amenities: _amenities.toList(),
          );
      ref.invalidate(pgBookProvider(widget.propertyId));
      if (!mounted) {
        return;
      }
      _say(context, 'Room added');
      _leave(context);
    } on PgManageFailure catch (error) {
      if (mounted) {
        _say(context, error.message);
      }
    } finally {
      if (mounted) {
        setState(() => _busy = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final rooms =
        ref.watch(pgBookProvider(widget.propertyId)).asData?.value.rooms ??
        const <PgRoom>[];
    final label = _nextLabel(rooms);
    final rent = int.tryParse(_rent.text.trim()) ?? 0;
    final name = '$label · ${homiziText(context, pgShareName(_sharing))}';
    const amenities = [
      ('attached_bath', 'bath_attached', 'Attached bath'),
      ('ac', 'am_ac', 'AC'),
      ('balcony', 'am_balcony', 'Balcony'),
      ('furnished', 'furnished', 'Furnished'),
      ('geyser', 'am_geyser', 'Geyser'),
      ('wifi', 'am_wifi', 'Wi-Fi'),
    ];
    const floors = [
      (0, 'Ground'),
      (1, '1st floor'),
      (2, '2nd floor'),
      (3, '3rd floor'),
    ];
    return PgPage(
      pageKey: const Key('pg-add-room-page'),
      header: PgHeader(
        plain: 'Add a',
        italic: 'room',
        subtitle: [
          if (widget.title.isNotEmpty) widget.title,
          label,
        ].join(' · '),
        onBack: () => _leave(context),
      ),
      bottom: PgCtaButton(
        buttonKey: const Key('pg-room-save'),
        label: _busy ? 'Saving…' : 'Add $name',
        onPressed: _busy ? null : () => _save(label),
      ),
      children: [
        PgOrange(
          padding: const EdgeInsets.fromLTRB(134, 22, 16, 22),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const PgOrangeLabel('Preview'),
              const SizedBox(height: 4),
              Text(
                name,
                style: Hz.display.copyWith(fontSize: 18, color: Colors.white),
              ),
              Text(
                rent > 0
                    ? '${formatInr(rent)} ${homiziText(context, 'a bed')} · '
                          '${formatInr(rent * _sharing)} '
                          '${homiziText(context, 'a month when full')}'
                    : homiziText(context, 'Set the rent for one bed'),
                style: const TextStyle(fontSize: 12, color: Color(0xEBFFFFFF)),
              ),
            ],
          ),
        ),
        _gap,
        const HzPgLabel('Sharing'),
        Row(
          children: [
            for (final n in const [1, 2, 3, 4])
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 3),
                  child: _ShareTile(
                    key: Key('pg-room-sharing-$n'),
                    sharing: n,
                    selected: _sharing == n,
                    onTap: () => setState(() => _sharing = n),
                  ),
                ),
              ),
          ],
        ),
        _gap,
        const HzPgLabel('Rent per bed, per month'),
        PgBox(
          child: Row(
            children: [
              PgRoundButton(plus: false, onTap: () => _step(-500)),
              Expanded(
                child: TextField(
                  key: const Key('pg-room-rent'),
                  controller: _rent,
                  onChanged: (_) => setState(() {}),
                  textAlign: TextAlign.center,
                  keyboardType: TextInputType.number,
                  inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                  style: Hz.display.copyWith(fontSize: 20),
                  decoration: const InputDecoration(
                    prefixIcon: Padding(
                      padding: EdgeInsets.only(left: 12, right: 4),
                      child: Text(
                        '₹',
                        style: TextStyle(
                          fontSize: 20,
                          fontWeight: FontWeight.w800,
                          color: Hz.ink,
                        ),
                      ),
                    ),
                    prefixIconConstraints: BoxConstraints(),
                    border: InputBorder.none,
                    enabledBorder: InputBorder.none,
                    focusedBorder: InputBorder.none,
                    filled: false,
                  ),
                ),
              ),
              PgRoundButton(plus: true, onTap: () => _step(500)),
            ],
          ),
        ),
        _gap,
        const HzPgLabel('This room has'),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final (wire, art, name) in amenities)
              HzArtChip(
                key: Key('pg-room-amenity-$wire'),
                label: name,
                art: art,
                filled: true,
                selected: _amenities.contains(wire),
                onTap: () => setState(() {
                  if (!_amenities.remove(wire)) {
                    _amenities.add(wire);
                  }
                }),
              ),
          ],
        ),
        _gap,
        const HzPgLabel('Floor'),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final (n, name) in floors)
              HzArtChip(
                key: Key('pg-room-floor-$n'),
                label: name,
                filled: true,
                selected: _floor == n,
                onTap: () => setState(() => _floor = _floor == n ? null : n),
              ),
          ],
        ),
      ],
    );
  }
}

class _ShareTile extends StatelessWidget {
  const _ShareTile({
    required this.sharing,
    required this.selected,
    required this.onTap,
    super.key,
  });

  final int sharing;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      selected: selected,
      child: GestureDetector(
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 300),
          padding: const EdgeInsets.fromLTRB(4, 10, 4, 9),
          decoration: BoxDecoration(
            color: selected ? const Color(0xFFFFF6F1) : Colors.white,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(
              color: selected ? Hz.accent : const Color(0xFFEFE4DA),
              width: 1.5,
            ),
          ),
          child: Column(
            children: [
              HzArt(pgShareArt(sharing), size: 48),
              const SizedBox(height: 4),
              Text(
                homiziText(context, pgShareName(sharing)),
                style: const TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w700,
                  color: Hz.ink,
                ),
              ),
              Text(
                homiziText(context, sharing == 1 ? '1 bed' : '$sharing beds'),
                style: const TextStyle(
                  fontSize: 10.5,
                  color: Color(0xFF7A8396),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// ------------------------------------------------------------ Allocate a bed

/// Canvas "Allocate a bed": pick a free bed, who moves in, the day, and
/// what to collect.
class PgAllocatePage extends ConsumerStatefulWidget {
  const PgAllocatePage({
    required this.propertyId,
    required this.title,
    this.bedId = '',
    this.today,
    super.key,
  });

  final String propertyId;
  final String title;

  /// Bed picked on the PG home, if any.
  final String bedId;

  /// Fixed date for tests. Null means the phone's date.
  final DateTime? today;

  @override
  ConsumerState<PgAllocatePage> createState() => _PgAllocatePageState();
}

class _PgAllocatePageState extends ConsumerState<PgAllocatePage> {
  String? _bedId;
  String? _leadId;
  var _byName = false;
  final _name = TextEditingController();
  late DateTime _day;
  var _busy = false;

  DateTime get _today {
    final now = widget.today ?? DateTime.now();
    return DateTime(now.year, now.month, now.day);
  }

  @override
  void initState() {
    super.initState();
    _bedId = widget.bedId.isEmpty ? null : widget.bedId;
    _day = _today;
  }

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  Future<void> _save(PgRoom room, PgBed bed, HostLeadRow? lead) async {
    final name = lead?.lead.nameLabel ?? _name.text.trim();
    if (name.isEmpty) {
      _say(context, 'Add the name of the person moving in.');
      return;
    }
    setState(() => _busy = true);
    try {
      final userId = lead?.lead.personUserId.trim() ?? '';
      await ref
          .read(pgManageGatewayProvider)
          .allocate(
            bed.id,
            name: name,
            moveInOn: _day,
            depositInr: room.rentPerBedInr * 2,
            userId: userId.isEmpty ? null : userId,
          );
      ref.invalidate(pgBookProvider(widget.propertyId));
      if (!mounted) {
        return;
      }
      _say(context, 'Bed allocated');
      _leave(context);
    } on PgManageFailure catch (error) {
      if (mounted) {
        _say(context, error.message);
      }
    } finally {
      if (mounted) {
        setState(() => _busy = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final header = PgHeader(
      plain: 'Allocate a',
      italic: 'bed',
      subtitle: widget.title,
      onBack: () => _leave(context),
      art: 'glass_pg',
    );
    return _BookGate(
      propertyId: widget.propertyId,
      header: header,
      builder: (book) => _page(context, book),
    );
  }

  Widget _page(BuildContext context, PgBook book) {
    final leads = [
      for (final row
          in ref.watch(pgLeadsProvider(widget.propertyId)).asData?.value ??
              const <HostLeadRow>[])
        if (row.lead.status != 'closed') row,
    ].take(3).toList();
    final open = [
      for (final room in book.rooms)
        if (room.beds.any((bed) => !bed.isOccupied && !bed.isHeld)) room,
    ];
    final free = book.occupancy.free;
    PgRoom? room;
    PgBed? bed;
    for (final r in book.rooms) {
      for (final b in r.beds) {
        if (b.id == _bedId && !b.isOccupied) {
          room = r;
          bed = b;
        }
      }
    }
    HostLeadRow? lead;
    for (final row in leads) {
      if (row.lead.id == _leadId) {
        lead = row;
      }
    }
    final someone = lead != null || (_byName && _name.text.trim().isNotEmpty);
    final days = [
      _today,
      _today.add(const Duration(days: 1)),
      _today.add(const Duration(days: 4)),
      _today.add(const Duration(days: 9)),
    ];
    final header = PgHeader(
      plain: 'Allocate a',
      italic: 'bed',
      subtitle: [
        free == 1 ? '1 free bed' : '$free free beds',
        if (widget.title.isNotEmpty) widget.title,
      ].join(' · '),
      onBack: () => _leave(context),
      art: 'glass_pg',
    );
    final pickedRoom = room;
    final pickedBed = bed;
    return PgPage(
      pageKey: const Key('pg-allocate-page'),
      header: header,
      bottom: PgCtaButton(
        buttonKey: const Key('pg-allocate-save'),
        label: _busy
            ? 'Saving…'
            : pickedRoom == null
            ? 'Pick a free bed'
            : 'Allocate ${pickedRoom.label} · Bed ${pickedBed!.label}',
        onPressed: _busy || pickedRoom == null || !someone
            ? null
            : () => _save(pickedRoom, pickedBed!, lead),
      ),
      children: [
        const HzPgLabel('1 · Pick a free bed'),
        if (open.isEmpty)
          const HzEmptyLine(
            'Every bed is taken or on hold. Add a room or vacate a bed first.',
            key: Key('pg-allocate-none'),
            art: 'share_double',
          )
        else
          PgBox(
            padding: const EdgeInsets.fromLTRB(14, 4, 14, 10),
            child: Column(
              children: [
                for (var i = 0; i < open.length; i++)
                  _AllocateRoomRow(
                    room: open[i],
                    first: i == 0,
                    selectedBed: _bedId,
                    onBed: (b) => setState(() => _bedId = b.id),
                  ),
                const Divider(height: 1, color: Color(0xFFF1ECE7)),
                const SizedBox(height: 8),
                const PgBedLegend(soft: true),
              ],
            ),
          ),
        _gap,
        const HzPgLabel('2 · Who moves in'),
        PgBox(
          padding: const EdgeInsets.fromLTRB(14, 2, 14, 2),
          child: Column(
            children: [
              for (var i = 0; i < leads.length; i++)
                PgPickRow(
                  rowKey: Key('pg-allocate-lead-${leads[i].lead.id}'),
                  first: i == 0,
                  leading: PgAvatar(name: leads[i].lead.nameLabel),
                  title: leads[i].lead.nameLabel,
                  subtitle: homiziText(
                    context,
                    leads[i].lead.kind == 'visit'
                        ? 'Asked for a visit · ${pgDay(leads[i].lead.createdAt)}'
                        : 'Enquired · ${pgDay(leads[i].lead.createdAt)}',
                  ),
                  selected: _leadId == leads[i].lead.id,
                  onTap: () => setState(() {
                    _leadId = leads[i].lead.id;
                    _byName = false;
                  }),
                ),
              PgPickRow(
                rowKey: const Key('pg-allocate-by-name'),
                first: leads.isEmpty,
                leading: Container(
                  width: 40,
                  height: 40,
                  alignment: Alignment.center,
                  decoration: const BoxDecoration(
                    color: Color(0xFFFFF1EB),
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(Icons.add, size: 18, color: Hz.accent),
                ),
                title: homiziText(context, 'Add by name'),
                subtitle: homiziText(context, 'Someone who did not enquire'),
                selected: _byName,
                onTap: () => setState(() {
                  _byName = true;
                  _leadId = null;
                }),
              ),
              if (_byName)
                Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: TextField(
                    key: const Key('pg-allocate-name'),
                    controller: _name,
                    onChanged: (_) => setState(() {}),
                    textCapitalization: TextCapitalization.words,
                    decoration: InputDecoration(
                      hintText: homiziText(
                        context,
                        'Name of the person moving in',
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
        _gap,
        const HzPgLabel('3 · Move-in date'),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final day in days)
              HzArtChip(
                key: Key('pg-allocate-day-${pgDate(day)}'),
                label: pgDay(day),
                selected: _day == day,
                onTap: () => setState(() => _day = day),
              ),
          ],
        ),
        if (pickedRoom != null) ...[
          _gap,
          PgBox(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const HzPgLabel('To collect at move-in'),
                _MoneyLine(
                  label: 'Deposit · 2 months',
                  amount: pickedRoom.rentPerBedInr * 2,
                ),
                _MoneyLine(
                  label: 'First month rent',
                  amount: pickedRoom.rentPerBedInr,
                ),
                const Divider(color: Color(0xFFF1ECE7)),
                _MoneyLine(
                  label: 'Total',
                  amount: pickedRoom.rentPerBedInr * 3,
                  strong: true,
                ),
              ],
            ),
          ),
        ],
      ],
    );
  }
}

class _AllocateRoomRow extends StatelessWidget {
  const _AllocateRoomRow({
    required this.room,
    required this.first,
    required this.selectedBed,
    required this.onBed,
  });

  final PgRoom room;
  final bool first;
  final String? selectedBed;
  final ValueChanged<PgBed> onBed;

  @override
  Widget build(BuildContext context) {
    return Container(
      key: Key('pg-room-${room.id}'),
      padding: const EdgeInsets.symmetric(vertical: 10),
      decoration: BoxDecoration(
        border: first
            ? null
            : const Border(top: BorderSide(color: Color(0xFFF1ECE7))),
      ),
      child: Row(
        children: [
          HzArt(pgShareArt(room.sharing), size: 48),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  room.label,
                  style: Hz.display.copyWith(fontSize: 14.5, letterSpacing: 0),
                ),
                Text(
                  '${homiziText(context, pgShareName(room.sharing))} · '
                  '${formatInr(room.rentPerBedInr)}',
                  style: const TextStyle(fontSize: 12, color: Hz.muted),
                ),
              ],
            ),
          ),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              for (final bed in room.beds)
                PgBedSquare(
                  squareKey: Key('pg-bed-${bed.id}'),
                  kind: bed.isOccupied
                      ? 'taken'
                      : bed.isHeld
                      ? 'held'
                      : 'free',
                  soft: true,
                  initials: bed.resident == null
                      ? ''
                      : pgInitials(bed.resident!.name),
                  selected: bed.id == selectedBed,
                  label: bed.isOccupied
                      ? 'Bed ${bed.label} · ${bed.resident!.name}'
                      : 'Bed ${bed.label} · Open',
                  onTap: bed.isOccupied || bed.isHeld ? null : () => onBed(bed),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

/// Free, On hold and Taken keys, with an optional hint on the right.
class PgBedLegend extends StatelessWidget {
  const PgBedLegend({this.soft = false, this.hint = '', super.key});

  final bool soft;
  final String hint;

  @override
  Widget build(BuildContext context) {
    Widget key(Color fill, Color? line, String label) => Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 16,
          height: 16,
          decoration: BoxDecoration(
            color: fill,
            borderRadius: BorderRadius.circular(5),
            border: line == null ? null : Border.all(color: line, width: 1.5),
          ),
        ),
        const SizedBox(width: 5),
        Text(
          homiziText(context, label),
          style: const TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w600,
            color: Color(0xFF4A5262),
          ),
        ),
      ],
    );
    return Row(
      children: [
        key(const Color(0xFFE8F5EC), const Color(0xFF14632F), 'Free'),
        const SizedBox(width: 12),
        key(const Color(0xFFFFF1EB), const Color(0xFFCC3015), 'On hold'),
        const SizedBox(width: 12),
        key(soft ? const Color(0xFFE8EEF9) : Hz.ink, null, 'Taken'),
        if (hint.isNotEmpty) ...[
          const Spacer(),
          Text(
            homiziText(context, hint),
            style: const TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: Hz.muted,
            ),
          ),
        ],
      ],
    );
  }
}

class _MoneyLine extends StatelessWidget {
  const _MoneyLine({
    required this.label,
    required this.amount,
    this.strong = false,
  });

  final String label;
  final int amount;
  final bool strong;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        children: [
          Expanded(
            child: Text(
              homiziText(context, label),
              style: TextStyle(
                fontSize: 13.5,
                fontWeight: strong ? FontWeight.w700 : FontWeight.w500,
                color: strong ? Hz.ink : const Color(0xFF4A5262),
              ),
            ),
          ),
          Text(
            formatInr(amount),
            style: Hz.display.copyWith(
              fontSize: strong ? 16 : 14,
              letterSpacing: 0,
              color: strong ? Hz.accent : Hz.ink,
            ),
          ),
        ],
      ),
    );
  }
}

// -------------------------------------------------------------- Vacate a bed

/// Canvas "Vacate a bed": who leaves, the day, deductions from the deposit
/// and a short checklist.
class PgVacatePage extends ConsumerStatefulWidget {
  const PgVacatePage({
    required this.propertyId,
    required this.title,
    this.bedId = '',
    this.today,
    super.key,
  });

  final String propertyId;
  final String title;
  final String bedId;
  final DateTime? today;

  @override
  ConsumerState<PgVacatePage> createState() => _PgVacatePageState();
}

class _PgVacatePageState extends ConsumerState<PgVacatePage> {
  String? _bedId;
  DateTime? _day;
  var _pending = false;
  var _damage = false;
  var _cleaning = false;
  var _key = false;
  final _checks = <String>{};
  var _busy = false;

  static const _damageInr = 1500;
  static const _cleaningInr = 500;
  static const _keyInr = 300;

  DateTime get _today {
    final now = widget.today ?? DateTime.now();
    return DateTime(now.year, now.month, now.day);
  }

  @override
  void initState() {
    super.initState();
    _bedId = widget.bedId.isEmpty ? null : widget.bedId;
  }

  Future<void> _save(
    PgBed bed,
    PgRentRow? due,
    int refund,
    DateTime day,
  ) async {
    setState(() => _busy = true);
    final gateway = ref.read(pgManageGatewayProvider);
    try {
      if (_pending && due != null) {
        // The pending rent is taken from the deposit, so it is paid.
        await gateway.markPaid(due, _today, _today);
      }
      await gateway.vacate(bed, moveOutOn: day, refundInr: refund);
      ref.invalidate(pgBookProvider(widget.propertyId));
      if (!mounted) {
        return;
      }
      _say(
        context,
        day.isAfter(_today) ? 'Move-out saved' : 'Bed is free again',
      );
      _leave(context);
    } on PgManageFailure catch (error) {
      if (mounted) {
        _say(context, error.message);
      }
    } finally {
      if (mounted) {
        setState(() => _busy = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final header = PgHeader(
      plain: 'Vacate a',
      italic: 'bed',
      subtitle: 'Move someone out and settle the deposit',
      onBack: () => _leave(context),
    );
    return _BookGate(
      propertyId: widget.propertyId,
      header: header,
      builder: (book) => _page(context, book, header),
    );
  }

  Widget _page(BuildContext context, PgBook book, Widget header) {
    final living = <(PgRoom, PgBed)>[
      for (final room in book.rooms)
        for (final bed in room.beds)
          if (bed.isOccupied) (room, bed),
    ];
    PgBed? bed;
    for (final (_, b) in living) {
      if (b.id == _bedId) {
        bed = b;
      }
    }
    final resident = bed?.resident;
    PgRentRow? unpaid;
    for (final row in book.rent) {
      if (row.tenancyId == resident?.tenancyId && !row.paid) {
        unpaid = row;
      }
    }
    final due = unpaid;
    final notice = resident?.moveOutOn;
    final days = <DateTime>{
      ?notice,
      _today,
      _today.add(const Duration(days: 5)),
      _today.add(const Duration(days: 15)),
      _today.add(const Duration(days: 31)),
    }.toList();
    final day = _day ?? notice ?? _today;
    final deposit = resident?.depositInr ?? 0;
    final deductions =
        (_pending && due != null ? due.amountInr : 0) +
        (_damage ? _damageInr : 0) +
        (_cleaning ? _cleaningInr : 0) +
        (_key ? _keyInr : 0);
    final refund = (deposit - deductions).clamp(0, deposit);
    final picked = bed;
    return PgPage(
      pageKey: const Key('pg-vacate-page'),
      header: header,
      bottom: PgCtaButton(
        buttonKey: const Key('pg-vacate'),
        label: _busy
            ? 'Saving…'
            : picked == null
            ? 'Pick who is moving out'
            : 'Move out · refund ${formatInr(refund)}',
        onPressed: _busy || picked == null
            ? null
            : () => _save(picked, due, refund, day),
      ),
      children: [
        const HzPgLabel('Who is moving out'),
        if (living.isEmpty)
          const HzEmptyLine(
            'Nobody lives here yet. Allocate a bed first.',
            key: Key('pg-vacate-none'),
            art: 'share_double',
          )
        else
          PgBox(
            padding: const EdgeInsets.fromLTRB(14, 2, 14, 2),
            child: Column(
              children: [
                for (var i = 0; i < living.length; i++)
                  PgPickRow(
                    rowKey: Key('pg-vacate-${living[i].$2.id}'),
                    first: i == 0,
                    leading: PgAvatar(name: living[i].$2.resident!.name),
                    title: living[i].$2.resident!.name,
                    subtitle: [
                      living[i].$1.label,
                      'Bed ${living[i].$2.label}',
                      if (living[i].$2.resident!.leaving)
                        'leaves ${pgDay(living[i].$2.resident!.moveOutOn!)}',
                    ].join(' · '),
                    selected: _bedId == living[i].$2.id,
                    onTap: () => setState(() {
                      _bedId = living[i].$2.id;
                      _day = null;
                      _pending = false;
                    }),
                  ),
              ],
            ),
          ),
        _gap,
        const HzPgLabel('Move-out date'),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final d in days)
              HzArtChip(
                key: Key('pg-vacate-day-${pgDate(d)}'),
                label: pgDay(d),
                filled: true,
                selected: d == day,
                onTap: () => setState(() => _day = d),
              ),
          ],
        ),
        if (resident != null) ...[
          _gap,
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(22),
              gradient: const LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [Color(0xFFE9F6EE), Color(0xFFF6FBF8)],
              ),
            ),
            child: Row(
              children: [
                const HzArt('paid_owner', size: 84),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const HzPgLabel('Deposit refund'),
                      Text(
                        formatInr(refund),
                        key: const Key('pg-vacate-refund'),
                        style: Hz.display.copyWith(
                          fontSize: 26,
                          color: const Color(0xFF1E6B3A),
                        ),
                      ),
                      Text(
                        homiziText(
                          context,
                          deductions == 0
                              ? 'of ${formatInr(deposit)} held'
                              : 'of ${formatInr(deposit)} held · '
                                    '${formatInr(deductions)} kept',
                        ),
                        style: const TextStyle(fontSize: 12, color: Hz.muted),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          _gap,
          const HzPgLabel('Deductions'),
          PgBox(
            padding: const EdgeInsets.fromLTRB(14, 2, 14, 2),
            child: Column(
              children: [
                PgSwitchRow(
                  rowKey: const Key('pg-vacate-pending'),
                  first: true,
                  art: 'fee_fixed',
                  title: 'Pending rent',
                  subtitle: due == null
                      ? 'Nothing due'
                      : '− ${formatInr(due.amountInr)}',
                  value: _pending && due != null,
                  onChanged: (on) =>
                      setState(() => _pending = due != null && on),
                ),
                PgSwitchRow(
                  art: 'furnished',
                  title: 'Room damage',
                  subtitle: '− ${formatInr(_damageInr)}',
                  value: _damage,
                  onChanged: (on) => setState(() => _damage = on),
                ),
                PgSwitchRow(
                  art: 'am_maid',
                  title: 'Deep cleaning',
                  subtitle: '− ${formatInr(_cleaningInr)}',
                  value: _cleaning,
                  onChanged: (on) => setState(() => _cleaning = on),
                ),
                PgSwitchRow(
                  art: 'visit_yes',
                  title: 'Lost key',
                  subtitle: '− ${formatInr(_keyInr)}',
                  value: _key,
                  onChanged: (on) => setState(() => _key = on),
                ),
              ],
            ),
          ),
          _gap,
          const HzPgLabel('Checklist'),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final item in const [
                'Keys returned',
                'Room checked',
                'Meter reading noted',
              ])
                HzArtChip(
                  label: item,
                  filled: true,
                  selected: _checks.contains(item),
                  onTap: () => setState(() {
                    if (!_checks.remove(item)) {
                      _checks.add(item);
                    }
                  }),
                ),
            ],
          ),
        ],
      ],
    );
  }
}

// --------------------------------------------------------------- Update rent

/// Canvas "Update rent": every room's rent per bed, with what the PG earns
/// when full.
class PgUpdateRentPage extends ConsumerStatefulWidget {
  const PgUpdateRentPage({
    required this.propertyId,
    required this.title,
    super.key,
  });

  final String propertyId;
  final String title;

  @override
  ConsumerState<PgUpdateRentPage> createState() => _PgUpdateRentPageState();
}

class _PgUpdateRentPageState extends ConsumerState<PgUpdateRentPage> {
  final _rent = <String, int>{};
  var _busy = false;

  int _of(PgRoom room) => _rent[room.id] ?? room.rentPerBedInr;

  void _set(PgRoom room, int value) {
    _rent[room.id] = value.clamp(500, 500000);
  }

  Future<void> _save(List<PgRoom> rooms) async {
    final changed = {
      for (final room in rooms)
        if (_of(room) != room.rentPerBedInr) room.id: _of(room),
    };
    setState(() => _busy = true);
    try {
      await ref.read(pgManageGatewayProvider).updateRents(changed);
      ref.invalidate(pgBookProvider(widget.propertyId));
      if (!mounted) {
        return;
      }
      _say(context, 'Rent updated');
      _leave(context);
    } on PgManageFailure catch (error) {
      if (mounted) {
        _say(context, error.message);
      }
    } finally {
      if (mounted) {
        setState(() => _busy = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final header = PgHeader(
      plain: 'Update',
      italic: 'rent',
      subtitle: 'Per bed, per month',
      onBack: () => _leave(context),
    );
    return _BookGate(
      propertyId: widget.propertyId,
      header: header,
      builder: (book) {
        final rooms = book.rooms;
        final full = rooms.fold<int>(
          0,
          (sum, room) => sum + _of(room) * room.beds.length,
        );
        final changed = rooms.any((room) => _of(room) != room.rentPerBedInr);
        return PgPage(
          pageKey: const Key('pg-update-rent-page'),
          header: header,
          bottom: PgCtaButton(
            buttonKey: const Key('pg-update-rent-save'),
            label: _busy ? 'Saving…' : 'Save new rent',
            onPressed: _busy || !changed ? null : () => _save(rooms),
          ),
          children: [
            PgOrange(
              child: Row(
                children: [
                  const HzArt('fee_fixed', size: 64),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const PgOrangeLabel('Monthly income when full'),
                        Text(
                          formatInr(full),
                          key: const Key('pg-update-rent-full'),
                          style: Hz.display.copyWith(
                            fontSize: 24,
                            color: Colors.white,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            _gap,
            Row(
              children: [
                const Expanded(child: HzPgLabel('Rooms')),
                PgChipButton(
                  label: 'All −₹500',
                  onTap: rooms.isEmpty
                      ? null
                      : () => setState(() {
                          for (final room in rooms) {
                            _set(room, _of(room) - 500);
                          }
                        }),
                ),
                const SizedBox(width: 6),
                PgChipButton(
                  label: 'All +₹500',
                  onTap: rooms.isEmpty
                      ? null
                      : () => setState(() {
                          for (final room in rooms) {
                            _set(room, _of(room) + 500);
                          }
                        }),
                ),
              ],
            ),
            const SizedBox(height: 8),
            if (rooms.isEmpty)
              const HzEmptyLine(
                'No rooms yet. Add a room first.',
                art: 'share_double',
              )
            else
              PgBox(
                padding: const EdgeInsets.fromLTRB(14, 2, 14, 2),
                child: Column(
                  children: [
                    for (var i = 0; i < rooms.length; i++)
                      Container(
                        padding: const EdgeInsets.symmetric(vertical: 10),
                        decoration: BoxDecoration(
                          border: i == 0
                              ? null
                              : const Border(
                                  top: BorderSide(color: Color(0xFFF1ECE7)),
                                ),
                        ),
                        child: Row(
                          children: [
                            HzArt(pgShareArt(rooms[i].sharing), size: 46),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    rooms[i].label,
                                    style: Hz.display.copyWith(
                                      fontSize: 14.5,
                                      letterSpacing: 0,
                                    ),
                                  ),
                                  Text(
                                    '${homiziText(context, pgShareName(rooms[i].sharing))}'
                                    ' · ${homiziText(context, 'was')} '
                                    '${formatInr(rooms[i].rentPerBedInr)}',
                                    style: const TextStyle(
                                      fontSize: 12,
                                      color: Hz.muted,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            PgRoundButton(
                              plus: false,
                              size: 30,
                              buttonKey: Key('pg-rent-less-${rooms[i].id}'),
                              onTap: () => setState(
                                () => _set(rooms[i], _of(rooms[i]) - 500),
                              ),
                            ),
                            SizedBox(
                              width: 72,
                              child: Text(
                                formatInr(_of(rooms[i])),
                                textAlign: TextAlign.center,
                                style: Hz.display.copyWith(
                                  fontSize: 13.5,
                                  letterSpacing: 0,
                                ),
                              ),
                            ),
                            PgRoundButton(
                              plus: true,
                              size: 30,
                              buttonKey: Key('pg-rent-more-${rooms[i].id}'),
                              onTap: () => setState(
                                () => _set(rooms[i], _of(rooms[i]) + 500),
                              ),
                            ),
                          ],
                        ),
                      ),
                  ],
                ),
              ),
          ],
        );
      },
    );
  }
}

// ------------------------------------------------------ Rent and collections

/// Canvas "Rent & collections": one month's rent per resident, marked paid
/// by the owner.
class PgRentPage extends ConsumerStatefulWidget {
  const PgRentPage({
    required this.propertyId,
    required this.title,
    this.today,
    super.key,
  });

  final String propertyId;
  final String title;
  final DateTime? today;

  @override
  ConsumerState<PgRentPage> createState() => _PgRentPageState();
}

class _PgRentPageState extends ConsumerState<PgRentPage> {
  late DateTime _month;
  String? _busyId;

  DateTime get _now => widget.today ?? DateTime.now();

  @override
  void initState() {
    super.initState();
    _month = DateTime(_now.year, _now.month);
  }

  Future<void> _markPaid(PgRentRow row) async {
    setState(() => _busyId = row.tenancyId);
    try {
      await ref.read(pgManageGatewayProvider).markPaid(row, _month, _now);
      ref
        ..invalidate(pgBookProvider(widget.propertyId))
        ..invalidate(
          pgMonthRentProvider((widget.propertyId, _month.year, _month.month)),
        );
      if (mounted) {
        _say(context, 'Marked paid');
      }
    } on PgManageFailure catch (error) {
      if (mounted) {
        _say(context, error.message);
      }
    } finally {
      if (mounted) {
        setState(() => _busyId = null);
      }
    }
  }

  void _allocate() => context.push(
    pgToolUri(RoutePaths.pgAllocate, widget.propertyId, widget.title),
  );

  @override
  Widget build(BuildContext context) {
    final header = PgHeader(
      plain: 'Rent &',
      italic: 'collections',
      subtitle: widget.title,
      onBack: () => _leave(context),
    );
    return _BookGate(
      propertyId: widget.propertyId,
      header: header,
      builder: (book) {
        if (book.residents == 0) {
          return PgPage(
            pageKey: const Key('pg-rent-page'),
            header: PgHeader(
              plain: 'Rent and collections',
              italic: '',
              onBack: () => _leave(context),
            ),
            children: [
              HzEmptyPage(
                key: const Key('pg-manage-no-rent'),
                art: 'paid_owner',
                badge: 'Collections show here',
                title: 'No rent due',
                italic: 'yet',
                body:
                    "Once tenants are in your beds, each month's rent, reminders and receipts show up here.",
                steps: const [
                  ('glass_pg', 'Allocate a bed', 'Add a tenant'),
                  ('paid_owner', 'Set rent', 'Per bed'),
                  ('scene_chat', 'Remind', 'One tap'),
                ],
                cta: 'Allocate a bed',
                ctaKey: const Key('pg-rent-allocate'),
                onCta: _allocate,
                footnote: 'Payments in HOMIZI are demo only for now',
              ),
            ],
          );
        }
        final key = (widget.propertyId, _month.year, _month.month);
        final rows = ref.watch(pgMonthRentProvider(key)).asData?.value;
        final due = rows?.fold<int>(0, (sum, row) => sum + row.amountInr) ?? 0;
        final collected =
            rows
                ?.where((row) => row.paid)
                .fold<int>(0, (sum, row) => sum + row.amountInr) ??
            0;
        final pending = rows?.where((row) => !row.paid).length ?? 0;
        final percent = due == 0 ? 0 : (collected * 100 / due).round();
        final months = [
          for (var i = -2; i <= 1; i++) DateTime(_now.year, _now.month + i),
        ];
        return PgPage(
          pageKey: const Key('pg-rent-page'),
          header: PgHeader(
            plain: 'Rent &',
            italic: 'collections',
            subtitle: [
              if (widget.title.isNotEmpty) widget.title,
              book.residents == 1 ? '1 tenant' : '${book.residents} tenants',
            ].join(' · '),
            onBack: () => _leave(context),
          ),
          onRefresh: () async => ref.invalidate(pgMonthRentProvider(key)),
          children: [
            Wrap(
              spacing: 8,
              children: [
                for (final month in months)
                  HzArtChip(
                    key: Key('pg-rent-month-${month.year}-${month.month}'),
                    label: pgMonthShort(month),
                    selected: month == _month,
                    onTap: () => setState(() => _month = month),
                  ),
              ],
            ),
            _gap,
            PgOrange(
              child: Row(
                children: [
                  SizedBox(
                    width: 92,
                    child: Column(
                      children: [
                        Text(
                          '$percent%',
                          style: Hz.display.copyWith(
                            fontSize: 24,
                            color: Colors.white,
                          ),
                        ),
                        Text(
                          homiziText(context, 'collected'),
                          style: const TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w700,
                            color: Colors.white,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const PgOrangeLabel('Rent'),
                        Text(
                          formatInr(collected),
                          style: Hz.display.copyWith(
                            fontSize: 22,
                            color: Colors.white,
                          ),
                        ),
                        Text(
                          homiziText(
                            context,
                            'of ${formatInr(due)} · $pending pending',
                          ),
                          style: const TextStyle(
                            fontSize: 12.5,
                            color: Color(0xEBFFFFFF),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const HzArt('fee_one_month', size: 60),
                ],
              ),
            ),
            _gap,
            if (rows == null)
              const RowListSkeleton(padding: EdgeInsets.zero)
            else
              PgBox(
                padding: const EdgeInsets.fromLTRB(14, 2, 14, 2),
                child: Column(
                  children: [
                    for (var i = 0; i < rows.length; i++)
                      Container(
                        key: Key('pg-rent-${rows[i].tenancyId}'),
                        padding: const EdgeInsets.symmetric(vertical: 10),
                        decoration: BoxDecoration(
                          border: i == 0
                              ? null
                              : const Border(
                                  top: BorderSide(color: Color(0xFFF1ECE7)),
                                ),
                        ),
                        child: Row(
                          children: [
                            PgAvatar(name: rows[i].residentName),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    rows[i].residentName,
                                    style: Hz.display.copyWith(
                                      fontSize: 14.5,
                                      letterSpacing: 0,
                                    ),
                                  ),
                                  Text(
                                    '${rows[i].roomLabel} · '
                                    '${formatInr(rows[i].amountInr)}',
                                    style: TextStyle(
                                      fontSize: 12.5,
                                      color: rows[i].paid
                                          ? Hz.muted
                                          : Hz.accent,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            if (rows[i].paid)
                              const PgPill('Paid', tone: 'ok')
                            else
                              PgChipButton(
                                buttonKey: Key(
                                  'pg-rent-paid-${rows[i].tenancyId}',
                                ),
                                dark: true,
                                label: 'Mark paid',
                                onTap: _busyId == null
                                    ? () => _markPaid(rows[i])
                                    : null,
                              ),
                          ],
                        ),
                      ),
                  ],
                ),
              ),
            _gap,
            PgBox(
              padding: EdgeInsets.zero,
              child: InkWell(
                key: const Key('pg-rent-change-rents'),
                borderRadius: BorderRadius.circular(20),
                onTap: () => context.push(
                  pgToolUri(
                    RoutePaths.pgUpdateRent,
                    widget.propertyId,
                    widget.title,
                  ),
                ),
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(14, 12, 12, 12),
                  child: Row(
                    children: [
                      const HzArt('share_double', size: 48),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              homiziText(context, 'Change room rents'),
                              style: Hz.display.copyWith(
                                fontSize: 14,
                                letterSpacing: 0,
                              ),
                            ),
                            Text(
                              homiziText(context, 'Per bed, per room'),
                              style: const TextStyle(
                                fontSize: 12,
                                color: Hz.muted,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const Icon(Icons.chevron_right, color: Hz.muted),
                    ],
                  ),
                ),
              ),
            ),
          ],
        );
      },
    );
  }
}

// ------------------------------------------------------ Requests and notices

/// Canvas "Requests & notices": what tenants raised, open, being fixed or
/// fixed.
class PgIssuesPage extends ConsumerStatefulWidget {
  const PgIssuesPage({
    required this.propertyId,
    required this.title,
    super.key,
  });

  final String propertyId;
  final String title;

  @override
  ConsumerState<PgIssuesPage> createState() => _PgIssuesPageState();
}

class _PgIssuesPageState extends ConsumerState<PgIssuesPage> {
  var _tab = 0;
  String? _busyId;

  Future<void> _next(PgIssue issue) async {
    setState(() => _busyId = issue.id);
    try {
      await ref
          .read(pgManageGatewayProvider)
          .setIssueStatus(
            issue.id,
            issue.status == 'open' ? 'in_progress' : 'resolved',
          );
      ref.invalidate(pgBookProvider(widget.propertyId));
      if (mounted) {
        _say(context, 'Issue updated');
      }
    } on PgManageFailure catch (error) {
      if (mounted) {
        _say(context, error.message);
      }
    } finally {
      if (mounted) {
        setState(() => _busyId = null);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final header = PgHeader(
      plain: 'Requests &',
      italic: 'notices',
      subtitle: 'Fix issues and talk to everyone at once',
      onBack: () => _leave(context),
    );
    return _BookGate(
      propertyId: widget.propertyId,
      header: header,
      builder: (book) {
        if (book.issues.isEmpty) {
          return PgPage(
            pageKey: const Key('pg-issues-page'),
            header: PgHeader(
              plain: 'Requests and notices',
              italic: '',
              onBack: () => _leave(context),
            ),
            children: [
              HzEmptyPage(
                key: const Key('pg-manage-no-issues'),
                art: 'am_washing',
                badge: 'All quiet',
                title: 'No requests',
                italic: 'from tenants',
                body:
                    'When a tenant reports a problem it shows up here, for you to fix and mark done.',
                steps: const [
                  ('scene_chat', 'Tenant asks', 'Geyser, Wi-Fi…'),
                  ('step_rules', 'Assign', 'To your staff'),
                  ('scene_verified', 'Mark fixed', 'Tenant is told'),
                ],
                cta: 'Back to my PG',
                onCta: () => _leave(context),
              ),
            ],
          );
        }
        const states = ['open', 'in_progress', 'resolved'];
        final counts = [
          for (final state in states)
            book.issues.where((issue) => issue.status == state).length,
        ];
        final shown = [
          for (final issue in book.issues)
            if (issue.status == states[_tab]) issue,
        ];
        return PgPage(
          pageKey: const Key('pg-issues-page'),
          header: header,
          children: [
            PgTabs(
              keyPrefix: 'pg-issues-tab',
              labels: [
                '${counts[0]} open',
                '${counts[1]} in progress',
                '${counts[2]} fixed',
              ],
              selected: _tab,
              onSelected: (i) => setState(() => _tab = i),
            ),
            _gap,
            const HzPgLabel('Tenant requests'),
            if (shown.isEmpty)
              const HzEmptyLine(
                'Nothing here right now.',
                art: 'scene_verified',
              )
            else
              PgBox(
                padding: const EdgeInsets.fromLTRB(14, 2, 14, 2),
                child: Column(
                  children: [
                    for (var i = 0; i < shown.length; i++)
                      _IssueRow(
                        issue: shown[i],
                        first: i == 0,
                        onNext: _busyId != null || shown[i].status == 'resolved'
                            ? null
                            : () => _next(shown[i]),
                      ),
                  ],
                ),
              ),
          ],
        );
      },
    );
  }
}

/// Picture for an issue from its words.
String pgIssueArt(String title) {
  final t = title.toLowerCase();
  if (t.contains('geyser') || t.contains('hot water')) {
    return 'am_geyser';
  }
  if (t.contains('wi-fi') || t.contains('wifi') || t.contains('internet')) {
    return 'am_wifi';
  }
  if (t.contains('wash')) {
    return 'am_washing';
  }
  if (t.contains('ac') || t.contains('air')) {
    return 'am_ac';
  }
  return 'step_rules';
}

/// "today", "yesterday" or "3 days ago".
String pgAgo(DateTime at, {DateTime? now}) {
  final today = now ?? DateTime.now();
  final days = DateTime(
    today.year,
    today.month,
    today.day,
  ).difference(DateTime(at.year, at.month, at.day)).inDays;
  if (days <= 0) {
    return 'today';
  }
  if (days == 1) {
    return 'yesterday';
  }
  return '$days days ago';
}

class _IssueRow extends StatelessWidget {
  const _IssueRow({
    required this.issue,
    required this.first,
    required this.onNext,
  });

  final PgIssue issue;
  final bool first;
  final VoidCallback? onNext;

  @override
  Widget build(BuildContext context) {
    final steps = switch (issue.status) {
      'in_progress' => 2,
      'resolved' => 3,
      _ => 1,
    };
    final done = issue.status == 'resolved';
    return Container(
      key: Key('pg-issue-${issue.id}'),
      padding: const EdgeInsets.symmetric(vertical: 12),
      decoration: BoxDecoration(
        border: first
            ? null
            : const Border(top: BorderSide(color: Color(0xFFF1ECE7))),
      ),
      child: Row(
        children: [
          HzArt(pgIssueArt(issue.title)),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  issue.title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: Hz.display.copyWith(fontSize: 14.5, letterSpacing: 0),
                ),
                Text(
                  homiziText(context, 'Raised ${pgAgo(issue.createdAt)}'),
                  style: const TextStyle(fontSize: 12, color: Hz.muted),
                ),
                const SizedBox(height: 6),
                Row(
                  children: [
                    for (var i = 0; i < 3; i++) ...[
                      if (i > 0) const SizedBox(width: 4),
                      Expanded(
                        child: Container(
                          height: 4,
                          decoration: BoxDecoration(
                            color: i < steps
                                ? (done ? const Color(0xFF1E9E55) : Hz.orange)
                                : const Color(0xFFF3ECE6),
                            borderRadius: BorderRadius.circular(4),
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(width: 10),
          if (onNext != null)
            PgChipButton(
              buttonKey: Key('pg-issue-next-${issue.id}'),
              dark: true,
              label: issue.status == 'open' ? 'Start' : 'Mark fixed',
              onTap: onNext,
            )
          else if (done)
            const PgPill('Fixed', tone: 'ok'),
        ],
      ),
    );
  }
}
