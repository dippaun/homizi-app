import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:homizi/core/l10n/translate.dart';
import 'package:homizi/core/routing/route_paths.dart';
import 'package:homizi/core/widgets/homizi_back.dart';
import 'package:homizi/ui/design/hz.dart';
import 'package:homizi/ui/design/hz_roommate.dart';
import 'package:homizi/ui/design/hz_social.dart';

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
    // Moving help (Smart Move) is hidden: it only kept a note on the
    // device. It comes back once its requests are stored in the database.
    _Tool(
      keyName: 'tool-smart-liver',
      art: 'fee_percent',
      money: true,
      title: 'Be a Smart Liver',
      body: 'A rent range from the income you enter.',
      path: RoutePaths.smartLiver,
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
        padding: const EdgeInsets.fromLTRB(20, 10, 20, 110),
        children: [
          Container(
            padding: const EdgeInsets.fromLTRB(18, 16, 12, 16),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(22),
              border: Border.all(color: const Color(0xFFF5DDD0)),
              gradient: const LinearGradient(
                colors: [Color(0xFFFFF1EB), Color(0xFFFFF8F4)],
              ),
            ),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        homiziText(context, 'YOUR RENT TOOLKIT'),
                        style: const TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w800,
                          letterSpacing: 0.9,
                          color: Hz.accent,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text.rich(
                        TextSpan(
                          children: [
                            TextSpan(
                              text:
                                  '${_tools.length} ${homiziText(context, 'tools for life after you')} ',
                            ),
                            TextSpan(
                              text: homiziText(context, 'find'),
                              style: Hz.serif.copyWith(fontSize: 20),
                            ),
                            TextSpan(
                              text: ' ${homiziText(context, 'the home')}',
                            ),
                          ],
                        ),
                        style: Hz.display.copyWith(fontSize: 19, height: 1.25),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                const HzArt('glass_2bhk', size: 84),
              ],
            ),
          ),
          const SizedBox(height: 14),
          HzSegments(
            labels: const ['All', 'Money', 'Moving in'],
            counts: [_tools.length, money.length, moving.length],
            selected: _filter,
            onSelected: (index) => setState(() => _filter = index),
            keyPrefix: 'tools-filter',
          ),
          const SizedBox(height: 14),
          HzCardList(
            children: [
              for (final tool in shown)
                HzRow(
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
