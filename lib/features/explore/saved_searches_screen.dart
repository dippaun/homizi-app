import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:homizi/core/l10n/translate.dart';
import 'package:homizi/core/routing/route_paths.dart';
import 'package:homizi/core/theme/homizi_colors.dart';
import 'package:homizi/core/widgets/homizi_back.dart';
import 'package:homizi/core/widgets/state_views.dart';
import 'package:homizi/features/discovery/feed_controller.dart';
import 'package:homizi/features/explore/explore_providers.dart';
import 'package:homizi/features/explore/saved_search.dart';
import 'package:homizi/ui/kit/kit.dart';

class SavedSearchesScreen extends ConsumerWidget {
  const SavedSearchesScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final saved = ref.watch(savedSearchesProvider);
    return HandoffScaffold(
      bar: HandoffBar(
        title: homiziText(context, 'Saved searches'),
        leading: const HomiziBackButton(),
      ),
      body: saved.when(
        loading: () => const LoadingState(message: 'Opening saved searches…'),
        error: (error, stackTrace) => ErrorState(
          title: 'Could not load saved searches',
          message: '$error',
          onRetry: () => ref.invalidate(savedSearchesProvider),
        ),
        data: (items) {
          if (items.isEmpty) {
            return const EmptyState(
              title: 'No saved searches yet',
              message:
                  'Save a search from Explore and new homes will be counted here.',
            );
          }
          return HandoffPage(
            children: [
              HandoffSection(
                padding: EdgeInsets.zero,
                child: Column(
                  children: [
                    for (var index = 0; index < items.length; index++)
                      _SavedSearchTile(
                        search: items[index],
                        last: index == items.length - 1,
                      ),
                  ],
                ),
              ),
              HandoffSecondaryCta(
                label: homiziText(context, 'Save the current search'),
                onPressed: () => context.go(RoutePaths.explore),
              ),
            ],
          );
        },
      ),
    );
  }
}

class _SavedSearchTile extends ConsumerWidget {
  const _SavedSearchTile({required this.search, required this.last});

  final SavedSearch search;
  final bool last;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final place = [
      if (search.locality != null) search.locality,
      if (search.city != null) search.city,
    ].whereType<String>().join(', ');
    return HandoffRow(
      rowKey: Key('saved-search-${search.id}'),
      title: homiziText(context, search.label),
      subtitle: place,
      divider: !last,
      leading: const IconTile(
        icon: Icons.notifications_none,
        meaning: IconTileMeaning.alerts,
        label: 'Saved search',
      ),
      onTap: () {
        ref.read(listingFilterProvider.notifier).replace(search.filters);
        context.go(RoutePaths.explore);
      },
      trailing: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          if (search.newCount > 0)
            Text(
              key: Key('saved-search-new-${search.id}'),
              homiziText(context, '${search.newCount} new'),
              style: handoffLabel.copyWith(
                color: HomiziColors.accent,
                fontWeight: FontWeight.w700,
              ),
            )
          else
            Text(
              homiziText(context, 'No new'),
              style: handoffLabel.copyWith(fontSize: 12.5),
            ),
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              IconButton(
                tooltip: homiziText(context, 'Mark checked'),
                onPressed: () => unawaited(_checked(ref)),
                icon: const Icon(Icons.done_all, size: 18),
              ),
              IconButton(
                tooltip: homiziText(context, 'Delete search'),
                onPressed: () => unawaited(_delete(ref)),
                icon: const Icon(Icons.delete_outline, size: 18),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Future<void> _checked(WidgetRef ref) async {
    await ref.read(exploreGatewayProvider).markSearchChecked(search.id);
    ref.invalidate(savedSearchesProvider);
  }

  Future<void> _delete(WidgetRef ref) async {
    await ref.read(exploreGatewayProvider).deleteSavedSearch(search.id);
    ref.invalidate(savedSearchesProvider);
  }
}
