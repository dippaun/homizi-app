import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:homizi/core/l10n/translate.dart';
import 'package:homizi/core/routing/route_paths.dart';
import 'package:homizi/core/supabase/supabase_ready.dart';
import 'package:homizi/features/chat/open_profile_chat.dart';
import 'package:homizi/features/demo/demo_success.dart';
import 'package:homizi/features/host/host_leads_screen.dart';
import 'package:homizi/features/owner/owner_dashboard_screen.dart';
import 'package:homizi/features/owner/owner_gateway.dart';
import 'package:homizi/features/owner/owner_models.dart';
import 'package:homizi/features/owner/owner_providers.dart';
import 'package:homizi/features/post_property/pg_owner_home.dart';
import 'package:homizi/features/seekers/host_seeker_cards.dart';
import 'package:homizi/ui/design/hz.dart';
import 'package:homizi/ui/design/hz_final_pg.dart';
import 'package:homizi/ui/design/hz_social.dart';
import 'package:homizi/ui/kit/kit.dart';

/// "1h", "3d": how long ago an enquiry came in.
String pgEnquiryAge(DateTime at, {DateTime? now}) {
  final gap = (now ?? DateTime.now()).difference(at);
  if (gap.inMinutes < 60) {
    return '${gap.inMinutes < 1 ? 1 : gap.inMinutes}m';
  }
  if (gap.inHours < 24) {
    return '${gap.inHours}h';
  }
  return '${gap.inDays}d';
}

/// The PG owner's Enquiries tab on the canvas: people who asked about
/// their PG, new and replied. A tap marks it replied and opens the chat.
class PgEnquiriesScreen extends ConsumerStatefulWidget {
  const PgEnquiriesScreen({super.key});

  @override
  ConsumerState<PgEnquiriesScreen> createState() => _PgEnquiriesScreenState();
}

class _PgEnquiriesScreenState extends ConsumerState<PgEnquiriesScreen> {
  List<HostLeadRow> _rows = const [];
  Map<String, HostLeadExtra> _extras = const {};
  var _loading = true;
  String? _error;
  String? _busyId;
  var _tab = 0;

