import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:homizi/core/l10n/translate.dart';
import 'package:homizi/core/location/city_locality_field.dart';
import 'package:homizi/core/routing/route_paths.dart';
import 'package:homizi/core/theme/homizi_colors.dart';
import 'package:homizi/core/widgets/homizi_back.dart';
import 'package:homizi/features/more/more_requests.dart';
import 'package:homizi/features/personalize/personalization.dart';
import 'package:homizi/features/services/domain/service_catalog.dart';
import 'package:homizi/features/services/service_providers.dart';
import 'package:homizi/ui/design/hz.dart';
import 'package:homizi/ui/design/hz_audit_owner.dart';
import 'package:homizi/ui/design/hz_everyone2.dart';
import 'package:homizi/ui/design/hz_roommate.dart';
import 'package:homizi/ui/design/hz_signup.dart';
import 'package:homizi/ui/design/hz_social.dart';
import 'package:homizi/ui/kit/kit.dart';

class ServiceInfoScreen extends ConsumerStatefulWidget {
  const ServiceInfoScreen({required this.id, super.key});

  final String id;

  @override
  ConsumerState<ServiceInfoScreen> createState() => _ServiceInfoScreenState();
}

class _ServiceInfoScreenState extends ConsumerState<ServiceInfoScreen> {
  final _note = TextEditingController();
  var _city = personalCities.first;
  var _pickedLocality = '';
  var _consent = false;
  var _busy = false;
  String? _error;
  var _saved = false;

  @override
  void dispose() {
    _note.dispose();
    super.dispose();
  }

  String get _title => moreRequestLabel(widget.id);

  String get _body {
    return switch (widget.id) {
      'appliance' =>
        'A HOMIZI partner can visit for a washing machine, fridge, or mixer. This page does not quote a visit fee.',
      'pest' =>
        'A HOMIZI partner can visit for pests in the home. This page does not quote a treatment fee.',
      'residential' =>
        'Tell us about a home you want help with. A partner confirms the scope. This page does not quote a plan fee.',
      'commercial' =>
        'Tell us about a shop, office, or other workspace. A partner confirms the scope. This page does not quote a plan fee.',
      _ =>
        'Tell HOMIZI what you need. A partner confirms the scope. This page does not quote a fee.',
    };
  }

