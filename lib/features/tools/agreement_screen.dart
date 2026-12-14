import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:homizi/core/format/inr.dart';
import 'package:homizi/core/l10n/translate.dart';
import 'package:homizi/core/location/city_locality_field.dart';
import 'package:homizi/core/location/location_models.dart';
import 'package:homizi/core/location/place_autocomplete_field.dart';
import 'package:homizi/core/theme/homizi_colors.dart';
import 'package:homizi/core/widgets/homizi_back.dart';
import 'package:homizi/features/demo/demo_success.dart';
import 'package:homizi/features/tools/domain/tool_pdf.dart';
import 'package:homizi/features/tools/domain/tool_records.dart';
import 'package:homizi/features/tools/pdf_delivery.dart';
import 'package:homizi/features/tools/tools_gateway.dart';
import 'package:homizi/features/tools/tools_providers.dart';
import 'package:homizi/ui/kit/kit.dart';

class AgreementScreen extends ConsumerStatefulWidget {
  const AgreementScreen({super.key});

  @override
  ConsumerState<AgreementScreen> createState() => _AgreementScreenState();
}

class _AgreementScreenState extends ConsumerState<AgreementScreen> {
  final _licensor = TextEditingController();
  final _licensee = TextEditingController();
  final _address = TextEditingController();
  final _city = TextEditingController();
  final _rent = TextEditingController();
  final _deposit = TextEditingController();
  final _maintenance = TextEditingController();
  final _start = TextEditingController();
  var _busy = false;
  String? _note;
  List<AgreementDraft> _saved = const [];

  @override
  void initState() {
    super.initState();
    unawaited(_load());
  }

  @override
  void dispose() {
    _licensor.dispose();
    _licensee.dispose();
    _address.dispose();
    _city.dispose();
    _rent.dispose();
    _deposit.dispose();
    _maintenance.dispose();
    _start.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    try {
      final rows = await ref.read(toolsGatewayProvider).loadAgreements();
      if (!mounted) {
        return;
      }
      setState(() => _saved = rows);
    } on ToolsFailure catch (error) {
      if (!mounted) {
        return;
      }
      setState(() => _note = error.message);
    }
  }

  Future<void> _save({AgreementDraft? again}) async {
    if (demoModeOn(ref)) {
      openDemoSuccess(
        context,
        title: 'Agreement saved',
        detail: 'The draft stays on this device for the demo.',
      );
      return;
    }
    final draft = again ?? _fromForm();
    if (draft == null) {
      return;
    }
    setState(() => _busy = true);
    try {
      final saved =
          again ?? await ref.read(toolsGatewayProvider).saveAgreement(draft);
      if (!mounted) {
        return;
      }
      if (again == null) {
        setState(() {
          _saved = [saved, ..._saved];
          _note =
              'Draft saved. The PDF is marked as not stamped or registered.';
        });
      }
      final bytes = await buildAgreementPdf(saved);
      try {
        await deliverPdf(
          bytes: bytes,
          filename: 'homizi-leave-and-licence-draft.pdf',
        );
      } catch (_) {
        if (mounted) {
          setState(() {
            _note = 'Draft saved. The PDF share sheet did not open.';
          });
        }
      }
    } on ToolsFailure catch (error) {
      if (!mounted) {
        return;
      }
      setState(() => _note = error.message);
    } finally {
      if (mounted) {
        setState(() => _busy = false);
      }
    }
  }

  AgreementDraft? _fromForm() {
    final start = parseDay(_start.text);
    if (start == null) {
      setState(() => _note = 'Enter the start date as YYYY-MM-DD.');
      return null;
    }
    final error = agreementError(
      licensorName: _licensor.text,
      licenseeName: _licensee.text,
      propertyAddress: _address.text,
      city: _city.text,
      monthlyRentInr: wholeRupees(_rent.text),
      depositInr: wholeRupees(_deposit.text),
      maintenanceInr: wholeRupees(_maintenance.text),
    );
    if (error != null) {
      setState(() => _note = error);
      return null;
    }
    return AgreementDraft(
      id: '',
      licensorName: _licensor.text.trim(),
      licenseeName: _licensee.text.trim(),
      propertyAddress: _address.text.trim(),
      city: _city.text.trim(),
      monthlyRentInr: wholeRupees(_rent.text)!,
      depositInr: wholeRupees(_deposit.text)!,
      maintenanceInr: wholeRupees(_maintenance.text)!,
      startDate: start,
      createdAt: DateTime.now().toUtc(),
    );
  }

