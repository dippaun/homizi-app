import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:homizi/core/config/app_config_provider.dart';
import 'package:homizi/core/format/inr.dart';
import 'package:homizi/core/ids/uuid_id.dart';
import 'package:homizi/core/l10n/translate.dart';
import 'package:homizi/core/routing/route_paths.dart';
import 'package:homizi/features/account/account_providers.dart';
import 'package:homizi/features/chat/open_profile_chat.dart';
import 'package:homizi/features/session/session_controller.dart';
import 'package:homizi/ui/design/hz.dart';
import 'package:homizi/ui/design/hz_owner.dart';
import 'package:homizi/ui/design/hz_social.dart';
import 'package:homizi/ui/kit/kit.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// A published seeker whose preferences include a PG or a shared room.
class PgSeeker {
  const PgSeeker({
    required this.userId,
    required this.name,
    required this.city,
    required this.looking,
    required this.budget,
  });

  final String userId;
  final String name;
  final String city;
  final String looking;
  final String budget;
}

bool requirementWantsPg(Map<String, dynamic> row) {
  bool has(Object? value, Set<String> needles) {
    if (value is List) {
      return value.any((item) => needles.contains('$item'));
    }
    return needles.contains('$value');
  }

  const types = {'pg', 'shared_room'};
  const rooms = {'shared', 'shared_room', 'pg'};
  return has(row['property_types'], types) || has(row['room_type'], rooms);
}

PgSeeker? pgSeekerFromRows({
  required Map<String, dynamic> requirement,
  required Map<String, dynamic> profile,
}) {
  final id = profile['user_id']?.toString() ?? '';
  if (!isUuid(id)) {
    return null;
  }
  final min = _money(requirement['budget_min_inr']);
  final max = _money(requirement['budget_max_inr']);
  final budget = min == null && max == null
      ? 'Budget not set'
      : min != null && max != null
      ? '${formatInr(min)}–${formatInr(max)}'
      : max != null
      ? 'Up to ${formatInr(max)}'
      : 'From ${formatInr(min!)}';
  final looking = _looking(requirement);
  return PgSeeker(
    userId: id,
    name: _text(profile['public_name'] ?? profile['display_name'], 'Tenant'),
    city: _text(requirement['city'], ''),
    looking: looking,
    budget: budget,
  );
}

final pgSeekersProvider = FutureProvider<List<PgSeeker>>((ref) async {
  final config = ref.watch(appConfigProvider);
  final session = ref.watch(sessionProvider);
  final self = session.userId;
  if (!config.connectsToSupabase ||
      ref.watch(forceDemoModeProvider) ||
      self == null ||
      !isUuid(self)) {
    return const [];
  }
  // The server decides who a PG owner may see: same city as their published
  // PGs (else their profile city), never someone hidden from hosts or
  // blocked. Never read the seeker table directly.
  final List<dynamic> rows;
  try {
    final raw = await Supabase.instance.client.rpc<dynamic>(
      'host_live_seekers',
    );
    rows = raw is List ? raw : const [];
  } on Object catch (error) {
    debugPrint('host_live_seekers: $error');
    return const [];
  }
  return pgSeekersFromHostRows(rows, self: self);
});

/// PG seekers from `host_live_seekers` rows: only people whose search
/// includes a PG or a shared room, once each, never [self].
List<PgSeeker> pgSeekersFromHostRows(
  List<dynamic> rows, {
  required String self,
}) {
  final seen = <String>{};
  final out = <PgSeeker>[];
  for (final raw in rows) {
    if (raw is! Map) {
      continue;
    }
    final row = Map<String, dynamic>.from(raw);
    final id = row['user_id']?.toString() ?? '';
    if (id == self || !isUuid(id) || !requirementWantsPg(row)) {
      continue;
    }
    if (!seen.add(id)) {
      continue;
    }
    final seeker = pgSeekerFromRows(requirement: row, profile: row);
    if (seeker != null) {
      out.add(seeker);
    }
  }
  return out;
}

/// Pushed from My PG: people looking for a PG, with one Back.
class PgSeekersScreen extends StatelessWidget {
  const PgSeekersScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      key: const Key('pg-seekers-screen'),
      backgroundColor: Colors.white,
      body: SafeArea(
        bottom: false,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            HzTitleBar(
              plain: 'PG',
              italic: 'seekers',
              subtitle: 'People looking for a PG near you',
              onBack: () => handoffLeave(context),
            ),
            const Expanded(child: PgSeekerHome()),
          ],
        ),
      ),
    );
  }
}

