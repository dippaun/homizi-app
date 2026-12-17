import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:homizi/core/l10n/translate.dart';
import 'package:homizi/core/routing/route_paths.dart';
import 'package:homizi/core/theme/homizi_colors.dart';
import 'package:homizi/core/widgets/homizi_back.dart';
import 'package:homizi/features/owner/owner_dashboard_screen.dart';
import 'package:homizi/ui/kit/kit.dart';

class ForOwnersScreen extends ConsumerWidget {
  const ForOwnersScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final listings = ref.watch(ownerListingsProvider);
    final hasDraft = listings.maybeWhen(
      data: (rows) => rows.any((row) => row.chip == 'draft'),
      orElse: () => false,
    );
    return HandoffScaffold(
      scaffoldKey: const Key('for-owners-screen'),
      bottom: HandoffBottomBar(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            HandoffCta(
              buttonKey: const Key('for-owners-start'),
              label: 'List my property',
              onPressed: () =>
                  context.push('${RoutePaths.listingEditor}?fresh=1'),
            ),
            if (hasDraft) ...[
              const SizedBox(height: 8),
              HandoffSecondaryCta(
                buttonKey: const Key('for-owners-resume'),
                label: 'Continue your draft',
                onPressed: () => context.push(RoutePaths.listingEditor),
              ),
            ],
          ],
        ),
      ),
      body: ListView(
        padding: EdgeInsets.zero,
        children: [
          SizedBox(
            height: 330,
            child: Stack(
              fit: StackFit.expand,
              children: [
                const DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [Color(0xFF6B5344), Color(0xFF171A21)],
                    ),
                  ),
                ),
                const DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [Color(0x00171A21), Color(0xC7171A21)],
                    ),
                  ),
                ),
                Positioned(
                  top: MediaQuery.paddingOf(context).top + 4,
                  left: 4,
                  child: const HomiziBackButton(),
                ),
                const Positioned(
                  left: 16,
                  right: 16,
                  bottom: 16,
                  child: Text(
                    'Rent to verified tenants, without the spam calls',
                    style: TextStyle(
                      fontFamily: 'PlusJakartaSans',
                      fontWeight: FontWeight.w700,
                      fontSize: 26,
                      height: 1.15,
                      letterSpacing: -0.3,
                      color: HomiziColors.white,
                    ),
                  ),
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 24),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const HandoffRowGroup(
                  children: [
                    HandoffRow(
                      leading: IconTile(
                        icon: Icons.verified_user_outlined,
                        meaning: IconTileMeaning.safety,
                        label: 'Every tenant is verified',
                      ),
                      title: 'Every tenant is verified',
                      subtitle: 'ID-checked before they can message you',
                    ),
                    HandoffRow(
                      leading: IconTile(
                        icon: Icons.lock_outline,
                        meaning: IconTileMeaning.people,
                        label: 'Your number stays private',
                      ),
                      title: 'Your number stays private',
                      subtitle: 'Share only with people you choose',
                    ),
                    HandoffRow(
                      leading: IconTile(
                        icon: Icons.star_outline,
                        meaning: IconTileMeaning.alerts,
                        label: 'Tenants matched by Fit',
                      ),
                      title: 'Tenants matched by Fit',
                      subtitle:
                          'Budget, lifestyle and commute, checked for you',
                    ),
                    HandoffRow(
                      leading: IconTile(
                        icon: Icons.currency_rupee,
                        meaning: IconTileMeaning.money,
                        label: 'Free to list',
                      ),
                      title: 'Free to list',
                      subtitle: 'No brokerage from you',
                      divider: false,
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                const Text('Three steps', style: handoffSectionTitle),
                const SizedBox(height: 8),
                const _OwnerStep(
                  index: '1',
                  title: 'List your home free',
                  body:
                      'Zero brokerage. HOMIZI does not charge a fee to list a home or to rent one. Add the home, the rent, house rules, and photos. A draft is saved as you go.',
                ),
                const _OwnerStep(
                  index: '2',
                  title: 'Match with verified tenants',
                  body:
                      'People who fit the home can show interest. You see verification badges, not their phone number.',
                ),
                const _OwnerStep(
                  index: '3',
                  title: 'Meet and finalise',
                  body:
                      'Agree a visit in the app, then decide together. The street address stays hidden until you accept the visit.',
                ),
                TextButton(
                  key: const Key('for-owners-dashboard'),
                  onPressed: () => context.push(RoutePaths.ownerDashboard),
                  child: Text(homiziText(context, 'My listings')),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _OwnerStep extends StatelessWidget {
  const _OwnerStep({
    required this.index,
    required this.title,
    required this.body,
  });

  final String index;
  final String title;
  final String body;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: HandoffSection(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            CircleAvatar(
              backgroundColor: HomiziColors.accent,
              foregroundColor: HomiziColors.onPrimary,
              child: Text(index),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    homiziText(context, title),
                    style: handoffBody.copyWith(fontWeight: FontWeight.w700),
                  ),
                  const SizedBox(height: 4),
                  Text(homiziText(context, body), style: handoffLabel),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
