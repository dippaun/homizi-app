import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:homizi/core/l10n/translate.dart';
import 'package:homizi/core/routing/route_paths.dart';
import 'package:homizi/core/widgets/homizi_back.dart';
import 'package:homizi/features/services/domain/service_catalog.dart';
import 'package:homizi/ui/kit/kit.dart';

class ServicesHubScreen extends StatelessWidget {
  const ServicesHubScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return HandoffScaffold(
      bar: HandoffBar(
        title: homiziText(context, 'Home services'),
        leading: const HomiziBackButton(),
      ),
      body: HandoffPage(
        children: [
          Text(
            homiziText(
              context,
              'Verified partners. You see the price before you book. A HOMIZI partner will contact you. This request is not a confirmed booking.',
            ),
            style: handoffLabel.copyWith(fontSize: 14, height: 1.5),
          ),
          GridView.count(
            crossAxisCount: 2,
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            mainAxisSpacing: 10,
            crossAxisSpacing: 10,
            childAspectRatio: 2.2,
            children: [
              for (final kind in ServiceKind.values)
                _ServiceCard(
                  kind: kind,
                  onTap: () => context.push(
                    '${RoutePaths.serviceRequest}?kind=${kind.wire}',
                  ),
                ),
            ],
          ),
          Text(
            homiziText(context, 'Your requests'),
            style: handoffSectionTitle,
          ),
          HandoffSection(
            padding: EdgeInsets.zero,
            sectionKey: const Key('service-my-requests'),
            onTap: () =>
                context.push('${RoutePaths.serviceRequest}?kind=cleaning'),
            child: HandoffRow(
              title: homiziText(context, 'Your requests'),
              subtitle: homiziText(
                context,
                'Open a request to see what you already sent',
              ),
              leading: const IconTile(
                icon: Icons.receipt_long_outlined,
                meaning: IconTileMeaning.chat,
                label: 'Your requests',
              ),
              trailing: const Icon(Icons.chevron_right),
              divider: false,
            ),
          ),
        ],
      ),
    );
  }
}

class _ServiceCard extends StatelessWidget {
  const _ServiceCard({required this.kind, required this.onTap});

  final ServiceKind kind;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final (icon, meaning) = switch (kind) {
      ServiceKind.packersMovers => (
        Icons.local_shipping_outlined,
        IconTileMeaning.money,
      ),
      ServiceKind.cleaning => (Icons.auto_awesome, IconTileMeaning.alerts),
      ServiceKind.painting => (
        Icons.format_paint_outlined,
        IconTileMeaning.likes,
      ),
      ServiceKind.acRepair => (Icons.ac_unit, IconTileMeaning.alerts),
      ServiceKind.plumbing => (Icons.plumbing, IconTileMeaning.home),
      ServiceKind.electrician => (
        Icons.electrical_services_outlined,
        IconTileMeaning.alerts,
      ),
      ServiceKind.carpentry => (Icons.carpenter_outlined, IconTileMeaning.home),
    };
    return HandoffSection(
      onTap: onTap,
      child: Row(
        children: [
          IconTile(icon: icon, meaning: meaning, label: kind.label),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              homiziText(context, kind.label),
              style: handoffBody.copyWith(
                fontWeight: FontWeight.w700,
                fontSize: 14.5,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
