import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:homizi/core/l10n/translate.dart';
import 'package:homizi/core/widgets/homizi_back.dart';
import 'package:homizi/features/demo/demo_success.dart';
import 'package:homizi/features/services/domain/service_catalog.dart';
import 'package:homizi/features/services/service_lead_gateway.dart';
import 'package:homizi/features/services/service_providers.dart';
import 'package:homizi/ui/design/hz.dart';
import 'package:homizi/ui/design/hz_batch4.dart';
import 'package:homizi/ui/design/hz_signup.dart';
import 'package:homizi/ui/design/hz_social.dart';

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
    final moving = widget.kind.asksForDestination;
    final from = _from.text.trim();
    final to = _to.text.trim();
    return Scaffold(
      backgroundColor: Colors.white,
      body: SafeArea(
        bottom: false,
        child: Column(
          children: [
            Expanded(
              child: ListView(
                padding: const EdgeInsets.only(bottom: 24),
                children: [
                  _Header(kind: widget.kind),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(20, 16, 20, 0),
                    child: HzHeroPanel(
                      label: moving ? 'Your move' : 'Your request',
                      art: 'hero_glass_city',
                      title: _HeroTitle(
                        from: from,
                        to: moving ? to : '',
                        fallback: homiziText(context, widget.kind.label),
                      ),
                      subtitle: '${homiziText(context, _size)} · $day',
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(20, 18, 20, 0),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        const HzFieldLabel('City'),
                        Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          children: [
                            for (final city in serviceCities)
                              HzChip(
                                label: city,
                                selected: _city == city,
                                onTap: () => setState(() => _city = city),
                              ),
                          ],
                        ),
                        const SizedBox(height: 16),
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Expanded(
                              child: HzTextField(
                                label: moving ? 'From' : 'Locality',
                                fieldKey: const Key('service-from'),
                                controller: _from,
                                onChanged: (_) => setState(() {}),
                              ),
                            ),
                            if (moving) ...[
                              const SizedBox(width: 10),
                              Expanded(
                                child: HzTextField(
                                  label: 'To',
                                  fieldKey: const Key('service-to'),
                                  controller: _to,
                                  onChanged: (_) => setState(() {}),
                                ),
                              ),
                            ],
                          ],
                        ),
                        const SizedBox(height: 16),
                        const HzFieldLabel('Home size'),
                        GridView(
                          shrinkWrap: true,
                          physics: const NeverScrollableScrollPhysics(),
                          padding: EdgeInsets.zero,
                          gridDelegate:
                              const SliverGridDelegateWithFixedCrossAxisCount(
                                crossAxisCount: 4,
                                mainAxisSpacing: 8,
                                crossAxisSpacing: 8,
                                mainAxisExtent: 90,
                              ),
                          children: [
                            for (final size in homeSizes)
                              HzPictureTile(
                                art: _sizeArt(size),
                                label: size,
                                selected: _size == size,
                                onTap: () => setState(() => _size = size),
                              ),
                          ],
                        ),
                        const SizedBox(height: 16),
                        HzPickBox(
                          label: moving ? 'Moving date' : 'Date',
                          value: day,
                          icon: Icons.calendar_today_outlined,
                          onTap: () => unawaited(_pickDate()),
                        ),
                        const SizedBox(height: 16),
                        HzTextField(
                          label: 'Notes (optional)',
                          controller: _notes,
                          maxLines: 3,
                        ),
                        const SizedBox(height: 16),
                        _ConsentRow(
                          value: _consent,
                          onChanged: (value) =>
                              setState(() => _consent = value),
                        ),
                        if (_note != null) ...[
                          const SizedBox(height: 12),
                          Text(
                            homiziText(context, _note!),
                            key: const Key('service-note'),
                            style: const TextStyle(
                              color: Hz.ink,
                              fontSize: 13.5,
                              height: 1.45,
                            ),
                          ),
                        ],
                        const SizedBox(height: 16),
                        const HzPeachNote(
                          'This request is not a confirmed booking. No phone number or email is shared.',
                        ),
                        const SizedBox(height: 24),
                        if (_rows.isNotEmpty) ...[
                          const HzSectionLabel('Your requests'),
                          const SizedBox(height: 10),
                          HzCardList(
                            children: [
                              for (final row in _rows)
                                HzRow(
                                  title: row.kind.label,
                                  subtitle: '${row.fromLocality}, ${row.city}',
                                  trailing: HzStatusPill(
                                    homiziText(context, row.statusLabel),
                                    good: row.status != 'requested',
                                  ),
                                ),
                            ],
                          ),
                        ] else
                          Text(
                            homiziText(context, 'No requests yet.'),
                            style: const TextStyle(
                              color: Hz.muted,
                              fontSize: 13,
                            ),
                          ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            Padding(
              padding: EdgeInsets.fromLTRB(
                20,
                8,
                20,
                16 + MediaQuery.paddingOf(context).bottom,
              ),
              child: HzSignupButton(
                buttonKey: const Key('service-submit'),
                label: 'Send request',
                busy: _busy,
                onPressed: () => unawaited(_submit()),
              ),
            ),
          ],
        ),
      ),
    );
  }

  String _sizeArt(String size) {
    return switch (size) {
      '1 RK' => 'glass_room',
      '1 BHK' => 'bhk_1',
      '2 BHK' => 'bhk_2',
      '3 BHK' => 'bhk_3',
      'Villa' => 'home_villa',
      _ => 'home_room',
    };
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

/// "Packers & Movers": the kind's name with the joining word in orange
/// italic, and the partner line under it.
class _Header extends StatelessWidget {
  const _Header({required this.kind});

  final ServiceKind kind;

  @override
  Widget build(BuildContext context) {
    final label = homiziText(context, kind.label);
    final words = kind == ServiceKind.packersMovers
        ? (
            '${homiziText(context, 'Packers')} ',
            '&',
            ' ${homiziText(context, 'Movers')}',
          )
        : (label, '', '');
    const display = TextStyle(
      fontFamily: 'PlusJakartaSans',
      color: Hz.ink,
      fontSize: 24,
      fontWeight: FontWeight.w800,
      height: 1.15,
      letterSpacing: -0.48,
    );
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 0),
      child: Row(
        children: [
          HzBackButton(onPressed: () => HomiziBackButton.leave(context)),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text.rich(
                  TextSpan(
                    children: [
                      TextSpan(text: words.$1),
                      if (words.$2.isNotEmpty)
                        TextSpan(
                          text: words.$2,
                          style: Hz.serif.copyWith(fontSize: 24),
                        ),
                      if (words.$3.isNotEmpty) TextSpan(text: words.$3),
                    ],
                  ),
                  style: display,
                ),
                const SizedBox(height: 3),
                Text(
                  homiziText(context, 'A HOMIZI partner will contact you'),
                  style: const TextStyle(fontSize: 12.5, color: Hz.muted),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// "Baner → Kharadi" from what the person typed, or the service name.
class _HeroTitle extends StatelessWidget {
  const _HeroTitle({
    required this.from,
    required this.to,
    required this.fallback,
  });

  final String from;
  final String to;
  final String fallback;

  @override
  Widget build(BuildContext context) {
    const style = TextStyle(
      fontFamily: 'PlusJakartaSans',
      color: Hz.ink,
      fontSize: 20,
      fontWeight: FontWeight.w800,
      letterSpacing: -0.3,
    );
    if (from.isEmpty) {
      return Text(fallback, style: style);
    }
    return Text.rich(
      TextSpan(
        children: [
          TextSpan(text: from),
          if (to.isNotEmpty) ...[
            const TextSpan(
              text: '  →  ',
              style: TextStyle(color: Hz.orange),
            ),
            TextSpan(text: to),
          ],
        ],
      ),
      style: style,
      maxLines: 2,
      overflow: TextOverflow.ellipsis,
    );
  }
}

/// The partner-may-call consent as a tappable card row with the orange tick.
class _ConsentRow extends StatelessWidget {
  const _ConsentRow({required this.value, required this.onChanged});

  final bool value;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      checked: value,
      child: Material(
        color: value ? Hz.wash : Colors.white,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: BorderSide(color: value ? Hz.orange : Hz.line, width: 1.5),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          key: const Key('service-consent'),
          onTap: () => onChanged(!value),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
            child: Row(
              children: [
                HzTick(selected: value),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    homiziText(
                      context,
                      'A HOMIZI partner may call me about this request',
                    ),
                    style: const TextStyle(
                      color: Hz.ink,
                      fontSize: 13.5,
                      fontWeight: FontWeight.w600,
                      height: 1.35,
                    ),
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
