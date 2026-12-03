import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:homizi/core/format/inr.dart';
import 'package:homizi/core/l10n/translate.dart';
import 'package:homizi/core/routing/route_paths.dart';
import 'package:homizi/core/widgets/listing_widgets.dart';
import 'package:homizi/core/widgets/state_views.dart';
import 'package:homizi/features/browse/browse_place.dart';
import 'package:homizi/features/chat/open_profile_chat.dart';
import 'package:homizi/features/likes/social_graph_controller.dart';
import 'package:homizi/features/likes/social_snapshot.dart';
import 'package:homizi/features/profile/domain/profile_activity.dart';
import 'package:homizi/features/profile/profile_hub_gateway.dart';
import 'package:homizi/features/profile/profile_hub_providers.dart';
import 'package:homizi/ui/kit/kit.dart';

/// Inquiries counted on the profile stats row.
///
/// The list is the same request rows [ProfileActivity] already loads. There
/// is no separate inquiries screen elsewhere.
class ProfileInquiriesScreen extends ConsumerStatefulWidget {
  const ProfileInquiriesScreen({super.key});

  @override
  ConsumerState<ProfileInquiriesScreen> createState() =>
      _ProfileInquiriesScreenState();
}

class _ProfileInquiriesScreenState
    extends ConsumerState<ProfileInquiriesScreen> {
  ProfileActivity? _activity;
  String? _error;
  var _loading = true;

  @override
  void initState() {
    super.initState();
    unawaited(_load());
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final activity = await ref.read(profileHubGatewayProvider).loadActivity();
      if (!mounted) {
        return;
      }
      setState(() {
        _activity = activity;
        _loading = false;
      });
    } on ProfileHubFailure catch (error) {
      if (!mounted) {
        return;
      }
      setState(() {
        _error = error.message;
        _loading = false;
      });
    } on Object {
      if (!mounted) {
        return;
      }
      setState(() {
        _error = 'Inquiries did not load.';
        _loading = false;
      });
    }
  }

  Widget _incoming(BuildContext context, WidgetRef ref, SocialSnapshot graph) {
    final city = ref.watch(feedCityProvider);
    final rows = graph.incomingInterests(city);
    return HandoffScaffold(
      scaffoldKey: const Key('profile-inquiries-screen'),
      bar: HandoffBar(
        title: homiziText(context, 'Who asked about you'),
        onBack: () => handoffLeave(context),
      ),
      body: rows.isEmpty
          ? const EmptyState(
              title: 'No inquiries yet',
              message:
                  'When someone likes you or a home you listed, it shows up here.',
            )
          : ListView(
              padding: const EdgeInsets.fromLTRB(16, 14, 16, 24),
              children: [
                Text(
                  homiziText(
                    context,
                    'People in your city who said they are interested.',
                  ),
                  style: handoffLabel,
                ),
                const SizedBox(height: 12),
                HandoffRowGroup(
                  children: [
                    for (var index = 0; index < rows.length; index++)
                      HandoffRow(
                        rowKey: Key('profile-inquiry-$index'),
                        title: rows[index].person.name,
                        subtitle: rows[index].home == null
                            ? 'Liked your profile'
                            : rows[index].home!.title,
                        leading: PersonPhoto(
                          name: rows[index].person.name,
                          photoRef: rows[index].person.photoRef,
                          diameter: 40,
                        ),
                        trailing: IconButton(
                          key: Key('profile-inquiry-message-$index'),
                          tooltip: homiziText(context, 'Message'),
                          onPressed: () => unawaited(
                            openProfileChat(
                              context,
                              ref,
                              otherUserId: rows[index].person.id,
                              name: rows[index].person.name,
                              avatarUrl: rows[index].person.photoRef,
                              listingId: rows[index].home?.id,
                              listingTitle: rows[index].home?.title,
                              profilePath: RoutePaths.roommatePerson(
                                rows[index].person.id,
                              ),
                            ),
                          ),
                          icon: const Icon(Icons.chat_bubble_outline),
                        ),
                        onTap: () {
                          final home = rows[index].home;
                          if (home != null) {
                            context.push(RoutePaths.listing(home.id));
                            return;
                          }
                          context.push(
                            RoutePaths.roommatePerson(rows[index].person.id),
                          );
                        },
                        divider: index < rows.length - 1,
                      ),
                  ],
                ),
              ],
            ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final graph = ref.watch(socialGraphProvider).asData?.value;
    if (graph != null && graph.live) {
      return _incoming(context, ref, graph);
    }
    final activity = _activity;
    final requests = [
      for (final request in activity?.requests ?? const <ActivityRequest>[])
        if (request.city.trim().isNotEmpty) request,
    ];
    return HandoffScaffold(
      scaffoldKey: const Key('profile-inquiries-screen'),
      bar: HandoffBar(
        title: homiziText(context, 'Who asked about you'),
        onBack: () => handoffLeave(context),
      ),
      body: _loading
          ? const LoadingState(message: 'Opening inquiries…')
          : _error != null
          ? ErrorState(
              title: 'Inquiries did not load',
              message: _error!,
              onRetry: () => unawaited(_load()),
            )
          : requests.isEmpty
          ? const EmptyState(
              title: 'No inquiries yet',
              message:
                  'When someone asks about a home, or you send a request, it shows up here.',
            )
          : ListView(
              padding: const EdgeInsets.fromLTRB(16, 14, 16, 24),
              children: [
                Text(
                  homiziText(
                    context,
                    'Owners and flatmates who opened your profile or asked about you.',
                  ),
                  style: handoffLabel,
                ),
                const SizedBox(height: 12),
                HandoffRowGroup(
                  children: [
                    for (var index = 0; index < requests.length; index++)
                      HandoffRow(
                        rowKey: Key('profile-inquiry-$index'),
                        title: requests[index].city.trim(),
                        subtitle:
                            '${formatInr(requests[index].budgetMinInr)} – ${formatInr(requests[index].budgetMaxInr)}',
                        leading: const IconTile(
                          icon: Icons.mail_outline,
                          meaning: IconTileMeaning.chat,
                          label: 'Inquiry',
                        ),
                        divider: index < requests.length - 1,
                      ),
                  ],
                ),
              ],
            ),
    );
  }
}