  Future<void> _submit() async {
    final locality = _pickedLocality.trim();
    if (locality.length < 2) {
      setState(() => _error = 'Choose a locality from the suggestions.');
      return;
    }
    if (!_consent) {
      setState(() => _error = 'Confirm that a HOMIZI partner may contact you.');
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await ref
          .read(moreRequestProvider.notifier)
          .add(
            kind: widget.id,
            city: _city,
            locality: locality,
            note: _note.text,
          );
      if (mounted) {
        setState(() {
          _busy = false;
          _saved = true;
        });
      }
    } on Object {
      if (mounted) {
        setState(() {
          _busy = false;
          _error = 'The request was not saved. Try again.';
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final (plain, italic) = _splitTitle(homiziText(context, _title));
    return HzPage(
      scaffoldKey: Key('service-info-${widget.id}'),
      plain: plain,
      italic: italic,
      onBack: () => HomiziBackButton.leave(context),
      bottom: _saved
          ? null
          : HzSignupButton(
              buttonKey: const Key('service-info-submit'),
              label: 'Send request',
              busy: _busy,
              onPressed: () => unawaited(_submit()),
            ),
      body: ContentBody(
        pageId: 'service-${widget.id}',
        child: _saved
            ? _Confirm(title: _title)
            : ListView(
                padding: const EdgeInsets.fromLTRB(20, 12, 20, 32),
                children: [
                  Text(
                    homiziText(context, _body),
                    style: const TextStyle(
                      color: HomiziColors.muted,
                      fontSize: 15,
                      height: 1.45,
                    ),
                  ),
                  const SizedBox(height: 16),
                  CityLocalityField(
                    cityKey: const Key('service-info-city'),
                    localityKey: const Key('service-info-locality'),
                    addKey: const Key('service-info-add-locality'),
                    maxLocalities: 1,
                    city: _city,
                    localities: [
                      if (_pickedLocality.isNotEmpty)
                        PickedPlace(label: _pickedLocality),
                    ],
                    onChanged: (selection) => setState(() {
                      _city = selection.city;
                      _pickedLocality = selection.localities.isEmpty
                          ? ''
                          : selection.localities.first.label;
                    }),
                  ),
                  KitTextField(
                    fieldKey: const Key('service-info-note'),
                    label: 'What do you need?',
                    controller: _note,
                    hint: 'A weekend deep clean',
                    icon: RealLifeIcons.cleaning,
                    maxLines: 3,
                  ),
                  Semantics(
                    checked: _consent,
                    child: GestureDetector(
                      key: const Key('service-info-consent'),
                      behavior: HitTestBehavior.opaque,
                      onTap: () => setState(() => _consent = !_consent),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(vertical: 12),
                        child: Row(
                          children: [
                            HzTick(selected: _consent),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Text(
                                homiziText(
                                  context,
                                  'A HOMIZI partner may contact me about this request.',
                                ),
                                style: const TextStyle(
                                  color: HomiziColors.ink,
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
                  if (_error != null)
                    Text(
                      key: const Key('service-info-error'),
                      homiziText(context, _error!),
                      style: const TextStyle(color: HomiziColors.error),
                    ),
                ],
              ),
      ),
    );
  }
}

/// The flow's end: the request is saved.
class _Confirm extends StatelessWidget {
  const _Confirm({required this.title});

  final String title;

  @override
  Widget build(BuildContext context) {
    return ListView(
      key: const Key('service-info-saved'),
      padding: const EdgeInsets.fromLTRB(24, 24, 24, 32),
      children: [
        Center(
          child: Image.asset(
            'assets/images/choice/scene_verified.webp',
            width: 176,
            height: 150,
            fit: BoxFit.contain,
            excludeFromSemantics: true,
            errorBuilder: (_, _, _) => const SizedBox(height: 150),
          ),
        ),
        const SizedBox(height: 16),
        Text.rich(
          TextSpan(
            children: [
              TextSpan(text: homiziText(context, 'Request ')),
              TextSpan(text: homiziText(context, 'sent'), style: Hz.serif),
            ],
          ),
          textAlign: TextAlign.center,
          style: Hz.display.copyWith(fontSize: 28, height: 1.15),
        ),
        const SizedBox(height: 10),
        Text(
          homiziText(
            context,
            'Your $title request is saved on this device. A partner confirms the scope. No fee was quoted.',
          ),
          textAlign: TextAlign.center,
          style: const TextStyle(
            color: HomiziColors.muted,
            fontSize: 15,
            height: 1.45,
          ),
        ),
        const SizedBox(height: 28),
        HzSignupButton(
          buttonKey: const Key('service-info-done'),
          label: 'Back to More',
          onPressed: () => context.go(RoutePaths.more),
        ),
      ],
    );
  }
}

/// "Pest control" → ("Pest", "control"): the last word is the italic accent.
(String, String) _splitTitle(String title) {
  final shown = title.trim();
  final cut = shown.lastIndexOf(' ');
  if (cut < 0) {
    return ('', shown);
  }
  return (shown.substring(0, cut), shown.substring(cut + 1));
}

class MyServicesScreen extends ConsumerStatefulWidget {
  const MyServicesScreen({super.key});

  @override
  ConsumerState<MyServicesScreen> createState() => _MyServicesScreenState();
}

class _MyServicesScreenState extends ConsumerState<MyServicesScreen> {
  var _filter = 0;

  @override
  Widget build(BuildContext context) {
    final local = ref.watch(moreRequestProvider);
    final remote = ref.watch(_myLeadsProvider);
    final leads = remote.asData?.value ?? const <ServiceLead>[];
    final empty =
        !remote.isLoading && !remote.hasError && leads.isEmpty && local.isEmpty;
    return HzPage(
      scaffoldKey: const Key('my-services-screen'),
      plain: empty ? 'My services' : 'My',
      italic: empty ? '' : 'services',
      subtitle: empty ? '' : 'Requests you have sent',
      onBack: () => HomiziBackButton.leave(context),
      body: remote.isLoading
          ? const RowListSkeleton(padding: EdgeInsets.fromLTRB(20, 8, 20, 0))
          : empty
          ? SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 110),
              child: HzEmptyPage(
                art: 'am_maid',
                badge: 'Requests show here',
                title: 'No service requests',
                italic: 'yet',
                body:
                    'Cleaning, shifting and repairs you book show up here with the status of each one.',
                steps: const [
                  ('am_maid', 'Pick a service', 'Cleaning, repairs'),
                  ('visit_common', 'Pick a time', 'That suits you'),
                  ('scene_verified', 'Get it done', 'Verified partners'),
                ],
                cta: 'Book a service',
                onCta: () => context.push(RoutePaths.services),
                footnote: 'Verified partners only',
              ),
            )
          : _list(local, leads, failed: remote.hasError),
    );
  }

  Widget _list(
    List<MoreRequest> local,
    List<ServiceLead> leads, {
    required bool failed,
  }) {
    final active = leads.where((l) => l.status != 'closed').length;
    final done = leads.length - active;
    final shown = [
      for (final lead in leads)
        if (_filter == 0 ||
            (_filter == 1 && lead.status != 'closed') ||
            (_filter == 2 && lead.status == 'closed'))
          lead,
    ];
    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 10, 20, 110),
      children: [
        if (failed) ...[
          DecoratedBox(
            decoration: BoxDecoration(
              color: Hz.dangerWash,
              borderRadius: BorderRadius.circular(16),
            ),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(14, 10, 6, 10),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      homiziText(
                        context,
                        'Could not load partner requests. Requests saved on this device are still listed below.',
                      ),
                      style: const TextStyle(fontSize: 13, color: Hz.ink),
                    ),
                  ),
                  TextButton(
                    key: const Key('retry-button'),
                    onPressed: () => ref.invalidate(_myLeadsProvider),
                    child: Text(
                      homiziText(context, 'Retry'),
                      style: const TextStyle(
                        color: Hz.danger,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 14),
        ],
        if (leads.isNotEmpty) ...[
          E2Hero(
            label: 'Live status',
            art: 'scene_verified',
            child: Row(
              children: [
                _Count(value: active, label: 'Active'),
                const SizedBox(width: 22),
                _Count(value: done, label: 'Done'),
              ],
            ),
          ),
          const SizedBox(height: 16),
          Wrap(
            spacing: 8,
            children: [
              for (final (index, label) in const [
                (0, 'All'),
                (1, 'Active'),
                (2, 'Done'),
              ])
                E2Chip(
                  chipKey: Key('my-services-filter-$index'),
                  label: label,
                  selected: _filter == index,
                  onTap: () => setState(() => _filter = index),
                ),
            ],
          ),
          const SizedBox(height: 14),
        ],
        if (shown.isNotEmpty || local.isNotEmpty)
          E2Card(
            children: [
              for (final lead in shown)
                E2Row(
                  art: _serviceArt(lead.kind),
                  title: lead.kind.label,
                  subtitle: [
                    if (lead.toLocality != null &&
                        lead.toLocality!.trim().isNotEmpty)
                      '${lead.fromLocality} → ${lead.toLocality}'
                    else if (lead.homeSize != null &&
                        lead.homeSize!.trim().isNotEmpty)
                      lead.homeSize!
                    else
                      lead.fromLocality,
                    _shortDay(lead.requestedOn),
                  ].join(' · '),
                  trailing: _StatusPill(status: lead.status),
                ),
              if (_filter == 0)
                for (final row in local)
                  E2Row(
                    rowKey: Key('my-service-${row.id}'),
                    art: 'am_maid',
                    title: moreRequestLabel(row.kind),
                    subtitle: '${row.locality}, ${row.city}',
                  ),
            ],
          ),
      ],
    );
  }
}

String _shortDay(DateTime day) {
  const months = [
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
  ];
  return '${day.day} ${months[day.month - 1]}';
}

String _serviceArt(ServiceKind kind) => switch (kind) {
  ServiceKind.packersMovers => 'bhk_2',
  ServiceKind.cleaning => 'am_maid',
  ServiceKind.painting => 'home_master_room',
  ServiceKind.acRepair => 'am_ac',
  ServiceKind.plumbing => 'am_geyser',
  ServiceKind.electrician => 'am_power',
  ServiceKind.carpentry => 'am_biometric',
};

class _Count extends StatelessWidget {
  const _Count({required this.value, required this.label});

  final int value;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('$value', style: Hz.display.copyWith(fontSize: 24)),
        Text(
          homiziText(context, label),
          style: const TextStyle(fontSize: 12.5, color: Hz.muted),
        ),
      ],
    );
  }
}

class _StatusPill extends StatelessWidget {
  const _StatusPill({required this.status});

  final String status;

  @override
  Widget build(BuildContext context) {
    return switch (status) {
      'closed' => const E2Badge(
        label: 'Done',
        background: Color(0xFFF0EBE6),
        color: Color(0xFF4A5262),
      ),
      'contacted' => const E2Badge(
        label: 'Contacted',
        background: Color(0xFFE7F5EC),
        color: Color(0xFF1E6B3A),
      ),
      _ => const E2Badge(
        label: 'Sent',
        background: Color(0xFFE8EEF9),
        color: Color(0xFF24408E),
      ),
    };
  }
}

final _myLeadsProvider = FutureProvider<List<ServiceLead>>((ref) async {
  return ref.watch(serviceLeadGatewayProvider).listMine();
});

class AboutHomiziScreen extends StatelessWidget {
  const AboutHomiziScreen({super.key});

  @override
  Widget build(BuildContext context) {
    const body = TextStyle(
      color: HomiziColors.muted,
      fontSize: 15,
      height: 1.45,
    );
    return HzPage(
      scaffoldKey: const Key('about-homizi'),
      plain: 'About',
      italic: 'HOMIZI',
      onBack: () => HomiziBackButton.leave(context),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 32),
        children: [
          Center(
            child: Image.asset(
              'assets/images/choice/glass_2bhk.webp',
              width: 190,
              height: 150,
              fit: BoxFit.contain,
              excludeFromSemantics: true,
              errorBuilder: (_, _, _) => const SizedBox(height: 150),
            ),
          ),
          const SizedBox(height: 12),
          Text.rich(
            TextSpan(
              children: [
                TextSpan(text: homiziText(context, 'Find a place. Find your ')),
                TextSpan(text: homiziText(context, 'people.'), style: Hz.serif),
              ],
            ),
            style: Hz.display.copyWith(fontSize: 26, height: 1.2),
          ),
          const SizedBox(height: 10),
          Text(
            homiziText(
              context,
              'HOMIZI is for people in India who want to rent a home, find a flatmate, or list a property. Rent smarter, live better.',
            ),
            style: body,
          ),
          const SizedBox(height: 12),
          Text(
            homiziText(
              context,
              'Identity checks run through Digio when that service is live. This page does not verify anyone and does not take a payment.',
            ),
            style: body,
          ),
          const SizedBox(height: 20),
          for (final (label, path) in const [
            ('Privacy', RoutePaths.privacy),
            ('Terms', RoutePaths.terms),
            ('Help & Support', RoutePaths.help),
          ])
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: HzLineButton(
                label: label,
                onPressed: () => context.push(path),
              ),
            ),
        ],
      ),
    );
  }
}
