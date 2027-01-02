import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:homizi/core/format/inr.dart';
import 'package:homizi/core/l10n/translate.dart';
import 'package:homizi/core/routing/route_paths.dart';
import 'package:homizi/core/widgets/water_score.dart';
import 'package:homizi/features/host/host_leads_screen.dart';
import 'package:homizi/features/listings/domain/poster_kind.dart';
import 'package:homizi/features/owner/owner_dashboard_screen.dart';
import 'package:homizi/features/owner/owner_gateway.dart';
import 'package:homizi/features/owner/owner_models.dart';
import 'package:homizi/features/pg_manage/pg_manage_models.dart';
import 'package:homizi/features/pg_manage/pg_manage_providers.dart';
import 'package:homizi/features/pg_manage/pg_pages.dart';
import 'package:homizi/ui/design/hz.dart';
import 'package:homizi/ui/design/hz_final_pg.dart';
import 'package:homizi/ui/design/hz_owner.dart';
import 'package:homizi/ui/design/hz_social.dart';
import 'package:homizi/ui/kit/homizi_refresh_indicator.dart';
import 'package:homizi/ui/kit/homizi_skeleton.dart';
import 'package:homizi/ui/kit/homizi_toast.dart';

/// The PG rows of the owner's own listings, drafts included. Only when no
/// row carries a type at all (the server sent none) are all rows kept, since a
/// PG owner's listings are then assumed to be their PGs.
List<OwnerListing> pgListingsOnly(List<OwnerListing> rows) {
  final anyTyped = rows.any((row) => row.propertyType.trim().isNotEmpty);
  if (!anyTyped) {
    return rows;
  }
  return [
    for (final row in rows)
      if (row.propertyType.trim() == 'pg' ||
          row.propertyType.trim() == posterPg)
        row,
  ];
}

/// PG owner's Home on the canvas: their PG from `list_my_listings`, beds
/// from the PG tables, rooms to manage, what is coming up and new
/// enquiries.
class PgOwnerHome extends ConsumerWidget {
  const PgOwnerHome({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final listings = ref.watch(ownerListingsProvider);
    final pgs = pgListingsOnly(listings.asData?.value ?? const []);
    final first = pgs.isEmpty ? null : pgs.first;
    return Scaffold(
      key: const Key('pg-owner-home'),
      backgroundColor: Colors.white,
      body: SafeArea(
        bottom: false,
        child: HomiziRefreshIndicator(
          onRefresh: () async {
            ref.invalidate(ownerListingsProvider);
            if (first != null) {
              ref
                ..invalidate(pgBookProvider(first.id))
                ..invalidate(pgLeadsProvider(first.id));
            }
          },
          child: ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.fromLTRB(20, 18, 20, 110),
            children: listings.when(
              loading: () => const [
                ListingListSkeleton(count: 2, padding: EdgeInsets.zero),
              ],
              error: (error, stack) => [
                HzEmptyLine(
                  error is OwnerFailure
                      ? error.message
                      : 'Check the connection and try again.',
                  key: const Key('pg-owner-error'),
                  art: 'home_pg',
                  title: 'Your PG did not load',
                ),
                const SizedBox(height: 12),
                HzCta(
                  label: 'Try again',
                  onPressed: () => ref.invalidate(ownerListingsProvider),
                ),
              ],
              data: (_) => first == null
                  ? [
                      _EmptyHome(
                        onCta: () =>
                            context.push('${RoutePaths.postPg}?list=1'),
                      ),
                    ]
                  : [_PgDesk(listing: first)],
            ),
          ),
        ),
      ),
    );
  }
}

/// Canvas PgHomeEmpty: "Your PG" and the first-room steps.
class _EmptyHome extends StatelessWidget {
  const _EmptyHome({required this.onCta});

  final VoidCallback onCta;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          homiziText(context, 'Your PG'),
          style: Hz.display.copyWith(fontSize: 21),
        ),
        const SizedBox(height: 14),
        HzEmptyPage(
          key: const Key('pg-owner-empty'),
          art: 'role_pg',
          badge: 'Seekers looking near you',
          title: 'Add your first',
          italic: 'room',
          body:
              'Add rooms and beds, set the rent, and your beds, tenants and rent all show up here.',
          steps: const [
            ('share_double', 'Add a room', 'Beds and sharing'),
            ('paid_owner', 'Set rent', 'Per bed'),
            ('glass_pg', 'Fill beds', 'Allocate tenants'),
          ],
          cta: 'Add a room',
          ctaKey: const Key('pg-add'),
          onCta: onCta,
          footnote: 'Free to list · verified seekers only',
        ),
      ],
    );
  }
}

