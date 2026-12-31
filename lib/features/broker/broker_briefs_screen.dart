import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:homizi/core/format/inr.dart';
import 'package:homizi/core/l10n/translate.dart';
import 'package:homizi/core/routing/route_paths.dart';
import 'package:homizi/core/widgets/homizi_back.dart';
import 'package:homizi/core/widgets/water_score.dart';
import 'package:homizi/features/chat/open_profile_chat.dart';
import 'package:homizi/features/requirements/domain/requirement_draft.dart';
import 'package:homizi/features/roles/seeker_match.dart';
import 'package:homizi/features/roles/seeker_providers.dart';
import 'package:homizi/ui/design/hz.dart';
import 'package:homizi/ui/design/hz_audit_broker.dart';
import 'package:homizi/ui/design/hz_batch10.dart';
import 'package:homizi/ui/design/hz_social.dart';
import 'package:homizi/ui/kit/kit.dart';

class BrokerBriefsScreen extends ConsumerStatefulWidget {
  const BrokerBriefsScreen({super.key});

  @override
  ConsumerState<BrokerBriefsScreen> createState() => _BrokerBriefsScreenState();
}

class _BrokerBriefsScreenState extends ConsumerState<BrokerBriefsScreen> {
  SeekerMatchPage? _page;
  String? _error;
  var _loading = true;

  /// The picked room-type chip; null is "All".
  String? _kind;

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
      final page = await ref.read(seekerMatchGatewayProvider).load();
      if (!mounted) {
        return;
      }
      setState(() {
        _page = page;
        _loading = false;
      });
    } catch (error) {
      if (!mounted) {
        return;
      }
      setState(() {
        _error = 'The seeker list could not be loaded.';
        _loading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final page = _page;
    final seekers = page?.seekers ?? const <SeekerMatch>[];
    final empty = !_loading && _error == null && seekers.isEmpty;
    return Scaffold(
      key: const Key('broker-briefs-screen'),
      backgroundColor: Colors.white,
      body: SafeArea(
        bottom: false,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            HzBkTop(
              plain: 'Tenant',
              italic: empty ? '' : 'briefs',
              sub: empty ? '' : 'In your areas · from people who opted in',
              onBack: () => handoffLeave(context),
            ),
            Expanded(
              child: _loading
                  ? const RowListSkeleton(
                      padding: EdgeInsets.fromLTRB(20, 8, 20, 0),
                    )
                  : HomiziReveal(
                      child: ListView(
                        padding: const EdgeInsets.only(bottom: 110),
                        children: [
                          if (_error != null)
                            Padding(
                              padding: const EdgeInsets.fromLTRB(20, 16, 20, 0),
                              child: HzEmptyLine(
                                _error!,
                                key: const Key('broker-briefs-error'),
                                art: 'live_any',
                                title: 'Briefs did not load',
                              ),
                            )
                          else if (empty)
                            Padding(
                              padding: const EdgeInsets.fromLTRB(20, 16, 20, 0),
                              child: HzEmptyPage(
                                key: const Key('broker-briefs-empty'),
                                art: 'step_areas',
                                badge: 'Same city only',
                                title: 'No briefs',
                                italic: 'yet',
                                body:
                                    'Tenants who post what they need in your areas show up here. Add more areas to see more briefs.',
                                steps: const [
                                  ('step_areas', 'Add areas', 'Where you work'),
                                  (
                                    'broker_individual',
                                    'Add homes',
                                    'Match briefs',
                                  ),
                                  ('scene_chat', 'Reply', 'Win the tenant'),
                                ],
                                cta: 'Add my areas',
                                ctaKey: const Key('broker-briefs-areas'),
                                onCta: () =>
                                    context.push(RoutePaths.brokerRegister),
                                footnote: 'Briefs are matched to your listings',
                              ),
                            )
                          else
                            ..._list(seekers),
                        ],
                      ),
                    ),
            ),
          ],
        ),
      ),
    );
  }

  List<Widget> _list(List<SeekerMatch> seekers) {
    final kinds = <String>[];
    for (final seeker in seekers) {
      final kind = _briefKind(seeker);
      if (kind.isNotEmpty && !kinds.contains(kind)) {
        kinds.add(kind);
      }
    }
    final picked = _kind != null && kinds.contains(_kind) ? _kind : null;
    final shown = [
      for (final seeker in seekers)
        if (picked == null || _briefKind(seeker) == picked) seeker,
    ];
    final area = _topArea(seekers);
    return [
      HzBkHero(
        heroKey: const Key('broker-briefs-hero'),
        big: '${seekers.length}',
        title: seekers.length == 1
            ? (area.isEmpty ? 'open brief' : 'open brief in $area')
            : (area.isEmpty ? 'open briefs' : 'open briefs in $area'),
        line: 'Answer first. Seekers see replies in the order they come.',
        art: 'who_friends',
      ),
      SizedBox(
        height: 52,
        child: ListView(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.fromLTRB(20, 14, 20, 2),
          children: [
            _KindChip(
              chipKey: const Key('broker-briefs-kind-all'),
              art: 'who_friends',
              label: 'All ${seekers.length}',
              on: picked == null,
              onTap: () => setState(() => _kind = null),
            ),
            for (final kind in kinds) ...[
              const SizedBox(width: 8),
              _KindChip(
                chipKey: Key('broker-briefs-kind-$kind'),
                art: _kindArt(kind),
                label: kind,
                on: picked == kind,
                onTap: () => setState(() => _kind = kind),
              ),
            ],
          ],
        ),
      ),
      const SizedBox(height: 14),
      for (var i = 0; i < shown.length; i++)
        _BriefCard(
          seeker: shown[i],
          first: i == 0,
          onOpen: () =>
              context.push(RoutePaths.brokerBrief(shown[i].requirementId)),
        ),
      const HzBkNote('Tenant numbers stay hidden until they reply to you.'),
    ];
  }
}

