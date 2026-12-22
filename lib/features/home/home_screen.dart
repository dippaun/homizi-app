import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:homizi/core/l10n/translate.dart';
import 'package:homizi/core/routing/account_prompt.dart';
import 'package:homizi/core/routing/route_paths.dart';
import 'package:homizi/core/theme/homizi_colors.dart';
import 'package:homizi/core/widgets/current_user_avatar.dart';
import 'package:homizi/core/widgets/glass_surface.dart';
import 'package:homizi/core/widgets/homizi_error_boundary.dart';
import 'package:homizi/core/widgets/homizi_home_bar.dart';
import 'package:homizi/features/admin/admin_preview.dart';
import 'package:homizi/features/admin/official_posts.dart';
import 'package:homizi/features/browse/browse_place.dart';
import 'package:homizi/features/home/home_kit.dart';
import 'package:homizi/features/home/home_role_section.dart';
import 'package:homizi/features/office/commute_reask.dart';
import 'package:homizi/features/owner/owner_dashboard_screen.dart';
import 'package:homizi/features/post_property/pg_owner_mode.dart';
import 'package:homizi/features/roles/flatmate_mode.dart';
import 'package:homizi/features/roles/role_provider.dart';
import 'package:homizi/features/roles/spec_role_flow.dart';
import 'package:homizi/features/roommates/roommate_home.dart';
import 'package:homizi/features/session/session_controller.dart';
import 'package:homizi/features/session/sign_in_source.dart';
import 'package:homizi/features/shell/min_touch.dart';
import 'package:homizi/ui/kit/kit.dart';

/// Phone-width column for the landing page on a wide web window.
const homeHubMaxWidth = 480.0;

const _gap = 12.0;
const _page = 16.0;

/// Landing home. Role homes stay on their own routes and in the menu.
class HomeScreen extends ConsumerWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final signedIn = ref.watch(signedInProvider);
    if (ref.watch(publishedNoticeProvider)) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!context.mounted) {
          return;
        }
        ref.read(publishedNoticeProvider.notifier).clear();
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(homiziText(context, 'Published'))),
        );
      });
    }
    final role = ref.watch(currentRoleProvider);
    final host = _hostHome(
      role,
      pgOwner: pgOwnerActive(ref.watch(pgOwnerModeProvider)),
    );
    // Signed-in seekers get the UI kit Home (Dec 2026). Visitors and hosts
    // keep the hub, drawn in the kit style below.
    if (signedIn && !host && (role == HomiziRole.tenant || role == null)) {
      return Align(
        alignment: Alignment.topCenter,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: homeHubMaxWidth),
          child: Scaffold(
            key: const Key('home-screen'),
            // The canvas Home sits on white; the flatmate Home keeps its own.
            backgroundColor: ref.watch(flatmateModeProvider)
                ? HomiziColors.soft
                : HomiziColors.white,
            body: HomiziErrorBoundary(
              child: SafeArea(
                bottom: false,
                // Looking for a flatmate only: a Home with roommate things
                // only (Homi House, open beds, roommates). No flats.
                child: ref.watch(flatmateModeProvider)
                    ? RoommateHome(
                        onNotifications: () => openAccountPath(
                          context,
                          ref.read(sessionProvider),
                          RoutePaths.notifications,
                        ),
                      )
                    : CommuteReaskTrigger(
                        child: KitHome(
                          signedIn: signedIn,
                          onNotifications: () => openAccountPath(
                            context,
                            ref.read(sessionProvider),
                            RoutePaths.notifications,
                          ),
                        ),
                      ),
              ),
            ),
          ),
        ),
      );
    }
    return Align(
      alignment: Alignment.topCenter,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: homeHubMaxWidth),
        child: Scaffold(
          key: const Key('home-screen'),
          backgroundColor: HomiziColors.soft,
          appBar: HomiziHomeBar(actions: [if (signedIn) const _NotifyButton()]),
          body: const HomiziErrorBoundary(child: _HomeBody()),
        ),
      ),
    );
  }
}

