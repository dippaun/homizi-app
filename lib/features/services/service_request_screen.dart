import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:homizi/core/l10n/translate.dart';
import 'package:homizi/core/widgets/homizi_back.dart';
import 'package:homizi/features/demo/demo_success.dart';
import 'package:homizi/features/services/domain/service_catalog.dart';
import 'package:homizi/features/services/service_lead_gateway.dart';
import 'package:homizi/features/services/service_providers.dart';
import 'package:homizi/ui/kit/kit.dart';

class ServiceRequestScreen extends ConsumerStatefulWidget {
  const ServiceRequestScreen({required this.kind, super.key});

  final ServiceKind kind;

  @override
  ConsumerState<ServiceRequestScreen> createState() =>
      _ServiceRequestScreenState();
}

class _ServiceRequestScreenState extends ConsumerState<ServiceRequestScreen> {
  final _from = TextEditingController();
  final _to = TextEditingController();
  final _notes = TextEditingController();
  String _city = serviceCities.first;
  String _size = homeSizes[2];
  DateTime _date = DateTime.now().add(const Duration(days: 7));
  var _consent = false;
  var _busy = false;
  String? _note;
  List<ServiceLead> _rows = const [];

  @override
  void initState() {
    super.initState();
    unawaited(_load());
  }

  @override
  void dispose() {
    _from.dispose();
    _to.dispose();
    _notes.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    final rows = await ref.read(serviceLeadGatewayProvider).listMine();
    if (mounted) {
      setState(() => _rows = rows);
    }
  }

  Future<void> _pickDate() async {
    final picked = await showDatePicker(
      context: context,
      firstDate: DateTime.now(),
      lastDate: DateTime.now().add(const Duration(days: 365)),
      initialDate: _date,
    );
    if (picked != null) {
      setState(() => _date = picked);
    }
  }

  Future<void> _submit() async {
    final draft = ServiceLeadDraft(
      kind: widget.kind,
      fromLocality: _from.text,
      toLocality: widget.kind.asksForDestination ? _to.text : null,
      city: _city,
      requestedOn: _date,
      homeSize: _size,
      notes: _notes.text,
      contactConsent: _consent,
    );
    final problem = validateServiceLead(draft);
    if (problem != null) {
      if (demoModeOn(ref)) {
        openDemoSuccess(
          context,
          title: 'Request sent',
          detail: 'A partner can see this request in the demo.',
        );
        return;
      }
      setState(() => _note = problem);
      return;
    }
    setState(() => _busy = true);
    try {
      await ref.read(serviceLeadGatewayProvider).submit(draft);
      if (!mounted) {
        return;
      }
      if (demoModeOn(ref)) {
        setState(() => _busy = false);
        openDemoSuccess(
          context,
          title: 'Request sent',
          detail: 'A partner can see this request in the demo.',
        );
        return;
      }
      setState(
        () => _note =
            'Request sent. A HOMIZI partner will contact you. This is not a confirmed booking.',
      );
      await _load();
    } on ServiceLeadFailure catch (error) {
      if (mounted) {
        setState(() => _note = error.message);
      }
    } finally {
      if (mounted) {
        setState(() => _busy = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final day =
        '${_date.day.toString().padLeft(2, '0')} ${_month(_date.month)} ${_date.year}';
    return HandoffScaffold(
      bar: HandoffBar(
        title: homiziText(context, widget.kind.label),
        leading: const HomiziBackButton(),
      ),
      bottom: HandoffBottomBar(
        child: HandoffCta(
          buttonKey: const Key('service-submit'),
          label: homiziText(context, 'Get a quote'),
          busy: _busy,
          onPressed: () => unawaited(_submit()),
        ),
      ),
      body: HandoffPage(
        children: [
          Text(
            homiziText(
              context,
              'A HOMIZI partner will contact you. This request is not a confirmed booking.',
            ),
          ),
          const SizedBox(height: 12),
          FormSection(
            title: homiziText(context, 'City'),
            icon: RealLifeIcons.locality,
            child: OptionGrid(
              children: [
                for (final city in serviceCities)
                  OptionTile(
                    label: city,
                    icon: RealLifeIcons.locality,
                    selected: _city == city,
                    onTap: () => setState(() => _city = city),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          TextField(
            key: const Key('service-from'),
            controller: _from,
            decoration: InputDecoration(
              labelText: homiziText(context, 'From locality'),
            ),
          ),
          if (widget.kind.asksForDestination) ...[
            const SizedBox(height: 12),
            TextField(
              key: const Key('service-to'),
              controller: _to,
              decoration: InputDecoration(
                labelText: homiziText(context, 'To locality'),
              ),
            ),
          ],
          const SizedBox(height: 12),
          ListTile(
            contentPadding: EdgeInsets.zero,
            title: Text(homiziText(context, 'Date')),
            subtitle: Text(day),
            trailing: const Icon(Icons.calendar_today_outlined),
            onTap: () => unawaited(_pickDate()),
          ),
          FormSection(
            title: homiziText(context, 'Home size'),
            icon: RealLifeIcons.house,
            child: OptionGrid(
              children: [
                for (final size in homeSizes)
                  OptionTile(
                    label: size,
                    icon: size == 'Villa'
                        ? RealLifeIcons.house
                        : RealLifeIcons.privateRoom,
                    selected: _size == size,
                    onTap: () => setState(() => _size = size),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _notes,
            maxLines: 3,
            decoration: InputDecoration(
              labelText: homiziText(context, 'Notes'),
            ),
          ),
          CheckboxListTile(
            key: const Key('service-consent'),
            contentPadding: EdgeInsets.zero,
            value: _consent,
            onChanged: (value) => setState(() => _consent = value ?? false),
            title: Text(
              homiziText(
                context,
                'A HOMIZI partner may call me about this request',
              ),
            ),
            controlAffinity: ListTileControlAffinity.leading,
          ),
          if (_note != null)
            Text(
              homiziText(context, _note!),
              key: const Key('service-note'),
              style: handoffBody,
            ),
          if (_rows.isNotEmpty) ...[
            Text(
              homiziText(context, 'Your requests'),
              style: handoffSectionTitle,
            ),
            HandoffSection(
              padding: EdgeInsets.zero,
              child: Column(
                children: [
                  for (var i = 0; i < _rows.length; i++)
                    HandoffRow(
                      title: homiziText(context, _rows[i].kind.label),
                      subtitle: '${_rows[i].fromLocality}, ${_rows[i].city}',
                      trailing: Text(
                        homiziText(context, _rows[i].statusLabel),
                        style: handoffLabel.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      divider: i < _rows.length - 1,
                    ),
                ],
              ),
            ),
          ] else
            Text(homiziText(context, 'No requests yet.'), style: handoffLabel),
        ],
      ),
    );
  }

  String _month(int month) {
    return const [
      'Jan',
      'Feb',
      'Mar',
      'Apr',
      'May',
      'Jun',
      'Jul',
      'Aug',
      'Sep',
      'Oct',
      'Nov',
      'Dec',
    ][month - 1];
  }
}