class _PgDesk extends ConsumerStatefulWidget {
  const _PgDesk({required this.listing});

  final OwnerListing listing;

  @override
  ConsumerState<_PgDesk> createState() => _PgDeskState();
}

class _PgDeskState extends ConsumerState<_PgDesk> {
  var _tab = 0;
  String? _busyIssue;

  String get _id => widget.listing.id;

  String get _title => widget.listing.title;

  void _open(String path, {String? bed}) =>
      context.push(pgToolUri(path, _id, _title, bed: bed));

  Future<void> _fix(PgIssue issue) async {
    setState(() => _busyIssue = issue.id);
    try {
      await ref
          .read(pgManageGatewayProvider)
          .setIssueStatus(issue.id, 'resolved');
      ref.invalidate(pgBookProvider(_id));
    } on PgManageFailure catch (error) {
      if (mounted) {
        showHomiziToast(
          context,
          homiziText(context, error.message),
          kind: HomiziToastKind.error,
        );
      }
    } finally {
      if (mounted) {
        setState(() => _busyIssue = null);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final book = ref.watch(pgBookProvider(_id));
    return book.when(
      loading: () => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _Header(listing: widget.listing),
          const SizedBox(height: 16),
          const ListingListSkeleton(count: 2, padding: EdgeInsets.zero),
        ],
      ),
      error: (error, stack) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _Header(listing: widget.listing),
          const SizedBox(height: 16),
          HzEmptyLine(
            error is PgManageFailure
                ? error.message
                : 'Check the connection and try again.',
            key: const Key('pg-manage-error'),
            art: 'home_pg',
            title: 'Rooms did not load',
          ),
        ],
      ),
      data: (book) {
        if (book.rooms.isEmpty) {
          return _EmptyHome(onCta: () => _open(RoutePaths.pgRoom));
        }
        return _desk(context, book);
      },
    );
  }

  Widget _desk(BuildContext context, PgBook book) {
    final leads = [
      for (final row
          in ref.watch(pgLeadsProvider(_id)).asData?.value ??
              const <HostLeadRow>[])
        if (row.lead.status == 'new') row,
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _Header(listing: widget.listing),
        const SizedBox(height: 16),
        _Occupancy(
          listing: widget.listing,
          book: book,
          onFree: () => _open(RoutePaths.pgAllocate),
          onHeld: () => context.go(RoutePaths.pgEnquiries),
          onLeaving: () => _open(RoutePaths.pgVacate),
        ),
        const SizedBox(height: 14),
        _ManageRooms(
          listingId: _id,
          onStop: _open,
          onAddPg: () => context.push(RoutePaths.pgAdd),
        ),
        const SizedBox(height: 18),
        PgTabs(
          keyPrefix: 'pg-home-tab',
          labels: const ['Beds', 'Rent', 'Tenants'],
          selected: _tab,
          onSelected: (i) => setState(() => _tab = i),
        ),
        const SizedBox(height: 12),
        switch (_tab) {
          1 => _RentPanel(book: book),
          2 => _TenantsPanel(book: book),
          _ => _BedsPanel(
            book: book,
            onFree: (bed) => _open(RoutePaths.pgAllocate, bed: bed.id),
            onTaken: (bed) => _open(RoutePaths.pgVacate, bed: bed.id),
          ),
        },
        const SizedBox(height: 10),
        _RentBookLink(onTap: () => _open(RoutePaths.pgRent)),
        const SizedBox(height: 14),
        _ComingUp(
          book: book,
          busyIssue: _busyIssue,
          onIssues: () => _open(RoutePaths.pgIssues),
          onVacate: (bed) => _open(RoutePaths.pgVacate, bed: bed.id),
          onFix: _fix,
        ),
        if (leads.isNotEmpty) ...[
          const SizedBox(height: 14),
          _NewEnquiries(
            leads: leads,
            onAllocate: () => _open(RoutePaths.pgAllocate),
            onReply: () => context.go(RoutePaths.pgEnquiries),
          ),
        ],
      ],
    );
  }
}