class _NotifyButton extends ConsumerWidget {
  const _NotifyButton();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return IconButton(
      key: const Key('home-notifications'),
      tooltip: homiziText(context, 'Notifications'),
      style: minTouchIconStyle(),
      onPressed: () => openAccountPath(
        context,
        ref.read(sessionProvider),
        RoutePaths.notifications,
      ),
      icon: const Icon(Icons.notifications_outlined),
    );
  }
}

class _HomeBody extends StatelessWidget {
  const _HomeBody();

  @override
  Widget build(BuildContext context) {
    return ListView(
      key: const Key('home-scroll'),
      padding: const EdgeInsets.only(bottom: 28),
      children: const [
        _HomeHeading(),
        AdminPreviewBanner(),
        OfficialPostsStrip(),
        _Hero(),
        SizedBox(height: 8),
        Padding(
          padding: EdgeInsets.symmetric(horizontal: _page),
          child: _ActionGrid(),
        ),
      ],
    );
  }
}

class _HomeHeading extends ConsumerWidget {
  const _HomeHeading();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final city = ref.watch(feedCityProvider).trim();
    final role = ref.watch(currentRoleProvider);
    final host = _hostHome(
      role,
      pgOwner: pgOwnerActive(ref.watch(pgOwnerModeProvider)),
    );
    final heading = host
        ? (city.isEmpty ? 'Your listings' : 'Your listings in')
        : (city.isEmpty ? 'Homes for you' : 'Homes for you in');
    return Padding(
      padding: const EdgeInsets.fromLTRB(_page, 4, 8, 8),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  homiziText(context, heading),
                  style: handoffLabel.copyWith(fontSize: 12),
                ),
                if (city.isNotEmpty)
                  Row(
                    children: [
                      const Icon(
                        Icons.location_on_outlined,
                        size: 18,
                        color: HomiziColors.accent,
                      ),
                      const SizedBox(width: 4),
                      Flexible(
                        child: Text(
                          city,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: handoffTitle.copyWith(fontSize: 20),
                        ),
                      ),
                    ],
                  ),
              ],
            ),
          ),
          // Hosts list homes and sharers fill a room; neither filters flats.
          if (!host && role != HomiziRole.roommate)
            HandoffPill(
              label: homiziText(context, 'Filters'),
              icon: Icons.tune,
              onTap: () => context.push(RoutePaths.searchStart),
            ),
        ],
      ),
    );
  }
}

class _Hero extends ConsumerWidget {
  const _Hero();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final host = _hostHome(
      ref.watch(currentRoleProvider),
      pgOwner: pgOwnerActive(ref.watch(pgOwnerModeProvider)),
    );
    if (host) {
      return const _HostHeader();
    }
    // UI kit (Dec 2026): big title on the page, then a rounded photo card.
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _HeroCopy(headingSize: 30, host: host),
          const SizedBox(height: 16),
          ClipRRect(
            borderRadius: BorderRadius.circular(24),
            child: const SizedBox(height: 170, child: _HeroPhoto()),
          ),
        ],
      ),
    );
  }
}

/// Warm living room, cover-fit on the right and faded into the page.
class _HeroPhoto extends StatelessWidget {
  const _HeroPhoto();

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: homiziText(context, 'Living room'),
      image: true,
      child: const _CoverPhoto(
        asset: 'assets/images/real/living_b.webp',
        alignment: Alignment(0.35, 0),
      ),
    );
  }
}

class _HeroCopy extends StatelessWidget {
  const _HeroCopy({required this.headingSize, required this.host});

  final double headingSize;
  final bool host;