/// The area most briefs ask for, else the city; empty when unknown.
String _topArea(List<SeekerMatch> seekers) {
  final counts = <String, int>{};
  for (final seeker in seekers) {
    for (final area in seeker.localities) {
      final clean = area.trim();
      if (clean.isNotEmpty) {
        counts[clean] = (counts[clean] ?? 0) + 1;
      }
    }
  }
  if (counts.isNotEmpty) {
    final best = counts.entries.reduce((a, b) => b.value > a.value ? b : a);
    return best.key;
  }
  for (final seeker in seekers) {
    if (seeker.city.trim().isNotEmpty) {
      return seeker.city.trim();
    }
  }
  return '';
}

/// "2 BHK", "Private room": the first room type on the brief.
String _briefKind(SeekerMatch seeker) {
  final first = seeker.roomType.split(',').first.trim();
  return first.isEmpty ? '' : requirementRoomTypeLabel(first);
}

String _kindArt(String kind) {
  final lower = kind.toLowerCase();
  if (lower.contains('room') || lower.contains('rk')) {
    return 'share_single';
  }
  if (lower.startsWith('1')) {
    return 'bhk_1';
  }
  if (lower.startsWith('3')) {
    return 'bhk_3';
  }
  if (lower.startsWith('4')) {
    return 'bhk_4';
  }
  return 'bhk_2';
}

/// "₹24–28k" from the brief's budget; empty when there is none.
String _shortBudget(SeekerMatch seeker) {
  String k(int value) {
    final thousands = value / 1000;
    return thousands == thousands.roundToDouble()
        ? '${thousands.round()}'
        : thousands.toStringAsFixed(1);
  }

  final low = seeker.budgetMinInr;
  final high = seeker.budgetMaxInr;
  if (low > 0 && high > 0 && low != high) {
    return '₹${k(low)}–${k(high)}k';
  }
  if (high > 0) {
    return '₹${k(high)}k';
  }
  if (low > 0) {
    return '₹${k(low)}k';
  }
  return '';
}

