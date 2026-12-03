import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:homizi/core/format/inr.dart';
import 'package:homizi/core/l10n/translate.dart';
import 'package:homizi/core/routing/route_paths.dart';
import 'package:homizi/core/theme/homizi_colors.dart';
import 'package:homizi/core/widgets/homizi_back.dart';
import 'package:homizi/features/demo/demo_success.dart';
import 'package:homizi/features/tools/domain/deposit_math.dart';
import 'package:homizi/features/tools/domain/tool_records.dart';
import 'package:homizi/features/tools/tools_gateway.dart';
import 'package:homizi/features/tools/tools_providers.dart';
import 'package:homizi/ui/kit/kit.dart';

class DepositScreen extends ConsumerStatefulWidget {
  const DepositScreen({super.key});

  @override
  ConsumerState<DepositScreen> createState() => _DepositScreenState();
}

class _DepositScreenState extends ConsumerState<DepositScreen> {
  final _label = TextEditingController();
  final _paid = TextEditingController();
  final _due = TextEditingController();
  final _deductionLabel = TextEditingController();
  final _deductionAmount = TextEditingController();
  String? _openId;
  var _busy = false;
  String? _note;
  List<DepositTracker> _rows = const [];

  @override
  void initState() {
    super.initState();
    unawaited(_load());
  }

  @override
  void dispose() {
    _label.dispose();
    _paid.dispose();
    _due.dispose();
    _deductionLabel.dispose();
    _deductionAmount.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    try {
      final rows = await ref.read(toolsGatewayProvider).loadDeposits();
      if (!mounted) {
        return;
      }
      setState(() => _rows = rows);
    } on ToolsFailure catch (error) {
      if (!mounted) {
        return;
      }
      setState(() => _note = error.message);
    }
  }

  DepositTracker? get _open {
    for (final row in _rows) {
      if (row.id == _openId) {
        return row;
      }
    }
    return null;
  }

