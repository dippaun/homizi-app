import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart' show ScrollCacheExtent;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:homizi/core/format/inr.dart';
import 'package:homizi/core/l10n/translate.dart';
import 'package:homizi/core/location/city_locality_field.dart';
import 'package:homizi/core/location/location_models.dart';
import 'package:homizi/core/location/place_autocomplete_field.dart';
import 'package:homizi/core/widgets/homizi_back.dart';
import 'package:homizi/features/demo/demo_success.dart';
import 'package:homizi/features/tools/domain/tool_pdf.dart';
import 'package:homizi/features/tools/domain/tool_records.dart';
import 'package:homizi/features/tools/pdf_delivery.dart';
import 'package:homizi/features/tools/tools_gateway.dart';
import 'package:homizi/features/tools/tools_providers.dart';
import 'package:homizi/ui/design/hz.dart';
import 'package:homizi/ui/design/hz_batch7.dart';
import 'package:homizi/ui/design/hz_batch8.dart';
import 'package:homizi/ui/design/hz_everyone2.dart';
import 'package:homizi/ui/design/hz_roommate.dart';
import 'package:homizi/ui/design/hz_social.dart';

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
    return HzPage(
      scaffoldKey: const Key('agreement-screen'),
      plain: 'Rent',
      italic: 'agreement',
      subtitle: '11-month leave and licence',
      onBack: () => HomiziBackButton.leave(context),
      bottom: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          HzMainButton(
            buttonKey: const Key('agreement-save'),
            label: _busy ? 'Preparing…' : 'Generate draft PDF',
            busy: _busy,
            onPressed: () => unawaited(_save()),
          ),
          if (latest != null) ...[
            const SizedBox(height: 8),
            HzOutlineButton(
              buttonKey: const Key('agreement-read'),
              label: 'Read full agreement',
              onPressed: _busy ? null : () => unawaited(_save(again: latest)),
            ),
          ],
        ],
      ),
      body: ListView(
        // Build the whole form so every field exists before it is scrolled
        // to.
        scrollCacheExtent: const ScrollCacheExtent.pixels(4000),
        padding: const EdgeInsets.fromLTRB(20, 14, 20, 40),
        children: [
          const E2Note(
            key: Key('agreement-watermark'),
            art: 'step_rules',
            text: agreementWatermark,
          ),
          const SizedBox(height: 14),
          HzBox(
            child: Column(
              children: [
                HzStepLine(
                  index: 1,
                  done: latest != null,
                  current: latest == null,
                  title: 'Fill the key terms',
                  detail: 'Names, address, rent, deposit',
                ),
                HzStepLine(
                  index: 2,
                  done: latest != null,
                  title: 'Get the draft PDF',
                  detail: 'Marked as not stamped or registered',
                ),
                HzStepLine(
                  index: 3,
                  current: latest != null,
                  title: 'Review it together',
                  detail: 'You and the other person read it in full',
                ),
                const HzStepLine(
                  index: 4,
                  title: 'Stamp and sign it',
                  detail: 'HOMIZI does not stamp or register it',
                ),
              ],
            ),
          ),
          const HzSectionLabel('Key terms'),
          _field(_licensor, 'Licensor (owner)', 'agreement-licensor'),
          _field(_licensee, 'Licensee (tenant)', 'agreement-licensee'),
          _place(
            _address,
            'Property address',
            'agreement-address',
            city: false,
          ),
          _place(_city, 'City', 'agreement-city', city: true),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: _field(
                  _rent,
                  'Monthly rent',
                  'agreement-rent',
                  number: true,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _field(
                  _deposit,
                  'Deposit',
                  'agreement-deposit',
                  number: true,
                ),
              ),
            ],
          ),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: _field(
                  _maintenance,
                  'Maintenance',
                  'agreement-maintenance',
                  number: true,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _field(
                  _start,
                  'Start date',
                  'agreement-start',
                  hint: 'YYYY-MM-DD',
                ),
              ),
            ],
          ),
          if (latest != null) ...[
            const HzSectionLabel('Latest draft'),
            HzBox(
              child: Column(
                children: [
                  HzInfo(
                    label: 'Monthly rent',
                    value: formatInr(latest.monthlyRentInr),
                  ),
                  HzInfo(label: 'Deposit', value: formatInr(latest.depositInr)),
                  HzInfo(label: 'Start date', value: _day(latest.startDate)),
                  HzInfo(
                    label: 'Lock-in',
                    value: '${latest.termMonths} months',
                  ),
                ],
              ),
            ),
          ],
          if (_note != null) ...[
            const SizedBox(height: 12),
            Text(
              homiziText(context, _note!),
              key: const Key('agreement-note'),
              style: const TextStyle(fontSize: 13, height: 1.45, color: Hz.ink),
            ),
          ],
          const HzSectionLabel('Saved drafts'),
          if (_saved.isEmpty)
            const HzEmptyLine(
              'No drafts yet.',
              art: 'step_rules',
              key: Key('agreement-empty'),
            )
          else
            HzCardList(
              children: [
                for (final draft in _saved)
                  HzRow(
                    art: 'db_bills',
                    title: draft.licenseeName,
                    subtitle:
                        '${draft.city} · ${formatInr(draft.monthlyRentInr)} · 11 months',
                    trailing: IconButton(
                      tooltip: homiziText(context, 'Download'),
                      onPressed: _busy
                          ? null
                          : () => unawaited(_save(again: draft)),
                      icon: const Icon(
                        Icons.download_rounded,
                        color: Hz.accent,
                      ),
                    ),
                  ),
              ],
            ),
        ],
      ),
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
    bool number = false,
    String? hint,
  }) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: HzField(
        fieldKey: Key(key),
        controller: controller,
        label: label,
        hint: number ? '₹' : hint,
        keyboardType: number ? TextInputType.number : null,
        textCapitalization: number
            ? TextCapitalization.none
            : TextCapitalization.words,
      ),
    );
  }
}