  @override
  Widget build(BuildContext context) {
    final latest = _saved.isEmpty ? null : _saved.first;
    return HandoffScaffold(
      bar: HandoffBar(
        title: homiziText(context, 'Rent agreement'),
        leading: const HomiziBackButton(),
      ),
      bottom: HandoffBottomBar(
        child: Column(
          children: [
            HandoffCta(
              buttonKey: const Key('agreement-save'),
              label: homiziText(context, 'Generate draft PDF'),
              busy: _busy,
              onPressed: () => unawaited(_save()),
            ),
            if (latest != null) ...[
              const SizedBox(height: 10),
              HandoffSecondaryCta(
                label: homiziText(context, 'Read full agreement'),
                onPressed: _busy ? null : () => unawaited(_save(again: latest)),
              ),
            ],
          ],
        ),
      ),
      body: HandoffPage(
        children: [
          Container(
            key: const Key('agreement-watermark'),
            width: double.infinity,
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: HomiziColors.mist,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Text(
              homiziText(context, agreementWatermark),
              textAlign: TextAlign.center,
              style: handoffBody.copyWith(fontWeight: FontWeight.w700),
            ),
          ),
          HandoffSection(
            child: Column(
              children: [
                _step(
                  done: latest != null,
                  index: '1',
                  title: 'Details filled from your profiles',
                  subtitle: 'Names, address, rent, deposit',
                ),
                _step(
                  done: latest != null,
                  index: '2',
                  title: 'Review together',
                  subtitle: 'You and the other person can both comment',
                ),
                _step(
                  done: false,
                  index: '3',
                  title: 'E-sign',
                  subtitle: 'Aadhaar e-sign, about 2 minutes each',
                  current: latest != null,
                ),
                _step(
                  done: false,
                  index: '4',
                  title: 'Get your copy',
                  subtitle: 'PDF in your email and here',
                  muted: true,
                ),
              ],
            ),
          ),
          HandoffSection(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(homiziText(context, 'Key terms'), style: handoffTitle),
                const SizedBox(height: 8),
                Text(
                  homiziText(
                    context,
                    'An 11-month leave and licence. HOMIZI does not stamp it or register it.',
                  ),
                  style: handoffLabel,
                ),
                const SizedBox(height: 8),
                _field(_licensor, 'Licensor (owner)', 'agreement-licensor'),
                _field(_licensee, 'Licensee (tenant)', 'agreement-licensee'),
                _place(
                  _address,
                  'Property address',
                  'agreement-address',
                  city: false,
                ),
                _place(_city, 'City', 'agreement-city', city: true),
                _field(_rent, 'Monthly rent', 'agreement-rent'),
                _field(_deposit, 'Deposit', 'agreement-deposit'),
                _field(_maintenance, 'Maintenance', 'agreement-maintenance'),
                _field(_start, 'Start date', 'agreement-start'),
              ],
            ),
          ),
          if (latest != null)
            HandoffSection(
              padding: EdgeInsets.zero,
              child: Column(
                children: [
                  _term(
                    Icons.currency_rupee,
                    IconTileMeaning.money,
                    'Monthly rent',
                    formatInr(latest.monthlyRentInr),
                  ),
                  _term(
                    Icons.account_balance_wallet_outlined,
                    IconTileMeaning.money,
                    'Deposit',
                    formatInr(latest.depositInr),
                  ),
                  _term(
                    Icons.calendar_today_outlined,
                    IconTileMeaning.safety,
                    'Start date',
                    _day(latest.startDate),
                  ),
                  _term(
                    Icons.schedule,
                    IconTileMeaning.alerts,
                    'Lock-in',
                    '${latest.termMonths} months',
                    divider: false,
                  ),
                ],
              ),
            ),
          if (_note != null)
            Text(
              homiziText(context, _note!),
              key: const Key('agreement-note'),
              style: handoffBody,
            ),
          Text(homiziText(context, 'Saved drafts'), style: handoffSectionTitle),
          if (_saved.isEmpty)
            Text(
              homiziText(context, 'No drafts yet.'),
              key: const Key('agreement-empty'),
              style: handoffLabel,
            )
          else
            HandoffSection(
              padding: EdgeInsets.zero,
              child: Column(
                children: [
                  for (var i = 0; i < _saved.length; i++)
                    HandoffRow(
                      title: _saved[i].licenseeName,
                      subtitle:
                          '${_saved[i].city} · ${formatInr(_saved[i].monthlyRentInr)} · 11 months',
                      divider: i < _saved.length - 1,
                      trailing: IconButton(
                        tooltip: homiziText(context, 'Download'),
                        onPressed: _busy
                            ? null
                            : () => unawaited(_save(again: _saved[i])),
                        icon: const Icon(Icons.download_outlined),
                      ),
                    ),
                ],
              ),
            ),
        ],
      ),
    );
  }

  Widget _step({
    required bool done,
    required String index,
    required String title,
    required String subtitle,
    bool current = false,
    bool muted = false,
  }) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (done)
            const Icon(
              Icons.check_circle,
              color: HomiziColors.success,
              size: 28,
            )
          else
            Container(
              width: 28,
              height: 28,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                border: Border.all(
                  color: current
                      ? HomiziColors.accent
                      : const Color(0xFFC9C5BE),
                  width: 2.5,
                ),
              ),
              child: Text(
                index,
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                  color: current
                      ? HomiziColors.accent
                      : const Color(0xFFC9C5BE),
                ),
              ),
            ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  homiziText(context, title),
                  style: handoffBody.copyWith(
                    fontWeight: FontWeight.w700,
                    color: muted ? HomiziColors.muted : HomiziColors.ink,
                  ),
                ),
                Text(homiziText(context, subtitle), style: handoffLabel),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _term(
    IconData icon,
    IconTileMeaning meaning,
    String label,
    String value, {
    bool divider = true,
  }) {
    return HandoffRow(
      title: homiziText(context, label),
      leading: IconTile(icon: icon, meaning: meaning, label: label),
      trailing: Text(
        value,
        style: handoffBody.copyWith(fontWeight: FontWeight.w700, fontSize: 14),
      ),
      divider: divider,
    );
  }

  String _day(DateTime date) {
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
    return '${date.day} ${months[date.month - 1]} ${date.year}';
  }

  /// Address and city use Google suggestions (India). A picked address
  /// also fills the city when it is still empty.
  Widget _place(
    TextEditingController controller,
    String label,
    String key, {
    required bool city,
  }) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: PlaceAutocompleteField(
        fieldKey: Key(key),
        controller: controller,
        labelText: homiziText(context, label),
        stackedLabel: true,
        pickOnly: city,
        allowTyped: true,
        textCapitalization: TextCapitalization.words,
        prefixIcon: Icon(
          city ? Icons.location_city_outlined : Icons.place_outlined,
        ),
        includedPrimaryTypes: city ? const ['(cities)'] : const [],
        nearbyLocalities: city ? catalogCitySuggestions() : const [],
        biasPoint: city ? null : cityCentreFor(_city.text),
        onSelected: (place) {
          if (city) {
            controller.text = catalogCityName(pickedCityName(place));
            return;
          }
          final found = (place.city ?? '').trim();
          if (_city.text.trim().isEmpty && found.isNotEmpty) {
            _city.text = catalogCityName(found);
          }
        },
      ),
    );
  }

  Widget _field(
    TextEditingController controller,
    String label,
    String key, {
    int lines = 1,
  }) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: TextField(
        key: Key(key),
        controller: controller,
        minLines: lines,
        maxLines: lines,
        style: handoffBody,
        decoration: InputDecoration(
          labelText: homiziText(context, label),
          filled: true,
          fillColor: HomiziColors.white,
          border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
        ),
      ),
    );
  }
}
