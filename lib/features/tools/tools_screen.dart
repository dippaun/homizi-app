import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:homizi/core/l10n/translate.dart';
import 'package:homizi/core/routing/route_paths.dart';
import 'package:homizi/core/theme/homizi_colors.dart';
import 'package:homizi/core/widgets/homizi_back.dart';
import 'package:homizi/ui/kit/kit.dart';

class ToolsScreen extends StatelessWidget {
  const ToolsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final tools = <_Tool>[
      const _Tool(
        keyName: 'tool-agreement',
        icon: Icons.description_outlined,
        meaning: IconTileMeaning.chat,
        title: 'Rent agreement',
        body: 'Fill, review and e-sign together',
        path: RoutePaths.rentAgreement,
      ),
      const _Tool(
        keyName: 'tool-deposit',
        icon: Icons.account_balance_wallet_outlined,
        meaning: IconTileMeaning.money,
        title: 'Deposit tracker',
        body: 'What you paid and what comes back',
        path: RoutePaths.depositTracker,
      ),
      const _Tool(
        keyName: 'tool-receipt',
        icon: Icons.receipt_long_outlined,
        meaning: IconTileMeaning.money,
        title: 'Rent receipts',
        body: 'Monthly receipts for HRA',
        path: RoutePaths.rentReceipt,
      ),
      const _Tool(
        keyName: 'tool-split',
        icon: Icons.groups_outlined,
        meaning: IconTileMeaning.people,
        title: 'Split rent and bills',
        body: 'Who owes what, settled simply',
        path: RoutePaths.rentSplit,
      ),
      const _Tool(
        keyName: 'tool-checklist',
        icon: Icons.checklist,
        meaning: IconTileMeaning.safety,
        title: 'Move-in checklist',
        body: 'Photos of the flat on day one',
        path: RoutePaths.moveInChecklist,
      ),
      const _Tool(
        keyName: 'tool-smart-move',
        icon: Icons.local_shipping_outlined,
        meaning: IconTileMeaning.money,
        title: 'Moving help',
        body: 'Packers, cleaning and Wi-Fi',
        path: RoutePaths.smartMove,
      ),
      const _Tool(
        keyName: 'tool-smart-liver',
        icon: Icons.savings_outlined,
        meaning: IconTileMeaning.alerts,
        title: 'Be a Smart Liver',
        body: 'A rent range from the income you enter.',
        path: RoutePaths.smartLiver,
      ),
    ];
    return HandoffScaffold(
      bar: HandoffBar(
        title: homiziText(context, 'Rent tools'),
        leading: const HomiziBackButton(),
      ),
      body: HandoffPage(
        children: [
          // UI kit (I1): big two-line title, second line italic orange.
          Padding(
            padding: const EdgeInsets.fromLTRB(2, 4, 2, 16),
            child: Text.rich(
              TextSpan(
                text: '${homiziText(context, 'Renting, made')}\n',
                children: [
                  TextSpan(
                    text: homiziText(context, 'simple'),
                    style: const TextStyle(
                      fontStyle: FontStyle.italic,
                      color: HomiziColors.primary,
                    ),
                  ),
                ],
              ),
              style: const TextStyle(
                fontFamily: 'PlusJakartaSans',
                fontSize: 30,
                height: 1.12,
                fontWeight: FontWeight.w800,
                letterSpacing: -0.8,
                color: HomiziColors.ink,
              ),
            ),
          ),
          GridView.count(
            crossAxisCount: 2,
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            mainAxisSpacing: 10,
            crossAxisSpacing: 10,
            childAspectRatio: 0.92,
            children: [for (final tool in tools) _ToolCard(tool: tool)],
          ),
        ],
      ),
    );
  }
}

class _ToolCard extends StatelessWidget {
  const _ToolCard({required this.tool});

  final _Tool tool;

  @override
  Widget build(BuildContext context) {
    return HandoffSection(
      onTap: () => context.push(tool.path),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          IconTile(icon: tool.icon, meaning: tool.meaning, label: tool.title),
          const SizedBox(height: 8),
          Text(
            homiziText(context, tool.title),
            key: Key(tool.keyName),
            style: handoffBody.copyWith(fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 4),
          Text(
            homiziText(context, tool.body),
            style: handoffLabel.copyWith(fontSize: 12.5, height: 1.4),
          ),
        ],
      ),
    );
  }
}

class _Tool {
  const _Tool({
    required this.keyName,
    required this.icon,
    required this.meaning,
    required this.title,
    required this.body,
    required this.path,
  });

  final String keyName;
  final IconData icon;
  final IconTileMeaning meaning;
  final String title;
  final String body;
  final String path;
}
