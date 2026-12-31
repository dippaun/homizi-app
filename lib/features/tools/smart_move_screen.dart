import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:homizi/core/format/inr.dart';
import 'package:homizi/core/l10n/translate.dart';
import 'package:homizi/core/widgets/homizi_back.dart';
import 'package:homizi/features/demo/demo_success.dart';
import 'package:homizi/features/tools/domain/smart_move.dart';
import 'package:homizi/features/tools/domain/tool_records.dart';
import 'package:homizi/ui/design/hz.dart';
import 'package:homizi/ui/design/hz_batch9.dart';
import 'package:homizi/ui/design/hz_desk.dart';
import 'package:homizi/ui/design/hz_social.dart';

/// Smart Move: illustrative rent-to-own explainer for growing Indian cities.
class SmartMoveScreen extends ConsumerStatefulWidget {
  const SmartMoveScreen({super.key});

  @override
  ConsumerState<SmartMoveScreen> createState() => _SmartMoveScreenState();
}

class _SmartMoveScreenState extends ConsumerState<SmartMoveScreen> {
  final _rent = TextEditingController();
  final _years = TextEditingController();
  final _name = TextEditingController();
  final _contact = TextEditingController();
  final _notes = TextEditingController();
  String _city = '';
  SmartMoveResult? _result;
  String? _calcNote;
  String? _formNote;
  var _busy = false;

  @override
  void dispose() {
    _rent.dispose();
    _years.dispose();
    _name.dispose();
    _contact.dispose();
    _notes.dispose();
    super.dispose();
  }

  void _calculate() {
    final rent = wholeRupees(_rent.text);
    final years = int.tryParse(_years.text.trim());
    if (_rent.text.trim().isEmpty || _years.text.trim().isEmpty) {
      setState(() {
        _result = null;
        _calcNote = null;
      });
      return;
    }
    if (rent == null || rent <= 0) {
      setState(() {
        _result = null;
        _calcNote = 'Enter monthly rent in whole rupees.';
      });
      return;
    }
    if (years == null || years < 1 || years > 30) {
      setState(() {
        _result = null;
        _calcNote = 'Enter years between 1 and 30.';
      });
      return;
    }
    try {
      final result = smartMove(
        SmartMoveInput(monthlyRentInr: rent, years: years),
      );
      setState(() {
        _result = result;
        _calcNote = null;
      });
    } on ArgumentError catch (error) {
      setState(() {
        _result = null;
        _calcNote = error.message?.toString() ?? 'Could not calculate.';
      });
    }
  }

  void _recalculate(String _) => _calculate();

  StateSetter? _sheetSetter;
  BuildContext? _sheetContext;

  void _refresh(VoidCallback change) {
    setState(change);
    _sheetSetter?.call(() {});
  }

