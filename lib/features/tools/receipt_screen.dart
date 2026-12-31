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
  late int _month = DateTime.now().month;
  late int _year = DateTime.now().year;
  var _mode = 'upi';
  var _busy = false;
  String? _note;

  @override
  void dispose() {
    _tenant.dispose();
    _owner.dispose();
    _address.dispose();
    _rent.dispose();
    _pan.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (demoModeOn(ref)) {
      openDemoSuccess(
        context,
        title: 'Receipt saved',
        detail: 'The receipt stays on this device for the demo.',
      );
      return;
    }
    final receipt = _fromForm();
    if (receipt == null) {
      return;
    }
    setState(() => _busy = true);
    try {
      final saved = await ref.read(toolsGatewayProvider).saveReceipt(receipt);
      if (!mounted) {
        return;
      }
      setState(() => _note = 'Receipt saved to your account.');
      final bytes = await buildReceiptPdf(saved);
      try {
        await deliverPdf(bytes: bytes, filename: 'homizi-rent-receipt.pdf');
      } catch (_) {
        if (mounted) {
          setState(() {
            _note = 'Receipt saved. The PDF share sheet did not open.';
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
    final start = DateTime(_year, _month);
    final end = start;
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
    final months = [
      for (var year = 2025; year <= 2028; year++)
        for (var month = 1; month <= 12; month++)
          (
            year * 12 + month - 1,
            '${monthLabels[month - 1].substring(0, 3)} $year',
          ),
    ];
    return HzPage(
      plain: 'Rent',
      italic: 'receipt',
      subtitle: 'For HRA',
      onBack: () => HomiziBackButton.leave(context),
      bottom: HzCta(
        buttonKey: const Key('receipt-save'),
        label: _busy ? 'Preparing…' : 'Download PDF',
        onPressed: () {
          if (!_busy) {
            unawaited(_save());
          }
        },
      ),
      body: ListView(
        // Build the whole form so every field exists before it is scrolled
        // to.
        scrollCacheExtent: const ScrollCacheExtent.pixels(4000),
        padding: const EdgeInsets.fromLTRB(20, 18, 20, 40),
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
                child: HzDropdown<int>(
                  fieldKey: const Key('receipt-month'),
                  label: 'Month',
                  value: _year * 12 + _month - 1,
                  items: months,
                  onChanged: (value) => setState(() {
                    _year = value ~/ 12;
                    _month = value % 12 + 1;
                  }),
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
          // Kept from the old form: the saved receipt and its PDF need the
          // address and how the rent was paid.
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
          HzDropdown<String>(
            fieldKey: const Key('receipt-mode'),
            label: 'Paid by',
            value: _mode,
            items: [
              for (final mode in paymentModes) (mode, paymentModeLabel(mode)),
            ],
            onChanged: (value) => setState(() => _mode = value),
          ),
          ListenableBuilder(
            listenable: Listenable.merge([_tenant, _owner, _address, _rent]),
            builder: (context, _) => _preview(context),
          ),
          if (_note != null) ...[
            const SizedBox(height: 12),
            Text(
              homiziText(context, _note!),
              key: const Key('receipt-note'),
              style: const TextStyle(fontSize: 13, height: 1.45, color: Hz.ink),
            ),
          ],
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
    final span = '${monthLabels[_month - 1].substring(0, 3)} $_year';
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
