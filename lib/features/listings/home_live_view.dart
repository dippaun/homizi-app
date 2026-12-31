import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:homizi/core/format/inr.dart';
import 'package:homizi/core/l10n/translate.dart';
import 'package:homizi/core/routing/route_paths.dart';
import 'package:homizi/core/widgets/water_score.dart';
import 'package:homizi/features/discovery/listing_share_sheet.dart';
import 'package:homizi/features/host_flow/listing_spec.dart';
import 'package:homizi/features/listings/domain/listing_draft.dart';
import 'package:homizi/features/listings/domain/listing_payload.dart';
import 'package:homizi/features/owner/owner_top_seekers.dart';
import 'package:homizi/ui/design/hz.dart';
import 'package:homizi/ui/design/hz_audit_owner.dart';
import 'package:homizi/ui/design/hz_social.dart';

/// "Your home is live" on the canvas (ListingLive): the orange hero with the
/// home and the seekers who fit it, the listing row, who it is shown to,
/// who is seeing it, what happens next, Share and Stats, and the main
/// button. A home that was only saved says so instead of "live".
class HomeLiveView extends ConsumerWidget {
  const HomeLiveView({
    required this.draft,
    required this.live,
    required this.onDone,
    this.doneLabel = 'Go to my home',
    this.doneKey = const Key('home-live-done'),
    this.extra,
    super.key,
  });

  final ListingDraft draft;
  final bool live;
  final VoidCallback onDone;
  final String doneLabel;
  final Key doneKey;

  /// Anything the caller must still show (a rent note, a verify nudge).
  final Widget? extra;

  static String _art(String configuration) => switch (configuration) {
    '1rk' => 'bhk_1rk',
    '1bhk' => 'bhk_1',
    '3bhk' => 'bhk_3',
    '4bhk' || '4plus' => 'bhk_4',
    _ => 'bhk_2',
  };

  /// "Shown to tenants who": the rules this home asked for.
  static List<(String, String)> shownTo(ListingDraft draft) {
    final rent = draft.rentInr;
    final occupation = draft.preferredOccupation;
    return [
      if (occupation.contains('working')) ('job_working', 'Are working people'),
      if (occupation.contains('student')) ('job_student', 'Are students'),
      if (draft.suitableFor.contains('family')) ('who_family', 'Are families'),
      if (draft.nonVegChoice == false) ('food_veg', 'Keep a veg kitchen'),
      if (draft.smokingChoice == false) ('smoke_no', "Don't smoke"),
      if (rent != null && rent > 0)
        ('db_bills', 'Can pay ${_shortInr(rent)}'),
    ].take(3).toList();
  }

