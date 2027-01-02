import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:homizi/core/l10n/translate.dart';
import 'package:homizi/core/routing/account_prompt.dart';
import 'package:homizi/core/routing/route_paths.dart';
import 'package:homizi/features/admin/admin_access.dart';
import 'package:homizi/features/post_property/post_listing_path.dart';
import 'package:homizi/features/profile/profile_me_screen.dart';
import 'package:homizi/features/roles/role_provider.dart';
import 'package:homizi/features/session/sign_in_source.dart';
import 'package:homizi/ui/design/hz.dart';
import 'package:homizi/ui/design/hz_social.dart';

/// Signed-out profile opens More. A ready session opens the profile dashboard.
class ProfileEntry extends ConsumerWidget {
  const ProfileEntry({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (ref.watch(signedInProvider)) {
      return const ProfileMeScreen();
    }
    return const MoreScreen();
  }
}

/// The signed-out Profile tab and `/more`, drawn like the canvas Profile and
/// Settings boards: a sign-in card, then white cards of picture rows. Nothing
/// here is made up: every row opens a real page.
class MoreScreen extends ConsumerWidget {
  const MoreScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final signedIn = ref.watch(signedInProvider);
    final admin = ref.watch(adminAccessProvider).asData?.value ?? false;
    final canPop = GoRouter.maybeOf(context)?.canPop() ?? false;
    return Scaffold(
      key: const Key('more-screen'),
      backgroundColor: Colors.white,
      body: SafeArea(
        bottom: false,
        child: ListView(
          key: const Key('more-scroll'),
          padding: const EdgeInsets.only(bottom: 120),
          children: [
            HzTitleBar(
              plain: 'Your',
              italic: 'profile',
              subtitle: signedIn
                  ? 'Your account, homes and tools'
                  : 'Browse first. Sign in when you want an account.',
              onBack: canPop ? () => context.pop() : null,
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 10, 20, 0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _AccountCard(signedIn: signedIn),
                  const HzSectionLabel('Homes'),
                  HzCardList(
                    children: [
                      HzRow(
                        rowKey: const Key('more-saved'),
                        art: 'home_flat',
                        title: 'Saved homes',
                        subtitle: 'Homes you liked',
                        onTap: () => context.go(RoutePaths.saved),
                      ),
                      HzRow(
                        rowKey: const Key('more-recent'),
                        art: 'home_room',
                        title: 'Recently viewed',
                        subtitle: 'Homes you opened',
                        onTap: () => context.push(RoutePaths.recentlyViewed),
                      ),
                      HzRow(
                        rowKey: const Key('more-post'),
                        art: 'role_owner',
                        title: 'Post your property',
                        subtitle: 'Free. Reach verified tenants',
                        onTap: () => context.push(postListingPathOf(context)),
                      ),
                      HzRow(
                        rowKey: const Key('more-post-room'),
                        art: 'role_flatmate',
                        title: 'Host a room in your flat',
                        subtitle: 'Find a flatmate',
                        onTap: () =>
                            context.push(postListingPath(HomiziRole.roommate)),
                      ),
                    ],
                  ),
                  const HzSectionLabel('Services'),
                  HzCardList(
                    children: [
                      HzRow(
                        rowKey: const Key('more-services'),
                        art: 'clean_help',
                        title: 'Home services',
                        subtitle: 'Cleaning, painting, movers and repairs',
                        onTap: () => context.push(RoutePaths.services),
                      ),
                      HzRow(
                        rowKey: const Key('more-my-services'),
                        art: 'db_bills',
                        title: 'My services',
                        subtitle: 'Requests you have sent',
                        onTap: () => context.push(RoutePaths.myServices),
                      ),
                      HzRow(
                        rowKey: const Key('more-residential'),
                        art: 'home_house',
                        title: 'Residential plans',
                        subtitle: 'Ask about a home plan',
                        onTap: () =>
                            context.push('${RoutePaths.plans}/residential'),
                      ),
                      HzRow(
                        rowKey: const Key('more-commercial'),
                        art: 'broker_agency',
                        title: 'Commercial plans',
                        subtitle: 'Ask about a workspace plan',
                        onTap: () =>
                            context.push('${RoutePaths.plans}/commercial'),
                      ),
                    ],
                  ),
                  const HzSectionLabel('Money and tools'),
                  HzCardList(
                    children: [
                      HzRow(
                        rowKey: const Key('more-tools'),
                        art: 'step_rules',
                        title: 'Rent tools',
                        subtitle: 'Agreement, receipts, rent split',
                        onTap: () => context.push(RoutePaths.tools),
                      ),
                      HzRow(
                        rowKey: const Key('more-payments'),
                        art: 'fee_one_month',
                        title: 'Payments',
                        subtitle: 'Plans, receipts and payment history',
                        onTap: () => context.push(RoutePaths.payments),
                      ),
                      HzRow(
                        rowKey: const Key('more-premium'),
                        art: 'scene_verified',
                        title: 'HOMIZI Premium',
                        subtitle: 'See who liked you, top placement',
                        onTap: () => context.push(RoutePaths.premium),
                      ),
                    ],
                  ),
                  const HzSectionLabel('Help and legal'),
                  HzCardList(
                    children: [
                      HzRow(
                        rowKey: const Key('more-help'),
                        art: 'scene_chat',
                        title: 'Help and safety',
                        subtitle: 'FAQs, report a problem, safety tips',
                        onTap: () => context.push(RoutePaths.help),
                      ),
                      HzRow(
                        rowKey: const Key('more-settings'),
                        art: 'work_home',
                        title: 'Settings',
                        subtitle: 'Language, privacy, account',
                        onTap: () => context.push(RoutePaths.settings),
                      ),
                      if (admin)
                        HzRow(
                          rowKey: const Key('more-admin'),
                          art: 'broker_individual',
                          title: 'HOMIZI admin',
                          subtitle:
                              'Every view, all the numbers, and posts as HOMIZI',
                          onTap: () => context.push(RoutePaths.adminHome),
                        ),
                      HzRow(
                        rowKey: const Key('more-about'),
                        art: 'splash_homes',
                        title: 'About HOMIZI',
                        subtitle: 'Terms, privacy policy, app version',
                        onTap: () => context.push(RoutePaths.about),
                      ),
                    ],
                  ),
                  const SizedBox(height: 26),
                  Text(
                    'HOMIZI',
                    textAlign: TextAlign.center,
                    style: Hz.display.copyWith(fontSize: 15),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    homiziText(
                      context,
                      'Homes and flatmates matched to how you live.',
                    ),
                    textAlign: TextAlign.center,
                    style: const TextStyle(fontSize: 12.5, color: Hz.muted),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// The top card: a HOMIZI picture, one line and the sign-in button. Signed
/// in, it opens the account instead.
class _AccountCard extends StatelessWidget {
  const _AccountCard({required this.signedIn});

  final bool signedIn;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(18, 18, 18, 18),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: const Color(0xFFF6E4D9)),
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFFFFF6F1), Colors.white],
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              const HzArt('role_home', size: 76),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text.rich(
                      TextSpan(
                        children: signedIn
                            ? [
                                TextSpan(
                                  text: '${homiziText(context, 'Your')} ',
                                ),
                                TextSpan(
                                  text: homiziText(context, 'account'),
                                  style: Hz.serif.copyWith(fontSize: 21),
                                ),
                              ]
                            : [
                                TextSpan(
                                  text: '${homiziText(context, 'Sign in to')} ',
                                ),
                                TextSpan(
                                  text: 'HOMIZI',
                                  style: Hz.serif.copyWith(fontSize: 21),
                                ),
                              ],
                      ),
                      style: Hz.display.copyWith(fontSize: 20, height: 1.2),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      homiziText(
                        context,
                        signedIn
                            ? 'Open your profile'
                            : 'Save homes, chat with owners and get matched.',
                      ),
                      style: const TextStyle(
                        fontSize: 13,
                        height: 1.4,
                        color: Hz.muted,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          HzCta(
            buttonKey: const Key('more-login'),
            label: signedIn ? 'Open my profile' : 'Login / Sign up',
            onPressed: () {
              if (signedIn) {
                context.push(RoutePaths.profileMe);
              } else {
                context.push(signInReturn(RoutePaths.more));
              }
            },
          ),
        ],
      ),
    );
  }
}
