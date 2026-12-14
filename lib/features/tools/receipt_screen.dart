import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:homizi/core/format/inr.dart';
import 'package:homizi/core/l10n/translate.dart';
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

class ReceiptScreen extends ConsumerStatefulWidget {
  const ReceiptScreen({super.key});

  @override
  ConsumerState<ReceiptScreen> createState() => _ReceiptScreenState();
}

class _ReceiptScreenState extends ConsumerState<ReceiptScreen> {
  final _tenant = TextEditingController();
  final _owner = TextEditingController();
  final _address = TextEditingController();
  final _rent = TextEditingController();
  final _pan = TextEditingController();
  late int _startMonth = DateTime.now().month;
  late int _startYear = DateTime.now().year;
  late int _endMonth = DateTime.now().month;
  late int _endYear = DateTime.now().year;
  var _mode = 'upi';
  var _busy = false;
  String? _note;
  List<RentReceipt> _saved = const [];

  @override
  void initState() {
    super.initState();
    unawaited(_load());
  }

  @override
  void dispose() {
    _tenant.dispose();
    _owner.dispose();
    _address.dispose();
    _rent.dispose();
    _pan.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    try {
      final rows = await ref.read(toolsGatewayProvider).loadReceipts();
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

  Future<void> _save({RentReceipt? again}) async {
    if (demoModeOn(ref)) {
      openDemoSuccess(
        context,
        title: 'Receipt saved',
        detail: 'The receipt stays on this device for the demo.',
      );
      return;
    }
    final receipt = again ?? _fromForm();
    if (receipt == null) {
      return;
    }
    setState(() => _busy = true);
    try {
      final saved =
          again ?? await ref.read(toolsGatewayProvider).saveReceipt(receipt);
      if (!mounted) {
        return;
      }
      if (again == null) {
        _tenant.clear();
        _owner.clear();
        _address.clear();
        _rent.clear();
        _pan.clear();
        setState(() {
          _saved = [saved, ..._saved];
          _note = 'Receipt saved. You can download it again below.';
        });
      }
      final bytes = await buildReceiptPdf(saved);
      try {
        await deliverPdf(bytes: bytes, filename: 'homizi-rent-receipt.pdf');
      } catch (_) {
        if (mounted) {
          setState(() {
            _note = again == null
                ? 'Receipt saved. The PDF share sheet did not open.'
                : 'The PDF share sheet did not open.';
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

  RentReceipt? _fromForm() {
    final pan = normalizePan(_pan.text);
    if (pan == '') {
      setState(() {
        _note = 'Owner PAN must look like ABCDE1234F, or stay blank.';
      });
      return null;
    }
    final start = DateTime(_startYear, _startMonth);
    final end = DateTime(_endYear, _endMonth);
    final error = receiptError(
      tenantName: _tenant.text,
      ownerName: _owner.text,
      propertyAddress: _address.text,
      monthlyRentInr: wholeRupees(_rent.text),
      periodStart: start,
      periodEnd: end,
      ownerPan: pan,
      paymentMode: _mode,
    );
    if (error != null) {
      setState(() => _note = error);
      return null;
    }
    return RentReceipt(
      id: '',
      tenantName: _tenant.text.trim(),
      ownerName: _owner.text.trim(),
      propertyAddress: _address.text.trim(),
      monthlyRentInr: wholeRupees(_rent.text)!,
      periodStart: start,
      periodEnd: end,
      ownerPan: pan,
      paymentMode: _mode,
      createdAt: DateTime.now().toUtc(),
    );
  }

  @override
  Widget build(BuildContext context) {
    final years = [for (var year = 2025; year <= 2028; year++) year];
    return HandoffScaffold(
      bar: HandoffBar(
        title: homiziText(context, 'Rent receipts'),
        leading: const HomiziBackButton(),
      ),
      body: HandoffPage(
        children: [
          Text(
            homiziText(
              context,
              "Download monthly receipts for HRA. The owner's PAN is added when they share it.",
            ),
            style: handoffLabel.copyWith(fontSize: 14, height: 1.5),
          ),
          if (_saved.isEmpty)
            Text(
              homiziText(
                context,
                'No receipts yet. A receipt stays on your account so you can download it again.',
              ),
              key: const Key('receipt-empty'),
              style: handoffLabel,
            )
          else
            HandoffSection(
              padding: EdgeInsets.zero,
              child: Column(
                children: [
                  for (var i = 0; i < _saved.length; i++)
                    HandoffRow(
                      rowKey: Key('receipt-${_saved[i].id}'),
                      title: monthSpan(
                        _saved[i].periodStart,
                        _saved[i].periodEnd,
                      ),
                      subtitle:
                          '${_saved[i].tenantName} · ${formatInr(_saved[i].monthlyRentInr)}',
                      leading: const IconTile(
                        icon: Icons.description_outlined,
                        meaning: IconTileMeaning.chat,
                        label: 'Receipt',
                      ),
                      divider: i < _saved.length - 1,
                      trailing: TextButton(
                        key: Key('receipt-download-${_saved[i].id}'),
                        onPressed: _busy
                            ? null
                            : () => unawaited(_save(again: _saved[i])),
                        child: Text(homiziText(context, 'Download')),
                      ),
                    ),
                ],
              ),
            ),
          if (_saved.isNotEmpty)
            HandoffSecondaryCta(
              label: homiziText(context, 'Download all for this year'),
              onPressed: _busy
                  ? null
                  : () async {
                      for (final receipt in _saved) {
                        await _save(again: receipt);
                      }
                    },
            ),
          HandoffSection(
            child: Column(
              children: [
                Text(
                  homiziText(
                    context,
                    'For a payment you already made. HOMIZI does not collect the rent.',
                  ),
                  style: handoffLabel,
                ),
                const SizedBox(height: 12),
                TextField(
                  key: const Key('receipt-tenant'),
                  controller: _tenant,
                  decoration: _box(context, 'Tenant'),
                ),
                const SizedBox(height: 12),
                TextField(
                  key: const Key('receipt-owner'),
                  controller: _owner,
                  decoration: _box(context, 'Owner'),
                ),
                const SizedBox(height: 12),
                PlaceAutocompleteField(
                  fieldKey: const Key('receipt-address'),
                  controller: _address,
                  labelText: homiziText(context, 'Property address'),
                  stackedLabel: true,
                  allowTyped: true,
                  textCapitalization: TextCapitalization.words,
                  prefixIcon: const Icon(Icons.place_outlined),
                  onSelected: (_) {},
                ),
                const SizedBox(height: 12),
                TextField(
                  key: const Key('receipt-rent'),
                  controller: _rent,
                  keyboardType: TextInputType.number,
                  decoration: _box(context, 'Monthly rent'),
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: _month(
                        _startMonth,
                        (value) => _startMonth = value,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: _year(
                        years,
                        _startYear,
                        (value) => _startYear = value,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Expanded(
                      child: _month(_endMonth, (value) => _endMonth = value),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: _year(
                        years,
                        _endYear,
                        (value) => _endYear = value,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                TextField(
                  key: const Key('receipt-pan'),
                  controller: _pan,
                  textCapitalization: TextCapitalization.characters,
                  decoration: _box(context, 'Owner PAN, optional'),
                ),
                const SizedBox(height: 12),
                KitChoiceField<String>(
                  key: const Key('receipt-mode'),
                  label: 'Payment mode',
                  icon: RealLifeIcons.wallet,
                  selected: _mode,
                  options: [
                    for (final mode in paymentModes)
                      KitOption(
                        value: mode,
                        label: paymentModeLabel(mode),
                        icon: RealLifeIcons.wallet,
                      ),
                  ],
                  onChanged: (value) => setState(() => _mode = value),
                ),
                const SizedBox(height: 16),
                HandoffCta(
                  buttonKey: const Key('receipt-save'),
                  label: homiziText(context, 'Generate PDF'),
                  busy: _busy,
                  onPressed: () => unawaited(_save()),
                ),
              ],
            ),
          ),
          if (_note != null)
            Text(
              homiziText(context, _note!),
              key: const Key('receipt-note'),
              style: handoffBody,
            ),
        ],
      ),
    );
  }

  InputDecoration _box(BuildContext context, String label) {
    return InputDecoration(
      labelText: homiziText(context, label),
      filled: true,
      fillColor: HomiziColors.white,
      border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
    );
  }

  Widget _month(int selected, ValueChanged<int> onChanged) {
    return KitChoiceField<int>(
      label: 'Month',
      icon: RealLifeIcons.calendar,
      dense: true,
      selected: selected,
      options: [
        for (var month = 1; month <= 12; month++)
          KitOption(
            value: month,
            label: monthLabels[month - 1],
            icon: RealLifeIcons.calendar,
          ),
      ],
      onChanged: (value) => setState(() => onChanged(value)),
    );
  }

  Widget _year(List<int> years, int selected, ValueChanged<int> onChanged) {
    return KitChoiceField<int>(
      label: 'Year',
      icon: RealLifeIcons.calendar,
      dense: true,
      selected: selected,
      options: [
        for (final year in years)
          KitOption(value: year, label: '$year', icon: RealLifeIcons.calendar),
      ],
      onChanged: (value) => setState(() => onChanged(value)),
    );
  }
}
