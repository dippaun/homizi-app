import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:homizi/core/l10n/translate.dart';
import 'package:homizi/core/routing/route_paths.dart';
import 'package:homizi/core/widgets/homizi_back.dart';
import 'package:homizi/features/services/domain/service_catalog.dart';
import 'package:homizi/ui/design/hz.dart';
import 'package:homizi/ui/design/hz_roommate.dart';
import 'package:homizi/ui/design/hz_social.dart';

class ServicesHubScreen extends StatelessWidget {
  const ServicesHubScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return HzPage(
      plain: 'Home',
      italic: 'services',
      subtitle: 'Verified partners · see the price before you book',
      onBack: () => HomiziBackButton.leave(context),
      trailing: HzIconButton(
        buttonKey: const Key('service-my-list'),
        icon: Icons.format_list_bulleted_rounded,
        label: 'My services',
        onPressed: () => context.push(RoutePaths.myServices),
      ),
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
                        homiziText(context, 'VERIFIED PARTNERS'),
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
                              text: '${homiziText(context, 'See the')} ',
                            ),
                            TextSpan(
                              text: homiziText(context, 'price'),
                              style: Hz.serif.copyWith(fontSize: 20),
                            ),
                            TextSpan(
                              text:
                                  ' ${homiziText(context, 'before you book')}',
                            ),
                          ],
                        ),
                        style: Hz.display.copyWith(fontSize: 19, height: 1.25),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                const HzArt('scene_verified', size: 84),
              ],
            ),
          ),
          const SizedBox(height: 14),
          GridView.count(
            crossAxisCount: 2,
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            mainAxisSpacing: 12,
            crossAxisSpacing: 12,
            childAspectRatio: 1.05,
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
          const SizedBox(height: 14),
          Text(
            homiziText(
              context,
              'A HOMIZI partner will contact you. This request is not a confirmed booking.',
            ),
            style: const TextStyle(fontSize: 12.5, color: Hz.muted),
          ),
          const SizedBox(height: 12),
          HzCardList(
            children: [
              HzRow(
                rowKey: const Key('service-my-requests'),
                art: 'db_bills',
                title: 'Your requests',
                subtitle: 'Open a request to see what you already sent',
                onTap: () =>
                    context.push('${RoutePaths.serviceRequest}?kind=cleaning'),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// A service on a white card: its HOMIZI picture, then its name.
class _ServiceCard extends StatelessWidget {
  const _ServiceCard({required this.kind, required this.onTap});

  final ServiceKind kind;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final art = switch (kind) {
      ServiceKind.packersMovers => 'bhk_2',
      ServiceKind.cleaning => 'am_maid',
      ServiceKind.painting => 'home_master_room',
      ServiceKind.acRepair => 'am_ac',
      ServiceKind.plumbing => 'am_geyser',
      ServiceKind.electrician => 'am_power',
      ServiceKind.carpentry => 'am_biometric',
    };
    return DecoratedBox(
      decoration: Hz.card(),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(20),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(14, 12, 14, 14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(child: Center(child: HzArt(art, size: 76))),
                const SizedBox(height: 6),
                Text(
                  homiziText(context, kind.label),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: Hz.display.copyWith(fontSize: 15),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