/// `.ch2 label`: a filter chip with a small picture; dark when picked.
class _KindChip extends StatelessWidget {
  const _KindChip({
    required this.chipKey,
    required this.art,
    required this.label,
    required this.on,
    required this.onTap,
  });

  final Key chipKey;
  final String art;
  final String label;
  final bool on;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      key: chipKey,
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 250),
        height: 36,
        padding: const EdgeInsets.fromLTRB(6, 0, 14, 0),
        decoration: BoxDecoration(
          color: on ? Hz.ink : Colors.white,
          borderRadius: BorderRadius.circular(99),
          border: Border.all(
            color: on ? Hz.ink : const Color(0xFFEDE5DF),
            width: 1.5,
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            HzArt(art, size: 26),
            const SizedBox(width: 6),
            Text(
              homiziText(context, label),
              style: TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.w700,
                color: on ? Colors.white : Hz.ink,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// `.bc`: one brief, split from the next by a thin line.
class _BriefCard extends StatelessWidget {
  const _BriefCard({
    required this.seeker,
    required this.first,
    required this.onOpen,
  });

  final SeekerMatch seeker;
  final bool first;
  final VoidCallback onOpen;

  @override
  Widget build(BuildContext context) {
    final line = [
      if (seeker.profession.trim().isNotEmpty) seeker.profession.trim(),
    ].join(' · ');
    final budget = _shortBudget(seeker);
    final kind = _briefKind(seeker);
    final areas = seeker.localities.where((a) => a.trim().isNotEmpty).toList();
    final where = areas.isNotEmpty ? areas.first.trim() : seeker.city.trim();
    return InkWell(
      key: Key('broker-brief-card-${seeker.requirementId}'),
      onTap: onOpen,
      child: Container(
        margin: const EdgeInsets.symmetric(horizontal: 20),
        padding: const EdgeInsets.symmetric(vertical: 16),
        decoration: BoxDecoration(
          border: first
              ? null
              : const Border(top: BorderSide(color: Color(0xFFF0EBE6))),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                HzBkFace(name: seeker.displayName, photo: seeker.photoUrl),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        seeker.age == null
                            ? seeker.displayName
                            : '${seeker.displayName}, ${seeker.age}',
                        style: Hz.display.copyWith(
                          fontSize: 15.5,
                          letterSpacing: 0,
                        ),
                      ),
                      if (line.isNotEmpty)
                        Text(
                          homiziText(context, line),
                          style: const TextStyle(
                            fontSize: 12,
                            color: Hz.muted,
                          ),
                        ),
                    ],
                  ),
                ),
                // The database score, the same one the chat header shows. No
                // circle until the database has a real score for this seeker.
                if (seeker.matchPercent case final percent?)
                  HomiziWaterScore(
                    key: Key('broker-brief-fit-${seeker.requirementId}'),
                    percent: percent,
                    size: 46,
                  ),
              ],
            ),
            if (budget.isNotEmpty || where.isNotEmpty) ...[
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: budget.isEmpty
                        ? const SizedBox.shrink()
                        : _Fx(
                            art: kind.isEmpty ? 'bhk_2' : _kindArt(kind),
                            text: budget,
                          ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: where.isEmpty
                        ? const SizedBox.shrink()
                        : _Fx(art: 'step_areas', text: where),
                  ),
                ],
              ),
            ],
            const SizedBox(height: 12),
            Align(
              alignment: Alignment.centerRight,
              child: Text(
                homiziText(context, 'Answer →'),
                style: Hz.display.copyWith(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 0,
                  color: Hz.accent,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// `.fx2 span`: a small picture and a bold short line.
class _Fx extends StatelessWidget {
  const _Fx({required this.art, required this.text});

  final String art;
  final String text;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        HzArt(art, size: 24),
        const SizedBox(width: 6),
        Flexible(
          child: Text(
            homiziText(context, text),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w700,
              color: Hz.ink,
            ),
          ),
        ),
      ],
    );
  }
}

class BrokerBriefScreen extends ConsumerStatefulWidget {
  const BrokerBriefScreen({required this.requirementId, super.key});

