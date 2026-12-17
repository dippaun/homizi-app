import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:homizi/core/backend/registration_repository.dart';
import 'package:homizi/core/config/app_config_provider.dart';
import 'package:homizi/core/ids/uuid_id.dart';
import 'package:homizi/core/l10n/translate.dart';
import 'package:homizi/core/routing/route_paths.dart';
import 'package:homizi/core/theme/homizi_colors.dart';
import 'package:homizi/core/widgets/glass_surface.dart';
import 'package:homizi/core/widgets/listing_widgets.dart';
import 'package:homizi/features/account/account_providers.dart';
import 'package:homizi/features/activity/activity_chip.dart';
import 'package:homizi/features/browse/browse_place.dart';
import 'package:homizi/features/fit/fit_providers.dart';
import 'package:homizi/features/home/home_kit.dart';
import 'package:homizi/features/session/sign_in_source.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// Today's best pick from the server's my_best_pick(): the best two-way fit
/// in the viewer's city. The app never picks or scores; the card's match %
/// still comes from flat_fit / flatmate_fit.
class BestPick {
  const BestPick({
    required this.kind,
    required this.target,
    required this.title,
    this.locality,
    this.city,
  });

  /// 'listing' or 'flatmate'.
  final String kind;
  final String target;
  final String title;
  final String? locality;
  final String? city;

  bool get isListing => kind == 'listing';
}

BestPick? bestPickFromRpc(Object? raw) {
  final row = raw is List && raw.isNotEmpty ? raw.first : raw;
  if (row is! Map) {
    return null;
  }
  final kind = row['kind'];
  final target = row['target'];
  if (kind is! String ||
      (kind != 'listing' && kind != 'flatmate') ||
      target is! String ||
      !isUuid(target)) {
    return null;
  }
  String? text(Object? value) =>
      value is String && value.trim().isNotEmpty ? value.trim() : null;
  return BestPick(
    kind: kind,
    target: target,
    title: text(row['title']) ?? '',
    locality: text(row['locality']),
    city: text(row['city']),
  );
}

abstract interface class BestPickClient {
  Future<BestPick?> today();
}

class EmptyBestPickClient implements BestPickClient {
  const EmptyBestPickClient();

  @override
  Future<BestPick?> today() async => null;
}

class SupabaseBestPickClient implements BestPickClient {
  const SupabaseBestPickClient(this._client);

  final SupabaseClient _client;

  @override
  Future<BestPick?> today() async {
    try {
      return bestPickFromRpc(await _client.rpc<dynamic>('my_best_pick'));
    } on Object {
      // A database without my_best_pick simply shows no pick.
      return null;
    }
  }
}

final bestPickClientProvider = Provider<BestPickClient>((ref) {
  final config = ref.watch(appConfigProvider);
  final forceDemo = ref.watch(forceDemoModeProvider);
  final signedIn = ref.watch(signedInProvider);
  if (!config.connectsToSupabase || forceDemo || !signedIn) {
    return const EmptyBestPickClient();
  }
  return SupabaseBestPickClient(Supabase.instance.client);
});

/// Saved profile photo of the person picked for today, from member_profile.
final bestPickFaceProvider = FutureProvider.family<String?, String>((
  ref,
  userId,
) async {
  final faces = await RegistrationRepository.faces([userId]);
  final avatar = faces[userId]?.avatar?.trim() ?? '';
  return avatar.isEmpty ? null : avatar;
});

final bestPickProvider = FutureProvider<BestPick?>((ref) {
  ref.watch(fitEpochProvider);
  return ref.watch(bestPickClientProvider).today();
});

/// First card on Home. Hidden when there is no pick, or when the picked home
/// is not in the homes loaded for the viewer's city.
class TodaysBestPick extends ConsumerWidget {
  const TodaysBestPick({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final pick = ref.watch(bestPickProvider).asData?.value;
    Widget? body;
    if (pick != null && pick.isListing) {
      final listing = ref
          .watch(locatedListingsProvider)
          .where((l) => l.id == pick.target)
          .firstOrNull;
      if (listing != null) {
        body = KitListingCard(listing: listing);
      }
    } else if (pick != null) {
      body = _PersonPick(pick: pick);
    }
    return AnimatedSize(
      duration: const Duration(milliseconds: 280),
      curve: Curves.easeOutCubic,
      child: AnimatedSwitcher(
        duration: const Duration(milliseconds: 320),
        child: body == null
            ? const SizedBox(width: double.infinity)
            : Padding(
                key: Key('home-best-pick-${pick!.target}'),
                padding: const EdgeInsets.only(bottom: 20),
                child: DecoratedBox(
                  key: const Key('home-best-pick'),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(28),
                    gradient: const LinearGradient(
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                      colors: [HomiziColors.primaryTint, HomiziColors.white],
                    ),
                    border: Border.all(color: HomiziColors.line),
                  ),
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(12, 12, 12, 12),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        _PickHeading(person: !pick.isListing),
                        const SizedBox(height: 12),
                        body,
                      ],
                    ),
                  ),
                ),
              ),
      ),
    );
  }
}

class _PickHeading extends StatelessWidget {
  const _PickHeading({required this.person});

  final bool person;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Container(
          width: 36,
          height: 36,
          decoration: const BoxDecoration(
            shape: BoxShape.circle,
            gradient: LinearGradient(
              colors: [HomiziColors.logoOrange, HomiziColors.primary],
            ),
          ),
          child: const Icon(
            Icons.auto_awesome,
            size: 20,
            color: HomiziColors.onPrimary,
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                homiziText(context, "Today's best pick"),
                style: const TextStyle(
                  fontFamily: 'PlusJakartaSans',
                  fontSize: 16,
                  fontWeight: FontWeight.w800,
                  color: HomiziColors.ink,
                ),
              ),
              Text(
                homiziText(
                  context,
                  person
                      ? 'A good fit both ways, from your answers and theirs'
                      : 'A good fit both ways, from your answers and the home\'s rules',
                ),
                style: const TextStyle(fontSize: 12, color: HomiziColors.muted),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _PersonPick extends ConsumerWidget {
  const _PersonPick({required this.pick});

  final BestPick pick;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final photo = ref.watch(bestPickFaceProvider(pick.target)).asData?.value;
    final name = pick.title.isEmpty
        ? homiziText(context, 'Flatmate')
        : pick.title;
    return DecoratedBox(
      decoration: kitCardDecoration(),
      child: Material(
        color: HomiziColors.clear,
        borderRadius: BorderRadius.circular(22),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          key: Key('home-best-pick-person-${pick.target}'),
          onTap: () =>
              unawaited(context.push(RoutePaths.roommatePerson(pick.target))),
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Row(
              children: [
                PersonPhoto(name: name, photoRef: photo, diameter: 56),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontFamily: 'PlusJakartaSans',
                          fontSize: 16,
                          fontWeight: FontWeight.w800,
                          color: HomiziColors.ink,
                        ),
                      ),
                      if (pick.city != null)
                        Row(
                          children: [
                            const Icon(
                              Icons.location_on_outlined,
                              size: 14,
                              color: HomiziColors.accent,
                            ),
                            const SizedBox(width: 2),
                            Flexible(
                              child: Text(
                                pick.city!,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontSize: 12.5,
                                  color: HomiziColors.muted,
                                ),
                              ),
                            ),
                          ],
                        ),
                      const SizedBox(height: 4),
                      PersonActivityChip(userId: pick.target),
                    ],
                  ),
                ),
                const Icon(Icons.chevron_right, color: HomiziColors.inkSoft),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