class _Header extends StatelessWidget {
  const _Header({required this.listing});

  final OwnerListing listing;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        const HzArt('home_pg', size: 48),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Text(
                    homiziText(context, 'PG owner'),
                    style: const TextStyle(fontSize: 12.5, color: Hz.muted),
                  ),
                  if (listing.chip == 'live') ...[
                    const SizedBox(width: 8),
                    const HzStatusPill(label: 'Live', tone: 'live'),
                  ],
                ],
              ),
              Text(
                listing.title.trim().isEmpty
                    ? homiziText(context, 'Your PG')
                    : listing.title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: Hz.display.copyWith(fontSize: 22),
              ),
            ],
          ),
        ),
        HzIconButton(
          icon: Icons.notifications_none,
          label: 'Notifications',
          onPressed: () => context.push(RoutePaths.notifications),
        ),
      ],
    );
  }
}

class _Occupancy extends StatelessWidget {
  const _Occupancy({
    required this.listing,
    required this.book,
    required this.onFree,
    required this.onHeld,
    required this.onLeaving,
  });

  final OwnerListing listing;
  final PgBook book;
  final VoidCallback onFree;
  final VoidCallback onHeld;
  final VoidCallback onLeaving;

  @override
  Widget build(BuildContext context) {
    final occupancy = book.occupancy;
    final rooms = book.rooms.length;
    final place = listing.place.trim();
    DateTime? soonest;
    for (final room in book.rooms) {
      for (final bed in room.beds) {
        final out = bed.resident?.moveOutOn;
        if (out != null && (soonest == null || out.isBefore(soonest))) {
          soonest = out;
        }
      }
    }
    final line = [
      if (place.isNotEmpty && place != ',') place,
      homiziText(context, rooms == 1 ? '1 room' : '$rooms rooms'),
    ].join(' · ');
    return Container(
      key: Key('pg-occupancy-${listing.id}'),
      padding: const EdgeInsets.all(16),
      decoration: Hz.card(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              HomiziWaterScore(
                percent: occupancy.percent,
                size: 88,
                caption: 'filled',
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      homiziText(
                        context,
                        '${occupancy.occupied} of ${occupancy.beds} beds filled',
                      ),
                      style: Hz.display.copyWith(fontSize: 19, height: 1.2),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      line,
                      style: const TextStyle(fontSize: 12, color: Hz.muted),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              _Count(
                countKey: const Key('pg-count-free'),
                value: occupancy.free,
                label: 'Free',
                color: const Color(0xFF14632F),
                art: 'share_single',
                onTap: onFree,
              ),
              const SizedBox(width: 8),
              _Count(
                countKey: const Key('pg-count-held'),
                value: occupancy.held,
                label: 'On hold',
                color: const Color(0xFFB3330F),
                art: 'step_rules',
                onTap: onHeld,
              ),
              const SizedBox(width: 8),
              _Count(
                countKey: const Key('pg-count-leaving'),
                value: occupancy.leaving,
                label: soonest == null
                    ? 'Leaving'
                    : 'Leaving ${pgDay(soonest)}',
                color: Hz.ink,
                art: 'visit_no',
                onTap: onLeaving,
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _Count extends StatelessWidget {
  const _Count({
    required this.value,
    required this.label,
    required this.color,
    required this.art,
    required this.onTap,
    this.countKey,
  });

  final int value;
  final String label;
  final Color color;
  final String art;
  final VoidCallback onTap;
  final Key? countKey;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: InkWell(
        key: countKey,
        borderRadius: BorderRadius.circular(14),
        onTap: onTap,
        child: Stack(
          children: [
            Padding(
              padding: const EdgeInsets.all(10),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '$value',
                    style: Hz.display.copyWith(fontSize: 20, color: color),
                  ),
                  Text(
                    homiziText(context, label),
                    style: const TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w600,
                      color: Hz.muted,
                    ),
                  ),
                ],
              ),
            ),
            Positioned(right: 6, top: 6, child: HzArt(art, size: 32)),
          ],
        ),
      ),
    );
  }
}