  final String requirementId;

  @override
  ConsumerState<BrokerBriefScreen> createState() => _BrokerBriefScreenState();
}

class _BrokerBriefScreenState extends ConsumerState<BrokerBriefScreen> {
  SeekerMatch? _seeker;
  var _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    unawaited(_load());
  }

  Future<void> _load() async {
    try {
      final page = await ref.read(seekerMatchGatewayProvider).load();
      SeekerMatch? match;
      for (final seeker in page.seekers) {
        if (seeker.requirementId == widget.requirementId) {
          match = seeker;
          break;
        }
      }
      if (!mounted) {
        return;
      }
      setState(() {
        _seeker = match;
        _loading = false;
        if (match == null) {
          _error = 'This brief is not available.';
        }
      });
    } catch (error) {
      if (!mounted) {
        return;
      }
      setState(() {
        _loading = false;
        _error = 'The seeker list could not be loaded.';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final seeker = _seeker;
    if (_loading) {
      return const Scaffold(
        key: Key('broker-brief-screen'),
        backgroundColor: Colors.white,
        body: SafeArea(child: ProfileSkeleton()),
      );
    }
    final header = HzBrokerTop(
      plain: 'Requirement',
      italic: 'brief',
      sub: seeker == null
          ? ''
          : [
              'Opted in',
              if (seeker.localities.any((a) => a.trim().isNotEmpty))
                seeker.localities.firstWhere((a) => a.trim().isNotEmpty).trim()
              else if (seeker.city.trim().isNotEmpty)
                seeker.city.trim(),
            ].join(' · '),
      onBack: () => HomiziBackButton.leave(context),
    );
    if (seeker == null) {
      return HzBrokerDetail(
        screenKey: const Key('broker-brief-screen'),
        header: header,
        bottom: HzCta(
          buttonKey: const Key('broker-brief-home'),
          label: 'Broker home',
          onPressed: () => context.go(RoutePaths.home),
        ),
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 24, 20, 0),
            child: HzEmptyLine(
              _error ?? 'This brief is not available.',
              art: 'step_rules',
            ),
          ),
        ],
      );
    }
    return HzBrokerDetail(
      screenKey: const Key('broker-brief-screen'),
      header: header,
      // Visits are asked for and agreed in the chat.
      bottom: seeker.userId.isEmpty
          ? null
          : HzBrokerButton(
              buttonKey: const Key('broker-brief-chat'),
              label: seeker.listingTitle.trim().isEmpty
                  ? 'Message'
                  : 'Send this home',
              onPressed: () => unawaited(
                openProfileChat(
                  context,
                  ref,
                  otherUserId: seeker.userId,
                  name: seeker.displayName,
                  listingTitle: seeker.listingTitle.trim().isEmpty
                      ? 'Requirement brief'
                      : seeker.listingTitle.trim(),
                ),
              ),
            ),
      children: [_BriefSummary(seeker: seeker)],
    );
  }
}

/// The brief on the canvas: the orange person card, "What they need" and
/// the broker's home that fits.
class _BriefSummary extends StatelessWidget {
  const _BriefSummary({required this.seeker});

  final SeekerMatch seeker;