  @override
  Widget build(BuildContext context) {
    final heading = TextStyle(
      fontFamily: 'PlusJakartaSans',
      fontSize: headingSize,
      height: 1.08,
      letterSpacing: -1,
      fontWeight: FontWeight.w800,
      color: HomiziColors.ink,
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          homiziText(context, host ? 'Host' : 'Search'),
          style: heading.copyWith(color: HomiziColors.accent, fontSize: 14),
        ),
        const SizedBox(height: 4),
        Text(
          homiziText(context, host ? 'Post your listing.' : 'Find a place.'),
          style: heading,
        ),
        const SizedBox(height: 2),
        Text(
          homiziText(
            context,
            host ? 'Reach verified tenants.' : 'Find your people.',
          ),
          style: heading.copyWith(
            color: HomiziColors.primary,
            fontStyle: FontStyle.italic,
          ),
        ),
        const SizedBox(height: 8),
        Text(
          homiziText(
            context,
            host
                ? 'List a room or a home you rent out.'
                : 'Rent smarter, live better.',
          ),
          style: const TextStyle(
            fontFamily: 'Inter',
            fontSize: 14,
            height: 1.3,
            fontWeight: FontWeight.w500,
            color: HomiziColors.muted,
          ),
        ),
      ],
    );
  }
}

class _HubAction {
  const _HubAction({
    required this.cardKey,
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.color,
    required this.path,
    this.image,
  });

  final Key cardKey;
  final IconData icon;
  final String title;
  final String subtitle;
  final Color color;
  final String path;
  final String? image;
}

const _actions = <_HubAction>[
  _HubAction(
    cardKey: Key('home-card-profile'),
    icon: Icons.verified_outlined,
    title: 'Create Your Profile',
    subtitle: 'Get verified and find genuine matches',
    color: HomiziColors.white,
    path: RoutePaths.profileCreate,
    image: 'assets/images/real/living.webp',
  ),
  _HubAction(
    cardKey: Key('home-card-post'),
    icon: Icons.home_work_outlined,
    title: 'Post Your Property',
    subtitle: 'List your property and reach verified tenants',
    color: HomiziColors.white,
    path: RoutePaths.postProperty,
    image: 'assets/images/real/exterior.webp',
  ),
  _HubAction(
    cardKey: Key('home-card-post-room'),
    icon: Icons.bedroom_parent_outlined,
    title: 'Post a room',
    subtitle: 'Share a room or the whole house you live in',
    color: HomiziColors.white,
    path: RoutePaths.postRoom,
    image: 'assets/images/real/bedroom.webp',
  ),
  _HubAction(
    cardKey: Key('home-card-roomie'),
    icon: Icons.groups_outlined,
    title: 'Find Your Roomie',
    subtitle: 'Connect with like-minded flatmates and search together',
    color: HomiziColors.white,
    path: RoutePaths.roommate,
    image: 'assets/images/real/people.webp',
  ),
  _HubAction(
    cardKey: Key('home-card-search'),
    icon: Icons.search,
    title: 'Search Properties',
    subtitle: 'Find your next home in your city',
    color: HomiziColors.white,
    path: RoutePaths.searchStart,
    image: 'assets/images/real/apartment.webp',
  ),
];

/// A tenant's "Post" tile: what they are looking for, not a room to share.
const _lookingForPlace = _HubAction(
  cardKey: Key('home-card-post'),
  icon: Icons.search_outlined,
  title: 'Looking for a place',
  subtitle: 'Post your budget and areas so hosts can find you',
  color: HomiziColors.white,
  path: '${RoutePaths.requirement}?kind=tenant',
  image: 'assets/images/real/exterior.webp',
);

/// Owner and PG owner shortcuts under Post your property (J5, L2).
const _ownerActions = <_HubAction>[
  _HubAction(
    cardKey: Key('home-card-top-tenants'),
    icon: Icons.people_outline,
    title: 'Top matching tenants',
    subtitle: 'People who fit your rules, best first',
    color: HomiziColors.white,
    path: RoutePaths.hostTopMatches,
  ),
  _HubAction(
    cardKey: Key('home-card-leads'),
    icon: Icons.chat_bubble_outline,
    title: 'Leads',
    subtitle: 'People who asked about your homes',
    color: HomiziColors.white,
    path: RoutePaths.hostLeads,
  ),
  _HubAction(
    cardKey: Key('home-card-visits'),
    icon: Icons.calendar_today_outlined,
    title: 'Visits',
    subtitle: 'Requested and booked viewings',
    color: HomiziColors.white,
    path: RoutePaths.hostVisits,
  ),
  _HubAction(
    cardKey: Key('home-card-host-priorities'),
    icon: Icons.tune,
    title: 'Preferred tenant profile',
    subtitle: 'Set who ranks first for your homes',
    color: HomiziColors.white,
    path: RoutePaths.hostPriorities,
  ),
];

