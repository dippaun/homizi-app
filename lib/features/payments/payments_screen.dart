import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:homizi/core/config/app_config_provider.dart';
import 'package:homizi/core/format/inr.dart';
import 'package:homizi/core/l10n/translate.dart';
import 'package:homizi/core/routing/route_paths.dart';
import 'package:homizi/core/widgets/homizi_back.dart';
import 'package:homizi/features/account/account_providers.dart';
import 'package:homizi/features/demo/demo_success.dart';
import 'package:homizi/features/discovery/discovery_controller.dart';
import 'package:homizi/features/discovery/domain/contact_gate.dart';
import 'package:homizi/features/discovery/domain/discovery_state.dart';
import 'package:homizi/features/payments/domain/payment_rules.dart';
import 'package:homizi/features/payments/payment_gateway.dart';
import 'package:homizi/features/payments/payment_providers.dart';
import 'package:homizi/features/payments/razorpay_checkout.dart';
import 'package:homizi/features/premium/premium_providers.dart';
import 'package:homizi/ui/design/hz.dart';
import 'package:homizi/ui/design/hz_social.dart';

class PaymentsScreen extends ConsumerStatefulWidget {
  const PaymentsScreen({super.key});

  @override
  ConsumerState<PaymentsScreen> createState() => _PaymentsScreenState();
}

class _PaymentsScreenState extends ConsumerState<PaymentsScreen> {
  final _amount = TextEditingController();
  static const _kind = PaymentKind.rent;
  String? _matchId;
  var _busy = false;
  String? _note;
  List<PaymentRecord> _rows = const [];

  @override
  void initState() {
    super.initState();
    unawaited(_load());
  }

  @override
  void dispose() {
    _amount.dispose();
    super.dispose();
  }

  List<MatchSummary> _matches() {
    final live = ref.read(discoveryProvider).matches;
    if (live.isNotEmpty) {
      return live;
    }
    final config = ref.read(appConfigProvider);
    if (config.connectsToSupabase && !ref.read(forceDemoModeProvider)) {
      return const [];
    }
    return const [
      MatchSummary(
        matchId: 'demo-match-lst_koramangala',
        otherUserId: 'demo-host-rohan',
        otherDisplayName: 'Rohan M.',
        listingTitle: 'Sunlit 2BHK in Koramangala',
        contact: ContactGate.hidden('demo'),
      ),
    ];
  }

  Future<void> _load() async {
    final rows = await ref.read(paymentGatewayProvider).listMine();
    if (!mounted) {
      return;
    }
    setState(() => _rows = rows);
  }

  Future<void> _start() async {
    if (demoModeOn(ref)) {
      openDemoSuccess(
        context,
        title: 'Payment recorded',
        detail: 'No real money moved. This stays in the demo.',
      );
      return;
    }
    final amount = int.tryParse(_amount.text.trim());
    final problem = validatePaymentAmount(amount);
    final matches = _matches();
    final matchId = _matchId ?? (matches.isEmpty ? '' : matches.first.matchId);
    if (problem != null || matchId.isEmpty || amount == null) {
      setState(() => _note = problem ?? 'Choose a match before paying.');
      return;
    }
    final named = matches.where((match) => match.matchId == matchId);
    final name = named.isEmpty ? null : named.first.otherDisplayName;
    setState(() {
      _busy = true;
      _note = null;
    });
    try {
      final session = await ref
          .read(paymentGatewayProvider)
          .start(
            matchId: matchId,
            kind: _kind,
            amountInr: amount,
            counterpartyName: name ?? 'Match',
            periodLabel: '',
          );
      if (!mounted) {
        return;
      }
      if (session.usesRazorpay) {
        final checkout = await openRazorpayCheckout(
          RazorpayCheckoutRequest(
            keyId: session.razorpayKeyId!,
            orderId: session.razorpayOrderId!,
            amountPaise: session.amountPaise ?? amountPaise(amount),
            description: '${_kind.label} to ${name ?? 'your match'}',
          ),
        );
        if (!mounted) {
          return;
        }
        setState(() => _note = checkout.message);
      } else {
        setState(
          () => _note = 'Test mode is ready. Simulate the result below.',
        );
      }
      await _load();
    } on PaymentFailure catch (error) {
      if (mounted) {
        setState(() => _note = error.message);
      }
    } finally {
      if (mounted) {
        setState(() => _busy = false);
      }
    }
  }

  Future<void> _finish(PaymentRecord row, bool success) async {
    setState(() => _busy = true);
    try {
      final next = await ref
          .read(paymentGatewayProvider)
          .completeDemo(paymentId: row.id, success: success);
      if (!mounted) {
        return;
      }
      if (success && demoModeOn(ref)) {
        setState(() => _busy = false);
        openDemoSuccess(
          context,
          title: 'Payment recorded',
          detail: 'No real money moved. This stays in the demo.',
        );
        return;
      }
      setState(() {
        _note = next.isPaid
            ? 'Marked paid in test mode. No real money moved.'
            : 'Marked failed in test mode. No real money moved.';
      });
      await _load();
    } on PaymentFailure catch (error) {
      if (mounted) {
        setState(() => _note = error.message);
      }
    } finally {
      if (mounted) {
        setState(() => _busy = false);
      }
    }
  }

