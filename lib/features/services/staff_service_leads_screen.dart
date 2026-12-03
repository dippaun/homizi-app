import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:homizi/core/l10n/translate.dart';
import 'package:homizi/core/theme/homizi_colors.dart';
import 'package:homizi/core/widgets/homizi_back.dart';
import 'package:homizi/features/demo/demo_success.dart';
import 'package:homizi/features/moderation/moderation_providers.dart';
import 'package:homizi/features/services/domain/service_catalog.dart';
import 'package:homizi/features/services/service_lead_gateway.dart';
import 'package:homizi/features/services/service_providers.dart';
import 'package:homizi/ui/kit/kit.dart';

class StaffServiceLeadsScreen extends ConsumerStatefulWidget {
  const StaffServiceLeadsScreen({super.key});

  @override
  ConsumerState<StaffServiceLeadsScreen> createState() =>
      _StaffServiceLeadsScreenState();
}

class _StaffServiceLeadsScreenState
    extends ConsumerState<StaffServiceLeadsScreen> {
  var _loading = true;
  var _tab = 0;
  String? _note;
  List<ServiceLead> _rows = const [];

  @override
  void initState() {
    super.initState();
    unawaited(_load());
  }

  Future<void> _load() async {
    final staff = await ref.read(moderationGatewayProvider).isStaff();
    if (!mounted) {
      return;
    }
    if (!staff) {
      setState(() {
        _loading = false;
        _note = 'You are not a staff account.';
      });
      return;
    }
    try {
      final rows = await ref.read(serviceLeadGatewayProvider).listForStaff();
      if (!mounted) {
        return;
      }
      setState(() {
        _loading = false;
        _rows = rows;
        _note = null;
      });
    } on ServiceLeadFailure catch (error) {
      if (mounted) {
        setState(() {
          _loading = false;
          _note = error.message;
        });
      }
    }
  }

  Future<void> _setStatus(ServiceLead lead, String status) async {
    if (demoModeOn(ref)) {
      openDemoSuccess(
        context,
        title: 'Request sent',
        detail: 'The request update is saved for this demo.',
      );
      return;
    }
    try {
      await ref.read(serviceLeadGatewayProvider).updateStatus(lead.id, status);
      await _load();
    } on ServiceLeadFailure catch (error) {
      if (mounted) {
        setState(() => _note = error.message);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final buckets = <String, List<ServiceLead>>{
      'requested': [
        for (final lead in _rows)
          if (lead.status == 'requested') lead,
      ],
      'contacted': [
        for (final lead in _rows)
          if (lead.status == 'contacted') lead,
      ],
      'closed': [
        for (final lead in _rows)
          if (lead.status == 'closed') lead,
      ],
    };
    final key = switch (_tab) {
      1 => 'contacted',
      2 => 'closed',
      _ => 'requested',
    };
    final visible = buckets[key] ?? const <ServiceLead>[];
    return HandoffScaffold(
      bar: HandoffBar(
        title: homiziText(context, 'Service leads'),
        leading: const HomiziBackButton(),
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : Column(
              children: [
                const ColoredBox(
                  color: HomiziColors.ink,
                  child: SizedBox(
                    height: 36,
                    width: double.infinity,
                    child: Center(
                      child: Text(
                        'STAFF ONLY',
                        style: TextStyle(
                          color: HomiziColors.white,
                          fontSize: 12.5,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ),
                ),
                Expanded(
                  child: HandoffPage(
                    children: [
                      HandoffTabs(
                        labels: [
                          'New · ${buckets['requested']!.length}',
                          'Quoted · ${buckets['contacted']!.length}',
                          'Done · ${buckets['closed']!.length}',
                        ],
                        index: _tab,
                        onChanged: (value) => setState(() => _tab = value),
                      ),
                      Text(
                        homiziText(
                          context,
                          'Requests from people who asked a HOMIZI partner to contact them. Phone numbers and email addresses are not shown.',
                        ),
                        style: handoffLabel,
                      ),
                      if (_note != null) Text(homiziText(context, _note!)),
                      if (visible.isEmpty && _note == null)
                        Text(
                          homiziText(context, 'No requests yet.'),
                          style: handoffLabel,
                        )
                      else if (visible.isNotEmpty)
                        HandoffSection(
                          padding: EdgeInsets.zero,
                          child: Column(
                            children: [
                              for (var i = 0; i < visible.length; i++)
                                HandoffRow(
                                  title: homiziText(
                                    context,
                                    visible[i].kind.label,
                                  ),
                                  subtitle:
                                      '${visible[i].fromLocality}${visible[i].toLocality == null ? '' : ' to ${visible[i].toLocality}'}, ${visible[i].city}',
                                  leading: IconTile(
                                    icon: Icons.home_repair_service_outlined,
                                    meaning: IconTileMeaning.money,
                                    label: visible[i].kind.label,
                                  ),
                                  divider: i < visible.length - 1,
                                  trailing: DropdownButton<String>(
                                    value: visible[i].status,
                                    items: [
                                      for (final status in serviceLeadStatuses)
                                        DropdownMenuItem(
                                          value: status,
                                          child: Text(
                                            homiziText(
                                              context,
                                              switch (status) {
                                                'contacted' => 'Contacted',
                                                'closed' => 'Closed',
                                                _ => 'Requested',
                                              },
                                            ),
                                          ),
                                        ),
                                    ],
                                    onChanged: (value) {
                                      if (value != null) {
                                        unawaited(
                                          _setStatus(visible[i], value),
                                        );
                                      }
                                    },
                                  ),
                                ),
                            ],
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