  @override
  Widget build(BuildContext context) {
    final kind = seeker.seekerKind == 'roommate' ? 'Flatmate' : 'Tenant';
    final percent = seeker.matchPercent;
    final rooms = seeker.roomType.trim().isEmpty
        ? ''
        : joinRequirementLabels(
            seeker.roomType.split(','),
            requirementRoomTypeLabel,
          );
    final areas = seeker.localities.where((a) => a.trim().isNotEmpty).toList();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Container(
          margin: const EdgeInsets.fromLTRB(20, 16, 20, 0),
          padding: const EdgeInsets.all(18),
          decoration: hzBrokerHot(),
          child: Row(
            children: [
              HzBkFace(
                name: seeker.displayName,
                photo: seeker.photoUrl,
                size: 76,
                border: 3,
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      seeker.age == null
                          ? homiziText(context, seeker.displayName)
                          : '${homiziText(context, seeker.displayName)}, '
                                '${seeker.age}',
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: Hz.display.copyWith(
                        fontSize: 20,
                        color: Colors.white,
                        letterSpacing: -0.3,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      homiziText(
                        context,
                        seeker.profession.trim().isEmpty
                            ? kind
                            : seeker.profession.trim(),
                      ),
                      style: const TextStyle(
                        fontSize: 12.5,
                        color: Color(0xE0FFFFFF),
                      ),
                    ),
                  ],
                ),
              ),
              if (percent != null) ...[
                const SizedBox(width: 10),
                HomiziWaterScore(percent: percent, size: 56),
              ],
            ],
          ),
        ),
        const HzBrokerHead('What they need', note: 'From their brief'),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _Fact(
                art: 'bhk_2',
                label: 'Looking for',
                value: rooms.isEmpty ? 'A home to rent' : rooms,
                wide: true,
              ),
              const SizedBox(height: 10),
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: _Fact(
                      art: 'step_areas',
                      label: 'Areas',
                      value: areas.isEmpty ? seeker.city : areas.join(', '),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: _Fact(
                      art: 'fee_fixed',
                      label: 'Budget',
                      value:
                          '${formatInr(seeker.budgetMinInr)} – ${formatInr(seeker.budgetMaxInr)}',
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
        if (seeker.listingTitle.trim().isNotEmpty) ...[
          const HzBrokerHead('Your homes that fit', note: '1 match'),
          Container(
            margin: const EdgeInsets.symmetric(horizontal: 20),
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(22),
              boxShadow: const [
                BoxShadow(
                  color: Color(0x1AD63E12),
                  blurRadius: 24,
                  offset: Offset(0, 12),
                ),
              ],
            ),
            child: Row(
              children: [
                Container(
                  width: 84,
                  height: 70,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(16),
                    gradient: const RadialGradient(
                      center: Alignment(-0.4, -0.6),
                      radius: 0.9,
                      colors: [Color(0xFFFFF1E8), Color(0xFFFBE3D4)],
                    ),
                  ),
                  child: const HzArt('bhk_2', size: 62),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        homiziText(context, 'BEST FIT'),
                        style: const TextStyle(
                          fontSize: 10.5,
                          fontWeight: FontWeight.w800,
                          letterSpacing: 0.6,
                          color: Hz.accent,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        homiziText(context, seeker.listingTitle.trim()),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: Hz.display.copyWith(
                          fontSize: 15,
                          fontWeight: FontWeight.w700,
                          letterSpacing: 0,
                        ),
                      ),
                    ],
                  ),
                ),
                if (percent != null) ...[
                  const SizedBox(width: 10),
                  HomiziWaterScore(percent: percent, size: 46),
                ],
              ],
            ),
          ),
        ],
      ],
    );
  }
}

/// `.ft2 div`: a picture, a small capital label and a bold value.
class _Fact extends StatelessWidget {
  const _Fact({
    required this.art,
    required this.label,
    required this.value,
    this.wide = false,
  });

  final String art;
  final String label;
  final String value;
  final bool wide;

  @override
  Widget build(BuildContext context) {
    final text = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: EdgeInsets.only(top: wide ? 0 : 6),
          child: Text(
            homiziText(context, label).toUpperCase(),
            style: const TextStyle(
              fontSize: 10.5,
              fontWeight: FontWeight.w700,
              letterSpacing: 0.6,
              color: Color(0xFF7A8396),
            ),
          ),
        ),
        const SizedBox(height: 2),
        Text(
          homiziText(context, value),
          style: Hz.display.copyWith(
            fontSize: 14,
            fontWeight: FontWeight.w700,
            letterSpacing: 0,
          ),
        ),
      ],
    );
    if (wide) {
      return Row(
        children: [
          HzArt(art, size: 48),
          const SizedBox(width: 12),
          Expanded(child: text),
        ],
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [HzArt(art), text],
    );
  }
}