  Future<void> _pickMatch(List<MatchSummary> matches, String selected) async {
    final picked = await showModalBottomSheet<String>(
      context: context,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (context) => SafeArea(
        child: ListView(
          shrinkWrap: true,
          padding: const EdgeInsets.symmetric(vertical: 12),
          children: [
            for (final match in matches)
              ListTile(
                title: Text(match.otherDisplayName),
                subtitle: Text(
                  homiziText(context, match.listingTitle ?? 'Home'),
                ),
                trailing: match.matchId == selected
                    ? const Icon(Icons.check_rounded, color: Hz.accent)
                    : null,
                onTap: () => Navigator.pop(context, match.matchId),
              ),
          ],
        ),
      ),
    );
    if (picked != null && mounted) {
      setState(() => _matchId = picked);
    }
  }

  @override
  Widget build(BuildContext context) {
    final matches = _matches();
    final premium = ref.watch(accountPremiumProvider).asData?.value;
    final planName = premium?.plan ?? '';
    final premiumOn =
        premium != null && premium.status == 'active' && planName.isNotEmpty;
    final config = ref.watch(appConfigProvider);
    final testMode = !config.connectsToSupabase || config.razorpayTestCheckout;
    Widget page(List<Widget> children) => Scaffold(
      backgroundColor: Colors.white,
      body: SafeArea(
        bottom: false,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            HzTitleBar(
              // The empty canvas has a plain title and no demo pill.
              plain: matches.isEmpty ? 'Payments' : '',
              italic: matches.isEmpty ? '' : 'Payments',
              onBack: () => HomiziBackButton.leave(context),
              trailing: testMode && matches.isNotEmpty
                  ? Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 5,
                      ),
                      decoration: BoxDecoration(
                        color: const Color(0xFFEFECE8),
                        borderRadius: BorderRadius.circular(99),
                      ),
                      child: Text(
                        homiziText(context, 'Demo only'),
                        style: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          color: Hz.muted,
                        ),
                      ),
                    )
                  : null,
            ),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(20, 10, 20, 110),
                children: children,
              ),
            ),
          ],
        ),
      ),
    );
    if (matches.isEmpty) {
      return page([
        HzEmptyPage(
          art: 'paid_tenant',
          badge: 'Receipts show here',
          title: 'No payments',
          italic: 'yet',
          body:
              'Token amounts and rent you pay through HOMIZI show up here '
              'with a receipt for each.',
          steps: const [
            ('glass_2bhk', 'Find a home', 'Matched to you'),
            ('visit_yes', 'Visit it', 'See in person'),
            ('paid_both', 'Pay token', 'Hold the home'),
          ],
          cta: 'Find a home',
          ctaKey: const Key('payments-empty-find'),
          onCta: () => context.go(RoutePaths.explore),
          footnote: testMode
              ? 'Payments in HOMIZI are demo only for now'
              : null,
        ),
      ]);
    }
    final selected = _matchId ?? matches.first.matchId;
    final chosen = matches.firstWhere(
      (match) => match.matchId == selected,
      orElse: () => matches.first,
    );
    final initials = chosen.otherDisplayName
        .trim()
        .split(RegExp(r'\s+'))
        .where((part) => part.isNotEmpty)
        .take(2)
        .map((part) => part.characters.first.toUpperCase())
        .join();
    return page([
      DecoratedBox(
        decoration: Hz.card(),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(14, 14, 14, 14),
          child: Row(
            children: [
              const HzArt('fee_none', size: 48),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      homiziText(
                        context,
                        premiumOn ? 'Premium plan' : 'Free plan',
                      ),
                      style: const TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w800,
                        color: Hz.ink,
                      ),
                    ),
                    Text(
                      homiziText(
                        context,
                        premiumOn ? planName : 'Upgrade to see who liked you',
                      ),
                      style: const TextStyle(fontSize: 12.5, color: Hz.muted),
                    ),
                  ],
                ),
              ),
              if (!premiumOn)
                HzPillButton(
                  key: const Key('payments-upgrade'),
                  label: 'Upgrade',
                  onPressed: () => context.push(RoutePaths.premium),
                ),
            ],
          ),
        ),
      ),
      const SizedBox(height: 18),
      Text(
        homiziText(context, 'Rent'),
        style: Hz.display.copyWith(fontSize: 18),
      ),
      const SizedBox(height: 10),
      Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(20),
          gradient: const LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [Color(0xFFFFF6F1), Colors.white],
          ),
          border: Border.all(color: const Color(0xFFF6E2D7)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            GestureDetector(
              key: const Key('payment-match'),
              behavior: HitTestBehavior.opaque,
              onTap: matches.length < 2
                  ? null
                  : () => unawaited(_pickMatch(matches, selected)),
              child: Row(
                children: [
                  CircleAvatar(
                    radius: 20,
                    backgroundColor: const Color(0xFFE8EEF9),
                    child: Text(
                      initials.isEmpty ? '?' : initials,
                      style: const TextStyle(
                        fontWeight: FontWeight.w800,
                        color: Color(0xFF2B4C8C),
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          homiziText(
                            context,
                            '${_kind.label} to ${chosen.otherDisplayName}',
                          ),
                          style: const TextStyle(
                            fontSize: 14.5,
                            fontWeight: FontWeight.w800,
                            color: Hz.ink,
                          ),
                        ),
                        Text(
                          homiziText(context, chosen.listingTitle ?? 'Home'),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 12.5,
                            color: Hz.muted,
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (matches.length > 1)
                    const Icon(
                      Icons.unfold_more_rounded,
                      size: 18,
                      color: Hz.muted,
                    ),
                  const HzArt('bhk_2', size: 84),
                ],
              ),
            ),
            const SizedBox(height: 8),
            TextField(
              key: const Key('payment-amount'),
              controller: _amount,
              keyboardType: TextInputType.number,
              onChanged: (_) => setState(() {}),
              style: Hz.display.copyWith(fontSize: 30, height: 1.15),
              decoration: InputDecoration(
                isDense: true,
                filled: false,
                border: InputBorder.none,
                enabledBorder: InputBorder.none,
                focusedBorder: InputBorder.none,
                contentPadding: EdgeInsets.zero,
                prefixText: '₹',
                prefixStyle: Hz.display.copyWith(fontSize: 30, height: 1.15),
                hintText: '₹ ${homiziText(context, 'amount')}',
                hintStyle: Hz.display.copyWith(
                  fontSize: 30,
                  height: 1.15,
                  color: const Color(0xFFC9C2BB),
                ),
              ),
            ),
          ],
        ),
      ),
      const SizedBox(height: 14),
      HzCta(
        buttonKey: const Key('payment-start'),
        label: _busy ? 'Opening Razorpay…' : 'Pay rent',
        onPressed: _busy ? () {} : () => unawaited(_start()),
      ),
      if (_note != null) ...[
        const SizedBox(height: 10),
        Text(
          homiziText(context, _note!),
          key: const Key('payment-note'),
          style: const TextStyle(fontSize: 13, color: Hz.ink),
        ),
      ],
      if (_rows.isNotEmpty) ...[
        const SizedBox(height: 22),
        Text(
          homiziText(context, 'History'),
          style: Hz.display.copyWith(fontSize: 18),
        ),
        const SizedBox(height: 10),
        DecoratedBox(
          decoration: Hz.card(),
          child: Column(
            children: [
              for (var i = 0; i < _rows.length; i++) ...[
                if (i > 0)
                  const Divider(
                    height: 1,
                    indent: 72,
                    color: Color(0xFFF0EBE6),
                  ),
                _PaymentTile(row: _rows[i], onFinish: _finish),
              ],
            ],
          ),
        ),
      ],
    ]);
  }
}

