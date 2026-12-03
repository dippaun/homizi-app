import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:homizi/core/l10n/translate.dart';
import 'package:homizi/core/routing/account_prompt.dart';
import 'package:homizi/core/routing/route_paths.dart';
import 'package:homizi/core/theme/homizi_colors.dart';
import 'package:homizi/core/widgets/homizi_error_boundary.dart';
import 'package:homizi/core/widgets/homizi_home_bar.dart';
import 'package:homizi/features/browse/browse_place.dart';
import 'package:homizi/features/discovery/discovery_controller.dart';
import 'package:homizi/features/discovery/flats_swipe_deck.dart';
import 'package:homizi/features/home/home_listing_deck.dart';
import 'package:homizi/features/session/session_controller.dart';
import 'package:homizi/features/session/sign_in_source.dart';
import 'package:homizi/features/shell/min_touch.dart';
import 'package:homizi/ui/kit/kit.dart';

/// Phone-width column for the landing page on a wide web window.
const homeHubMaxWidth = 480.0;

const _page = 16.0;

/// Landing home. Role homes stay on their own routes and in the menu.
class HomeScreen extends ConsumerWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final signedIn = ref.watch(signedInProvider);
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
    return const Column(
      key: Key('home-scroll'),
      children: [
        FadeUp(child: _HomeHeading()),
        Expanded(child: _RentalStrip()),
      ],
    );
  }
}

class _HomeHeading extends ConsumerWidget {
  const _HomeHeading();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final city = ref.watch(feedCityProvider).trim();
    return Padding(
      padding: const EdgeInsets.fromLTRB(_page, 4, 8, 8),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  homiziText(
                    context,
                    city.isEmpty ? 'Homes for you' : 'Homes for you in',
                  ),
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

class _RentalStrip extends ConsumerWidget {
  const _RentalStrip();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final discovery = ref.watch(discoveryProvider);
    final listings = homeSwipeListings(ref.watch(locatedListingsProvider));
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (discovery.sample)
          const Padding(
            padding: EdgeInsets.only(bottom: 8),
            child: _SampleTag(key: Key('home-sample-tag')),
          ),
        FadeUp(
          delay: const Duration(milliseconds: 60),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  homiziText(context, 'Explore rentals'),
                  style: const TextStyle(
                    fontFamily: 'PlusJakartaSans',
                    fontSize: 20,
                    fontWeight: FontWeight.w800,
                    color: HomiziColors.ink,
                  ),
                ),
              ),
              TextButton(
                key: const Key('home-see-all'),
                onPressed: () => context.push(RoutePaths.flats),
                child: Text(
                  homiziText(context, 'See all >'),
                  style: const TextStyle(
                    fontFamily: 'Inter',
                    color: HomiziColors.accent,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 8),
        Expanded(
          key: const Key('home-rentals'),
          child: FlatsSwipeDeck(
            listings: listings,
            returnPath: RoutePaths.home,
            cardKey: const Key('home-flats-card'),
            surfaceKey: const Key('home-flats-surface'),
            hintKey: const Key('home-flats-hint'),
          ),
        ),
      ],
    );
  }
}

class _SampleTag extends StatelessWidget {
  const _SampleTag({super.key});

  @override
  Widget build(BuildContext context) {
    return Align(
      alignment: Alignment.centerLeft,
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: HomiziColors.accentWash,
          borderRadius: BorderRadius.circular(999),
        ),
        child: const Padding(
          padding: EdgeInsets.symmetric(horizontal: 10, vertical: 4),
          child: Text(
            'Sample',
            style: TextStyle(
              fontFamily: 'Inter',
              fontWeight: FontWeight.w700,
              color: HomiziColors.ink,
            ),
          ),
        ),
      ),
    );
  }
}
