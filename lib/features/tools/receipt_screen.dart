import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart' show ScrollCacheExtent;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:homizi/core/format/inr.dart';
import 'package:homizi/core/l10n/translate.dart';
import 'package:homizi/core/location/place_autocomplete_field.dart';
import 'package:homizi/core/widgets/homizi_back.dart';
import 'package:homizi/features/demo/demo_success.dart';
import 'package:homizi/features/tools/domain/tool_pdf.dart';
import 'package:homizi/features/tools/domain/tool_records.dart';
import 'package:homizi/features/tools/pdf_delivery.dart';
import 'package:homizi/features/tools/tools_gateway.dart';
import 'package:homizi/features/tools/tools_providers.dart';
import 'package:homizi/ui/design/hz.dart';
import 'package:homizi/ui/design/hz_batch8.dart';
import 'package:homizi/ui/design/hz_roommate.dart';
import 'package:homizi/ui/design/hz_social.dart';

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
    final months = [
      for (var month = 1; month <= 12; month++) (month, monthLabels[month - 1]),
    ];
    final yearItems = [for (final year in years) (year, '$year')];
    return HzPage(
      plain: 'Rent',
      italic: 'receipt',
      subtitle: 'For HRA',
      onBack: () => HomiziBackButton.leave(context),
      body: ListView(
        // Build the whole form so every field exists before it is scrolled
        // to.
        scrollCacheExtent: const ScrollCacheExtent.pixels(4000),
        padding: const EdgeInsets.fromLTRB(20, 14, 20, 110),
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: HzField(
                  fieldKey: const Key('receipt-tenant'),
                  label: 'Tenant',
                  controller: _tenant,
                  textCapitalization: TextCapitalization.words,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: HzField(
                  fieldKey: const Key('receipt-owner'),
                  label: 'Owner',
                  controller: _owner,
                  textCapitalization: TextCapitalization.words,
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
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
          const SizedBox(height: 14),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: HzField(
                  fieldKey: const Key('receipt-rent'),
                  label: 'Monthly rent',
                  hint: '₹',
                  controller: _rent,
                  keyboardType: TextInputType.number,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: HzDropdown<String>(
                  fieldKey: const Key('receipt-mode'),
                  label: 'Paid by',
                  value: _mode,
                  items: [
                    for (final mode in paymentModes)
                      (mode, paymentModeLabel(mode)),
                  ],
                  onChanged: (value) => setState(() => _mode = value),
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(
                child: HzDropdown<int>(
                  label: 'From',
                  value: _startMonth,
                  items: months,
                  onChanged: (value) => setState(() => _startMonth = value),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: HzDropdown<int>(
                  label: 'Year',
                  value: _startYear,
                  items: yearItems,
                  onChanged: (value) => setState(() => _startYear = value),
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(
                child: HzDropdown<int>(
                  label: 'To',
                  value: _endMonth,
                  items: months,
                  onChanged: (value) => setState(() => _endMonth = value),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: HzDropdown<int>(
                  label: 'Year',
                  value: _endYear,
                  items: yearItems,
                  onChanged: (value) => setState(() => _endYear = value),
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          HzField(
            fieldKey: const Key('receipt-pan'),
            label: 'Owner PAN (above ₹1 lakh a year)',
            hint: 'ABCDE1234F',
            controller: _pan,
            textCapitalization: TextCapitalization.characters,
          ),
          ListenableBuilder(
            listenable: Listenable.merge([_tenant, _owner, _address, _rent]),
            builder: (context, _) => _preview(context),
          ),
          const SizedBox(height: 18),
          HzCta(
            buttonKey: const Key('receipt-save'),
            label: _busy ? 'Preparing…' : 'Download PDF',
            onPressed: () {
              if (!_busy) {
                unawaited(_save());
              }
            },
          ),
          const SizedBox(height: 10),
          Text(
            homiziText(
              context,
              'For a payment you already made. HOMIZI does not collect the rent.',
            ),
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 12, color: Hz.muted),
          ),
          if (_note != null) ...[
            const SizedBox(height: 12),
            Text(
              homiziText(context, _note!),
              key: const Key('receipt-note'),
              style: const TextStyle(fontSize: 13, height: 1.45, color: Hz.ink),
            ),
          ],
          const SizedBox(height: 24),
          Row(
            children: [
              Expanded(
                child: Text(
                  homiziText(context, 'Your receipts'),
                  style: Hz.display.copyWith(fontSize: 18),
                ),
              ),
              if (_saved.isNotEmpty)
                GestureDetector(
                  key: const Key('receipt-download-all'),
                  onTap: _busy
                      ? null
                      : () async {
                          for (final receipt in _saved) {
                            await _save(again: receipt);
                          }
                        },
                  child: Text(
                    homiziText(context, 'Download all'),
                    style: const TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                      color: Hz.accent,
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 10),
          if (_saved.isEmpty)
            const HzNote(
              'No receipts yet. A receipt stays on your account so you can download it again.',
              art: 'db_bills',
              key: Key('receipt-empty'),
            )
          else
            HzRowCard(
              children: [
                for (final receipt in _saved)
                  HzListRow(
                    rowKey: Key('receipt-${receipt.id}'),
                    art: 'db_bills',
                    title: receipt.tenantName,
                    subtitle:
                        '${monthSpan(receipt.periodStart, receipt.periodEnd)} · ${formatInr(receipt.monthlyRentInr)}',
                    trailing: TextButton(
                      key: Key('receipt-download-${receipt.id}'),
                      onPressed: _busy
                          ? null
                          : () => unawaited(_save(again: receipt)),
                      style: TextButton.styleFrom(foregroundColor: Hz.accent),
                      child: Text(homiziText(context, 'Download')),
                    ),
                  ),
              ],
            ),
        ],
      ),
    );
  }

  Widget _preview(BuildContext context) {
    final rent = wholeRupees(_rent.text);
    final tenant = _tenant.text.trim();
    final owner = _owner.text.trim();
    final address = _address.text.trim();
    if (rent == null || rent < 1 || tenant.isEmpty) {
      return const SizedBox.shrink();
    }
    final span = monthSpan(
      DateTime(_startYear, _startMonth),
      DateTime(_endYear, _endMonth),
    );
    return Padding(
      padding: const EdgeInsets.only(top: 18),
      child: CustomPaint(
        painter: const _DashedBorder(),
        child: Padding(
          padding: const EdgeInsets.all(18),
          child: Stack(
            children: [
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              homiziText(context, 'PREVIEW'),
                              style: Hz.label.copyWith(
                                color: const Color(0xFFB3330F),
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              '${homiziText(context, 'RENT RECEIPT')} · $span',
                              style: Hz.display.copyWith(fontSize: 15),
                            ),
                            const SizedBox(height: 6),
                            Text(
                              formatInr(rent),
                              style: Hz.display.copyWith(
                                fontSize: 28,
                                height: 1.15,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 12),
                      const HzArt('db_bills', size: 76),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      const HzArt('paid_tenant'),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          address.isEmpty
                              ? 'Received ${formatInr(rent)} from $tenant.'
                              : 'Received ${formatInr(rent)} from $tenant for $address.',
                          style: const TextStyle(
                            fontSize: 13,
                            height: 1.6,
                            color: Hz.ink,
                          ),
                        ),
                      ),
                    ],
                  ),
                  if (owner.isNotEmpty) ...[
                    const SizedBox(height: 6),
                    Padding(
                      padding: const EdgeInsets.only(right: 86),
                      child: Row(
                        children: [
                          const HzArt('role_owner'),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Text(
                              'Signed: $owner',
                              style: const TextStyle(
                                fontSize: 13,
                                color: Hz.muted,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ],
              ),
              Positioned(
                right: 0,
                bottom: 0,
                child: Transform.rotate(
                  angle: -0.14,
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      border: Border.all(
                        color: const Color(0xD91E6B3A),
                        width: 2,
                      ),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Text(
                      homiziText(context, 'RECEIVED'),
                      style: Hz.display.copyWith(
                        fontSize: 11,
                        letterSpacing: 0.9,
                        color: const Color(0xD91E6B3A),
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// `.rcp`: white card, 20px corners, a dashed peach border.
class _DashedBorder extends CustomPainter {
  const _DashedBorder();

  @override
  void paint(Canvas canvas, Size size) {
    final rrect = RRect.fromRectAndRadius(
      Offset.zero & size,
      const Radius.circular(20),
    );
    canvas.drawRRect(rrect, Paint()..color = Colors.white);
    final paint = Paint()
      ..color = const Color(0xFFE8CFC2)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.5;
    final path = Path()..addRRect(rrect);
    for (final metric in path.computeMetrics()) {
      var distance = 0.0;
      while (distance < metric.length) {
        canvas.drawPath(metric.extractPath(distance, distance + 6), paint);
        distance += 10;
      }
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
