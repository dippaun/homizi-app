import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:homizi/core/format/inr.dart';
import 'package:homizi/core/l10n/translate.dart';
import 'package:homizi/core/routing/route_paths.dart';
import 'package:homizi/core/widgets/homizi_back.dart';
import 'package:homizi/core/widgets/water_score.dart';
import 'package:homizi/features/broker/broker_page.dart';
import 'package:homizi/features/chat/open_profile_chat.dart';
import 'package:homizi/features/requirements/domain/requirement_draft.dart';
import 'package:homizi/features/roles/seeker_match.dart';
import 'package:homizi/features/roles/seeker_providers.dart';
import 'package:homizi/ui/design/hz.dart';
import 'package:homizi/ui/design/hz_batch10.dart';
import 'package:homizi/ui/design/hz_owner.dart';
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
    final areas = <String>{
      for (final seeker in page?.seekers ?? const <SeekerMatch>[])
        ...seeker.localities.where((item) => item.trim().isNotEmpty),
    };
    return Scaffold(
      key: const Key('broker-briefs-screen'),
      backgroundColor: Colors.white,
      body: SafeArea(
        bottom: false,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            HzTitleBar(
              plain: 'Tenant',
              italic: 'briefs',
              subtitle: 'In your areas',
              onBack: () => handoffLeave(context),
            ),
            Expanded(
              child: _loading
                  ? const RowListSkeleton(
                      padding: EdgeInsets.fromLTRB(20, 8, 20, 0),
                    )
                  : HomiziReveal(
                      child: ListView(
                        padding: const EdgeInsets.fromLTRB(20, 8, 20, 110),
                        children: [
                          if (areas.isNotEmpty) ...[
                            Wrap(
                              spacing: 6,
                              runSpacing: 6,
                              children: [
                                for (final area in areas)
                                  HzFitPill(label: area, art: 'step_areas'),
                              ],
                            ),
                            const SizedBox(height: 10),
                          ],
                          Text(
                            homiziText(
                              context,
                              page?.basis ??
                                  'Briefs from people who opted in. Phone numbers stay hidden.',
                            ),
                            style: const TextStyle(
                              fontSize: 12.5,
                              color: Hz.muted,
                              height: 1.4,
                            ),
                          ),
                          const SizedBox(height: 12),
                          if (_error != null)
                            HzEmptyLine(
                              _error!,
                              key: const Key('broker-briefs-error'),
                              art: 'live_any',
                              title: 'Briefs did not load',
                            )
                          else if (page == null || page.seekers.isEmpty)
                            HzEmptyPage(
                              key: const Key('broker-briefs-empty'),
                              art: 'live_any',
                              badge: 'Seekers searching now',
                              title: 'No briefs',
                              italic: 'yet',
                              body:
                                  'No discoverable briefs match your listings yet. Add homes in more areas to see more seekers.',
                              steps: const [
                                ('step_areas', 'Pick areas', 'Where you work'),
                                (
                                  'home_flat',
                                  'Add listings',
                                  'Homes you manage',
                                ),
                                ('live_any', 'Get briefs', 'Matched seekers'),
                              ],
                              cta: 'Manage listings',
                              onCta: () =>
                                  context.go(RoutePaths.brokerListings),
                            ),
                          for (final seeker
                              in page?.seekers ?? const <SeekerMatch>[])
                            _BriefCard(
                              seeker: seeker,
                              onOpen: () => context.push(
                                RoutePaths.brokerBrief(seeker.requirementId),
                              ),
                              onMessage: seeker.userId.isEmpty
                                  ? null
                                  : () => unawaited(
                                      openProfileChat(
                                        context,
                                        ref,
                                        otherUserId: seeker.userId,
                                        name: seeker.displayName,
                                        listingTitle: 'Requirement brief',
                                      ),
                                    ),
                            ),
                          const SizedBox(height: 4),
                          const HzNote(
                            'Tenant numbers stay hidden until they reply to you.',
                          ),
                          // The empty page already has its own Manage listings
                          // button. One button only.
                          if (_error != null ||
                              (page != null && page.seekers.isNotEmpty)) ...[
                            const SizedBox(height: 12),
                            HzCardButton(
                              buttonKey: const Key('broker-briefs-listings'),
                              label: 'Manage listings',
                              onPressed: () =>
                                  context.go(RoutePaths.brokerListings),
                            ),
                          ],
                        ],
                      ),
                    ),
            ),
          ],
        ),
      ),
    );
  }
}

