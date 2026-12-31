import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:homizi/core/l10n/translate.dart';
import 'package:homizi/core/routing/route_paths.dart';
import 'package:homizi/core/supabase/supabase_ready.dart';
import 'package:homizi/core/widgets/homizi_back.dart';
import 'package:homizi/features/chat/open_profile_chat.dart';
import 'package:homizi/features/demo/demo_success.dart';
import 'package:homizi/features/host/host_leads_screen.dart';
import 'package:homizi/features/owner/owner_gateway.dart';
import 'package:homizi/features/owner/owner_models.dart';
import 'package:homizi/features/owner/owner_providers.dart';
import 'package:homizi/features/seekers/host_seeker_cards.dart';
import 'package:homizi/ui/design/hz.dart';
import 'package:homizi/ui/design/hz_audit_owner.dart';
import 'package:homizi/ui/design/hz_social.dart';
import 'package:homizi/ui/kit/homizi_reveal.dart';
import 'package:homizi/ui/kit/homizi_skeleton.dart';

/// Visit requests on the host's own homes. The street stays hidden.
class HostVisitsScreen extends ConsumerStatefulWidget {
  const HostVisitsScreen({super.key});

  @override
  ConsumerState<HostVisitsScreen> createState() => _HostVisitsScreenState();
}

class _HostVisitsScreenState extends ConsumerState<HostVisitsScreen> {
  List<HostLeadRow> _rows = const [];
  var _loading = true;
  String? _error;
  String? _busyId;
  Map<String, HostLeadExtra> _extras = const {};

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
        _rows = [
          for (final row in rows)
            if (row.lead.kind == 'visit') row,
        ];
        _loading = false;
      });
      final client = supabaseClientOrNull();
      if (client != null && _rows.isNotEmpty && !demoModeOn(ref)) {
        final extras = await loadHostLeadExtras(client, [
          for (final row in _rows) row.lead.id,
        ]);
        if (mounted && extras.isNotEmpty) {
          setState(() => _extras = extras);
        }
      }
    } on OwnerFailure catch (error) {
      if (!mounted) {
        return;
      }
      setState(() {
        _loading = false;
        _error = error.message;
      });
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

  /// The new status shows at once. A save that fails puts the old one back.
  Future<void> _reply(OwnerLead lead) async {
    if (demoModeOn(ref)) {
      openDemoSuccess(
        context,
        title: 'Visit booked',
        detail: 'A time is saved. The street address stays hidden.',
      );
      return;
    }
    setState(() {
      _busyId = lead.id;
      _show(lead.copyWith(status: 'replied'));
    });
    try {
      final updated = await ref
          .read(ownerGatewayProvider)
          .setLeadStatus(lead.id, 'replied');
      if (!mounted) {
        return;
      }
      setState(() => _show(updated));
    } on OwnerFailure catch (error) {
      if (!mounted) {
        return;
      }
      setState(() => _show(lead));
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(homiziText(context, error.message))),
      );
    } finally {
      if (mounted) {
        setState(() => _busyId = null);
      }
    }
  }

  /// The chat with this visitor, where visit times are offered and agreed.
  Future<void> _openChat(HostLeadRow row) {
    final lead = row.lead;
    return openProfileChat(
      context,
      ref,
      otherUserId: lead.personUserId,
      name: lead.nameLabel,
      listingId: lead.propertyId,
      listingTitle: row.place,
      offerVisits: true,
    );
  }

  @override
  Widget build(BuildContext context) {
    final empty = !_loading && _error == null && _rows.isEmpty;
    return Scaffold(
      key: const Key('host-visits-screen'),
      backgroundColor: Colors.white,
      body: SafeArea(
        bottom: false,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            HzOwnerTitle(
              plain: empty ? 'Visit requests' : 'Visit',
              italic: empty ? '' : 'requests',
              onBack: () => HomiziBackButton.leave(context),
              trailing: empty ? null : const HzArt('visit_yes', size: 56),
            ),
            Expanded(
              child: _loading
                  ? const RowListSkeleton(
                      padding: EdgeInsets.fromLTRB(20, 8, 20, 0),
                    )
                  : HomiziReveal(
                      child: ListView(
                        padding: const EdgeInsets.fromLTRB(20, 16, 20, 110),
                        children: [
                          if (_error != null) ...[
                            HzEmptyLine(
                              _error!,
                              art: 'visit_yes',
                              title: 'Visits did not load',
                            ),
                            const SizedBox(height: 12),
                            HzCta(
                              label: 'Try again',
                              onPressed: () => unawaited(_load()),
                            ),
                          ] else if (empty)
                            HzOwnerEmpty(
                              key: const Key('host-visits-empty'),
                              art: 'visit_common',
                              badge: 'Requests show here',
                              title: 'No visit requests',
                              italic: 'yet',
                              body:
                                  'Tenants who want to see your home ask for a time here. You confirm or suggest another time.',
                              steps: const [
                                ('visit_yes', 'Set times', "When you're free"),
                                ('scene_chat', 'Tenant asks', 'Pick or change'),
                                (
                                  'scene_verified',
                                  'Meet them',
                                  'Verified tenants',
                                ),
                              ],
                              cta: 'Back to leads',
                              footnote:
                                  "You'll get a reminder before each visit",
                              onCta: () => context.push(RoutePaths.hostLeads),
                            )
                          else ...[
                            for (final row in _rows) ...[
                              _VisitCard(
                                row: row,
                                extra: _extras[row.lead.id],
                                busy: _busyId != null,
                                onChat: () => unawaited(_openChat(row)),
                                onReply: () => unawaited(_reply(row.lead)),
                                onAccept: () => unawaited(_accept(row)),
                              ),
                              const SizedBox(height: 16),
                            ],
                            const _AddressNote(),
                          ],
                        ],
                      ),
                    ),
            ),
          ],
        ),
      ),
    );
  }

  /// Accept marks the request replied and opens the chat, where the visit
  /// card confirms the time with the tenant.
  Future<void> _accept(HostLeadRow row) async {
    if (row.lead.status != 'replied') {
      await _reply(row.lead);
    }
    if (!mounted || row.lead.personUserId.trim().isEmpty) {
      return;
    }
    await _openChat(row);
  }
}

