import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:homizi/core/format/inr.dart';
import 'package:homizi/core/l10n/translate.dart';
import 'package:homizi/core/routing/route_paths.dart';
import 'package:homizi/core/theme/homizi_colors.dart';
import 'package:homizi/core/widgets/homizi_back.dart';
import 'package:homizi/core/widgets/water_score.dart';
import 'package:homizi/features/chat/open_profile_chat.dart';
import 'package:homizi/features/profile/profile_photo_viewer.dart';
import 'package:homizi/features/registration/engine_asked_fields.dart';
import 'package:homizi/features/seekers/domain/host_property.dart';
import 'package:homizi/features/seekers/domain/seeker_profile.dart';
import 'package:homizi/features/seekers/seeker_confirm_screen.dart';
import 'package:homizi/features/seekers/seeker_score.dart';
import 'package:homizi/features/seekers/seeker_shortlist.dart';
import 'package:homizi/ui/design/hz.dart';
import 'package:homizi/ui/design/hz_app_bar.dart';
import 'package:homizi/ui/design/hz_audit_owner.dart';
import 'package:homizi/ui/design/hz_social.dart';
import 'package:homizi/ui/kit/choice_photos.dart';

class SeekerPreviewArgs {
  const SeekerPreviewArgs({
    required this.profile,
    required this.property,
    required this.fit,
    this.fromEngine = false,
  });

  final SeekerPublicProfile profile;
  final HostProperty property;
  final SeekerFit fit;

  /// True when [fit] is the rules engine's `seeker_fit_for_host` score.
  /// Nothing is scored on the device then.
  final bool fromEngine;
}

class SeekerPreviewScreen extends ConsumerStatefulWidget {
  const SeekerPreviewScreen({
    required this.requirementId,
    this.args,
    super.key,
  });

  final String requirementId;
  final SeekerPreviewArgs? args;

  @override
  ConsumerState<SeekerPreviewScreen> createState() =>
      _SeekerPreviewScreenState();
}

class _SeekerPreviewScreenState extends ConsumerState<SeekerPreviewScreen> {
  var _tab = 0;

  SeekerPreviewArgs? get _args => widget.args;

