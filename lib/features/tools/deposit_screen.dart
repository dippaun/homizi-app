import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:homizi/core/format/inr.dart';
import 'package:homizi/core/l10n/translate.dart';
import 'package:homizi/core/routing/route_paths.dart';
import 'package:homizi/core/widgets/homizi_back.dart';
import 'package:homizi/features/demo/demo_success.dart';
import 'package:homizi/features/tools/domain/deposit_math.dart';
import 'package:homizi/features/tools/domain/tool_records.dart';
import 'package:homizi/features/tools/tools_gateway.dart';
import 'package:homizi/features/tools/tools_providers.dart';
import 'package:homizi/ui/design/hz.dart';
import 'package:homizi/ui/design/hz_batch8.dart';
import 'package:homizi/ui/design/hz_roommate.dart';
import 'package:homizi/ui/design/hz_social.dart';
import 'package:homizi/ui/design/hz_wizard.dart';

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
  var _adding = false;
  var _showForm = false;
  var _addingDeduction = false;
  final _reminded = <String>{};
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
        _adding = false;
        _showForm = false;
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
    final open = _open ?? (_rows.isEmpty ? null : _rows.first);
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
        _addingDeduction = false;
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
    final open = _open ?? (_rows.isEmpty ? null : _rows.first);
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
        if (saved) {
          _reminded.add(open.id);
        }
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
    final open = _open ?? (_rows.isEmpty ? null : _rows.first);
    final adding = _adding || (_rows.isEmpty && _showForm);
    final showEmpty = _rows.isEmpty && !adding;
    return HzPage(
      plain: 'Deposit',
      italic: 'tracker',
      subtitle: open == null || adding ? '' : open.propertyLabel,
      onBack: () => HomiziBackButton.leave(context),
      bottom: open == null || adding
          ? null
          : HzOutlineButton(
              buttonKey: const Key('deduction-open'),
              label: _addingDeduction ? 'Close' : '+  Add a deduction',
              onPressed: () =>
                  setState(() => _addingDeduction = !_addingDeduction),
            ),
      body: ListView(
        padding: EdgeInsets.fromLTRB(
          20,
          10,
          20,
          open == null || adding ? 110 : 24,
        ),
        children: [
          if (showEmpty)
            HzEmptyPage(
              art: 'paid_both',
              badge: 'Keep your deposit safe',
              title: 'No deposit',
              italic: 'tracked yet',
              body:
                  "Add the deposit you paid and we'll keep the amount, the date and move-in photos together for move-out day.",
              steps: const [
                ('paid_both', 'Add amount', 'What you paid'),
                ('step_photo', 'Move-in photos', 'Every room'),
                ('step_rules', 'Get it back', 'With proof'),
              ],
              cta: 'Add my deposit',
              ctaKey: const Key('deposit-start'),
              onCta: () => setState(() => _showForm = true),
              footnote: 'Only you can see this',
            )
          else if (adding)
            ..._form(context)
          else if (open != null)
            ..._tracker(context, open),
          if (_note != null) ...[
            const SizedBox(height: 14),
            Text(
              homiziText(context, _note!),
              key: const Key('deposit-note'),
              style: const TextStyle(
                fontSize: 13,
                height: 1.45,
                color: Hz.muted,
              ),
            ),
          ],
        ],
      ),
    );
  }

  List<Widget> _form(BuildContext context) {
    return [
      const SizedBox(height: 8),
      HzField(
        fieldKey: const Key('deposit-label'),
        label: 'Home',
        hint: '2 BHK, Kharadi',
        controller: _label,
      ),
      const SizedBox(height: 14),
      HzField(
        fieldKey: const Key('deposit-paid'),
        label: 'Deposit paid',
        hint: '₹',
        controller: _paid,
        keyboardType: TextInputType.number,
      ),
      const SizedBox(height: 14),
      HzField(
        fieldKey: const Key('deposit-due'),
        label: 'Refund due date',
        hint: 'YYYY-MM-DD',
        controller: _due,
      ),
      const SizedBox(height: 14),
      const HzNote(
        'Record a deposit you already paid. The reminder stays inside HOMIZI.',
        art: 'paid_both',
      ),
      const SizedBox(height: 20),
      HzCta(
        buttonKey: const Key('deposit-save'),
        label: _busy ? 'Saving…' : 'Save deposit',
        onPressed: () {
          if (!_busy) {
            unawaited(_save());
          }
        },
      ),
      if (_rows.isNotEmpty) ...[
        const SizedBox(height: 10),
        HzOutlineButton(
          label: 'Cancel',
          onPressed: () => setState(() => _adding = false),
        ),
      ],
    ];
  }

  List<Widget> _tracker(BuildContext context, DepositTracker open) {
    final paid = open.depositPaidInr;
    final back = paid <= 0 ? 0.0 : (open.refundInr / paid).clamp(0.0, 1.0);
    final backPct = (back * 100).round();
    final due = open.refundDueOn;
    // Saved on the server (reminder_set_at) or just set in this visit.
    final reminded =
        open.reminderSetAt != null || _reminded.contains(open.id);
    return [
      const SizedBox(height: 6),
      HzMoneyHero(
        eyebrow: 'Coming back to you',
        amount: formatInr(open.refundInr),
        amountKey: Key('deposit-hero-${open.id}'),
        line:
            'Paid ${formatInr(paid)} · deductions ${formatInr(open.deductionsInr)}',
        art: 'fee_one_month',
      ),
      if (paid > 0) ...[
        const SizedBox(height: 14),
        HzBar(fraction: back.toDouble()),
        const SizedBox(height: 6),
        Row(
          children: [
            Expanded(
              child: Text(
                homiziText(context, '$backPct% comes back'),
                style: const TextStyle(fontSize: 12, color: Hz.muted),
              ),
            ),
            Text(
              homiziText(context, '${100 - backPct}% deducted'),
              style: const TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w700,
                color: Color(0xFFB3330F),
              ),
            ),
          ],
        ),
      ],
      if (deductionsExceedDeposit(paid, open.deductionsInr)) ...[
        const SizedBox(height: 10),
        Text(
          homiziText(
            context,
            'Deductions are higher than the deposit. The refund shown is zero.',
          ),
          style: const TextStyle(fontSize: 12.5, color: Hz.danger),
        ),
      ],
      const SizedBox(height: 22),
      Row(
        children: [
          Expanded(
            child: Text(
              homiziText(context, 'Deductions'),
              style: Hz.display.copyWith(fontSize: 18),
            ),
          ),
          if (open.deductions.isNotEmpty)
            HzWarnPill(
              open.deductions.length == 1
                  ? '1 item'
                  : '${open.deductions.length} items',
            ),
        ],
      ),
      const SizedBox(height: 10),
      HzRowCard(
        children: [
          if (open.deductions.isEmpty)
            const HzListRow(
              art: 'home_master_room',
              title: 'None yet',
              subtitle: "You'll both see and approve any deduction here",
            )
          else
            for (final item in open.deductions)
              HzListRow(
                art: 'home_master_room',
                title: item.label,
                trailing: Text(
                  formatInr(item.amountInr),
                  style: Hz.display.copyWith(fontSize: 15),
                ),
              ),
        ],
      ),
      if (_addingDeduction) ...[
        const SizedBox(height: 14),
        Container(
          padding: const EdgeInsets.all(16),
          decoration: Hz.card(),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              HzField(
                fieldKey: const Key('deduction-label'),
                label: 'Deduction',
                hint: 'Painting',
                controller: _deductionLabel,
              ),
              const SizedBox(height: 12),
              HzField(
                fieldKey: const Key('deduction-amount'),
                label: 'Amount',
                hint: '₹',
                controller: _deductionAmount,
                keyboardType: TextInputType.number,
              ),
              const SizedBox(height: 14),
              HzCta(
                buttonKey: const Key('deduction-add'),
                label: 'Add deduction',
                onPressed: () {
                  if (!_busy) {
                    unawaited(_deduct());
                  }
                },
              ),
            ],
          ),
        ),
      ],
      const SizedBox(height: 14),
      HzRowCard(
        children: [
          HzListRow(
            rowKey: const Key('deposit-remind-row'),
            art: 'paid_tenant',
            title: due == null
                ? 'Remind me in the app'
                : 'Remind me on ${hzDay(due)}',
            subtitle: due == null ? 'No refund date added' : 'Refund due date',
            trailing: HzSwitch(
              key: const Key('deposit-remind'),
              value: reminded,
              onChanged: reminded || _busy ? null : (_) => unawaited(_remind()),
            ),
          ),
          HzListRow(
            rowKey: const Key('deposit-checklist'),
            art: 'step_photo',
            title: 'Move-in photos',
            subtitle: 'Your move-in photos protect your deposit.',
            trailing: const Icon(
              Icons.chevron_right_rounded,
              color: Color(0xFF9AA1AD),
            ),
            onTap: () => context.push(RoutePaths.moveInChecklist),
          ),
        ],
      ),
      const SizedBox(height: 22),
      Row(
        children: [
          Expanded(
            child: Text(
              homiziText(context, 'Your deposits'),
              style: Hz.display.copyWith(fontSize: 18),
            ),
          ),
          GestureDetector(
            key: const Key('deposit-add-another'),
            onTap: () => setState(() {
              _adding = true;
              _addingDeduction = false;
            }),
            child: Text(
              homiziText(context, '+ Add another'),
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
      HzRowCard(
        children: [
          for (final row in _rows)
            HzListRow(
              rowKey: Key('deposit-${row.id}'),
              art: 'fee_one_month',
              title: row.propertyLabel,
              subtitle: 'Refund due ${formatInr(row.refundInr)}',
              trailing: row.id == open.id
                  ? const Icon(Icons.check_circle_rounded, color: Hz.accent)
                  : null,
              onTap: () => setState(() => _openId = row.id),
            ),
        ],
      ),
    ];
  }
}