/// The peach note under the cards: the street stays hidden until a visit
/// is accepted.
class _AddressNote extends StatelessWidget {
  const _AddressNote();

  @override
  Widget build(BuildContext context) {
    Widget bar(double width) => Container(
      width: width,
      height: 8,
      decoration: BoxDecoration(
        color: const Color(0x1A172033),
        borderRadius: BorderRadius.circular(8),
      ),
    );
    return Container(
      key: const Key('host-visits-address-note'),
      padding: const EdgeInsets.fromLTRB(12, 14, 14, 14),
      decoration: BoxDecoration(
        color: const Color(0xFFFFF4EE),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        children: [
          const HzArt('scene_verified', size: 52),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  homiziText(
                    context,
                    'Agree a visit in the app. The street address stays hidden until you accept.',
                  ),
                  style: const TextStyle(
                    fontSize: 13,
                    height: 1.4,
                    color: Hz.muted,
                  ),
                ),
                const SizedBox(height: 10),
                bar(186),
                const SizedBox(height: 8),
                bar(120),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _VisitCard extends StatefulWidget {
  const _VisitCard({
    required this.row,
    required this.busy,
    required this.onChat,
    required this.onReply,
    required this.onAccept,
    this.extra,
  });

  final HostLeadRow row;

  /// Asked-for times, photo and shown age. Null before they load.
  final HostLeadExtra? extra;
  final bool busy;
  final VoidCallback onChat;
  final VoidCallback onReply;
  final VoidCallback onAccept;

  @override
  State<_VisitCard> createState() => _VisitCardState();
}

class _VisitCardState extends State<_VisitCard> {
  var _pick = 0;

  static const _days = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];

  static String _day(DateTime at) => _days[at.weekday - 1];

  static String _time(DateTime at) {
    final hour = at.hour % 12 == 0 ? 12 : at.hour % 12;
    final half = at.hour < 12 ? 'AM' : 'PM';
    return at.minute == 0
        ? '$hour $half'
        : '$hour:${at.minute.toString().padLeft(2, '0')} $half';
  }

  @override
  Widget build(BuildContext context) {
    final row = widget.row;
    final extra = widget.extra;
    final lead = row.lead;
    final replied = lead.status == 'replied';
    final slots = (extra?.visitSlots ?? const <DateTime>[]).take(3).toList();
    final pick = slots.isEmpty ? null : slots[_pick.clamp(0, slots.length - 1)];
    final first = lead.nameLabel.split(' ').first;
    final photo = extra?.photoUrl ?? '';
    return Container(
      key: Key('host-visit-${lead.id}'),
      padding: const EdgeInsets.all(18),
      decoration: Hz.card(radius: 22),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              if (photo.isNotEmpty)
                HzPhoto(photo: photo, name: lead.nameLabel, size: 46)
              else
                const HzArt('live_any', size: 46),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      extra?.age == null
                          ? homiziText(context, lead.nameLabel)
                          : '${homiziText(context, lead.nameLabel)}, ${extra!.age}',
                      style: Hz.display.copyWith(
                        fontSize: 16,
                        letterSpacing: 0,
                      ),
                    ),
                    Text(
                      homiziText(context, 'wants to visit your home'),
                      style: const TextStyle(fontSize: 12.5, color: Hz.muted),
                    ),
                  ],
                ),
              ),
              HzTintPill(
                label: replied ? 'Replied' : 'Visit',
                tone: replied ? 'ok' : 'info',
              ),
            ],
          ),
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: const Color(0xFFF8F1EC),
              borderRadius: BorderRadius.circular(16),
            ),
            child: Row(
              children: [
                const HzArt('bhk_2', size: 56),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        homiziText(context, row.place),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: Hz.display.copyWith(
                          fontSize: 14.5,
                          letterSpacing: 0,
                        ),
                      ),
                      Text(
                        homiziText(context, 'The home $first asked about'),
                        style: const TextStyle(fontSize: 12.5, color: Hz.muted),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          if (pick != null) ...[
            const SizedBox(height: 16),
            const Text('PICK A TIME', style: Hz.label),
            const SizedBox(height: 8),
            Row(
              key: Key('host-visit-${lead.id}-times'),
              children: [
                for (var i = 0; i < slots.length; i++) ...[
                  if (i > 0) const SizedBox(width: 8),
                  Expanded(
                    child: _SlotChip(
                      day: _day(slots[i]),
                      time: _time(slots[i]),
                      on: slots[i] == pick,
                      onTap: () => setState(() => _pick = i),
                    ),
                  ),
                ],
                for (var i = slots.length; i < 3; i++) ...[
                  const SizedBox(width: 8),
                  const Expanded(child: SizedBox.shrink()),
                ],
              ],
            ),
            const SizedBox(height: 14),
            _ChosenTime(
              day: _day(pick).toUpperCase(),
              title: 'Visit ${_day(pick)} ${_time(pick)}',
              line: '$first sees this time once you accept',
            ),
          ],
          const SizedBox(height: 16),
          Row(
            children: [
              if (lead.personUserId.trim().isNotEmpty) ...[
                Expanded(
                  flex: 4,
                  child: HzLineButton(
                    buttonKey: Key('host-visit-chat-${lead.id}'),
                    label: 'Open chat',
                    height: 48,
                    fontSize: 16,
                    onPressed: widget.onChat,
                  ),
                ),
                const SizedBox(width: 10),
              ],
              Expanded(
                flex: 6,
                child: HzPlainCta(
                  buttonKey: Key('host-visit-reply-${lead.id}'),
                  label: pick != null
                      ? 'Accept  ${_day(pick)} ${_time(pick)}'
                      : (replied ? 'Replied' : 'Mark replied'),
                  height: 48,
                  fontSize: 16,
                  onPressed: widget.busy
                      ? null
                      : pick != null
                      ? widget.onAccept
                      : (replied ? null : widget.onReply),
                ),
              ),
            ],
          ),
          if (pick != null && lead.personUserId.trim().isNotEmpty) ...[
            const SizedBox(height: 10),
            Center(
              child: InkWell(
                key: Key('host-visit-other-${lead.id}'),
                onTap: widget.onChat,
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    vertical: 6,
                    horizontal: 8,
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        homiziText(context, 'None of these times work?'),
                        style: const TextStyle(
                          fontSize: 13.5,
                          fontWeight: FontWeight.w600,
                          color: Hz.muted,
                        ),
                      ),
                      const SizedBox(width: 4),
                      const Icon(
                        Icons.expand_more_rounded,
                        size: 18,
                        color: Hz.muted,
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

/// One asked-for time: day over time, orange with a tick when chosen.
class _SlotChip extends StatelessWidget {
  const _SlotChip({
    required this.day,
    required this.time,
    required this.on,
    required this.onTap,
  });

  final String day;
  final String time;
  final bool on;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Container(
            height: 56,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: on ? const Color(0xFFFFF1EB) : Colors.white,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(
                color: on ? Hz.accent : Hz.line,
                width: 1.5,
              ),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  day,
                  style: TextStyle(
                    fontSize: 12.5,
                    color: on ? Hz.accent : Hz.muted,
                  ),
                ),
                Text(
                  time,
                  style: Hz.display.copyWith(
                    fontSize: 15,
                    letterSpacing: 0,
                    color: on ? const Color(0xFFB3330F) : Hz.ink,
                  ),
                ),
              ],
            ),
          ),
          if (on)
            Positioned(
              right: -6,
              top: -6,
              child: Container(
                width: 20,
                height: 20,
                decoration: BoxDecoration(
                  color: Hz.accent,
                  shape: BoxShape.circle,
                  border: Border.all(color: Colors.white, width: 2),
                ),
                child: const Icon(Icons.check, size: 12, color: Colors.white),
              ),
            ),
        ],
      ),
    );
  }
}

/// The chosen time: a small calendar page and what the tenant will see.
class _ChosenTime extends StatelessWidget {
  const _ChosenTime({
    required this.day,
    required this.title,
    required this.line,
  });

  final String day;
  final String title;
  final String line;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: const Color(0xFFFFF7F2),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFF3C3AE)),
      ),
      child: Row(
        children: [
          Container(
            width: 44,
            height: 44,
            clipBehavior: Clip.antiAlias,
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(10),
              boxShadow: const [
                BoxShadow(
                  color: Color(0x1A172033),
                  blurRadius: 6,
                  offset: Offset(0, 2),
                ),
              ],
            ),
            child: Column(
              children: [
                Container(height: 12, color: Hz.accent),
                Expanded(
                  child: Center(
                    child: Text(
                      day,
                      style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w800,
                        color: Hz.ink,
                      ),
                    ),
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
                Text(
                  homiziText(context, title),
                  style: Hz.display.copyWith(fontSize: 14.5, letterSpacing: 0),
                ),
                Text(
                  homiziText(context, line),
                  style: const TextStyle(fontSize: 12, color: Hz.muted),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
