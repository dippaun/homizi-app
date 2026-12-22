import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:homizi/core/l10n/translate.dart';
import 'package:homizi/core/location/city_locality_field.dart';
import 'package:homizi/core/routing/route_paths.dart';
import 'package:homizi/core/theme/homizi_colors.dart';
import 'package:homizi/core/widgets/homizi_back.dart';
import 'package:homizi/core/widgets/state_views.dart';
import 'package:homizi/features/more/more_requests.dart';
import 'package:homizi/features/personalize/personalization.dart';
import 'package:homizi/features/services/domain/service_catalog.dart';
import 'package:homizi/features/services/service_providers.dart';
import 'package:homizi/ui/design/hz.dart';
import 'package:homizi/ui/design/hz_roommate.dart';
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
    return Scaffold(
      key: Key('service-info-${widget.id}'),
      backgroundColor: HomiziColors.white,
      appBar: AppBar(
        automaticallyImplyLeading: false,
        leading: const HomiziBackButton(),
        title: Text(homiziText(context, _title)),
      ),
      body: ContentBody(
        pageId: 'service-${widget.id}',
        child: _saved
            ? _Confirm(title: _title)
            : ListView(
                padding: const EdgeInsets.fromLTRB(20, 12, 20, 32),
                children: [
                  Text(homiziText(context, _body)),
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
                  CheckboxListTile(
                    key: const Key('service-info-consent'),
                    contentPadding: EdgeInsets.zero,
                    value: _consent,
                    onChanged: (value) =>
                        setState(() => _consent = value ?? false),
                    title: Text(
                      homiziText(
                        context,
                        'A HOMIZI partner may contact me about this request.',
                      ),
                    ),
                  ),
                  if (_error != null)
                    Text(
                      key: const Key('service-info-error'),
                      homiziText(context, _error!),
                      style: const TextStyle(color: HomiziColors.error),
                    ),
                  const SizedBox(height: 12),
                  FilledButton(
                    key: const Key('service-info-submit'),
                    onPressed: _busy ? null : () => unawaited(_submit()),
                    child: Text(
                      homiziText(context, _busy ? 'Sending…' : 'Send request'),
                    ),
                  ),
                ],
              ),
      ),
    );
  }
}

class _Confirm extends StatelessWidget {
  const _Confirm({required this.title});

  final String title;