class _BriefCard extends StatelessWidget {
  const _BriefCard({
    required this.seeker,
    required this.onOpen,
    required this.onMessage,
  });

  final SeekerMatch seeker;
  final VoidCallback onOpen;

  /// Null when the seeker's account is unknown: no Message button.
  final VoidCallback? onMessage;

  @override
  Widget build(BuildContext context) {
    final where = [
      if (seeker.roomType.trim().isNotEmpty) seeker.roomType.trim(),
      ...seeker.localities.where((item) => item.trim().isNotEmpty),
      if (seeker.city.trim().isNotEmpty) seeker.city.trim(),
    ].join(' · ');
    final budget = seeker.budgetMinInr > 0 && seeker.budgetMaxInr > 0
        ? '${formatInr(seeker.budgetMinInr)}–${formatInr(seeker.budgetMaxInr)}'
        : seeker.budgetMaxInr > 0
        ? 'Up to ${formatInr(seeker.budgetMaxInr)}'
        : seeker.budgetMinInr > 0
        ? 'From ${formatInr(seeker.budgetMinInr)}'
        : '';
    return BrokerTapCard(
      cardKey: Key('broker-brief-card-${seeker.requirementId}'),
      onTap: onOpen,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              HzRing(
                photo: seeker.photoUrl,
                name: seeker.displayName,
                size: 50,
              ),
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
                        fontSize: 16,
                        letterSpacing: 0,
                      ),
                    ),
                    if (where.isNotEmpty)
                      Text(
                        where,
                        style: const TextStyle(fontSize: 12.5, color: Hz.muted),
                      ),
                  ],
                ),
              ),
              // The database score, the same one the chat header shows. No
              // pill until the database has a real score for this seeker.
              if (seeker.matchPercent case final percent?)
                HzFitPill(
                  key: Key('broker-brief-fit-${seeker.requirementId}'),
                  label: '$percent% Fit',
                  strong: true,
                ),
            ],
          ),
          if (budget.isNotEmpty) ...[
            const SizedBox(height: 10),
            Align(
              alignment: Alignment.centerLeft,
              child: HzFitPill(label: budget, art: 'fee_fixed'),
            ),
          ],
          if (onMessage != null) ...[
            const SizedBox(height: 12),
            Align(
              alignment: Alignment.centerRight,
              child: HzCardButton(
                label: 'Send a home',
                primary: true,
                onPressed: onMessage,
              ),
            ),
          ],
        ],
      ),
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
              if (seeker.seekerKind == 'roommate') 'Flatmate' else 'Tenant',
              if (seeker.city.trim().isNotEmpty) seeker.city.trim(),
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
          : HzCta(
              buttonKey: const Key('broker-brief-chat'),
              label: 'Message',
              onPressed: () => unawaited(
                openProfileChat(
                  context,
                  ref,
                  otherUserId: seeker.userId,
                  name: seeker.displayName,
                  listingTitle: 'Requirement brief',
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
              HzBrokerFace(name: seeker.displayName, size: 76),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      homiziText(context, seeker.displayName),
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
                            : '${seeker.profession.trim()} · $kind',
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
        if (seeker.aboutMe.trim().isNotEmpty) ...[
          const HzBrokerHead('In their words'),
          Container(
            margin: const EdgeInsets.symmetric(horizontal: 20),
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
            decoration: const BoxDecoration(
              color: Color(0xFFF4EEE9),
              borderRadius: BorderRadius.only(
                topLeft: Radius.circular(20),
                topRight: Radius.circular(20),
                bottomRight: Radius.circular(20),
                bottomLeft: Radius.circular(6),
              ),
            ),
            child: Text(
              homiziText(context, seeker.aboutMe.trim()),
              style: const TextStyle(
                fontSize: 14.5,
                height: 1.5,
                color: Hz.ink,
              ),
            ),
          ),
        ],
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
