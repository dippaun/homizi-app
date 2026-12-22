import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:homizi/core/l10n/translate.dart';
import 'package:homizi/core/widgets/homizi_back.dart';
import 'package:homizi/features/premium/domain/premium_models.dart';
import 'package:homizi/features/premium/premium_providers.dart';
import 'package:homizi/ui/design/hz.dart';
import 'package:homizi/ui/design/hz_signup.dart';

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
    final bottom = MediaQuery.paddingOf(context).bottom;
    return Scaffold(
      key: const Key('premium-screen'),
      backgroundColor: Colors.white,
      body: DecoratedBox(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment(0, -0.4),
            colors: [Color(0xFFFFF1EA), Colors.white],
          ),
        ),
        child: SafeArea(
          bottom: false,
          child: Column(
            children: [
              Expanded(
                child: ListView(
                  padding: const EdgeInsets.fromLTRB(20, 10, 20, 24),
                  children: [
                    const _Hero(),
                    const SizedBox(height: 14),
                    for (final benefit in premiumBenefits) ...[
                      _BenefitRow(benefit: benefit),
                      const SizedBox(height: 10),
                    ],
                    const SizedBox(height: 2),
                    const _AccountPremiumLine(),
                    if (mode.chargesNothing) ...[
                      const SizedBox(height: 10),
                      Container(
                        key: const Key('premium-sandbox-note'),
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: Hz.wash,
                          borderRadius: BorderRadius.circular(14),
                        ),
                        child: Row(
                          children: [
                            const Icon(
                              Icons.science_outlined,
                              size: 20,
                              color: Hz.ink,
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Text(
                                homiziText(
                                  context,
                                  'Test mode. No real money is charged.',
                                ),
                                style: const TextStyle(
                                  fontSize: 13,
                                  color: Hz.ink,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                    const SizedBox(height: 14),
                    if (active)
                      _ActiveCard(status: status!)
                    else ...[
                      for (final plan in _plans) ...[
                        _PlanCard(
                          plan: plan,
                          saving: PremiumPlan.annualSavingInr(
                            monthly: premiumDefaultPlans.first.priceInr,
                            annual: premiumDefaultPlans.last.priceInr,
                          ),
                          selected:
                              _selected != null && plan.period == _selected,
                          onTap: () => setState(() => _selected = plan.period),
                        ),
                        const SizedBox(height: 12),
                      ],
                      Center(
                        child: TextButton(
                          key: const Key('premium-restore'),
                          style: TextButton.styleFrom(foregroundColor: Hz.ink),
                          onPressed: _busy ? null : () => unawaited(_restore()),
                          child: Text(
                            homiziText(context, 'Restore purchase'),
                            style: const TextStyle(
                              fontWeight: FontWeight.w700,
                              decoration: TextDecoration.underline,
                            ),
                          ),
                        ),
                      ),
                    ],
                    if (_note != null)
                      Padding(
                        padding: const EdgeInsets.only(top: 4),
                        child: Text(
                          homiziText(context, _note!),
                          key: const Key('premium-note'),
                          textAlign: TextAlign.center,
                          style: const TextStyle(fontSize: 13.5, color: Hz.ink),
                        ),
                      ),
                    const SizedBox(height: 12),
                    Text(
                      homiziText(
                        context,
                        'Rent and deposits are paid separately and are not part of Premium. Cancel anytime from Payments.',
                      ),
                      style: const TextStyle(
                        fontSize: 12.5,
                        height: 1.45,
                        color: Hz.muted,
                      ),
                    ),
                  ],
                ),
              ),
              if (!active)
                Padding(
                  padding: EdgeInsets.fromLTRB(20, 8, 20, 16 + bottom),
                  child: HzSignupButton(
                    buttonKey: const Key('premium-subscribe'),
                    label: _plan == null
                        ? homiziText(context, 'Choose a plan')
                        : '${homiziText(context, 'Get Premium')} · '
                              '${_plan!.priceLabel}/${homiziText(context, _plan!.periodWord)}',
                    onPressed: _plan == null ? null : () => unawaited(_buy()),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Hero extends StatelessWidget {
  const _Hero();

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 172,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Positioned(
            right: -14,
            top: -6,
            child: Image.asset(
              'assets/images/choice/hero_glass_city.webp',
              width: 160,
              height: 180,
              fit: BoxFit.contain,
              excludeFromSemantics: true,
              errorBuilder: (_, _, _) => const SizedBox.shrink(),
            ),
          ),
          Align(
            alignment: Alignment.topLeft,
            child: Tooltip(
              message: homiziText(context, 'Back'),
              child: HzBackButton(
                onPressed: () => HomiziBackButton.leave(context),
              ),
            ),
          ),
          Positioned(
            left: 0,
            right: 150,
            bottom: 0,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      width: 7,
                      height: 7,
                      decoration: const BoxDecoration(
                        color: Hz.orange,
                        shape: BoxShape.circle,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Text(
                      homiziText(context, 'HOMIZI Premium').toUpperCase(),
                      style: Hz.label.copyWith(color: Hz.accent),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                Text(
                  homiziText(context, 'Find your place'),
                  style: Hz.display.copyWith(fontSize: 26, height: 1.1),
                ),
                Text(
                  homiziText(context, 'faster'),
                  style: Hz.serif.copyWith(fontSize: 28, height: 1.15),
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
  const _BenefitRow({required this.benefit});

  final PremiumBenefit benefit;

  @override
  Widget build(BuildContext context) {
    final art = switch (benefit.key) {
      'contacts' => 'glass_flatmates',
      'boost' => 'role_owner',
      'priority' => 'step_areas',
      _ => 'scene_verified',
    };
    return Container(
      key: Key('premium-benefit-${benefit.key}'),
      decoration: Hz.card(radius: 18),
      padding: const EdgeInsets.fromLTRB(12, 10, 16, 10),
      child: Row(
        children: [
          HzArt(art, size: 52),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  homiziText(context, benefit.title),
                  style: const TextStyle(
                    fontFamily: 'PlusJakartaSans',
                    fontSize: 14.5,
                    fontWeight: FontWeight.w700,
                    color: Hz.ink,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  homiziText(context, benefit.detail),
                  style: const TextStyle(fontSize: 12.5, color: Hz.muted),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          const Icon(Icons.check_rounded, color: Color(0xFF16A34A), size: 20),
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
    return Semantics(
      selected: selected,
      button: true,
      child: InkWell(
        key: Key('premium-plan-${plan.period.name}'),
        borderRadius: BorderRadius.circular(18),
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 160),
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 16),
          decoration: BoxDecoration(
            color: selected ? Hz.wash : Colors.white,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(
              color: selected ? Hz.accent : const Color(0xFFDDD8D2),
              width: 2,
            ),
          ),
          child: Row(
            children: [
              AnimatedContainer(
                duration: const Duration(milliseconds: 160),
                width: 22,
                height: 22,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: selected ? Hz.accent : const Color(0xFFD8D1CA),
                    width: 2,
                  ),
                ),
                alignment: Alignment.center,
                child: selected
                    ? Container(
                        width: 10,
                        height: 10,
                        decoration: const BoxDecoration(
                          color: Hz.accent,
                          shape: BoxShape.circle,
                        ),
                      )
                    : null,
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      homiziText(context, plan.title),
                      style: const TextStyle(
                        fontFamily: 'PlusJakartaSans',
                        fontSize: 15.5,
                        fontWeight: FontWeight.w800,
                        color: Hz.ink,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      plan.isAnnual
                          ? '${homiziText(context, 'Best value')} · '
                                '${homiziText(context, 'Save')} ₹$saving'
                          : homiziText(context, 'Cancel anytime'),
                      style: const TextStyle(fontSize: 12.5, color: Hz.muted),
                    ),
                  ],
                ),
              ),
              Text.rich(
                TextSpan(
                  children: [
                    TextSpan(
                      text: plan.priceLabel,
                      style: Hz.display.copyWith(fontSize: 17),
                    ),
                    TextSpan(
                      text: '/${homiziText(context, plan.periodWord)}',
                      style: const TextStyle(fontSize: 12, color: Hz.muted),
                    ),
                  ],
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
        color: const Color(0xFFE8F5EC),
        borderRadius: BorderRadius.circular(18),
      ),
      child: Row(
        children: [
          const Icon(Icons.verified, color: Color(0xFF15803D)),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              '${homiziText(context, 'You have HOMIZI Premium')} '
              '(${homiziText(context, period)})',
              style: const TextStyle(
                fontFamily: 'PlusJakartaSans',
                fontSize: 15,
                fontWeight: FontWeight.w800,
                color: Hz.ink,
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
      style: const TextStyle(fontSize: 12.5, color: Hz.muted),
    );
  }
}