  @override
  Widget build(BuildContext context) {
    return ListView(
      key: const Key('service-info-saved'),
      padding: const EdgeInsets.fromLTRB(24, 32, 24, 32),
      children: [
        const Icon(Icons.check_circle, color: HomiziColors.success, size: 48),
        const SizedBox(height: 16),
        Text(
          homiziText(context, 'Request sent'),
          style: Theme.of(context).textTheme.headlineSmall?.copyWith(
            fontWeight: FontWeight.w800,
            color: HomiziColors.ink,
          ),
        ),
        const SizedBox(height: 8),
        Text(
          homiziText(
            context,
            'Your $title request is saved on this device. A partner confirms the scope. No fee was quoted.',
          ),
        ),
        const SizedBox(height: 24),
        FilledButton(
          onPressed: () => context.go(RoutePaths.more),
          child: Text(homiziText(context, 'Back to More')),
        ),
      ],
    );
  }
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
      plain: 'My',
      italic: 'services',
      subtitle: empty ? '' : 'Requests you have sent',
      onBack: () => HomiziBackButton.leave(context),
      body: remote.isLoading
          ? const LoadingState(message: 'Loading your requests…')
          : empty
          ? SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 110),
              child: HzEmptyPage(
                art: 'am_maid',
                badge: 'Requests show here',
                title: 'No service requests',
                italic: 'yet',
                body:
                    'Painting, cleaning, and the other services you ask for show up here.',
                steps: const [
                  ('am_maid', 'Pick a service', 'Cleaning, repairs'),
                  ('visit_common', 'Pick a time', 'That suits you'),
                  ('scene_verified', 'Get it done', 'Verified partners'),
                ],
                cta: 'Book a service',
                onCta: () => context.push(RoutePaths.services),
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
          Container(
            padding: const EdgeInsets.fromLTRB(18, 14, 12, 14),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(22),
              border: Border.all(color: const Color(0xFFF5DDD0)),
              gradient: const LinearGradient(
                colors: [Color(0xFFFFF1EB), Color(0xFFFFF8F4)],
              ),
            ),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        homiziText(context, 'LIVE STATUS'),
                        style: const TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w800,
                          letterSpacing: 0.9,
                          color: Hz.accent,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Row(
                        children: [
                          _Count(value: active, label: 'Active'),
                          const SizedBox(width: 22),
                          _Count(value: done, label: 'Done'),
                        ],
                      ),
                    ],
                  ),
                ),
                const HzArt('scene_verified', size: 80),
              ],
            ),
          ),
          const SizedBox(height: 14),
          HzSegments(
            labels: const ['All', 'Active', 'Done'],
            counts: [leads.length, active, done],
            selected: _filter,
            onSelected: (index) => setState(() => _filter = index),
            keyPrefix: 'my-services-filter',
          ),
          const SizedBox(height: 14),
        ],
        if (shown.isNotEmpty || local.isNotEmpty)
          HzCardList(
            children: [
              for (final lead in shown)
                HzRow(
                  art: _serviceArt(lead.kind),
                  title: lead.kind.label,
                  subtitle: [
                    if (lead.toLocality != null &&
                        lead.toLocality!.trim().isNotEmpty)
                      '${lead.fromLocality} → ${lead.toLocality}'
                    else
                      lead.fromLocality,
                    lead.city,
                  ].join(', '),
                  trailing: _StatusPill(
                    label: lead.statusLabel,
                    done: lead.status == 'closed',
                  ),
                ),
              if (_filter == 0)
                for (final row in local)
                  HzRow(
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
  const _StatusPill({required this.label, required this.done});

  final String label;
  final bool done;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
      decoration: BoxDecoration(
        color: done ? const Color(0xFFF1ECE8) : const Color(0xFFE6F4EA),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Text(
        homiziText(context, label),
        style: TextStyle(
          fontSize: 11.5,
          fontWeight: FontWeight.w700,
          color: done ? Hz.muted : const Color(0xFF14632F),
        ),
      ),
    );
  }
}

final _myLeadsProvider = FutureProvider<List<ServiceLead>>((ref) async {
  return ref.watch(serviceLeadGatewayProvider).listMine();
});

class AboutHomiziScreen extends StatelessWidget {
  const AboutHomiziScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      key: const Key('about-homizi'),
      backgroundColor: HomiziColors.white,
      appBar: AppBar(
        automaticallyImplyLeading: false,
        leading: const HomiziBackButton(),
        title: Text(homiziText(context, 'About HOMIZI')),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 32),
        children: [
          Text(
            homiziText(context, 'Find a place. Find your people.'),
            style: Theme.of(context).textTheme.headlineSmall?.copyWith(
              fontWeight: FontWeight.w800,
              color: HomiziColors.ink,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            homiziText(
              context,
              'HOMIZI is for people in India who want to rent a home, find a flatmate, or list a property. Rent smarter, live better.',
            ),
          ),
          const SizedBox(height: 12),
          Text(
            homiziText(
              context,
              'Identity checks run through Digio when that service is live. This page does not verify anyone and does not take a payment.',
            ),
          ),
          const SizedBox(height: 16),
          TextButton(
            onPressed: () => context.push(RoutePaths.privacy),
            child: Text(homiziText(context, 'Privacy')),
          ),
          TextButton(
            onPressed: () => context.push(RoutePaths.terms),
            child: Text(homiziText(context, 'Terms')),
          ),
          TextButton(
            onPressed: () => context.push(RoutePaths.help),
            child: Text(homiziText(context, 'Help & Support')),
          ),
        ],
      ),
    );
  }
}