  Future<void> _openInterest() async {
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (sheetContext) => StatefulBuilder(
        builder: (context, setSheet) {
          _sheetSetter = setSheet;
          _sheetContext = sheetContext;
          return Padding(
            padding: EdgeInsets.only(
              bottom: MediaQuery.viewInsetsOf(context).bottom,
            ),
            child: SafeArea(
              top: false,
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(20, 20, 20, 16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    _interestForm(context),
                    const SizedBox(height: 16),
                    HzCta(
                      buttonKey: const Key('smart-move-send-interest'),
                      label: _busy ? 'Saving…' : 'Send',
                      onPressed: () => unawaited(_submitInterest()),
                    ),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
    _sheetSetter = null;
    _sheetContext = null;
  }

  Future<void> _submitInterest() async {
    if (_busy) {
      return;
    }
    final rent = wholeRupees(_rent.text) ?? _result?.monthlyRentInr;
    final problem = SmartMoveInterestStore.instance.validate(
      name: _name.text,
      city: _city,
      contact: _contact.text,
      monthlyRentInr: rent,
    );
    if (problem != null) {
      _refresh(() => _formNote = problem);
      return;
    }
    final rentInr = rent!;
    _refresh(() {
      _busy = true;
      _formNote = null;
    });
    try {
      SmartMoveInterestStore.instance.save(
        name: _name.text,
        city: _city,
        contact: _contact.text,
        monthlyRentInr: rentInr,
        notes: _notes.text,
      );
      if (!mounted) {
        return;
      }
      final sheet = _sheetContext;
      if (sheet != null && sheet.mounted) {
        Navigator.of(sheet).pop();
      }
      openDemoSuccess(
        context,
        title: 'Interest saved',
        detail:
            'Thanks. Smart Move is a concept only — not a financial offer or booking. '
            'We stored this on your device for the demo.',
      );
    } on ArgumentError catch (error) {
      if (mounted) {
        _refresh(() => _formNote = error.message?.toString());
      }
    } finally {
      if (mounted) {
        _refresh(() => _busy = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final result = _result;
    return Scaffold(
      key: const Key('smart-move-screen'),
      backgroundColor: Colors.white,
      body: SafeArea(
        bottom: false,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Expanded(
              child: ListView(
                padding: const EdgeInsets.only(bottom: 24),
                children: [
                  _hero(context),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(20, 6, 20, 0),
                    child: Text(
                      homiziText(
                        context,
                        'You live in a flat HOMIZI helps own. If you shift, '
                        'HOMIZI can buy it back or move you to another home, '
                        'and about 70% of the rent you paid could count back.',
                      ),
                      style: const TextStyle(
                        fontSize: 14,
                        height: 1.55,
                        color: Hz.muted,
                      ),
                    ),
                  ),
                  const Padding(
                    padding: EdgeInsets.fromLTRB(20, 16, 20, 0),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        _Step(
                          art: 'glass_2bhk',
                          title: 'Live now',
                          line: 'In a flat HOMIZI helps own',
                        ),
                        SizedBox(width: 10),
                        _Step(
                          art: 'hero_glass_city',
                          title: 'Move later',
                          line: 'Buy back or shift homes',
                        ),
                        SizedBox(width: 10),
                        _Step(
                          art: 'fee_percent',
                          title: 'Keep more',
                          line: 'About 70% counts back',
                        ),
                      ],
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(20, 16, 20, 0),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          child: HzLabeledField(
                            label: 'Monthly rent',
                            controller: _rent,
                            fieldKey: const Key('smart-move-rent'),
                            hint: '₹26,000',
                            number: true,
                            onChanged: _recalculate,
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: HzLabeledField(
                            label: 'Years',
                            controller: _years,
                            fieldKey: const Key('smart-move-years'),
                            hint: '5',
                            number: true,
                            onChanged: _recalculate,
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (_calcNote != null)
                    Padding(
                      padding: const EdgeInsets.fromLTRB(20, 12, 20, 0),
                      child: Text(
                        homiziText(context, _calcNote!),
                        key: const Key('smart-move-calc-note'),
                        style: const TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                          color: Hz.danger,
                        ),
                      ),
                    ),
                  if (result != null)
                    Padding(
                      padding: const EdgeInsets.fromLTRB(20, 18, 20, 0),
                      child: _resultCard(context, result),
                    ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 12, 20, 34),
              child: HzCta(
                buttonKey: const Key('smart-move-interest'),
                label: 'I am interested',
                onPressed: () => unawaited(_openInterest()),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _hero(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 22),
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFFFFF6F1), Colors.white],
          stops: [0, 0.7],
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          HzBackButton(onPressed: () => HomiziBackButton.leave(context)),
          const SizedBox(height: 18),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(child: _heroText(context)),
              const SizedBox(width: 8),
              const HzArt('hero_glass_city', size: 120),
            ],
          ),
        ],
      ),
    );
  }

  Widget _heroText(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
          Container(
            height: 24,
            padding: const EdgeInsets.symmetric(horizontal: 9),
            decoration: BoxDecoration(
              color: const Color(0xFFFFF1EB),
              borderRadius: BorderRadius.circular(999),
            ),
            alignment: Alignment.center,
            child: Text(
              homiziText(context, 'Concept · illustrative'),
              style: const TextStyle(
                fontSize: 11.5,
                fontWeight: FontWeight.w700,
                color: Color(0xFFB3330F),
              ),
            ),
          ),
          const SizedBox(height: 10),
          Text.rich(
            TextSpan(
              children: [
                TextSpan(
                  text:
                      '${homiziText(context, 'Live now. Move later. Keep more of your')} ',
                ),
                TextSpan(
                  text: homiziText(context, 'rent.'),
                  style: Hz.serif.copyWith(fontSize: 27, color: Hz.orange),
                ),
              ],
            ),
            style: Hz.display.copyWith(fontSize: 27, height: 1.15),
          ),
      ],
    );
  }

  Widget _resultCard(BuildContext context, SmartMoveResult result) {
    return HzPeachPanel(
      panelKey: const Key('smart-move-result'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      homiziText(
                        context,
                        'Could count back after ${result.years} years',
                      ),
                      style: const TextStyle(fontSize: 12.5, color: Hz.muted),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      formatInr(result.estimatedReturnInr),
                      key: const Key('smart-move-return'),
                      style: Hz.display.copyWith(fontSize: 28, height: 1.15),
                    ),
                  ],
                ),
              ),
              const HzArt('paid_tenant', size: 72),
            ],
          ),
        ],
      ),
    );
  }

  Widget _interestForm(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const HzFormLabel("I'm interested"),
        const HzWashNote(
          'Concept and illustrative numbers only. Not a financial '
          'offer, loan, investment product, or guaranteed return. '
          'No real payments run through HOMIZI here.',
          art: 'paid_tenant',
          noteKey: Key('smart-move-disclaimer'),
        ),
        const SizedBox(height: 12),
        Text(
          homiziText(
            context,
            'Leave a demo interest note. Nothing is charged and no outside service is called.',
          ),
          style: const TextStyle(fontSize: 13, height: 1.45, color: Hz.muted),
        ),
        const SizedBox(height: 12),
        HzLabeledField(
          label: 'Your name',
          controller: _name,
          fieldKey: const Key('smart-move-name'),
        ),
        const SizedBox(height: 12),
        Text(
          homiziText(context, 'City'),
          style: const TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.w600,
            color: Hz.ink,
          ),
        ),
        const SizedBox(height: 6),
        Wrap(
          key: const Key('smart-move-city'),
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final city in smartMoveCities)
              HzChip(
                label: city,
                selected: _city == city,
                onTap: () => _refresh(() => _city = city),
              ),
          ],
        ),
        const SizedBox(height: 12),
        HzLabeledField(
          label: 'Phone or email',
          controller: _contact,
          fieldKey: const Key('smart-move-contact'),
        ),
        const SizedBox(height: 12),
        HzLabeledField(
          label: 'Notes, optional',
          controller: _notes,
          fieldKey: const Key('smart-move-notes'),
          maxLines: 3,
        ),
        if (_formNote != null) ...[
          const SizedBox(height: 12),
          Text(
            homiziText(context, _formNote!),
            key: const Key('smart-move-form-note'),
            style: const TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w600,
              color: Hz.danger,
            ),
          ),
        ],
      ],
    );
  }
}

class _Step extends StatelessWidget {
  const _Step({required this.art, required this.title, required this.line});

  final String art;
  final String title;
  final String line;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.fromLTRB(8, 12, 8, 12),
        decoration: Hz.card(),
        child: Column(
          children: [
            HzArt(art, size: 54),
            const SizedBox(height: 8),
            Text(
              homiziText(context, title),
              textAlign: TextAlign.center,
              style: Hz.display.copyWith(fontSize: 13),
            ),
            const SizedBox(height: 2),
            Text(
              homiziText(context, line),
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontSize: 11,
                height: 1.35,
                color: Hz.muted,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