class _ManageRooms extends StatelessWidget {
  const _ManageRooms({
    required this.listingId,
    required this.onStop,
    required this.onAddPg,
  });

  final String listingId;
  final void Function(String path, {String? bed}) onStop;
  final VoidCallback onAddPg;

  @override
  Widget build(BuildContext context) {
    final stops = [
      (
        Key('pg-manage-open-$listingId'),
        'home_room',
        'Add room',
        RoutePaths.pgRoom,
      ),
      (
        const Key('pg-manage-update-rent'),
        'fee_fixed',
        'Update rent',
        RoutePaths.pgUpdateRent,
      ),
      (
        const Key('pg-manage-allocate'),
        'share_single',
        'Allocate bed',
        RoutePaths.pgAllocate,
      ),
      (
        const Key('pg-manage-vacate'),
        'visit_no',
        'Vacate bed',
        RoutePaths.pgVacate,
      ),
    ];
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 14),
      decoration: Hz.card(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            homiziText(context, 'Manage rooms'),
            style: Hz.display.copyWith(
              fontSize: 16.5,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 10),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              for (final (key, art, label, path) in stops)
                Expanded(
                  child: InkWell(
                    key: key,
                    borderRadius: BorderRadius.circular(14),
                    onTap: () => onStop(path),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        vertical: 10,
                        horizontal: 4,
                      ),
                      child: Column(
                        children: [
                          HzArt(art, size: 46),
                          const SizedBox(height: 6),
                          Text(
                            homiziText(context, label),
                            textAlign: TextAlign.center,
                            style: const TextStyle(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w700,
                              color: Hz.ink,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 10),
          Material(
            color: const Color(0xFFFFF1EB),
            borderRadius: BorderRadius.circular(14),
            child: InkWell(
              key: const Key('pg-add'),
              borderRadius: BorderRadius.circular(14),
              onTap: onAddPg,
              child: SizedBox(
                height: 46,
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    const HzArt('home_pg', size: 30),
                    const SizedBox(width: 8),
                    Text(
                      homiziText(context, 'Add another PG'),
                      style: const TextStyle(
                        fontSize: 13.5,
                        fontWeight: FontWeight.w700,
                        color: Color(0xFFB3330F),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _BedsPanel extends StatelessWidget {
  const _BedsPanel({
    required this.book,
    required this.onFree,
    required this.onTaken,
  });

  final PgBook book;
  final ValueChanged<PgBed> onFree;
  final ValueChanged<PgBed> onTaken;

  @override
  Widget build(BuildContext context) {
    const line = Border(top: BorderSide(color: Color(0xFFF1ECE7)));
    return Container(
      key: const Key('pg-home-beds'),
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 6),
      decoration: Hz.card(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Padding(
            padding: EdgeInsets.fromLTRB(0, 8, 0, 10),
            child: PgBedLegend(hint: 'Tap + to allocate'),
          ),
          for (final room in book.rooms)
            Container(
              key: Key('pg-room-${room.id}'),
              padding: const EdgeInsets.symmetric(vertical: 11),
              decoration: const BoxDecoration(border: line),
              child: Row(
                children: [
                  SizedBox(
                    width: 64,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          room.label,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontWeight: FontWeight.w700,
                            color: Hz.ink,
                          ),
                        ),
                        Text(
                          homiziText(context, pgShareName(room.sharing)),
                          style: const TextStyle(
                            fontSize: 11.5,
                            color: Hz.muted,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Wrap(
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
                            initials: bed.resident == null
                                ? ''
                                : pgInitials(bed.resident!.name),
                            leaving: bed.resident?.leaving ?? false,
                            label: bed.isOccupied
                                ? 'Bed ${bed.label} · ${bed.resident!.name}'
                                : 'Bed ${bed.label} · Open',
                            onTap: bed.isOccupied
                                ? () => onTaken(bed)
                                : bed.isHeld
                                ? null
                                : () => onFree(bed),
                          ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  Text(
                    formatInr(room.rentPerBedInr),
                    style: const TextStyle(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w700,
                      color: Hz.ink,
                    ),
                  ),
                ],
              ),
            ),
          Container(
            padding: const EdgeInsets.fromLTRB(0, 10, 0, 8),
            decoration: const BoxDecoration(border: line),
            child: Row(
              children: [
                const HzArt('fee_fixed', size: 32),
                const SizedBox(width: 10),
                Expanded(
                  child: Text.rich(
                    TextSpan(
                      style: const TextStyle(
                        fontSize: 11.5,
                        height: 1.4,
                        color: Hz.muted,
                      ),
                      children: [
                        TextSpan(
                          text:
                              '${homiziText(context, 'Rent is per bed, per month.')} ',
                        ),
                        TextSpan(
                          text: homiziText(context, 'Orange dot'),
                          style: const TextStyle(
                            fontWeight: FontWeight.w700,
                            color: Hz.accent,
                          ),
                        ),
                        TextSpan(
                          text:
                              ' ${homiziText(context, 'means leaving soon.')}',
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _RentPanel extends StatelessWidget {
  const _RentPanel({required this.book});

  final PgBook book;

  static const _months = [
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

  @override
  Widget build(BuildContext context) {
    final rows = book.rent;
    final due = rows.fold<int>(0, (sum, row) => sum + row.amountInr);
    final collected = rows
        .where((row) => row.paid)
        .fold<int>(0, (sum, row) => sum + row.amountInr);
    final paid = rows.where((row) => row.paid).length;
    final unpaid = [
      for (final row in rows)
        if (!row.paid) row,
    ];
    var deposits = 0;
    for (final room in book.rooms) {
      for (final bed in room.beds) {
        deposits += bed.resident?.depositInr ?? 0;
      }
    }
    final share = due == 0 ? 0.0 : collected / due;
    final month = _months[DateTime.now().month - 1];
    return Column(
      key: const Key('pg-home-rent'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Container(
          padding: const EdgeInsets.all(16),
          decoration: Hz.card(),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                homiziText(context, '$month rent'),
                style: const TextStyle(
                  fontWeight: FontWeight.w700,
                  color: Hz.ink,
                ),
              ),
              const SizedBox(height: 8),
              Row(
                crossAxisAlignment: CrossAxisAlignment.baseline,
                textBaseline: TextBaseline.alphabetic,
                children: [
                  Text(
                    formatInr(collected),
                    style: Hz.display.copyWith(fontSize: 28),
                  ),
                  const SizedBox(width: 6),
                  Flexible(
                    child: Text(
                      homiziText(context, 'of ${formatInr(due)} collected'),
                      style: const TextStyle(fontSize: 13, color: Hz.muted),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              ClipRRect(
                borderRadius: BorderRadius.circular(8),
                child: LinearProgressIndicator(
                  value: share,
                  minHeight: 8,
                  color: Hz.orange,
                  backgroundColor: const Color(0xFFF0EBE6),
                ),
              ),
              const SizedBox(height: 14),
              Row(
                children: [
                  _Stat(
                    value: '$paid',
                    label: 'Paid',
                    color: const Color(0xFF1E6B3A),
                  ),
                  _Stat(
                    value: formatInr(due - collected),
                    label: '${unpaid.length} pending',
                    color: const Color(0xFFB3330F),
                  ),
                  _Stat(
                    value: formatInrCompact(deposits),
                    label: 'Deposits held',
                    color: Hz.ink,
                  ),
                ],
              ),
            ],
          ),
        ),
        if (unpaid.isNotEmpty) ...[
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.fromLTRB(16, 2, 16, 2),
            decoration: Hz.card(),
            child: Column(
              children: [
                for (var i = 0; i < unpaid.length; i++)
                  _PersonLine(
                    first: i == 0,
                    name: unpaid[i].residentName,
                    line:
                        '${unpaid[i].roomLabel} · ${formatInr(unpaid[i].amountInr)}',
                    trailing: const PgPill('Rent due', tone: 'warn'),
                  ),
              ],
            ),
          ),
        ],
      ],
    );
  }
}

class _Stat extends StatelessWidget {
  const _Stat({required this.value, required this.label, required this.color});

  final String value;
  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(value, style: Hz.display.copyWith(fontSize: 18, color: color)),
            Text(
              homiziText(context, label),
              style: const TextStyle(
                fontSize: 11.5,
                fontWeight: FontWeight.w600,
                color: Hz.muted,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _TenantsPanel extends StatelessWidget {
  const _TenantsPanel({required this.book});

  final PgBook book;

  @override
  Widget build(BuildContext context) {
    final paid = {
      for (final row in book.rent)
        if (row.paid) row.tenancyId,
    };
    final living = <(PgRoom, PgBed)>[
      for (final room in book.rooms)
        for (final bed in room.beds)
          if (bed.isOccupied) (room, bed),
    ];
    if (living.isEmpty) {
      return const HzEmptyLine(
        'Nobody lives here yet. Tap a free bed to allocate it.',
        key: Key('pg-home-tenants'),
        art: 'share_double',
      );
    }
    return Container(
      key: const Key('pg-home-tenants'),
      padding: const EdgeInsets.fromLTRB(16, 2, 16, 2),
      decoration: Hz.card(),
      child: Column(
        children: [
          for (var i = 0; i < living.length; i++)
            _PersonLine(
              first: i == 0,
              name: living[i].$2.resident!.name,
              line: '${living[i].$1.label} · Bed ${living[i].$2.label}',
              trailing: living[i].$2.resident!.leaving
                  ? PgPill(
                      'Leaves ${pgDay(living[i].$2.resident!.moveOutOn!)}',
                      tone: 'warn',
                    )
                  : paid.contains(living[i].$2.resident!.tenancyId)
                  ? const PgPill('Paid', tone: 'ok')
                  : const PgPill('Rent due', tone: 'warn'),
            ),
        ],
      ),
    );
  }
}

class _PersonLine extends StatelessWidget {
  const _PersonLine({
    required this.first,
    required this.name,
    required this.line,
    required this.trailing,
  });

  final bool first;
  final String name;
  final String line;
  final Widget trailing;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 11),
      decoration: BoxDecoration(
        border: first
            ? null
            : const Border(top: BorderSide(color: Color(0xFFF1ECE7))),
      ),
      child: Row(
        children: [
          PgAvatar(name: name, size: 38),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontWeight: FontWeight.w700,
                    color: Hz.ink,
                  ),
                ),
                Text(
                  homiziText(context, line),
                  style: const TextStyle(fontSize: 12, color: Hz.muted),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          trailing,
        ],
      ),
    );
  }
}

class _RentBookLink extends StatelessWidget {
  const _RentBookLink({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(14),
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFFFFF4EC), Color(0xFFFFE3D2)],
        ),
      ),
      child: Material(
        type: MaterialType.transparency,
        child: InkWell(
          key: const Key('pg-open-rent-book'),
          borderRadius: BorderRadius.circular(14),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            child: Row(
              children: [
                const HzArt('fee_days', size: 42),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        homiziText(context, 'Open rent book'),
                        style: Hz.display.copyWith(
                          fontSize: 14,
                          letterSpacing: 0,
                        ),
                      ),
                      Text(
                        homiziText(context, 'Rent paid and due, room rents'),
                        style: const TextStyle(fontSize: 12, color: Hz.muted),
                      ),
                    ],
                  ),
                ),
                const Text(
                  '›',
                  style: TextStyle(
                    fontSize: 22,
                    fontWeight: FontWeight.w700,
                    color: Hz.accent,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _ComingUp extends StatelessWidget {
  const _ComingUp({
    required this.book,
    required this.busyIssue,
    required this.onIssues,
    required this.onVacate,
    required this.onFix,
  });

  final PgBook book;
  final String? busyIssue;
  final VoidCallback onIssues;
  final ValueChanged<PgBed> onVacate;
  final ValueChanged<PgIssue> onFix;

  @override
  Widget build(BuildContext context) {
    final leaving =
        <(PgRoom, PgBed)>[
          for (final room in book.rooms)
            for (final bed in room.beds)
              if (bed.resident?.leaving ?? false) (room, bed),
        ]..sort(
          (a, b) =>
              a.$2.resident!.moveOutOn!.compareTo(b.$2.resident!.moveOutOn!),
        );
    final open = [
      for (final issue in book.issues)
        if (issue.status != 'resolved') issue,
    ];
    final rows = <Widget>[
      for (final (room, bed) in leaving)
        _Upcoming(
          leading: const HzArt('visit_no', size: 42),
          title:
              '${bed.resident!.name} moves out · ${pgDay(bed.resident!.moveOutOn!)}',
          line:
              '${room.label} · Bed ${bed.label} opens · deposit ${formatInr(bed.resident!.depositInr)}',
          action: PgChipButton(
            buttonKey: Key('pg-coming-vacate-${bed.id}'),
            label: 'Settle',
            onTap: () => onVacate(bed),
          ),
        ),
      for (final issue in open)
        _Upcoming(
          leading: HzArt(pgIssueArt(issue.title), size: 42),
          title: issue.title,
          line: 'Raised ${pgAgo(issue.createdAt)}',
          action: PgChipButton(
            buttonKey: Key('pg-issue-next-${issue.id}'),
            label: 'Mark fixed',
            onTap: busyIssue == null ? () => onFix(issue) : null,
          ),
        ),
    ];
    return Container(
      key: const Key('pg-coming-up'),
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
      decoration: Hz.card(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  homiziText(context, 'Coming up'),
                  style: Hz.display.copyWith(
                    fontSize: 16.5,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              InkWell(
                key: const Key('pg-requests-link'),
                onTap: onIssues,
                child: Text(
                  homiziText(context, 'Requests & notices ›'),
                  style: const TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w700,
                    color: Hz.accent,
                  ),
                ),
              ),
            ],
          ),
          if (rows.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 12),
              child: Text(
                homiziText(
                  context,
                  'Nothing coming up. Move-outs and requests show here.',
                ),
                style: const TextStyle(fontSize: 12.5, color: Hz.muted),
              ),
            )
          else
            for (var i = 0; i < rows.length; i++)
              Container(
                decoration: BoxDecoration(
                  border: i == 0
                      ? null
                      : const Border(top: BorderSide(color: Color(0xFFF1ECE7))),
                ),
                child: rows[i],
              ),
        ],
      ),
    );
  }
}

class _Upcoming extends StatelessWidget {
  const _Upcoming({
    required this.leading,
    required this.title,
    required this.line,
    required this.action,
  });

  final Widget leading;
  final String title;
  final String line;
  final Widget action;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 11),
      child: Row(
        children: [
          leading,
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  homiziText(context, title),
                  style: const TextStyle(
                    fontWeight: FontWeight.w700,
                    color: Hz.ink,
                  ),
                ),
                Text(
                  homiziText(context, line),
                  style: const TextStyle(fontSize: 12, color: Hz.muted),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          action,
        ],
      ),
    );
  }
}

class _NewEnquiries extends StatelessWidget {
  const _NewEnquiries({
    required this.leads,
    required this.onAllocate,
    required this.onReply,
  });

  final List<HostLeadRow> leads;
  final VoidCallback onAllocate;
  final VoidCallback onReply;

  @override
  Widget build(BuildContext context) {
    final shown = leads.take(3).toList();
    return Container(
      key: const Key('pg-new-enquiries'),
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
      decoration: Hz.card(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  homiziText(context, 'New enquiries'),
                  style: Hz.display.copyWith(
                    fontSize: 16.5,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: Hz.accent,
                  borderRadius: BorderRadius.circular(99),
                ),
                child: Text(
                  '${leads.length}',
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: Colors.white,
                  ),
                ),
              ),
            ],
          ),
          for (var i = 0; i < shown.length; i++)
            Container(
              key: Key('pg-enquiry-${shown[i].lead.id}'),
              decoration: BoxDecoration(
                border: i == 0
                    ? null
                    : const Border(top: BorderSide(color: Color(0xFFF1ECE7))),
              ),
              child: _Upcoming(
                leading: PgAvatar(name: shown[i].lead.nameLabel, size: 38),
                title: shown[i].lead.nameLabel,
                line: shown[i].lead.kind == 'visit'
                    ? 'Asked for a visit · ${pgDay(shown[i].lead.createdAt)}'
                    : 'Enquired · ${pgDay(shown[i].lead.createdAt)}',
                action: i == 0
                    ? PgChipButton(
                        label: 'Allocate',
                        soft: true,
                        onTap: onAllocate,
                      )
                    : PgChipButton(label: 'Reply', onTap: onReply),
              ),
            ),
        ],
      ),
    );
  }
}
