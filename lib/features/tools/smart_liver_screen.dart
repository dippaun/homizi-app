import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:homizi/core/format/inr.dart';
import 'package:homizi/core/l10n/translate.dart';
import 'package:homizi/core/routing/route_paths.dart';
import 'package:homizi/core/widgets/homizi_back.dart';
import 'package:homizi/features/discovery/domain/listing_filters.dart';
import 'package:homizi/features/discovery/feed_controller.dart';
import 'package:homizi/features/tools/domain/smart_liver.dart';
import 'package:homizi/features/tools/domain/tool_records.dart';
import 'package:homizi/ui/design/hz.dart';
import 'package:homizi/ui/design/hz_batch9.dart';
import 'package:homizi/ui/design/hz_social.dart';

/// Be a Smart Liver: rent affordability calculator for tenants.
class SmartLiverScreen extends ConsumerStatefulWidget {
  const SmartLiverScreen({super.key});

  @override
  ConsumerState<SmartLiverScreen> createState() => _SmartLiverScreenState();
}

class _SmartLiverScreenState extends ConsumerState<SmartLiverScreen> {
  final _income = TextEditingController();
  final _emis = TextEditingController();
  SmartLiverResult? _result;
  String? _note;

  @override
  void dispose() {
    _income.dispose();
    _emis.dispose();
    super.dispose();
  }

  void _calculate() {
    final income = wholeRupees(_income.text);
    final emisRaw = _emis.text.trim();
    final emis = emisRaw.isEmpty ? 0 : wholeRupees(emisRaw);
    if (income == null || income <= 0) {
      setState(() {
        _result = null;
        _note = 'Enter your monthly take-home income in whole rupees.';
      });
      return;
    }
    if (emis == null) {
      setState(() {
        _result = null;
        _note = 'Enter other EMIs in whole rupees, or leave them blank.';
      });
      return;
    }
    try {
      final result = smartLiver(
        SmartLiverInput(monthlyIncomeInr: income, otherEmisInr: emis),
      );
      setState(() {
        _result = result;
        _note = null;
      });
    } on ArgumentError catch (error) {
      setState(() {
        _result = null;
        _note = error.message?.toString() ?? 'Could not calculate.';
      });
    }
  }

  void _searchHomes(SmartLiverResult result) {
    ref
        .read(listingFilterProvider.notifier)
        .replace(
          ListingFilters(
            budgetMinInr: result.rentMinInr,
            budgetMaxInr: result.rentMaxInr,
          ),
        );
    context.go(RoutePaths.explore);
  }

  void _recalculate(String _) {
    if (_result != null) {
      _calculate();
    }
  }

  @override
  Widget build(BuildContext context) {
    final result = _result;
    return Scaffold(
      key: const Key('smart-liver-screen'),
      backgroundColor: Colors.white,
      body: SafeArea(
        bottom: false,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            HzTitleBar(
              plain: 'Be a Smart',
              italic: 'Liver',
              subtitle: 'See how much rent fits your income',
              onBack: () => HomiziBackButton.leave(context),
            ),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
                children: [
                  _fieldRow(
                    art: 'job_working',
                    child: HzLabeledField(
                      label: 'Monthly take-home income',
                      controller: _income,
                      fieldKey: const Key('smart-liver-income'),
                      hint: '₹60,000',
                      number: true,
                      onChanged: _recalculate,
                    ),
                  ),
                  const SizedBox(height: 14),
                  _fieldRow(
                    art: 'db_bills',
                    child: HzLabeledField(
                      label: 'Other EMIs, optional',
                      controller: _emis,
                      fieldKey: const Key('smart-liver-emis'),
                      hint: '₹8,000',
                      number: true,
                      onChanged: _recalculate,
                    ),
                  ),
                  if (_note != null) ...[
                    const SizedBox(height: 14),
                    Text(
                      homiziText(context, _note!),
                      key: const Key('smart-liver-note'),
                      style: const TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        color: Hz.danger,
                      ),
                    ),
                  ],
                  if (result != null) ...[
                    const SizedBox(height: 18),
                    _RangeCard(result: result),
                  ],
                  const SizedBox(height: 16),
                  const HzWashNote(
                    'HOMIZI does not collect rent or give financial advice.',
                    art: 'paid_tenant',
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 12, 20, 34),
              child: result == null
                  ? HzCta(
                      buttonKey: const Key('smart-liver-calculate'),
                      label: 'Calculate healthy rent',
                      onPressed: _calculate,
                    )
                  : HzCta(
                      buttonKey: const Key('smart-liver-search'),
                      label: 'Search homes in this range',
                      onPressed: () => _searchHomes(result),
                    ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _fieldRow({required String art, required Widget child}) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        Padding(
          padding: const EdgeInsets.only(bottom: 2),
          child: HzArt(art, size: 56),
        ),
        const SizedBox(width: 12),
        Expanded(child: child),
      ],
    );
  }
}

/// The green "Healthy rent range" card with the 0–50% gauge.
class _RangeCard extends StatelessWidget {
  const _RangeCard({required this.result});