/// Real seekers for a PG owner, then an empty state.
class PgSeekerHome extends ConsumerWidget {
  const PgSeekerHome({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final seekers = ref.watch(pgSeekersProvider);
    void addPg() => context.push('${RoutePaths.postPg}?list=1');
    return ListView(
      key: const Key('pg-seeker-home'),
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 110),
      children: [
        Text(
          homiziText(
            context,
            'Seekers in your city whose preferences include a PG or a shared room.',
          ),
          style: const TextStyle(color: Hz.muted, fontSize: 13, height: 1.4),
        ),
        const SizedBox(height: 14),
        seekers.when(
          loading: () => const Padding(
            padding: EdgeInsets.symmetric(vertical: 24),
            child: Center(child: CircularProgressIndicator()),
          ),
          error: (error, stack) => const HzEmptyLine(
            'Check the connection and open this page again.',
            key: Key('pg-seeker-empty'),
            art: 'live_any',
            title: 'Seekers did not load',
          ),
          data: (rows) {
            if (rows.isEmpty) {
              return HzEmptyPage(
                key: const Key('pg-seeker-empty'),
                art: 'home_pg',
                badge: 'Seekers looking near you',
                title: 'No PG seekers',
                italic: 'yet',
                body:
                    'When someone in your city looks for a PG or a shared room, they show up here.',
                steps: const [
                  ('step_photo', 'Add photos', 'Rooms and meals'),
                  ('fee_fixed', 'Set rent', 'Per bed'),
                  ('live_any', 'Get seen', 'By seekers near you'),
                ],
                cta: 'Add your PG',
                ctaKey: const Key('pg-add'),
                onCta: addPg,
                footnote: 'Free to list · verified seekers only',
              );
            }
            return Column(
              children: [
                for (var i = 0; i < rows.length; i++)
                  _SeekerCard(seeker: rows[i], index: i),
                const SizedBox(height: 6),
                HzCta(
                  buttonKey: const Key('pg-add'),
                  label: 'Add your PG',
                  onPressed: addPg,
                ),
              ],
            );
          },
        ),
      ],
    );
  }
}

class _SeekerCard extends ConsumerWidget {
  const _SeekerCard({required this.seeker, required this.index});

  final PgSeeker seeker;
  final int index;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(14),
      decoration: Hz.card(),
      child: Row(
        children: [
          HzRing(photo: '', name: seeker.name, size: 52),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  seeker.name,
                  key: Key('pg-seeker-${seeker.userId}'),
                  style: Hz.display.copyWith(fontSize: 16, letterSpacing: 0),
                ),
                Text(
                  [
                    seeker.looking,
                    if (seeker.city.isNotEmpty) seeker.city,
                  ].join(' · '),
                  style: const TextStyle(fontSize: 12.5, color: Hz.muted),
                ),
                const SizedBox(height: 6),
                HzFitPill(label: seeker.budget, art: 'fee_fixed'),
              ],
            ),
          ),
          const SizedBox(width: 8),
          HzCardButton(
            buttonKey: Key('pg-seeker-message-${seeker.userId}'),
            primary: true,
            label: 'Message',
            onPressed: () => openProfileChat(
              context,
              ref,
              otherUserId: seeker.userId,
              name: seeker.name,
            ),
          ),
        ],
      ),
    );
  }
}

String _looking(Map<String, dynamic> row) {
  final types = row['property_types'];
  final rooms = row['room_type'];
  final labels = <String>[];
  void add(Object? value) {
    if (value is List) {
      for (final item in value) {
        final label = _typeLabel('$item');
        if (label.isNotEmpty && !labels.contains(label)) {
          labels.add(label);
        }
      }
      return;
    }
    final label = _typeLabel('$value');
    if (label.isNotEmpty && !labels.contains(label)) {
      labels.add(label);
    }
  }

  add(types);
  add(rooms);
  if (labels.isEmpty) {
    return 'Looking for a PG';
  }
  return 'Looking for ${labels.join(' · ')}';
}

String _typeLabel(String value) {
  return switch (value) {
    'pg' => 'PG',
    'shared_room' || 'shared' => 'Shared room',
    _ => '',
  };
}

String _text(Object? value, String fallback) {
  final text = value?.toString().trim() ?? '';
  return text.isEmpty ? fallback : text;
}

int? _money(Object? value) {
  if (value is int) {
    return value;
  }
  if (value is num) {
    return value.round();
  }
  return int.tryParse('$value');
}