  Future<void> _save() async {
    if (demoModeOn(ref)) {
      openDemoSuccess(
        context,
        title: 'Deposit saved',
        detail: 'No real money moved. This stays in the demo.',
      );
      return;
    }
    final paid = wholeRupees(_paid.text);
    final dueText = _due.text.trim();
    final due = dueText.isEmpty ? null : parseDay(dueText);
    if (dueText.isNotEmpty && due == null) {
      setState(
        () => _note = 'Enter the refund date as YYYY-MM-DD, or leave it blank.',
      );
      return;
    }
    if (paid == null) {
      setState(() => _note = 'Enter the deposit in whole rupees.');
      return;
    }
    setState(() => _busy = true);
    try {
      final saved = await ref
          .read(toolsGatewayProvider)
          .saveDeposit(
            propertyLabel: _label.text,
            depositPaidInr: paid,
            refundDueOn: due,
          );
      if (!mounted) {
        return;
      }
      _label.clear();
      _paid.clear();
      _due.clear();
      setState(() {
        _rows = [saved, ..._rows];
        _openId = saved.id;
        _note = 'Deposit saved. HOMIZI did not move this money.';
      });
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

  Future<void> _deduct() async {
    if (demoModeOn(ref)) {
      openDemoSuccess(
        context,
        title: 'Deposit saved',
        detail: 'No real money moved. This stays in the demo.',
      );
      return;
    }
    final open = _open;
    final amount = wholeRupees(_deductionAmount.text);
    if (open == null || amount == null) {
      setState(() => _note = 'Enter a deduction in whole rupees.');
      return;
    }
    setState(() => _busy = true);
    try {
      final deduction = await ref
          .read(toolsGatewayProvider)
          .addDeduction(
            trackerId: open.id,
            label: _deductionLabel.text,
            amountInr: amount,
          );
      if (!mounted) {
        return;
      }
      _deductionLabel.clear();
      _deductionAmount.clear();
      setState(() {
        _rows = [
          for (final row in _rows)
            if (row.id == open.id)
              DepositTracker(
                id: row.id,
                propertyLabel: row.propertyLabel,
                depositPaidInr: row.depositPaidInr,
                refundDueOn: row.refundDueOn,
                deductions: [...row.deductions, deduction],
              )
            else
              row,
        ];
        _note = 'Deduction added.';
      });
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

  Future<void> _remind() async {
    if (demoModeOn(ref)) {
      openDemoSuccess(
        context,
        title: 'Request sent',
        detail: 'The reminder is saved for this demo.',
      );
      return;
    }
    final open = _open;
    if (open == null) {
      return;
    }
    setState(() => _busy = true);
    try {
      final saved = await ref.read(toolsGatewayProvider).remindDeposit(open.id);
      if (!mounted) {
        return;
      }
      setState(() {
        _note = saved
            ? 'Reminder added to notifications. No phone alert was sent.'
            : 'System notifications are off, so no reminder was added.';
      });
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

  @override
  Widget build(BuildContext context) {
    final open = _open;
    final fraction = open == null || open.depositPaidInr <= 0
        ? 0.0
        : (open.refundInr / open.depositPaidInr).clamp(0.0, 1.0);
    return HandoffScaffold(
      bar: HandoffBar(
        title: homiziText(context, 'Deposit tracker'),
        leading: const HomiziBackButton(),
      ),
      body: HandoffPage(
        children: [
          Text(
            homiziText(
              context,
              'Record a deposit you already paid. The reminder stays inside HOMIZI.',
            ),
            style: handoffLabel.copyWith(fontSize: 14, height: 1.5),
          ),
          if (open != null && open.depositPaidInr > 0)
            HandoffSection(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(open.propertyLabel, style: handoffLabel),
                  const SizedBox(height: 4),
                  Text(
                    formatInr(open.depositPaidInr),
                    style: handoffHeadline.copyWith(fontSize: 30),
                  ),
                  const SizedBox(height: 12),
                  _PaidBar(fraction: fraction),
                  const SizedBox(height: 6),
                  Text(
                    homiziText(
                      context,
                      'Paid ${formatInr(open.depositPaidInr)} · deductions ${formatInr(open.deductionsInr)}',
                    ),
                    style: handoffLabel.copyWith(fontSize: 12.5),
                  ),
                  if (deductionsExceedDeposit(
                    open.depositPaidInr,
                    open.deductionsInr,
                  ))
                    Text(
                      homiziText(
                        context,
                        'Deductions are higher than the deposit. The refund shown is zero.',
                      ),
                      style: handoffLabel,
                    ),
                ],
              ),
            ),
          Text(
            homiziText(context, 'Deductions agreed at move-out'),
            style: handoffSectionTitle,
          ),
          if (open == null || open.deductions.isEmpty)
            HandoffSection(
              padding: EdgeInsets.zero,
              child: HandoffRow(
                title: homiziText(context, 'None yet'),
                subtitle: homiziText(
                  context,
                  "You'll both see and approve any deduction here",
                ),
                leading: const IconTile(
                  icon: Icons.home_outlined,
                  meaning: IconTileMeaning.home,
                  label: 'Deductions',
                ),
                divider: false,
              ),
            )
          else
            HandoffSection(
              padding: EdgeInsets.zero,
              child: Column(
                children: [
                  for (var i = 0; i < open.deductions.length; i++)
                    HandoffRow(
                      title: open.deductions[i].label,
                      subtitle: formatInr(open.deductions[i].amountInr),
                      divider: i < open.deductions.length - 1,
                    ),
                ],
              ),
            ),
          HandoffBanner(
            tone: HandoffTone.caution,
            icon: Icons.photo_camera_outlined,
            text: homiziText(
              context,
              'Your move-in photos protect your deposit.',
            ),
          ),
          HandoffSecondaryCta(
            label: homiziText(context, 'Open move-in checklist'),
            onPressed: () => context.push(RoutePaths.moveInChecklist),
          ),
          HandoffSection(
            child: Column(
              children: [
                TextField(
                  key: const Key('deposit-label'),
                  controller: _label,
                  decoration: _box(context, 'Home'),
                ),
                const SizedBox(height: 12),
                TextField(
                  key: const Key('deposit-paid'),
                  controller: _paid,
                  keyboardType: TextInputType.number,
                  decoration: _box(context, 'Deposit paid'),
                ),
                const SizedBox(height: 12),
                TextField(
                  key: const Key('deposit-due'),
                  controller: _due,
                  decoration: _box(context, 'Refund due date'),
                ),
                const SizedBox(height: 12),
                HandoffCta(
                  buttonKey: const Key('deposit-save'),
                  label: homiziText(context, 'Save deposit'),
                  busy: _busy,
                  onPressed: () => unawaited(_save()),
                ),
              ],
            ),
          ),
          if (_note != null)
            Text(
              homiziText(context, _note!),
              key: const Key('deposit-note'),
              style: handoffBody,
            ),
          for (final row in _rows)
            HandoffSection(
              sectionKey: Key('deposit-${row.id}'),
              onTap: () => setState(() => _openId = row.id),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    row.propertyLabel,
                    style: handoffBody.copyWith(fontWeight: FontWeight.w700),
                  ),
                  Text(
                    homiziText(
                      context,
                      'Refund due ${formatInr(row.refundInr)}',
                    ),
                    key: Key('deposit-refund-${row.id}'),
                    style: handoffLabel,
                  ),
                ],
              ),
            ),
          if (open != null) ...[
            TextField(
              key: const Key('deduction-label'),
              controller: _deductionLabel,
              decoration: _box(context, 'Deduction'),
            ),
            TextField(
              key: const Key('deduction-amount'),
              controller: _deductionAmount,
              keyboardType: TextInputType.number,
              decoration: _box(context, 'Amount'),
            ),
            HandoffSecondaryCta(
              buttonKey: const Key('deduction-add'),
              label: homiziText(context, 'Add deduction'),
              onPressed: _busy ? null : () => unawaited(_deduct()),
            ),
            HandoffCta(
              buttonKey: const Key('deposit-remind'),
              label: homiziText(context, 'Remind me in the app'),
              busy: _busy,
              onPressed: () => unawaited(_remind()),
            ),
          ],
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
}

class _PaidBar extends StatelessWidget {
  const _PaidBar({required this.fraction});

  final double fraction;

  @override
  Widget build(BuildContext context) {
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: fraction),
      duration: const Duration(milliseconds: 1100),
      curve: const Cubic(0.2, 0.8, 0.2, 1),
      builder: (context, value, _) {
        return ClipRRect(
          borderRadius: BorderRadius.circular(10),
          child: SizedBox(
            height: 10,
            child: ColoredBox(
              color: const Color(0xFFF1EFEB),
              child: Align(
                alignment: Alignment.centerLeft,
                child: FractionallySizedBox(
                  widthFactor: value,
                  child: const ColoredBox(color: HomiziColors.success),
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}
