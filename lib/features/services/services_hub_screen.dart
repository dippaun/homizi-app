import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:homizi/core/l10n/translate.dart';
import 'package:homizi/core/routing/route_paths.dart';
import 'package:homizi/core/widgets/homizi_back.dart';
import 'package:homizi/features/services/domain/service_catalog.dart';
import 'package:homizi/ui/design/hz.dart';
import 'package:homizi/ui/design/hz_everyone2.dart';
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
        padding: const EdgeInsets.fromLTRB(20, 16, 20, 110),
        children: [
          E2Hero(
            label: 'Verified partners',
            art: 'scene_verified',
            child: Text.rich(
              TextSpan(
                children: [
                  TextSpan(text: '${homiziText(context, 'See the')} '),
                  TextSpan(
                    text: homiziText(context, 'price'),
                    style: Hz.serif.copyWith(fontSize: 19, color: Hz.orange),
                  ),
                  TextSpan(text: ' ${homiziText(context, 'before you book')}'),
                ],
              ),
              style: Hz.display.copyWith(fontSize: 19, height: 1.25),
            ),
          ),
          const SizedBox(height: 16),
          GridView.count(
            crossAxisCount: 2,
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            mainAxisSpacing: 12,
            crossAxisSpacing: 12,
            childAspectRatio: 1.08,
            children: [
              for (final (keyName, art, label, path) in _tiles)
                _ServiceCard(
                  cardKey: Key('service-tile-$keyName'),
                  art: art,
                  label: label,
                  onTap: () => context.push(path),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

/// The six canvas services: (key, picture, name, where it opens).
final _tiles = <(String, String, String, String)>[
  (
    ServiceKind.packersMovers.wire,
    'bhk_2',
    'Packers & Movers',
    '${RoutePaths.serviceRequest}?kind=${ServiceKind.packersMovers.wire}',
  ),
  (
    ServiceKind.cleaning.wire,
    'am_maid',
    'Home cleaning',
    '${RoutePaths.serviceRequest}?kind=${ServiceKind.cleaning.wire}',
  ),
  (
    ServiceKind.acRepair.wire,
    'am_ac',
    'AC repair',
    '${RoutePaths.serviceRequest}?kind=${ServiceKind.acRepair.wire}',
  ),
  (
    'appliance',
    'am_washing',
    'Appliance service',
    '${RoutePaths.serviceInfo}?id=appliance',
  ),
  (
    'pest',
    'home_master_room',
    'Pest control',
    '${RoutePaths.serviceInfo}?id=pest',
  ),
  (
    'locksmith',
    'am_biometric',
    'Locksmith',
    '${RoutePaths.serviceInfo}?id=locksmith',
  ),
];

/// A service on a white card: its HOMIZI picture, then its name.
class _ServiceCard extends StatelessWidget {
  const _ServiceCard({
    required this.cardKey,
    required this.art,
    required this.label,
    required this.onTap,
  });

  final Key cardKey;
  final String art;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: Hz.card(),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          key: cardKey,
          borderRadius: BorderRadius.circular(20),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(child: Center(child: HzArt(art, size: 80))),
                const SizedBox(height: 6),
                Text(
                  homiziText(context, label),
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
