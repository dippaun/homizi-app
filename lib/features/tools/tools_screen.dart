import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:homizi/core/l10n/translate.dart';
import 'package:homizi/core/routing/route_paths.dart';
import 'package:homizi/core/widgets/homizi_back.dart';
import 'package:homizi/ui/design/hz.dart';
import 'package:homizi/ui/design/hz_everyone2.dart';
import 'package:homizi/ui/design/hz_roommate.dart';

class ToolsScreen extends StatefulWidget {
  const ToolsScreen({super.key});

  @override
  State<ToolsScreen> createState() => _ToolsScreenState();
}

class _ToolsScreenState extends State<ToolsScreen> {
  var _filter = 0;

  static const _tools = <_Tool>[
    _Tool(
      keyName: 'tool-agreement',
      art: 'step_rules',
      money: false,
      title: 'Rent agreement',
      body: 'Fill, review and e-sign together',
      path: RoutePaths.rentAgreement,
    ),
    _Tool(
      keyName: 'tool-deposit',
      art: 'fee_one_month',
      money: true,
      title: 'Deposit tracker',
      body: 'What you paid and what comes back',
      path: RoutePaths.depositTracker,
    ),
    _Tool(
      keyName: 'tool-receipt',
      art: 'db_bills',
      money: true,
      title: 'Rent receipts',
      body: 'Monthly receipts for HRA',
      path: RoutePaths.rentReceipt,
    ),
    _Tool(
      keyName: 'tool-split',
      art: 'paid_both',
      money: true,
      title: 'Split rent and bills',
      body: 'Who owes what, settled simply',
      path: RoutePaths.rentSplit,
    ),
    _Tool(
      keyName: 'tool-checklist',
      art: 'step_photo',
      money: false,
      title: 'Move-in checklist',
      body: 'Photos of the flat on day one',
      path: RoutePaths.moveInChecklist,
    ),
    _Tool(
      keyName: 'tool-smart-liver',
      art: 'fee_percent',
      money: true,
      title: 'Be a Smart Liver',
      body: 'A rent range from your income',
      path: RoutePaths.smartLiver,
    ),
    _Tool(
      keyName: 'tool-smart-move',
      art: 'glass_2bhk',
      money: false,
      title: 'Smart Move',
      body: 'Live now. Move later. Keep more of your rent.',
      path: RoutePaths.smartMove,
    ),
  ];

  @override
  Widget build(BuildContext context) {
    final money = [
      for (final tool in _tools)
        if (tool.money) tool,
    ];
    final moving = [
      for (final tool in _tools)
        if (!tool.money) tool,
    ];
    final shown = switch (_filter) {
      1 => money,
      2 => moving,
      _ => _tools,
    };
    return HzPage(
      plain: 'Rent',
      italic: 'tools',
      subtitle: 'Agreement, deposit, receipts and more',
      onBack: () => HomiziBackButton.leave(context),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 16, 20, 110),
        children: [
          E2Hero(
            label: 'Your rent toolkit',
            art: 'glass_2bhk',
            artWidth: 84,
            artHeight: 100,
            child: Text.rich(
              TextSpan(
                children: [
                  TextSpan(
                    text:
                        '${_tools.length} ${homiziText(context, 'tools for life after you')} ',
                  ),
                  TextSpan(
                    text: homiziText(context, 'find'),
                    style: Hz.serif.copyWith(fontSize: 20, color: Hz.orange),
                  ),
                  TextSpan(text: ' ${homiziText(context, 'the home')}'),
                ],
              ),
              style: Hz.display.copyWith(fontSize: 20, height: 1.2),
            ),
          ),
          const SizedBox(height: 16),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final (index, label, count) in [
                (0, 'All', _tools.length),
                (1, 'Money', money.length),
                (2, 'Moving in', moving.length),
              ])
                E2Chip(
                  chipKey: Key('tools-filter-$index'),
                  label: label,
                  count: count,
                  selected: _filter == index,
                  onTap: () => setState(() => _filter = index),
                ),
            ],
          ),
          const SizedBox(height: 14),
          E2Card(
            children: [
              for (final tool in shown)
                E2Row(
                  rowKey: Key(tool.keyName),
                  art: tool.art,
                  title: tool.title,
                  subtitle: tool.body,
                  onTap: () => context.push(tool.path),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

class _Tool {
  const _Tool({
    required this.keyName,
    required this.art,
    required this.money,
    required this.title,
    required this.body,
    required this.path,
  });

  final String keyName;
  final String art;

  /// Money tools; the rest are for moving in.
  final bool money;
  final String title;
  final String body;
  final String path;
}