/// Property partner shortcuts (K5).
const _brokerActions = <_HubAction>[
  _HubAction(
    cardKey: Key('home-card-briefs'),
    icon: Icons.description_outlined,
    title: 'Tenant briefs',
    subtitle: 'People looking in your areas',
    color: HomiziColors.white,
    path: RoutePaths.brokerBriefs,
  ),
  _HubAction(
    cardKey: Key('home-card-broker-listings'),
    icon: Icons.apartment_outlined,
    title: 'My listings',
    subtitle: 'Homes you posted for owners',
    color: HomiziColors.white,
    path: RoutePaths.brokerListings,
  ),
  _HubAction(
    cardKey: Key('home-card-leads'),
    icon: Icons.chat_bubble_outline,
    title: 'Leads',
    subtitle: 'People who asked about a listing',
    color: HomiziColors.white,
    path: RoutePaths.brokerLeads,
  ),
  _HubAction(
    cardKey: Key('home-card-visits'),
    icon: Icons.calendar_today_outlined,
    title: 'Visits',
    subtitle: 'Requested and booked viewings',
    color: HomiziColors.white,
    path: RoutePaths.brokerVisits,
  ),
];

/// Host, partner and PG owner header (J5, K5, L2): greeting, role and the
/// listing numbers in kit stat tiles.
class _HostHeader extends ConsumerWidget {
  const _HostHeader();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final role = ref.watch(currentRoleProvider);
    final pg = pgOwnerActive(ref.watch(pgOwnerModeProvider));
    final session = ref.watch(sessionProvider);
    final name = currentUserName(ref, session.contact).split(' ').first;
    final label = pg
        ? 'PG owner'
        : role == HomiziRole.broker
        ? 'Property partner'
        : 'Owner';
    final rows = ref.watch(ownerListingsProvider).asData?.value;
    final views = rows?.fold<int>(0, (sum, row) => sum + row.views) ?? 0;
    final interested =
        rows?.fold<int>(0, (sum, row) => sum + row.interests) ?? 0;
    final visits =
        rows?.fold<int>(0, (sum, row) => sum + row.visitRequests) ?? 0;
    final picture = pg
        ? 'assets/images/category/pgs.webp'
        : role == HomiziRole.broker
        ? 'assets/images/choice/broker_individual.webp'
        : 'assets/images/choice/home_house.webp';
    return Padding(
      key: const Key('home-host-header'),
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(28),
        child: DecoratedBox(
          decoration: const BoxDecoration(color: HomiziColors.ink),
          child: Stack(
            children: [
              const Positioned.fill(
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: RadialGradient(
                      center: Alignment.topRight,
                      radius: 1.1,
                      colors: [Color(0x73F75620), Color(0x00F75620)],
                    ),
                  ),
                ),
              ),
              Positioned(
                right: 6,
                top: 10,
                child: TweenAnimationBuilder<double>(
                  tween: Tween(begin: 0, end: 1),
                  duration: const Duration(milliseconds: 700),
                  curve: Curves.easeOutBack,
                  builder: (context, t, child) => Transform.translate(
                    offset: Offset(0, (1 - t) * 18),
                    child: Opacity(opacity: t.clamp(0.0, 1.0), child: child),
                  ),
                  child: Image.asset(
                    picture,
                    width: 128,
                    height: 108,
                    fit: BoxFit.contain,
                    excludeFromSemantics: true,
                    errorBuilder: (context, error, stack) =>
                        const SizedBox(width: 128, height: 108),
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(18, 18, 18, 16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Padding(
                      padding: const EdgeInsets.only(right: 120),
                      child: Text(
                        homiziText(
                          context,
                          '$label · ${rows == null ? 'loading your homes' : '${rows.length} ${rows.length == 1 ? 'listing' : 'listings'}'}',
                        ),
                        key: const Key('home-host-role'),
                        style: const TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w700,
                          letterSpacing: 0.3,
                          color: Color(0xFFFFB79C),
                        ),
                      ),
                    ),
                    const SizedBox(height: 4),
                    Padding(
                      padding: const EdgeInsets.only(right: 120),
                      child: Text(
                        '${homiziText(context, 'Hi')}, ${name.isEmpty ? homiziText(context, 'there') : name}',
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontFamily: 'PlusJakartaSans',
                          fontSize: 30,
                          height: 1.1,
                          letterSpacing: -1,
                          fontWeight: FontWeight.w800,
                          color: HomiziColors.white,
                        ),
                      ),
                    ),
                    const SizedBox(height: 28),
                    Row(
                      children: [
                        _HostStat(value: views, label: 'Views'),
                        const SizedBox(width: 8),
                        _HostStat(value: interested, label: 'Interested'),
                        const SizedBox(width: 8),
                        _HostStat(value: visits, label: 'Visits'),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// One number on the dark host card, counting up when it first shows.
class _HostStat extends StatelessWidget {
  const _HostStat({required this.value, required this.label});

  final int value;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Semantics(
        label: '$value ${homiziText(context, label)}',
        excludeSemantics: true,
        child: Container(
          padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
          decoration: BoxDecoration(
            color: const Color(0x1FFFFFFF),
            borderRadius: BorderRadius.circular(16),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              TweenAnimationBuilder<double>(
                tween: Tween(begin: 0, end: value.toDouble()),
                duration: const Duration(milliseconds: 900),
                curve: Curves.easeOutCubic,
                builder: (context, v, _) => Text(
                  '${v.round()}',
                  style: const TextStyle(
                    fontFamily: 'PlusJakartaSans',
                    fontWeight: FontWeight.w800,
                    fontSize: 22,
                    color: HomiziColors.white,
                  ),
                ),
              ),
              Text(
                homiziText(context, label),
                style: const TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: Color(0xC7FFFFFF),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

bool _hostHome(HomiziRole? role, {required bool pgOwner}) {
  return pgOwner || role == HomiziRole.host || role == HomiziRole.broker;
}

/// Slot that replaced the signed-in "Create Your Profile" tile.
///
/// Holds the role block: your listings for owners and brokers.
/// The block lives in home_role_section.dart.
class HomeCustomSection extends StatelessWidget {
  const HomeCustomSection({super.key});

  @override
  Widget build(BuildContext context) {
    return const KeyedSubtree(
      key: Key('home-custom-section'),
      child: HomeRoleSection(),
    );
  }
}

class _ActionGrid extends ConsumerWidget {
  const _ActionGrid();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final role = ref.watch(currentRoleProvider);
    final signedIn = ref.watch(signedInProvider);
    final host = _hostHome(
      role,
      pgOwner: pgOwnerActive(ref.watch(pgOwnerModeProvider)),
    );
    // Until the saved role loads, a signed-in account is a seeker, the same
    // as after sign-up, so Home shows the same cards every session.
    final seeker = role == HomiziRole.tenant || (signedIn && role == null);
    final actions = host
        ? [
            for (final action in _actions)
              if (action.path == RoutePaths.postProperty) action,
            ...(role == HomiziRole.broker ? _brokerActions : _ownerActions),
          ]
        : [
            for (final action in _actions)
              // A sharer posts a room; one card for that, not two.
              if ((action.path != RoutePaths.postProperty ||
                      role != HomiziRole.roommate) &&
                  (action.path != RoutePaths.profileCreate || !signedIn) &&
                  (action.path != RoutePaths.searchStart ||
                      (signedIn && seeker)) &&
                  (action.path != RoutePaths.postRoom ||
                      seeker ||
                      role == HomiziRole.roommate))
                if (action.path == RoutePaths.postProperty && seeker)
                  _lookingForPlace
                else
                  action,
          ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (signedIn) const HomeCustomSection(),
        // UI kit: one full-width card per action.
        for (var index = 0; index < actions.length; index++) ...[
          if (index > 0) const SizedBox(height: _gap),
          _ActionCard(action: actions[index]),
        ],
      ],
    );
  }
}

class _ActionCard extends StatelessWidget {
  const _ActionCard({required this.action});

  final _HubAction action;

  @override
  Widget build(BuildContext context) {
    final spoken = [
      homiziText(context, action.title),
      homiziText(context, action.subtitle),
    ].join('. ');
    // Posting is the orange banner from the kit; other actions are white
    // cards with an orange icon tile.
    final banner = action.path == RoutePaths.postProperty;
    final fg = banner ? HomiziColors.onPrimary : HomiziColors.ink;
    return DecoratedBox(
      decoration: banner
          ? BoxDecoration(
              borderRadius: BorderRadius.circular(22),
              gradient: const RadialGradient(
                center: Alignment.topRight,
                radius: 1.8,
                colors: [
                  HomiziColors.logoOrange,
                  HomiziColors.primary,
                  HomiziColors.brandRedOrange,
                ],
                stops: [0, 0.45, 1],
              ),
              boxShadow: [
                BoxShadow(
                  color: HomiziColors.primary.withValues(alpha: 0.35),
                  blurRadius: 24,
                  spreadRadius: -8,
                  offset: const Offset(0, 12),
                ),
              ],
            )
          : kitCardDecoration(),
      child: Material(
        color: HomiziColors.clear,
        borderRadius: BorderRadius.circular(22),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          key: action.cardKey,
          onTap: () => context.push(action.path),
          child: Semantics(
            button: true,
            label: spoken,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 16, 14, 16),
              child: Row(
                children: [
                  Container(
                    width: 48,
                    height: 48,
                    decoration: BoxDecoration(
                      color: banner
                          ? HomiziColors.white.withValues(alpha: 0.2)
                          : HomiziColors.primaryTint,
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: Icon(
                      action.icon,
                      size: 24,
                      color: banner
                          ? HomiziColors.onPrimary
                          : HomiziColors.primary,
                    ),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          homiziText(context, action.title),
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontFamily: 'PlusJakartaSans',
                            fontSize: 16,
                            height: 1.2,
                            fontWeight: FontWeight.w800,
                            color: fg,
                          ),
                        ),
                        const SizedBox(height: 3),
                        Text(
                          homiziText(context, action.subtitle),
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 13,
                            height: 1.35,
                            color: banner
                                ? HomiziColors.onPrimary
                                : HomiziColors.muted,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  ExcludeSemantics(
                    child: Icon(
                      Icons.chevron_right,
                      color: banner
                          ? HomiziColors.onPrimary
                          : HomiziColors.muted,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _CoverPhoto extends StatelessWidget {
  const _CoverPhoto({required this.asset, this.alignment = Alignment.center});

  final String asset;
  final Alignment alignment;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final logical = constraints.maxWidth.isFinite
            ? constraints.maxWidth
            : MediaQuery.sizeOf(context).width;
        final height = constraints.maxHeight.isFinite
            ? constraints.maxHeight
            : 180.0;
        if (!logical.isFinite || logical <= 0 || !height.isFinite) {
          return const ColoredBox(color: HomiziColors.mist);
        }
        final cacheWidth = (logical * MediaQuery.devicePixelRatioOf(context))
            .round()
            .clamp(64, 1600);
        return Image.asset(
          asset,
          fit: BoxFit.cover,
          alignment: alignment,
          width: double.infinity,
          height: double.infinity,
          cacheWidth: cacheWidth,
          excludeFromSemantics: true,
          gaplessPlayback: true,
          errorBuilder: (context, error, stackTrace) {
            return const ColoredBox(color: HomiziColors.mist);
          },
        );
      },
    );
  }
}
