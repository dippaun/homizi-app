import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:homizi/core/l10n/translate.dart';
import 'package:homizi/core/theme/homizi_colors.dart';
import 'package:homizi/core/widgets/homizi_back.dart';
import 'package:homizi/features/premium/domain/premium_models.dart';
import 'package:homizi/features/premium/premium_providers.dart';
import 'package:homizi/ui/kit/kit.dart';

/// HOMIZI Premium paywall: benefits, the two plans, and one confirm button.
/// A finished purchase opens the shared confirmation page.
class PremiumScreen extends ConsumerStatefulWidget {
  const PremiumScreen({super.key});

  @override
  ConsumerState<PremiumScreen> createState() => _PremiumScreenState();
}

class _PremiumScreenState extends ConsumerState<PremiumScreen> {
  PremiumPeriod? _selected;
  List<PremiumPlan> _plans = premiumDefaultPlans;
  var _busy = false;
  String? _note;

  @override
  void initState() {
    super.initState();
    unawaited(_loadPlans());
  }

  Future<void> _loadPlans() async {
    try {
      final plans = await ref.read(premiumServiceProvider).loadPlans();
      if (mounted) {
        setState(() => _plans = plans);
      }
    } on PremiumFailure catch (error) {
      if (mounted) {
        setState(() => _note = error.message);
      }
    }
  }

  PremiumPlan? get _plan {
    final selected = _selected;
    if (selected == null) {
      return null;
    }
    for (final plan in _plans) {
      if (plan.period == selected) {
        return plan;
      }
    }
    return null;
  }

  Future<void> _buy() async {
    setState(() {
      _note = 'Payments are not available yet.';
    });
  }