  static String _shortInr(int rupees) {
    if (rupees >= 1000 && rupees % 1000 == 0) {
      return '₹${rupees ~/ 1000}k';
    }
    return formatInr(rupees);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final seekers = live
        ? ref.watch(ownerTopSeekersProvider).asData?.value ?? const []
        : const <OwnerTopSeeker>[];
    final id = draft.id ?? '';
    final place = [
      if (draft.locality.trim().isNotEmpty) draft.locality.trim(),
      if (draft.city.trim().isNotEmpty) draft.city.trim(),
    ].join(', ');
    final rent = draft.rentInr;
    final tiles = shownTo(draft);
    final bottom = MediaQuery.paddingOf(context).bottom;
    return Stack(
      children: [
        ListView(
          padding: EdgeInsets.only(bottom: 150 + bottom),
          children: [
            _Hero(
              art: _art(draft.configuration),
              live: live,
              seekers: seekers,
            ),
            const SizedBox(height: 22),
            Text.rich(
              TextSpan(
                children: [
                  TextSpan(
                    text: homiziText(context, 'Your home is'),
                    style: Hz.display.copyWith(fontSize: 27),
                  ),
                  TextSpan(
                    text: ' ${homiziText(context, live ? 'live' : 'saved')}',
                    style: Hz.serif.copyWith(fontSize: 28),
                  ),
                ],
              ),
              key: const Key('home-live-title'),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 6),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 24),
              child: Text(
                homiziText(
                  context,
                  live
                      ? "We'll ping you the moment someone is interested."
                      : 'It is not live yet, so tenants cannot see it. Open it from your listings to finish what is missing.',
                ),
                textAlign: TextAlign.center,
                style: const TextStyle(fontSize: 14, color: Hz.muted),
              ),
            ),
            if (extra != null)
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 12, 20, 0),
                child: extra,
              ),
            const SizedBox(height: 22),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: Row(
                children: [
                  ClipRRect(
                    borderRadius: BorderRadius.circular(18),
                    child: SizedBox(
                      width: 76,
                      height: 76,
                      child: draft.photos.isEmpty
                          ? DecoratedBox(
                              decoration: const BoxDecoration(
                                gradient: LinearGradient(
                                  colors: [
                                    Color(0xFFFFF1E8),
                                    Color(0xFFFBE3D4),
                                  ],
                                ),
                              ),
                              child: Center(
                                child: HzArt(
                                  _art(draft.configuration),
                                  size: 60,
                                ),
                              ),
                            )
                          : ListingSlotImage(
                              photo: orderedPhotoSlots(draft.photos).first,
                            ),
                    ),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          [
                            if (rent != null) '${formatInr(rent)}/month',
                            if (place.isNotEmpty) place,
                          ].join(' · '),
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: Hz.display.copyWith(
                            fontSize: 15,
                            letterSpacing: 0,
                          ),
                        ),
                        const SizedBox(height: 6),
                        const HzTintPill(label: 'From your listing'),
                      ],
                    ),
                  ),
                  if (id.isNotEmpty)
                    HzLineButton(
                      buttonKey: const Key('home-live-edit'),
                      label: '✎  Edit',
                      height: 40,
                      fontSize: 13.5,
                      onPressed: () =>
                          context.push('${RoutePaths.listingEditor}?id=$id'),
                    ),
                ],
              ),
            ),
            if (tiles.isNotEmpty) ...[
              const SizedBox(height: 26),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 20),
                child: Text(
                  homiziText(context, 'Shown to tenants who'),
                  style: Hz.display.copyWith(fontSize: 16, letterSpacing: 0),
                ),
              ),
              const SizedBox(height: 12),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 20),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    for (final tile in tiles)
                      Expanded(
                        child: Column(
                          children: [
                            HzArt(tile.$1, size: 48),
                            const SizedBox(height: 6),
                            Text(
                              homiziText(context, tile.$2),
                              textAlign: TextAlign.center,
                              style: const TextStyle(
                                fontSize: 12.5,
                                fontWeight: FontWeight.w700,
                                color: Hz.ink,
                              ),
                            ),
                          ],
                        ),
                      ),
                    for (var i = tiles.length; i < 3; i++)
                      const Expanded(child: SizedBox.shrink()),
                  ],
                ),
              ),
            ],
            if (seekers.isNotEmpty) ...[
              const SizedBox(height: 22),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 20),
                child: _SeeingNow(seekers: seekers),
              ),
            ],
            const SizedBox(height: 14),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: _NextSteps(live: live),
            ),
            if (id.isNotEmpty) ...[
              const SizedBox(height: 14),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 20),
                child: Row(
                  children: [
                    if (live) ...[
                      Expanded(
                        child: _Tile(
                          tileKey: const Key('home-live-share'),
                          art: 'splash_homes',
                          label: 'Share',
                          onTap: () => unawaited(
                            showListingShareSheet(
                              context: context,
                              listingId: id,
                              title: draft.title.trim(),
                              place: place,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                    ],
                    Expanded(
                      child: _Tile(
                        tileKey: const Key('home-live-stats'),
                        art: 'fee_percent',
                        label: 'Stats',
                        onTap: () =>
                            context.push(RoutePaths.listingStats(id)),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ],
        ),
        Positioned(
          left: 0,
          right: 0,
          bottom: 0,
          child: DecoratedBox(
            decoration: const BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [Color(0x00FFFFFF), Colors.white],
                stops: [0, 0.3],
              ),
            ),
            child: Padding(
              padding: EdgeInsets.fromLTRB(20, 14, 20, 12 + bottom),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  HzCta(
                    buttonKey: doneKey,
                    label: doneLabel,
                    onPressed: onDone,
                  ),
                  if (live && id.isNotEmpty)
                    TextButton.icon(
                      key: const Key('home-live-share-link'),
                      onPressed: () => unawaited(
                        showListingShareSheet(
                          context: context,
                          listingId: id,
                          title: draft.title.trim(),
                          place: place,
                        ),
                      ),
                      icon: const Icon(
                        Icons.ios_share_rounded,
                        size: 18,
                        color: Hz.ink,
                      ),
                      label: Text(
                        homiziText(context, 'Share listing'),
                        style: const TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w700,
                          color: Hz.ink,
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _Hero extends StatelessWidget {
  const _Hero({required this.art, required this.live, required this.seekers});

  final String art;
  final bool live;
  final List<OwnerTopSeeker> seekers;

  @override
  Widget build(BuildContext context) {
    final top = MediaQuery.paddingOf(context).top;
    final faces = [
      for (final row in seekers.take(3))
        if (row.profile.photoAsset.trim().isNotEmpty) row.profile,
    ];
    const spots = [
      Alignment(-0.78, -0.42),
      Alignment(0.82, -0.62),
      Alignment(-0.66, 0.28),
    ];
    final count = seekers.isEmpty ? 0 : seekers.first.total;
    return Container(
      height: 290 + top,
      padding: EdgeInsets.only(top: top),
      decoration: const BoxDecoration(
        borderRadius: BorderRadius.vertical(bottom: Radius.circular(36)),
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFFEE6A3C), Color(0xFFD63E12), Color(0xFFB8350D)],
        ),
      ),
      child: Stack(
        children: [
          Center(
            child: Container(
              width: 250,
              height: 250,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                border: Border.all(color: const Color(0x2EFFFFFF), width: 1.5),
              ),
            ),
          ),
          Center(child: HzArt(art, size: 190)),
          for (var i = 0; i < faces.length; i++)
            Align(
              alignment: spots[i],
              child: HzPhoto(
                photo: faces[i].photoAsset,
                name: faces[i].name,
                size: 40,
                border: 2.5,
              ),
            ),
          Positioned(
            left: 20,
            top: 14,
            child: Container(
              height: 30,
              padding: const EdgeInsets.symmetric(horizontal: 12),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(99),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: 8,
                    height: 8,
                    decoration: BoxDecoration(
                      color: live
                          ? const Color(0xFF1E9E50)
                          : const Color(0xFFB0872F),
                      shape: BoxShape.circle,
                    ),
                  ),
                  const SizedBox(width: 7),
                  Text(
                    homiziText(context, live ? 'Live now' : 'Saved as a draft'),
                    style: TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w700,
                      color: live
                          ? const Color(0xFF1E6B3A)
                          : const Color(0xFF7A5B12),
                    ),
                  ),
                ],
              ),
            ),
          ),
          if (live && count > 0)
            Positioned(
              left: 0,
              right: 0,
              bottom: 18,
              child: Center(
                child: Container(
                  height: 36,
                  padding: const EdgeInsets.symmetric(horizontal: 18),
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(99),
                  ),
                  child: Text(
                    homiziText(
                      context,
                      count == 1
                          ? '1 matching tenant can see it'
                          : '$count matching tenants can see it',
                    ),
                    style: const TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                      color: Hz.ink,
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// "Seeing it right now": the best-fitting seekers with their fit.
class _SeeingNow extends StatelessWidget {
  const _SeeingNow({required this.seekers});

  final List<OwnerTopSeeker> seekers;

  @override
  Widget build(BuildContext context) {
    return Container(
      key: const Key('home-live-seeing'),
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 6),
      decoration: Hz.card(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  homiziText(context, 'Seeing it right now'),
                  style: Hz.display.copyWith(fontSize: 15, letterSpacing: 0),
                ),
              ),
              Container(
                width: 7,
                height: 7,
                decoration: const BoxDecoration(
                  color: Color(0xFF1E9E50),
                  shape: BoxShape.circle,
                ),
              ),
              const SizedBox(width: 6),
              Text(
                homiziText(context, 'Live'),
                style: const TextStyle(fontSize: 12.5, color: Hz.muted),
              ),
            ],
          ),
          for (var i = 0; i < seekers.length && i < 3; i++) ...[
            if (i > 0) const Divider(height: 1, color: Color(0xFFF0EBE6)),
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 10),
              child: Row(
                children: [
                  HzPhoto(
                    photo: seekers[i].profile.photoAsset,
                    name: seekers[i].profile.name,
                    size: 40,
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      seekers[i].profile.name.trim().isEmpty
                          ? homiziText(context, 'Seeker')
                          : seekers[i].profile.name.trim(),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: Hz.display.copyWith(
                        fontSize: 14,
                        letterSpacing: 0,
                      ),
                    ),
                  ),
                  HomiziWaterScore(percent: seekers[i].score, size: 36),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}

/// "What happens next": three steps; tap one to read it.
class _NextSteps extends StatefulWidget {
  const _NextSteps({required this.live});

  final bool live;

  @override
  State<_NextSteps> createState() => _NextStepsState();
}

class _NextStepsState extends State<_NextSteps> {
  var _open = 0;

  static const _steps = [
    (
      'Tenants see it',
      'Happening now. Only tenants who fit your rules see your home in their deck.',
    ),
    (
      'You get a ping',
      'Each time someone likes your home or asks a question, you get a notification.',
    ),
    (
      'Chat and visit',
      'Reply in the chat and agree a visit. Your number stays private.',
    ),
  ];

  @override
  Widget build(BuildContext context) {
    return Container(
      key: const Key('home-live-next'),
      padding: const EdgeInsets.all(16),
      decoration: Hz.card(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  homiziText(context, 'What happens next'),
                  style: Hz.display.copyWith(fontSize: 15, letterSpacing: 0),
                ),
              ),
              Text(
                homiziText(context, 'Tap a step'),
                style: const TextStyle(fontSize: 12.5, color: Hz.muted),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              for (var i = 0; i < _steps.length; i++)
                Expanded(
                  child: GestureDetector(
                    key: Key('home-live-step-$i'),
                    behavior: HitTestBehavior.opaque,
                    onTap: () => setState(() => _open = i),
                    child: Column(
                      children: [
                        Container(
                          width: 38,
                          height: 38,
                          alignment: Alignment.center,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: i == 0 && widget.live
                                ? Hz.accent
                                : const Color(0xFFFFF1EB),
                            border: Border.all(
                              color: i == _open
                                  ? const Color(0xFFF2B79F)
                                  : Colors.transparent,
                              width: 4,
                            ),
                          ),
                          child: i == 0 && widget.live
                              ? const Icon(
                                  Icons.check_rounded,
                                  color: Colors.white,
                                  size: 18,
                                )
                              : Text(
                                  '${i + 1}',
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w800,
                                    color: Hz.accent,
                                  ),
                                ),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          homiziText(context, _steps[i].$1),
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: i == _open
                                ? FontWeight.w700
                                : FontWeight.w600,
                            color: i == _open ? Hz.ink : Hz.muted,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: const Color(0xFFFAF6F2),
              borderRadius: BorderRadius.circular(14),
            ),
            child: Text(
              homiziText(context, _steps[_open].$2),
              style: const TextStyle(
                fontSize: 13,
                height: 1.4,
                color: Hz.muted,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _Tile extends StatelessWidget {
  const _Tile({
    required this.tileKey,
    required this.art,
    required this.label,
    required this.onTap,
  });

  final Key tileKey;
  final String art;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      key: tileKey,
      borderRadius: BorderRadius.circular(18),
      onTap: onTap,
      child: Container(
        height: 104,
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: const Color(0xFFECE6E0)),
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            HzArt(art, size: 46),
            const SizedBox(height: 8),
            Text(
              homiziText(context, label),
              style: const TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w700,
                color: Hz.ink,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