  final SmartLiverResult result;

  static const _green = Color(0xFF1E6B3A);

  @override
  Widget build(BuildContext context) {
    final income = result.monthlyIncomeInr;
    // The gauge runs from 0% to 50% of take-home.
    final start = income <= 0
        ? 0.0
        : (result.rentMinInr / income / 0.5).clamp(0.0, 1.0);
    final end = income <= 0
        ? 0.0
        : (result.rentMaxInr / income / 0.5).clamp(0.0, 1.0);
    final after = result.otherEmisInr > 0
        ? ', after ${formatInr(result.otherEmisInr)} in other EMIs'
        : ' take-home';
    return Container(
      key: const Key('smart-liver-result'),
      padding: const EdgeInsets.fromLTRB(20, 18, 16, 18),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: const Color(0xFFD3ECDC)),
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFFE9F7EE), Colors.white],
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Container(
                          width: 8,
                          height: 8,
                          decoration: const BoxDecoration(
                            color: _green,
                            shape: BoxShape.circle,
                          ),
                        ),
                        const SizedBox(width: 8),
                        Text(
                          homiziText(context, 'Healthy rent range'),
                          style: const TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                            color: _green,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text(
                      '${formatInr(result.rentMinInr)} – ${formatInr(result.rentMaxInr)}',
                      key: const Key('smart-liver-range'),
                      style: Hz.display.copyWith(
                        fontSize: 22,
                        height: 1.15,
                        color: const Color(0xFF14502B),
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      homiziText(
                        context,
                        'About 25–30% of ${formatInr(income)}$after.',
                      ),
                      style: const TextStyle(fontSize: 12.5, color: _green),
                    ),
                  ],
                ),
              ),
              const HzArt('fee_percent', size: 70),
            ],
          ),
          const SizedBox(height: 14),
          SizedBox(
            height: 18,
            child: LayoutBuilder(
              builder: (context, box) {
                final width = box.maxWidth;
                final left = width * start;
                final span = (width * (end - start)).clamp(8.0, width);
                return Stack(
                  clipBehavior: Clip.none,
                  children: [
                    Positioned(
                      left: 0,
                      right: 0,
                      top: 3,
                      height: 12,
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(99),
                          gradient: const LinearGradient(
                            colors: [
                              Color(0xFFE7F5EC),
                              Color(0xFFBFE3CB),
                              Color(0xFFBFE3CB),
                              Color(0xFFFFE1D4),
                              Color(0xFFFFC9B3),
                            ],
                            stops: [0, 0.25, 0.3, 0.45, 1],
                          ),
                        ),
                      ),
                    ),
                    Positioned(
                      left: left.clamp(0.0, width - span),
                      top: 0,
                      width: span,
                      height: 18,
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          color: _green,
                          borderRadius: BorderRadius.circular(6),
                          boxShadow: const [
                            BoxShadow(
                              color: Color(0x661E6B3A),
                              blurRadius: 8,
                              offset: Offset(0, 2),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                );
              },
            ),
          ),
          const SizedBox(height: 6),
          const Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text('0%', style: TextStyle(fontSize: 11.5, color: Hz.muted)),
              Text(
                '25–30%',
                style: TextStyle(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w700,
                  color: _green,
                ),
              ),
              Text('50%+', style: TextStyle(fontSize: 11.5, color: Hz.muted)),
            ],
          ),
          const SizedBox(height: 14),
          Text(
            homiziText(context, result.tip),
            key: const Key('smart-liver-tip'),
            style: const TextStyle(fontSize: 13, height: 1.45, color: Hz.ink),
          ),
        ],
      ),
    );
  }
}