class _PaymentTile extends StatelessWidget {
  const _PaymentTile({required this.row, required this.onFinish});

  final PaymentRecord row;
  final Future<void> Function(PaymentRecord row, bool success) onFinish;

  @override
  Widget build(BuildContext context) {
    final open = row.isOpen && row.isDemo;
    final status = _statusLabel(row.status);
    final paid = status == 'Paid';
    return Padding(
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              HzArt(row.kind == PaymentKind.rent ? 'paid_tenant' : 'paid_both'),
              const SizedBox(width: 14),
              Expanded(
                child: Text(
                  homiziText(context, row.kind.label),
                  style: const TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                    color: Hz.ink,
                  ),
                ),
              ),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text(
                    formatInr(row.amountInr),
                    style: const TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w800,
                      color: Hz.ink,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 2,
                    ),
                    decoration: BoxDecoration(
                      color: paid
                          ? const Color(0xFFE6F4EC)
                          : const Color(0xFFF3EFEA),
                      borderRadius: BorderRadius.circular(99),
                    ),
                    child: Text(
                      homiziText(context, status),
                      style: TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w700,
                        color: paid ? const Color(0xFF16794A) : Hz.muted,
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
          if (open)
            Wrap(
              children: [
                TextButton(
                  key: const Key('payment-success'),
                  onPressed: () => unawaited(onFinish(row, true)),
                  child: Text(homiziText(context, 'Simulate success')),
                ),
                TextButton(
                  key: const Key('payment-failure'),
                  onPressed: () => unawaited(onFinish(row, false)),
                  child: Text(homiziText(context, 'Simulate failure')),
                ),
              ],
            ),
        ],
      ),
    );
  }
}

String _statusLabel(String status) {
  return switch (status) {
    'succeeded' || 'paid' => 'Paid',
    'failed' => 'Failed',
    'refunded' => 'Refunded',
    _ => 'Pending',
  };
}
