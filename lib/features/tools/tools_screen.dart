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
        body: 'Fill, review and keep an 11-month draft. It is not stamped.',
        path: RoutePaths.rentAgreement,
      ),
      const _Tool(
        keyName: 'tool-deposit',
        icon: Icons.account_balance_wallet_outlined,
        meaning: IconTileMeaning.money,
        title: 'Deposit tracker',
        body: 'What you paid and what comes back.',
        path: RoutePaths.depositTracker,
      ),
      const _Tool(
        keyName: 'tool-receipt',
        icon: Icons.receipt_long_outlined,
        meaning: IconTileMeaning.money,
        title: 'Rent receipt',
        body: 'Monthly receipts for rent you already paid.',
        path: RoutePaths.rentReceipt,
      ),
      const _Tool(
        keyName: 'tool-split',
        icon: Icons.groups_outlined,
        meaning: IconTileMeaning.people,
        title: 'Split rent and bills',
        body: 'Split by room size, bathroom, and who lives where.',
        path: RoutePaths.rentSplit,
      ),
      const _Tool(
        keyName: 'tool-checklist',
        icon: Icons.checklist,
        meaning: IconTileMeaning.safety,
        title: 'Move-in checklist',
        body: 'Note each room, its condition, and an optional photo.',
        path: RoutePaths.moveInChecklist,
      ),
      const _Tool(
        keyName: 'tool-smart-move',
        icon: Icons.local_shipping_outlined,
        meaning: IconTileMeaning.money,
        title: 'Moving help',
        body: 'An illustrative rent-to-own idea. Not an offer.',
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
    return Scaffold(
      backgroundColor: HomiziColors.soft,
      appBar: AppBar(
        automaticallyImplyLeading: false,
        backgroundColor: HomiziColors.soft,
        surfaceTintColor: HomiziColors.soft,
        leading: const HomiziBackButton(),
        title: Text(homiziText(context, 'Tools for renters')),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 32),
        children: [
          FadeUp(
            child: Text(
              homiziText(
                context,
                'Paperwork for a rental. HOMIZI does not collect rent or stamp an agreement.',
              ),
              style: const TextStyle(color: HomiziColors.muted, height: 1.4),
            ),
          ),
          const SizedBox(height: 14),
          GridView.count(
            crossAxisCount: 2,
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            mainAxisSpacing: 10,
            crossAxisSpacing: 10,
            childAspectRatio: 0.92,
            children: [
              for (var i = 0; i < tools.length; i++)
                _ToolCard(tool: tools[i], index: i),
            ],
          ),
        ],
      ),
    );
  }
}

class _ToolCard extends StatelessWidget {
  const _ToolCard({required this.tool, required this.index});

  final _Tool tool;
  final int index;

  @override
  Widget build(BuildContext context) {
    return HandoffCard(
      index: index,
      onTap: () => context.push(tool.path),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          IconTile(icon: tool.icon, meaning: tool.meaning, label: tool.title),
          const SizedBox(height: 10),
          Text(
            homiziText(context, tool.title),
            key: Key(tool.keyName),
            style: const TextStyle(
              color: HomiziColors.ink,
              fontWeight: FontWeight.w700,
              fontSize: 15,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            homiziText(context, tool.body),
            style: const TextStyle(
              color: HomiziColors.muted,
              fontSize: 12.5,
              height: 1.35,
            ),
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
