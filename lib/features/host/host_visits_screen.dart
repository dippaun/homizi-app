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
import 'package:homizi/features/owner/owner_rules.dart';
import 'package:homizi/features/seekers/host_seeker_cards.dart';
import 'package:homizi/ui/design/hz.dart';
import 'package:homizi/ui/design/hz_owner.dart';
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
    return Scaffold(
      key: const Key('host-visits-screen'),
      backgroundColor: Colors.white,
      body: SafeArea(
        bottom: false,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            HzTitleBar(
              plain: 'Visit',
              italic: 'requests',
              onBack: () => HomiziBackButton.leave(context),
              trailing: HzIconButton(
                buttonKey: const Key('host-visits-chats'),
                icon: Icons.chat_bubble_outline,
                label: 'Open chats',
                onPressed: () => context.push(RoutePaths.chats),
              ),
            ),
            Expanded(
              child: _loading
                  ? const RowListSkeleton(
                      padding: EdgeInsets.fromLTRB(20, 8, 20, 0),
                    )
                  : HomiziReveal(
                      child: ListView(
                        padding: const EdgeInsets.fromLTRB(20, 8, 20, 110),
                        children: [
                          if (_error != null) ...[
                            const SizedBox(height: 16),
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
                          ] else if (_rows.isEmpty)
                            HzEmptyPage(
                              key: const Key('host-visits-empty'),
                              art: 'visit_yes',
                              badge: 'Requests show here',
                              title: 'No visit requests',
                              italic: 'yet',
                              body:
                                  'Tenants who want to see your home ask for a time here. You confirm or suggest another time.',
                              steps: const [
                                ('visit_yes', 'Set times', "When you're free"),
                                ('live_any', 'Tenant asks', 'Pick or change'),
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
                          else
                            for (final row in _rows) ...[
                              _VisitCard(
                                row: row,
                                extra: _extras[row.lead.id],
                                busy: _busyId != null,
                                onChat: () => unawaited(_openChat(row)),
                                onReply: () => unawaited(_reply(row.lead)),
                              ),
                              const SizedBox(height: 14),
                            ],
                          const SizedBox(height: 6),
                          const HzNote(
                            'Agree a visit in the app. The street address stays hidden until you accept.',
                          ),
                        ],
                      ),
                    ),
            ),
          ],
        ),
      ),
    );
  }
}

class _VisitCard extends StatelessWidget {
  const _VisitCard({
    required this.row,
    required this.busy,
    required this.onChat,
    required this.onReply,
    this.extra,
  });

  final HostLeadRow row;

  /// Asked-for times, photo and shown age. Null before they load.
  final HostLeadExtra? extra;
  final bool busy;
  final VoidCallback onChat;
  final VoidCallback onReply;

  @override
  Widget build(BuildContext context) {
    final lead = row.lead;
    final replied = lead.status == 'replied';
    return Container(
      key: Key('host-visit-${lead.id}'),
      padding: const EdgeInsets.all(16),
      decoration: Hz.card(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              if ((extra?.photoUrl ?? '').isNotEmpty)
                HzRing(photo: extra!.photoUrl, name: lead.nameLabel, size: 48)
              else
                const HzArt('live_any', size: 48),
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
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                decoration: BoxDecoration(
                  color: const Color(0xFFE9EDFB),
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Text(
                  homiziText(context, ownerLeadStatusLabel(lead.status)),
                  style: const TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w700,
                    color: Color(0xFF3B4A8C),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: const Color(0xFFF8F3EF),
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
                        homiziText(context, 'The home they asked about'),
                        style: const TextStyle(fontSize: 12, color: Hz.muted),
                      ),
                      if (extra?.visitSlots.isNotEmpty ?? false)
                        Padding(
                          padding: const EdgeInsets.only(top: 4),
                          child: Text(
                            homiziText(
                              context,
                              'Asked for ${[for (final slot in extra!.visitSlots) leadVisitTimeLabel(slot)].join(' · ')}',
                            ),
                            key: Key('host-visit-${lead.id}-times'),
                            style: const TextStyle(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w700,
                              color: Hz.accent,
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              if (lead.personUserId.trim().isNotEmpty) ...[
                Expanded(
                  child: HzCardButton(
                    buttonKey: Key('host-visit-chat-${lead.id}'),
                    label: 'Open chat',
                    onPressed: onChat,
                  ),
                ),
                const SizedBox(width: 10),
              ],
              Expanded(
                child: HzCardButton(
                  buttonKey: Key('host-visit-reply-${lead.id}'),
                  primary: true,
                  label: replied ? 'Replied' : 'Mark replied',
                  onPressed: busy || replied ? null : onReply,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