  @override
  void initState() {
    super.initState();
    unawaited(_load());
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final rows = await loadHostLeadRows(ref.read(ownerGatewayProvider));
      if (!mounted) {
        return;
      }
      setState(() {
        _rows = rows;
        _loading = false;
      });
      final client = supabaseClientOrNull();
      if (client == null || rows.isEmpty || demoModeOn(ref)) {
        return;
      }
      final extras = await loadHostLeadExtras(client, [
        for (final row in rows) row.lead.id,
      ]);
      if (mounted && extras.isNotEmpty) {
        setState(() => _extras = extras);
      }
    } on OwnerFailure catch (error) {
      if (mounted) {
        setState(() {
          _loading = false;
          _error = error.message;
        });
      }
    }
  }

  void _show(OwnerLead lead) {
    _rows = [
      for (final row in _rows)
        if (row.lead.id == lead.id)
          HostLeadRow(lead: lead, place: row.place)
        else
          row,
    ];
  }

  Future<void> _reply(HostLeadRow row) async {
    final lead = row.lead;
    if (_busyId != null) {
      return;
    }
    if (demoModeOn(ref)) {
      openDemoSuccess(
        context,
        title: 'Request sent',
        detail: 'The lead update is saved for this demo.',
      );
      return;
    }
    if (lead.status != 'replied') {
      setState(() => _busyId = lead.id);
      try {
        final updated = await ref
            .read(ownerGatewayProvider)
            .setLeadStatus(lead.id, 'replied');
        if (!mounted) {
          return;
        }
        setState(() => _show(updated));
      } on OwnerFailure catch (error) {
        if (mounted) {
          showHomiziToast(
            context,
            homiziText(context, error.message),
            kind: HomiziToastKind.error,
          );
        }
        return;
      } finally {
        if (mounted) {
          setState(() => _busyId = null);
        }
      }
    }
    if (!mounted || lead.personUserId.trim().isEmpty) {
      return;
    }
    await openProfileChat(
      context,
      ref,
      otherUserId: lead.personUserId,
      name: lead.nameLabel,
      listingId: lead.propertyId,
      listingTitle: row.place,
      suggestGreeting: true,
      offerVisits: true,
    );
  }

  @override
  Widget build(BuildContext context) {
    final pgs = pgListingsOnly(
      ref.watch(ownerListingsProvider).asData?.value ?? const [],
    );
    final title = pgs.isEmpty ? '' : pgs.first.title;
    final open = [
      for (final row in _rows)
        if (row.lead.status != 'closed') row,
    ];
    final fresh = [
      for (final row in open)
        if (row.lead.status == 'new') row,
    ];
    final replied = [
      for (final row in open)
        if (row.lead.status != 'new') row,
    ];
    final shown = _tab == 0 ? fresh : replied;
    void back() {
      if (context.canPop()) {
        context.pop();
      } else {
        context.go(RoutePaths.home);
      }
    }

    if (!_loading && _error == null && open.isEmpty) {
      return PgPage(
        pageKey: const Key('pg-enquiries-screen'),
        header: PgHeader(plain: 'Enquiries', italic: '', onBack: back),
        onRefresh: _load,
        children: [
          HzEmptyPage(
            key: const Key('pg-enquiries-empty'),
            art: 'share_double',
            badge: 'Enquiries show here',
            title: 'No enquiries',
            italic: 'yet',
            body:
                'Seekers who ask about a bed show up here. Allocate a bed straight from the enquiry.',
            steps: const [
              ('step_photo', 'Add photos', 'Rooms and food'),
              ('glass_pg', 'Free beds', 'Keep them open'),
              ('scene_chat', 'Reply fast', 'Fill beds sooner'),
            ],
            cta: 'Back to beds',
            onCta: () => context.go(RoutePaths.postPg),
            footnote: 'Verified seekers only',
          ),
        ],
      );
    }
    return PgPage(
      pageKey: const Key('pg-enquiries-screen'),
      header: PgHeader(
        plain: '',
        italic: 'Enquiries',
        subtitle: title,
        onBack: back,
      ),
      onRefresh: _load,
      children: [
        if (_loading)
          const RowListSkeleton(padding: EdgeInsets.zero)
        else if (_error != null) ...[
          HzEmptyLine(
            _error!,
            art: 'scene_chat',
            title: 'Enquiries did not load',
          ),
          const SizedBox(height: 12),
          HzCta(label: 'Try again', onPressed: () => unawaited(_load())),
        ] else ...[
          PgOrange(
            padding: const EdgeInsets.fromLTRB(18, 16, 12, 16),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '${fresh.length}',
                        key: const Key('pg-enquiries-new-count'),
                        style: Hz.display.copyWith(
                          fontSize: 28,
                          color: Colors.white,
                        ),
                      ),
                      Text(
                        homiziText(
                          context,
                          fresh.length == 1
                              ? 'needs your reply'
                              : 'need your reply',
                        ),
                        style: Hz.display.copyWith(
                          fontSize: 15,
                          letterSpacing: 0,
                          color: Colors.white,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        homiziText(
                          context,
                          'Reply soon so they visit your PG first.',
                        ),
                        style: const TextStyle(
                          fontSize: 12.5,
                          color: Color(0xEBFFFFFF),
                        ),
                      ),
                    ],
                  ),
                ),
                const HzArt('scene_chat', size: 96),
              ],
            ),
          ),
          const SizedBox(height: 16),
          PgTabs(
            keyPrefix: 'pg-enquiries-tab',
            labels: const ['New', 'Replied'],
            counts: [fresh.length, replied.length],
            selected: _tab,
            onSelected: (i) => setState(() => _tab = i),
          ),
          const SizedBox(height: 8),
          if (shown.isEmpty)
            const Padding(
              padding: EdgeInsets.only(top: 16),
              child: HzEmptyLine('Nothing here right now.', art: 'scene_chat'),
            )
          else
            for (var i = 0; i < shown.length; i++)
              _EnquiryRow(
                row: shown[i],
                extra: _extras[shown[i].lead.id],
                first: i == 0,
                busy: _busyId == shown[i].lead.id,
                onTap: () => unawaited(_reply(shown[i])),
              ),
        ],
      ],
    );
  }
}

class _EnquiryRow extends StatelessWidget {
  const _EnquiryRow({
    required this.row,
    required this.first,
    required this.busy,
    required this.onTap,
    this.extra,
  });

  final HostLeadRow row;
  final HostLeadExtra? extra;
  final bool first;
  final bool busy;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final lead = row.lead;
    final name = extra?.age == null
        ? lead.nameLabel
        : '${lead.nameLabel}, ${extra!.age}';
    final visit = lead.kind == 'visit';
    return InkWell(
      key: Key('host-lead-${lead.id}'),
      onTap: busy ? null : onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 14),
        decoration: BoxDecoration(
          border: first
              ? null
              : const Border(top: BorderSide(color: Color(0xFFF1ECE7))),
        ),
        child: Row(
          children: [
            PgAvatar(
              name: lead.nameLabel,
              photo: extra?.photoUrl ?? '',
              size: 48,
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: Hz.display.copyWith(fontSize: 15, letterSpacing: 0),
                  ),
                  Text(
                    (extra?.message ?? '').isNotEmpty
                        ? extra!.message
                        : homiziText(
                            context,
                            visit ? 'Asked for a visit' : 'Asked about a bed',
                          ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 12.5, color: Hz.muted),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                if (visit)
                  const PgPill('Visit asked', tone: 'info')
                else if (lead.status == 'new')
                  const PgPill('New', tone: 'warn', dot: true)
                else
                  const PgPill('Replied', tone: 'ok'),
                const SizedBox(height: 6),
                Text(
                  pgEnquiryAge(lead.createdAt),
                  style: const TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w600,
                    color: Hz.muted,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
