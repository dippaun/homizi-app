import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:homizi/core/l10n/translate.dart';
import 'package:homizi/core/theme/homizi_colors.dart';
import 'package:homizi/core/widgets/state_views.dart';
import 'package:homizi/features/owner/listing_stats_chart.dart';
import 'package:homizi/features/owner/owner_dashboard_screen.dart';
import 'package:homizi/features/owner/owner_gateway.dart';
import 'package:homizi/features/owner/owner_models.dart';
import 'package:homizi/features/owner/owner_providers.dart';
import 'package:homizi/features/owner/owner_rules.dart';
import 'package:homizi/ui/kit/kit.dart';

final listingStatsProvider = FutureProvider.autoDispose
    .family<ListingStats, String>((ref, propertyId) {
      return ref.watch(ownerGatewayProvider).stats(propertyId);
    });

class ListingStatsScreen extends ConsumerStatefulWidget {
  const ListingStatsScreen({required this.propertyId, super.key});

  final String propertyId;

  @override
  ConsumerState<ListingStatsScreen> createState() => _ListingStatsScreenState();
}

class _ListingStatsScreenState extends ConsumerState<ListingStatsScreen> {
  var _days = 7;

  @override
  Widget build(BuildContext context) {
    final stats = ref.watch(listingStatsProvider(widget.propertyId));
    final listings = ref.watch(ownerListingsProvider);
    final title = listings.maybeWhen(
      data: (rows) {
        for (final row in rows) {
          if (row.id == widget.propertyId && row.title.trim().isNotEmpty) {
            return row.title.trim();
          }
        }
        return 'Listing performance';
      },
      orElse: () => 'Listing performance',
    );
    return HandoffScaffold(
      scaffoldKey: const Key('listing-stats-screen'),
      bar: HandoffBar(title: title, onBack: () => handoffLeave(context)),
      body: stats.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (error, stack) => Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  homiziText(
                    context,
                    error is OwnerFailure
                        ? error.message
                        : 'Stats did not load.',
                  ),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 12),
                FilledButton(
                  onPressed: () =>
                      ref.invalidate(listingStatsProvider(widget.propertyId)),
                  child: Text(homiziText(context, 'Try again')),
                ),
              ],
            ),
          ),
        ),
        data: (data) {
          final window = trailingDays(data.days, _days);
          final peak = window.fold<int>(
            0,
            (max, day) => day.views > max ? day.views : max,
          );
          // Nothing has happened on this home yet: say so plainly instead
          // of an empty chart.
          final quiet =
              data.viewsFor(_days) == 0 &&
              data.saves == 0 &&
              data.interests == 0 &&
              data.visitRequests == 0;
          return ListView(
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 24),
            children: [
              Row(
                children: [
                  Expanded(
                    child: HandoffStat(
                      value: '${data.viewsFor(_days)}',
                      label: 'Views',
                      meaning: IconTileMeaning.chat,
                      icon: Icons.visibility_outlined,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: HandoffStat(
                      value: '${data.interests}',
                      label: 'Interested',
                      meaning: IconTileMeaning.likes,
                      icon: Icons.favorite_border,
                      tone: HandoffTone.roommate,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: HandoffStat(
                      value: '${data.visitRequests}',
                      label: 'Visits',
                      meaning: IconTileMeaning.safety,
                      icon: Icons.calendar_today_outlined,
                      tone: HandoffTone.success,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              HandoffTabs(
                labels: const ['7 days', '30 days'],
                index: _days == 30 ? 1 : 0,
                onChanged: (index) =>
                    setState(() => _days = index == 1 ? 30 : 7),
              ),
              const SizedBox(height: 12),
              Text(
                homiziText(context, '${data.viewsFor(_days)} views'),
                style: handoffHeadline.copyWith(fontSize: 22),
              ),
              const SizedBox(height: 12),
              if (window.isNotEmpty && peak > 0)
                HandoffSection(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        _days == 7 ? 'Views this week' : 'Views',
                        style: handoffSectionTitle,
                      ),
                      const SizedBox(height: 12),
                      SizedBox(
                        height: 120,
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.end,
                          children: [
                            for (var i = 0; i < window.length; i++)
                              Expanded(
                                child: Padding(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 3,
                                  ),
                                  child: Column(
                                    mainAxisAlignment: MainAxisAlignment.end,
                                    children: [
                                      if (window[i].views > 0)
                                        HandoffGrow(
                                          delay: Duration(milliseconds: 60 * i),
                                          child: Container(
                                            height:
                                                96 * (window[i].views / peak),
                                            decoration: BoxDecoration(
                                              color: i == window.length - 1
                                                  ? HomiziColors.accent
                                                  : HomiziColors.primaryTint,
                                              borderRadius:
                                                  const BorderRadius.vertical(
                                                    top: Radius.circular(6),
                                                  ),
                                            ),
                                          ),
                                        ),
                                      const SizedBox(height: 6),
                                      Text(
                                        _weekday(window[i].day),
                                        style: handoffLabel.copyWith(
                                          fontSize: 11,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              const SizedBox(height: 12),
              if (quiet)
                const EmptyState(
                  key: Key('listing-stats-empty'),
                  title: 'No views yet',
                  message:
                      'Counts start as soon as seekers in your city open this home.',
                )
              else ...[
                ListingStatsChart(days: window),
                const SizedBox(height: 16),
                _StatTile(label: '${data.saves} saves'),
                _StatTile(label: '${data.interests} interests'),
                _StatTile(label: '${data.visitRequests} visit requests'),
              ],
            ],
          );
        },
      ),
    );
  }
}

String _weekday(DateTime day) {
  const letters = ['M', 'T', 'W', 'T', 'F', 'S', 'S'];
  return letters[day.weekday - 1];
}

class _StatTile extends StatelessWidget {
  const _StatTile({required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    return ListTile(
      contentPadding: EdgeInsets.zero,
      leading: const Icon(Icons.insights_outlined, color: HomiziColors.accent),
      title: Text(homiziText(context, label)),
    );
  }
}