  Future<void> _restore() async {
    setState(() {
      _busy = true;
      _note = null;
    });
    try {
      final status = await ref.read(premiumStatusProvider.notifier).restore();
      if (mounted) {
        setState(
          () => _note = status.isActive
              ? 'Your Premium plan is back.'
              : 'No earlier Premium plan was found.',
        );
      }
    } on PremiumFailure catch (error) {
      if (mounted) {
        setState(() => _note = error.message);
      }
    } finally {
      if (mounted) {
        setState(() => _busy = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final status = ref.watch(premiumStatusProvider).value;
    final active = status?.isActive ?? false;
    final mode = ref.watch(premiumServiceProvider).mode;
    final theme = Theme.of(context);
    return HandoffScaffold(
      scaffoldKey: const Key('premium-screen'),
      bar: const HandoffBar(
        title: '',
        leading: HomiziBackButton(),
        showDivider: false,
        backgroundColor: HomiziColors.clear,
      ),
      bottom: active
          ? null
          : HandoffBottomBar(
              child: Column(
                children: [
                  HandoffCta(
                    buttonKey: const Key('premium-subscribe'),
                    label: _plan == null
                        ? homiziText(context, 'Choose a plan')
                        : '${homiziText(context, 'Get Premium')} · '
                              '${_plan!.priceLabel}/${homiziText(context, _plan!.periodWord)}',
                    onPressed: _plan == null ? null : () => unawaited(_buy()),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    homiziText(context, 'Cancel anytime from Payments.'),
                    textAlign: TextAlign.center,
                    style: handoffLabel.copyWith(fontSize: 12),
                  ),
                ],
              ),
            ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
        children: [
          const _Hero(),
          const SizedBox(height: 12),
          const _AccountPremiumLine(),
          const SizedBox(height: 12),
          HandoffSection(
            padding: EdgeInsets.zero,
            child: Column(
              children: [
                for (var i = 0; i < premiumBenefits.length; i++)
                  _BenefitRow(
                    benefit: premiumBenefits[i],
                    divider: i < premiumBenefits.length - 1,
                  ),
              ],
            ),
          ),
          const SizedBox(height: 8),
          if (mode.chargesNothing)
            Container(
              key: const Key('premium-sandbox-note'),
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: HomiziColors.accentWash,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Row(
                children: [
                  const Icon(
                    Icons.science_outlined,
                    size: 20,
                    color: HomiziColors.ink,
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      homiziText(
                        context,
                        'Test mode. No real money is charged.',
                      ),
                      style: theme.textTheme.bodyMedium?.copyWith(
                        color: HomiziColors.ink,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          if (mode.chargesNothing) const SizedBox(height: 12),
          const SizedBox(height: 8),
          if (active)
            _ActiveCard(status: status!)
          else ...[
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                for (final plan in _plans) ...[
                  if (plan != _plans.first) const SizedBox(width: 10),
                  Expanded(
                    child: _PlanCard(
                      plan: plan,
                      saving: PremiumPlan.annualSavingInr(
                        monthly: premiumDefaultPlans.first.priceInr,
                        annual: premiumDefaultPlans.last.priceInr,
                      ),
                      selected: _selected != null && plan.period == _selected,
                      onTap: () => setState(() => _selected = plan.period),
                    ),
                  ),
                ],
              ],
            ),
            TextButton(
              key: const Key('premium-restore'),
              onPressed: _busy ? null : () => unawaited(_restore()),
              child: Text(homiziText(context, 'Restore purchase')),
            ),
          ],
          if (_note != null)
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Text(
                homiziText(context, _note!),
                key: const Key('premium-note'),
                textAlign: TextAlign.center,
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: HomiziColors.inkSoft,
                ),
              ),
            ),
          const SizedBox(height: 12),
          Text(
            homiziText(
              context,
              'Cancel any time. Rent and deposits are paid separately and are not part of Premium.',
            ),
            textAlign: TextAlign.center,
            style: theme.textTheme.bodySmall?.copyWith(
              color: HomiziColors.muted,
            ),
          ),
        ],
      ),
    );
  }
}

class _Hero extends StatelessWidget {
  const _Hero();

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 180,
      width: double.infinity,
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(24),
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFFE04A1A), Color(0xFFD63E12), Color(0xFFA82F0C)],
          stops: [0, 0.45, 1],
        ),
      ),
      child: Stack(
        children: [
          Positioned(
            right: -6,
            bottom: -4,
            child: Image.asset(
              'assets/images/choice/paid_tenant.webp',
              width: 150,
              height: 150,
              fit: BoxFit.contain,
              excludeFromSemantics: true,
              errorBuilder: (_, _, _) => const SizedBox.shrink(),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(18, 18, 150, 18),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.end,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  homiziText(context, 'HOMIZI Premium'),
                  style: handoffHeadline.copyWith(
                    color: HomiziColors.white,
                    fontSize: 26,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  homiziText(context, 'Find your place faster'),
                  style: handoffLabel.copyWith(
                    color: HomiziColors.white,
                    fontStyle: FontStyle.italic,
                    fontSize: 15,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _BenefitRow extends StatelessWidget {
  const _BenefitRow({required this.benefit, this.divider = true});

  final PremiumBenefit benefit;
  final bool divider;

  @override
  Widget build(BuildContext context) {
    return Container(
      key: Key('premium-benefit-${benefit.key}'),
      decoration: BoxDecoration(
        border: divider
            ? const Border(bottom: BorderSide(color: Color(0xFFF1EFEB)))
            : null,
      ),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Icon(Icons.check_circle, color: HomiziColors.success, size: 22),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  homiziText(context, benefit.title),
                  style: Theme.of(context).textTheme.titleSmall?.copyWith(
                    fontWeight: FontWeight.w800,
                    color: HomiziColors.ink,
                  ),
                ),
                Text(
                  homiziText(context, benefit.detail),
                  style: Theme.of(
                    context,
                  ).textTheme.bodyMedium?.copyWith(color: HomiziColors.muted),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _PlanCard extends StatelessWidget {
  const _PlanCard({
    required this.plan,
    required this.saving,
    required this.selected,
    required this.onTap,
  });

  final PremiumPlan plan;
  final int saving;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Semantics(
      selected: selected,
      button: true,
      child: InkWell(
        key: Key('premium-plan-${plan.period.name}'),
        borderRadius: BorderRadius.circular(16),
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 160),
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: selected ? HomiziColors.accentWash : HomiziColors.white,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: selected ? HomiziColors.accent : HomiziColors.line,
              width: selected ? 2 : 1,
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                homiziText(context, plan.title),
                style: theme.textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.w800,
                  color: HomiziColors.ink,
                ),
              ),
              Text(
                '${plan.priceLabel}/${homiziText(context, plan.periodWord)}',
                style: handoffHeadline.copyWith(fontSize: 22),
              ),
              if (plan.isAnnual)
                Padding(
                  padding: const EdgeInsets.only(top: 6),
                  child: Text(
                    '${homiziText(context, 'Best value')} · '
                    '${homiziText(context, 'Save')} ₹$saving',
                    style: theme.textTheme.labelSmall?.copyWith(
                      color: HomiziColors.ink,
                      fontWeight: FontWeight.w800,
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

class _ActiveCard extends StatelessWidget {
  const _ActiveCard({required this.status});

  final PremiumStatus status;

  @override
  Widget build(BuildContext context) {
    final period = status.period == PremiumPeriod.annual ? 'yearly' : 'monthly';
    return Container(
      key: const Key('premium-active'),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: HomiziColors.successWash,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Row(
        children: [
          const Icon(Icons.verified, color: HomiziColors.success),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              '${homiziText(context, 'You have HOMIZI Premium')} '
              '(${homiziText(context, period)})',
              style: Theme.of(context).textTheme.titleSmall?.copyWith(
                fontWeight: FontWeight.w800,
                color: HomiziColors.ink,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _AccountPremiumLine extends ConsumerWidget {
  const _AccountPremiumLine();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final row = ref.watch(accountPremiumProvider).asData?.value;
    final plan = row?.plan ?? '';
    final active = row != null && row.status == 'active' && plan.isNotEmpty;
    return Text(
      homiziText(
        context,
        active
            ? 'Premium $plan is on this account.'
            : 'No premium plan on this account.',
      ),
      key: const Key('premium-account-status'),
    );
  }
}