  @override
  Widget build(BuildContext context) {
    final args = _args;
    if (args == null || args.profile.id != widget.requirementId) {
      return const _MissingSeeker();
    }
    final deck = ref.watch(seekerDeckProvider);
    final saved = deck.shortlisted.contains(args.profile.id);
    final profile = args.profile;
    final first = profile.name.trim().isEmpty
        ? 'them'
        : profile.name.trim().split(' ').first;
    final about = engineShowsDetail(EngineDetail.bio)
        ? profile.about.trim()
        : '';
    final top = MediaQuery.paddingOf(context).top;
    final bottom = MediaQuery.paddingOf(context).bottom;
    return Scaffold(
      key: const Key('seeker-preview'),
      backgroundColor: Colors.white,
      body: Stack(
        children: [
          ListView(
            padding: EdgeInsets.fromLTRB(20, top + 8, 20, 120 + bottom),
            children: [
              Row(
                children: [
                  HzBackButton(
                    onPressed: () => HomiziBackButton.leave(context),
                  ),
                  const Spacer(),
                  HzIconButton(
                    buttonKey: const Key('seeker-preview-heart'),
                    icon: saved
                        ? Icons.favorite_rounded
                        : Icons.favorite_border_rounded,
                    label: 'Shortlist',
                    onPressed: () => ref
                        .read(seekerDeckProvider.notifier)
                        .toggleShortlist(profile.id),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              _Hero(args: args),
              if (about.isNotEmpty) ...[
                const SizedBox(height: 18),
                Text.rich(
                  TextSpan(
                    children: [
                      TextSpan(
                        text: homiziText(context, 'About'),
                        style: Hz.display.copyWith(fontSize: 18),
                      ),
                      TextSpan(
                        text: ' $first',
                        style: Hz.serif.copyWith(fontSize: 19),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 10),
                Container(
                  key: const Key('seeker-preview-about'),
                  padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
                  decoration: const BoxDecoration(
                    color: Color(0xFFFFF6F1),
                    borderRadius: BorderRadius.horizontal(
                      right: Radius.circular(18),
                    ),
                    border: Border(
                      left: BorderSide(color: Hz.orange, width: 3),
                    ),
                  ),
                  child: Text(
                    '“${homiziText(context, about)}”',
                    style: const TextStyle(
                      fontSize: 14,
                      height: 1.55,
                      color: Hz.ink,
                    ),
                  ),
                ),
              ],
              if (profile.lifestyle.isNotEmpty) ...[
                const SizedBox(height: 16),
                const Text('INTERESTS', style: Hz.label),
                const SizedBox(height: 8),
                _ArtWords(labels: profile.lifestyle),
              ],
              if (profile.languages.isNotEmpty) ...[
                const SizedBox(height: 14),
                const Text('SPEAKS', style: Hz.label),
                const SizedBox(height: 8),
                _ArtWords(labels: profile.languages),
              ],
              const SizedBox(height: 20),
              Row(
                children: [
                  Expanded(
                    child: _TabPill(
                      tabKey: const Key('seeker-tab-why'),
                      label: 'Why $first fits',
                      on: _tab == 0,
                      onTap: () => setState(() => _tab = 0),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: _TabPill(
                      tabKey: const Key('seeker-tab-details'),
                      label: "$first's details",
                      on: _tab == 1,
                      onTap: () => setState(() => _tab = 1),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 18),
              if (_tab == 0) _WhyFits(args: args) else _Details(args: args),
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
                padding: EdgeInsets.fromLTRB(20, 16, 20, 14 + bottom),
                child: Row(
                  children: [
                    Expanded(
                      flex: 4,
                      child: HzLineButton(
                        buttonKey: const Key('seeker-not-fit'),
                        label: 'Pass',
                        onPressed: () => _notFit(args),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      flex: 6,
                      child: HzPlainCta(
                        buttonKey: const Key('seeker-message'),
                        label: 'Invite to visit',
                        onPressed: () => _message(args),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _notFit(SeekerPreviewArgs args) async {
    ref.read(seekerDeckProvider.notifier).dismiss(args.profile.id);
    if (!mounted) {
      return;
    }
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (routeContext) => SeekerConfirmScreen(
          title: 'Not a fit',
          message:
              '${args.profile.name} is hidden for ${args.property.label}. Phone, email, and verification documents were not used.',
          actionLabel: 'Back to seekers',
          onAction: () {
            final navigator = Navigator.of(routeContext);
            navigator.pop();
            if (navigator.canPop()) {
              navigator.pop();
            }
          },
        ),
      ),
    );
  }

  Future<void> _message(SeekerPreviewArgs args) async {
    ref.read(seekerDeckProvider.notifier).connect(args.profile.id);
    final profile = args.profile;
    final other = profile.userId.trim().isNotEmpty
        ? profile.userId.trim()
        : profile.id;
    await openProfileChat(
      context,
      ref,
      otherUserId: other,
      name: profile.name,
      avatarUrl: profile.photoAsset,
      listingTitle: args.property.label,
      profilePath: RoutePaths.seekerPreview(profile.id),
      offerVisits: true,
    );
  }
}

class _MissingSeeker extends StatelessWidget {
  const _MissingSeeker();

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: HomiziColors.white,
      appBar: const HzAppBar(title: 'Seeker'),
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Image.asset(
                'assets/images/choice/glass_flatmates.webp',
                width: 170,
                height: 130,
                fit: BoxFit.contain,
                excludeFromSemantics: true,
                errorBuilder: (_, _, _) => const SizedBox(height: 130),
              ),
              const SizedBox(height: 16),
              Text(
                homiziText(
                  context,
                  'Open this seeker from Interested Seekers.',
                ),
                textAlign: TextAlign.center,
                style: const TextStyle(
                  color: HomiziColors.muted,
                  fontSize: 15,
                  height: 1.45,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// The orange card: photo with the fit, name, line and three traits.
class _Hero extends StatelessWidget {
  const _Hero({required this.args});

  final SeekerPreviewArgs args;

  @override
  Widget build(BuildContext context) {
    final profile = args.profile;
    final name = profile.name.trim();
    final parts = name.split(' ');
    final firstName = parts.first;
    final rest = parts.length > 1 ? parts.sublist(1).join(' ') : '';
    final line = [
      if (engineShowsDetail(EngineDetail.occupation) &&
          profile.occupationLabel.trim().isNotEmpty)
        profile.occupationLabel.trim(),
      if (profile.hometown.trim().isNotEmpty)
        'moving from ${profile.hometown.trim()}',
    ].join(' · ');
    final traits = <(String, String)>[
      if (profile.lifestyleKnown)
        profile.wantsNonVeg ? ('food_non_veg', 'Non-veg') : ('food_veg', 'Veg'),
      if (profile.occupationLabel.trim().isNotEmpty)
        ('job_working', profile.occupationLabel.trim()),
      if (profile.lifestyleKnown)
        profile.smokes ? ('smoke_yes', 'Smokes') : ('smoke_no', 'No smoking'),
      if (profile.hasPets) ('pets_ok', 'Has pets'),
    ].take(3).toList();
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 20, 16, 18),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(24),
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFFE04A1A), Color(0xFFD63E12), Color(0xFFA82F0C)],
          stops: [0, 0.45, 1],
        ),
        boxShadow: const [
          BoxShadow(
            color: Color(0x42D63E12),
            blurRadius: 22,
            offset: Offset(0, 10),
          ),
        ],
      ),
      child: Column(
        children: [
          SizedBox(
            width: 120,
            height: 136,
            child: Stack(
              clipBehavior: Clip.none,
              alignment: Alignment.topCenter,
              children: [
                Positioned(
                  top: 16,
                  child: Container(
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      border: Border.all(color: Colors.white, width: 3),
                    ),
                    child: GestureDetector(
                      key: Key('seeker-photo-${profile.id}'),
                      onTap: () => openProfilePhotoViewer(
                        context: context,
                        heroTag: 'seeker-photo-${profile.id}',
                        name: profile.name,
                        photoRef: profile.photoAsset.isEmpty
                            ? null
                            : profile.photoAsset,
                      ),
                      child: Hero(
                        tag: 'seeker-photo-${profile.id}',
                        child: HzPhoto(
                          photo: profile.photoAsset,
                          name: profile.name,
                          size: 104,
                        ),
                      ),
                    ),
                  ),
                ),
                Positioned(
                  top: -6,
                  child: Column(
                    children: [
                      HomiziWaterScore(
                        key: const Key('seeker-preview-percent'),
                        percent: args.fit.percent,
                        size: 50,
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 10),
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Flexible(
                child: Text.rich(
                  TextSpan(
                    children: [
                      TextSpan(text: homiziText(context, firstName)),
                      if (rest.isNotEmpty)
                        TextSpan(
                          text: ' $rest',
                          style: Hz.serif.copyWith(
                            fontSize: 25,
                            color: const Color(0xFFFFE6DA),
                          ),
                        ),
                      if (profile.age != null)
                        TextSpan(text: ', ${profile.age}'),
                    ],
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: Hz.display.copyWith(fontSize: 24, color: Colors.white),
                ),
              ),
              if (profile.verified) ...[
                const SizedBox(width: 6),
                Container(
                  width: 24,
                  height: 24,
                  decoration: const BoxDecoration(
                    color: Colors.white,
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(
                    Icons.verified_user_outlined,
                    size: 15,
                    color: Color(0xFF1E6B3A),
                  ),
                ),
              ],
            ],
          ),
          if (line.isNotEmpty) ...[
            const SizedBox(height: 4),
            Text(
              homiziText(context, line),
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 13.5, color: Color(0xEBFFFFFF)),
            ),
          ],
          if (traits.isNotEmpty) ...[
            const SizedBox(height: 12),
            Wrap(
              alignment: WrapAlignment.center,
              spacing: 14,
              runSpacing: 6,
              children: [
                for (final trait in traits)
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      HzArt(trait.$1, size: 26),
                      const SizedBox(width: 5),
                      Text(
                        homiziText(context, trait.$2),
                        style: const TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w700,
                          color: Colors.white,
                        ),
                      ),
                    ],
                  ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

/// A row of pictures with words, for interests and languages.
class _ArtWords extends StatelessWidget {
  const _ArtWords({required this.labels});

  final List<String> labels;

  @override
  Widget build(BuildContext context) {
    return Wrap(
      spacing: 14,
      runSpacing: 8,
      children: [
        for (final label in labels.take(6))
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (choicePhotoAsset(label) case final String asset)
                SizedBox(
                  width: 28,
                  height: 28,
                  child: Image.asset(
                    asset,
                    fit: BoxFit.contain,
                    excludeFromSemantics: true,
                    errorBuilder: (_, _, _) => const SizedBox.shrink(),
                  ),
                ),
              const SizedBox(width: 6),
              Text(
                homiziText(context, label),
                style: const TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  color: Hz.ink,
                ),
              ),
            ],
          ),
      ],
    );
  }
}

class _TabPill extends StatelessWidget {
  const _TabPill({
    required this.tabKey,
    required this.label,
    required this.on,
    required this.onTap,
  });

  final Key tabKey;
  final String label;
  final bool on;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      key: tabKey,
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 220),
        height: 44,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: on ? const Color(0xFFFFF1EB) : Colors.transparent,
          borderRadius: BorderRadius.circular(14),
        ),
        child: Text(
          homiziText(context, label),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            fontSize: 14,
            fontWeight: FontWeight.w700,
            color: on ? const Color(0xFFB3330F) : Hz.muted,
          ),
        ),
      ),
    );
  }
}

/// "Why {name} fits": the budget against the rent, then each reason the
/// score gave, ticked, and anything that does not fit, plain.
class _WhyFits extends StatelessWidget {
  const _WhyFits({required this.args});

  final SeekerPreviewArgs args;

  @override
  Widget build(BuildContext context) {
    final profile = args.profile;
    final rent = args.property.rentInr;
    final low = profile.budgetMinInr;
    final high = profile.budgetMaxInr;
    final budget = profile.hasBudget && rent > 0 && high > 0;
    final fits = budget && rent >= low && rent <= high;
    return Column(
      key: const Key('seeker-preview-why'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (budget) ...[
          Row(
            children: [
              Expanded(
                child: Text(
                  homiziText(
                    context,
                    fits ? 'Budget fits your rent' : 'Budget and your rent',
                  ),
                  style: Hz.display.copyWith(fontSize: 15, letterSpacing: 0),
                ),
              ),
              _Tick(on: fits),
            ],
          ),
          const SizedBox(height: 14),
          _BudgetBar(low: low, high: high, rent: rent),
          const SizedBox(height: 14),
          const Divider(height: 1, color: Color(0xFFF0EBE6)),
        ],
        for (final reason in args.fit.topReasons) ...[
          _ReasonRow(text: reason, on: true),
          const Divider(height: 1, color: Color(0xFFF0EBE6)),
        ],
        for (final gap in args.fit.missing) ...[
          _ReasonRow(text: gap, on: false),
          const Divider(height: 1, color: Color(0xFFF0EBE6)),
        ],
      ],
    );
  }
}

class _BudgetBar extends StatelessWidget {
  const _BudgetBar({required this.low, required this.high, required this.rent});

  final int low;
  final int high;
  final int rent;

  @override
  Widget build(BuildContext context) {
    final from = (low > 0 ? low : high) * 0.8;
    final to = high * 1.2;
    double at(num value) =>
        ((value - from) / (to - from)).clamp(0, 1).toDouble();
    return LayoutBuilder(
      builder: (context, box) {
        final width = box.maxWidth;
        return Column(
          children: [
            SizedBox(
              height: 22,
              child: Stack(
                alignment: Alignment.centerLeft,
                children: [
                  Container(
                    height: 8,
                    decoration: BoxDecoration(
                      color: const Color(0xFFF1ECE8),
                      borderRadius: BorderRadius.circular(8),
                    ),
                  ),
                  Positioned(
                    left: width * at(low > 0 ? low : high),
                    width: (width * (at(high) - at(low > 0 ? low : high)))
                        .clamp(0.0, width),
                    child: Container(
                      height: 8,
                      decoration: BoxDecoration(
                        color: const Color(0xFFFAD2C2),
                        borderRadius: BorderRadius.circular(8),
                      ),
                    ),
                  ),
                  Positioned(
                    left: (width * at(rent) - 11)
                        .clamp(0.0, width - 22)
                        .toDouble(),
                    child: Container(
                      width: 22,
                      height: 22,
                      decoration: BoxDecoration(
                        color: Hz.accent,
                        shape: BoxShape.circle,
                        border: Border.all(color: Colors.white, width: 3),
                        boxShadow: const [
                          BoxShadow(
                            color: Color(0x33D63E12),
                            blurRadius: 6,
                            offset: Offset(0, 2),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                Text(
                  low > 0 ? formatInr(low) : '',
                  style: const TextStyle(fontSize: 12, color: Hz.muted),
                ),
                Expanded(
                  child: Text(
                    '${homiziText(context, 'Your rent')} ${formatInr(rent)}',
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w700,
                      color: Hz.accent,
                    ),
                  ),
                ),
                Text(
                  formatInr(high),
                  style: const TextStyle(fontSize: 12, color: Hz.muted),
                ),
              ],
            ),
          ],
        );
      },
    );
  }
}

class _ReasonRow extends StatelessWidget {
  const _ReasonRow({required this.text, required this.on});

  final String text;
  final bool on;

  @override
  Widget build(BuildContext context) {
    final asset = choicePhotoAsset(text);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 12),
      child: Row(
        children: [
          SizedBox(
            width: 52,
            height: 46,
            child: asset == null
                ? HzArt(on ? 'scene_verified' : 'step_rules', size: 46)
                : Image.asset(
                    asset,
                    fit: BoxFit.contain,
                    excludeFromSemantics: true,
                    errorBuilder: (_, _, _) => const SizedBox.shrink(),
                  ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Text(
              homiziText(context, text),
              style: TextStyle(
                fontSize: 14,
                height: 1.35,
                fontWeight: on ? FontWeight.w700 : FontWeight.w500,
                color: on ? Hz.ink : Hz.muted,
              ),
            ),
          ),
          const SizedBox(width: 8),
          _Tick(on: on),
        ],
      ),
    );
  }
}

class _Tick extends StatelessWidget {
  const _Tick({required this.on});

  final bool on;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 26,
      height: 26,
      decoration: BoxDecoration(
        color: on ? const Color(0xFFE7F5EC) : const Color(0xFFF0EBE6),
        shape: BoxShape.circle,
      ),
      child: Icon(
        on ? Icons.check_rounded : Icons.remove_rounded,
        size: 16,
        color: on ? const Color(0xFF1E6B3A) : Hz.muted,
      ),
    );
  }
}

/// "{name}'s details": what they are looking for.
class _Details extends StatelessWidget {
  const _Details({required this.args});

  final SeekerPreviewArgs args;

  @override
  Widget build(BuildContext context) {
    final profile = args.profile;
    final budget = profile.budgetText;
    final where = profile.localities.isEmpty
        ? profile.city
        : profile.localities.join(', ');
    final rows = <(String, String)>[
      if (profile.propertyLine.trim().isNotEmpty)
        ('Looking for', profile.propertyLine),
      if (profile.hasBudget)
        ('Budget', profile.perPerson ? '$budget / person' : budget),
      if (where.trim().isNotEmpty) ('Areas', where),
      if (profile.moveInLabel.isNotEmpty) ('Moves in', profile.moveInLabel),
      if (profile.lookingWith.isNotEmpty)
        ('Moving in with', profile.lookingWith),
      if (engineShowsDetail(EngineDetail.stayDuration) &&
          profile.stayLabel.isNotEmpty)
        ('Stays for', profile.stayLabel),
      for (final rule in profile.houseRules.take(3)) ('House rule', rule),
    ];
    if (rows.isEmpty) {
      return Text(
        homiziText(context, 'No details shared yet.'),
        style: const TextStyle(color: Hz.muted),
      );
    }
    return Column(
      key: const Key('seeker-preview-details'),
      children: [
        for (final row in rows) ...[
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 12),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SizedBox(
                  width: 120,
                  child: Text(
                    homiziText(context, row.$1),
                    style: const TextStyle(fontSize: 13, color: Hz.muted),
                  ),
                ),
                Expanded(
                  child: Text(
                    homiziText(context, row.$2),
                    style: const TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w700,
                      color: Hz.ink,
                    ),
                  ),
                ),
              ],
            ),
          ),
          const Divider(height: 1, color: Color(0xFFF0EBE6)),
        ],
      ],
    );
  }
}
