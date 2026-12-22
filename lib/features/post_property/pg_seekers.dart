import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:homizi/core/config/app_config_provider.dart';
import 'package:homizi/core/format/inr.dart';
import 'package:homizi/core/format/occupation_label.dart';
import 'package:homizi/core/ids/uuid_id.dart';
import 'package:homizi/core/l10n/translate.dart';
import 'package:homizi/core/routing/route_paths.dart';
import 'package:homizi/core/widgets/water_score.dart';
import 'package:homizi/features/account/account_providers.dart';
import 'package:homizi/features/chat/open_profile_chat.dart';
import 'package:homizi/features/fit/host_fit_rpc.dart';
import 'package:homizi/features/seekers/host_seeker_cards.dart';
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
    this.photo = '',
    this.age,
    this.score,
    this.detail = '',
  });

  final String userId;
  final String name;
  final String city;
  final String looking;
  final String budget;

  /// Public photo URL from `host_seeker_cards`; empty shows the initial.
  final String photo;

  /// Shown only when the seeker shows their age on their profile.
  final int? age;

  /// The seeker's own fit for the PG owner's best home
  /// (`seeker_fit_reasons_for_host`). Null when there is no real score.
  final int? score;

  /// "Student · moves 1 Jan" from `host_seeker_cards`; empty when unknown.
  final String detail;

  PgSeeker withCard({
    String photo = '',
    int? age,
    int? score,
    String detail = '',
  }) => PgSeeker(
    userId: userId,
    name: name,
    city: city,
    looking: looking,
    budget: budget,
    photo: photo,
    age: age,
    score: score,
    detail: detail,
  );
}

/// "Student · moves 1 Jan" from a seeker card. Empty when neither is known.
String pgSeekerDetail(HostSeekerCard? card) {
  if (card == null) {
    return '';
  }
  const months = [
    'Jan',
    'Feb',
    'Mar',
    'Apr',
    'May',
    'Jun',
    'Jul',
    'Aug',
    'Sep',
    'Oct',
    'Nov',
    'Dec',
  ];
  final job = card.occupation.trim().isEmpty
      ? ''
      : humanOccupationLabel(card.occupation.trim());
  final moveIn = card.moveIn;
  return [
    if (job.trim().isNotEmpty) job.trim(),
    if (moveIn != null) 'moves ${moveIn.day} ${months[moveIn.month - 1]}',
  ].join(' · ');
}

/// Adds the photo and shown age ([cards]) and the server fit score
/// ([scores], keyed by user id) to each seeker; best fit first, then the
/// rest in their order.
List<PgSeeker> withPgSeekerCards(
  List<PgSeeker> seekers, {
  Map<String, HostSeekerCard> cards = const {},
  Map<String, int> scores = const {},
}) {
  final out = [
    for (final seeker in seekers)
      seeker.withCard(
        photo: cards[seeker.userId]?.photoUrl ?? '',
        age: cards[seeker.userId]?.age,
        score: scores[seeker.userId],
        detail: pgSeekerDetail(cards[seeker.userId]),
      ),
  ];
  final indexed = [for (var i = 0; i < out.length; i++) (i, out[i])];
  indexed.sort((a, b) {
    final left = a.$2.score;
    final right = b.$2.score;
    if (left != null && right != null && left != right) {
      return right.compareTo(left);
    }
    if (left == null && right != null) {
      return 1;
    }
    if (left != null && right == null) {
      return -1;
    }
    return a.$1.compareTo(b.$1);
  });
  return [for (final item in indexed) item.$2];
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
  final seekers = pgSeekersFromHostRows(rows, self: self);
  if (seekers.isEmpty) {
    return seekers;
  }
  final client = Supabase.instance.client;
  final ids = [for (final seeker in seekers) seeker.userId];
  final cards = await loadHostSeekerCards(client, ids);
  var scores = const <String, int>{};
  try {
    scores = hostFitScores(await seekerFitRows(client, ids));
  } on Object catch (error) {
    debugPrint('seeker_fit_reasons_for_host: $error');
  }
  return withPgSeekerCards(seekers, cards: cards, scores: scores);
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
    // QA 23 Dec 2026: the Message button and score squeezed the text into
    // a narrow column of small grey lines. The text now has the full width
    // in a darker, larger style; Message sits on its own row.
    const line = TextStyle(
      fontSize: 13.5,
      height: 1.35,
      color: Color(0xFF4A4F5C),
    );
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(14),
      decoration: Hz.card(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              HzRing(photo: seeker.photo, name: seeker.name, size: 52),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      seeker.name,
                      key: Key('pg-seeker-${seeker.userId}'),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: Hz.display.copyWith(
                        fontSize: 17,
                        letterSpacing: 0,
                      ),
                    ),
                    if (seeker.age != null || seeker.detail.isNotEmpty)
                      Text(
                        homiziText(
                          context,
                          [
                            if (seeker.age != null) '${seeker.age} years',
                            if (seeker.detail.isNotEmpty) seeker.detail,
                          ].join(' · '),
                        ),
                        key: Key('pg-seeker-detail-${seeker.userId}'),
                        style: line,
                      ),
                    Text(
                      [
                        seeker.looking,
                        if (seeker.city.isNotEmpty) seeker.city,
                      ].join(' · '),
                      style: line,
                    ),
                  ],
                ),
              ),
              if (seeker.score != null) ...[
                const SizedBox(width: 8),
                HomiziWaterScore(
                  key: Key('pg-seeker-fit-${seeker.userId}'),
                  percent: seeker.score,
                  size: 44,
                ),
              ],
            ],
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Flexible(
                child: HzFitPill(label: seeker.budget, art: 'fee_fixed'),
              ),
              const Spacer(),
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
