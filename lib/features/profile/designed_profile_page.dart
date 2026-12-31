import 'dart:async';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:homizi/core/backend/registration_repository.dart';
import 'package:homizi/core/format/inr.dart';
import 'package:homizi/core/l10n/translate.dart';
import 'package:homizi/core/routing/route_paths.dart';
import 'package:homizi/core/supabase/supabase_ready.dart';
import 'package:homizi/core/theme/homizi_colors.dart';
import 'package:homizi/core/widgets/current_user_avatar.dart';
import 'package:homizi/core/widgets/glass_surface.dart';
import 'package:homizi/core/widgets/homizi_date_field.dart';
import 'package:homizi/core/widgets/water_score.dart';
import 'package:homizi/features/account/auth_contact.dart';
import 'package:homizi/features/account/delete_account_flow.dart';
import 'package:homizi/features/browse/browse_place.dart';
import 'package:homizi/features/chat/open_profile_chat.dart';
import 'package:homizi/features/fit/fit_providers.dart';
import 'package:homizi/features/fit/fit_result.dart';
import 'package:homizi/features/fit/seeker_host_fit.dart';
import 'package:homizi/features/likes/social_graph_controller.dart';
import 'package:homizi/features/likes/social_snapshot.dart';
import 'package:homizi/features/owner/owner_rules.dart';
import 'package:homizi/features/post_property/pg_owner_mode.dart';
import 'package:homizi/features/profile/domain/profile_activity.dart';
import 'package:homizi/features/profile/photo_editor.dart';
import 'package:homizi/features/profile/profile_extras.dart';
import 'package:homizi/features/profile/profile_hub_providers.dart';
import 'package:homizi/features/profile/profile_photo_gallery.dart';
import 'package:homizi/features/profile/profile_tile_lines.dart';
import 'package:homizi/features/profile_create/verification_gate.dart';
import 'package:homizi/features/quality/quality_card.dart';
import 'package:homizi/features/roles/role_provider.dart';
import 'package:homizi/features/roommates/also_search_flats.dart';
import 'package:homizi/features/roommates/habit_compare.dart';
import 'package:homizi/features/session/log_out.dart';
import 'package:homizi/features/session/session_controller.dart';
import 'package:homizi/ui/design/hz.dart';
import 'package:homizi/ui/design/hz_social.dart';
import 'package:homizi/ui/kit/choice_photos.dart';
import 'package:homizi/ui/kit/handoff_widgets.dart' show handoffMotionOff;
import 'package:homizi/ui/kit/homizi_reveal.dart';
import 'package:homizi/ui/kit/homizi_sheet.dart';
import 'package:homizi/ui/kit/homizi_skeleton.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// Why to finish the profile, in the words of the people who read it:
/// tenants hear from owners, owners and PG owners from tenants, and
/// brokers from seekers. [wire] is the saved role name.
String profileStrengthLine(String wire) {
  switch (wire) {
    case 'owner':
    case 'pg':
      return 'Tenants trust complete profiles';
    case 'broker':
      return 'Seekers trust complete profiles';
  }
  return 'Owners reply faster to complete profiles';
}

/// One profile page for every role.
///
/// Own page has Edit and View. A visitor sees View, without edit or account,
/// plus the rules-engine fit and Message / Like.
class DesignedProfilePage extends ConsumerStatefulWidget {
  const DesignedProfilePage({this.userId, super.key});

  /// Null is the signed-in person.
  final String? userId;

  bool get visitor => userId != null && userId!.isNotEmpty;

  @override
  ConsumerState<DesignedProfilePage> createState() =>
      _DesignedProfilePageState();
}

class _ProfileRole {
  const _ProfileRole(this.wire, this.label);

  /// tenant, owner, pg or broker. Never guessed: an account with no saved
  /// role keeps the tenant layout and an empty [label].
  final String wire;

  /// The role's name, or empty when the database has no role for this person.
  final String label;
}

class _ListingCard {
  const _ListingCard({
    required this.title,
    required this.detail,
    required this.status,
    this.meta = '',
    this.id = '',
    this.draft = false,
  });

  /// `properties.id`: the tile opens this listing (a draft opens the editor).
  final String id;
  final bool draft;
  final String title;
  final String detail;
  final String status;
  final String meta;
}

/// One saved answer shown on a profile.
class _FactRow {
  const _FactRow(this.label, this.value);

  final String label;
  final String value;
}

/// A card of saved answers. Built only from filled values, so a section with
/// nothing in it never exists.
class _FactSection {
  const _FactSection(this.title, this.icon, this.rows);

  final String title;
  final IconData icon;
  final List<_FactRow> rows;
}

class _ProfileFacts {
  const _ProfileFacts({
    required this.role,
    required this.name,
    required this.subtitle,
    this.roleNames = const [],
    this.email = '',
    this.phone = '',
    this.gender = '',
    this.age = '',
    this.city = '',
    this.office = '',
    this.moveIn = '',
    this.budget = '',
    this.about = '',
    this.aboutRows = const [],
    this.habitRows = const [],
    this.ownerPrefRows = const [],
    this.listings = const [],
    this.pgRows = const [],
    this.brokerRows = const [],
    this.sections = const [],
    this.media = const ProfileMedia(),
    this.avatarUrl = '',
  });

  final _ProfileRole role;

  /// Every role name saved for this person, from the database.
  final List<String> roleNames;
  final String name;
  final String subtitle;
  final String email;
  final String phone;
  final String gender;
  final String age;
  final String city;
  final String office;
  final String moveIn;
  final String budget;

  /// Bio: `role_tenant.about_me` or `role_owner.bio`, one field.
  final String about;
  final List<(String, String)> aboutRows;
  final List<(String, String)> habitRows;
  final List<(String, String)> ownerPrefRows;
  final List<_ListingCard> listings;
  final List<(String, String)> pgRows;
  final List<(String, String)> brokerRows;

  /// What a visitor sees, section by section, from `member_profile`.
  final List<_FactSection> sections;
  final ProfileMedia media;

  /// The round profile photo other people see. Empty until one is set.
  final String avatarUrl;
}

class _DesignedProfilePageState extends ConsumerState<DesignedProfilePage> {
  var _edit = true;
  var _loading = true;
  _ProfileFacts? _facts;
  Future<ProfileActivity>? _activity;
  Future<ProfileTileLines?>? _lines;
  Future<(ProfileActivity, ProfileTileLines?)>? _tiles;

  /// The lines under the tiles and in "Who asked about you". Null hides them.
  Future<ProfileTileLines?> _linesFuture() =>
      _lines ??= loadProfileTileLines(ref);

  /// Tile counts and their lines, read together once.
  Future<(ProfileActivity, ProfileTileLines?)> _tilesFuture() {
    return _tiles ??= () async {
      final both = await Future.wait<Object?>([
        _activityFuture(),
        _linesFuture(),
      ]);
      return (both[0] as ProfileActivity, both[1] as ProfileTileLines?);
    }();
  }

  /// Counts for the tiles on your own page. Read once; empty on failure.
  Future<ProfileActivity> _activityFuture() {
    return _activity ??= () async {
      try {
        return await ref.read(profileHubGatewayProvider).loadActivity();
      } catch (_) {
        return ProfileActivity.empty;
      }
    }();
  }

  @override
  void initState() {
    super.initState();
    _edit = !widget.visitor;
    unawaited(_load());
    _countView();
  }

  /// A visitor's open counts toward the person's "views this week".
  void _countView() {
    final id = widget.userId;
    if (widget.visitor && id != null) {
      unawaited(recordProfileView(ref, id));
    }
  }

  @override
  void didUpdateWidget(covariant DesignedProfilePage oldWidget) {
    super.didUpdateWidget(oldWidget);
    // Another person's page opened in the same place: read them afresh,
    // never keep the last person's answers on screen.
    if (oldWidget.userId != widget.userId) {
      _edit = !widget.visitor;
      setState(() {
        _facts = null;
        _loading = true;
      });
      unawaited(_load());
      _countView();
    }
  }

  Future<void> _load() async {
    final wanted = widget.userId;
    final facts = await _readFacts(wanted);
    if (!mounted || wanted != widget.userId) {
      return;
    }
    setState(() {
      _facts = facts;
      _loading = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    // A role switch can finish on another page: read the profile again so
    // the role, its sections and "Switch role" match the new role.
    if (!widget.visitor) {
      ref.listen(currentRoleProvider, (previous, next) {
        if (previous != next && mounted) {
          unawaited(_load());
        }
      });
      ref.listen(pgOwnerModeProvider, (previous, next) {
        if (previous?.value != next.value && mounted) {
          unawaited(_load());
        }
      });
    }
    if (widget.visitor) {
      return _visitorPage();
    }
    final facts = _facts;
    return Scaffold(
      key: const Key('profile-me'),
      backgroundColor: Colors.white,
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 390),
            child: _loading || facts == null
                ? const ProfileSkeleton()
                : HomiziReveal(
                    child: Column(
                      children: [
                        Expanded(
                          child: ListView(
                            padding: const EdgeInsets.only(bottom: 110),
                            children: [
                              // Your own hero runs edge to edge, as the canvas.
                              _myHead(facts),
                              for (final child in <Widget>[
                                _myStats(facts),
                                _whoAsked(),
                                _howYouLive(facts),
                                _strength(facts),
                                _myMenu(facts),
                                // Only seekers show up in people decks.
                                if (facts.role.wire == 'tenant' ||
                                    facts.role.wire.isEmpty)
                                  const ProfileQualityCard(),
                                _tabs(),
                                if (_edit)
                                  ..._editBody(facts)
                                else
                                  ..._viewBody(facts),
                              ])
                                Padding(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 16,
                                  ),
                                  child: child,
                                ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
          ),
        ),
      ),
    );
  }

  /// A visited profile, as the canvas: a full photo hero, a white sheet
  /// with the match and facts, how they live, the fit, prompts and photos,
  /// then Message and Like pinned at the bottom.
  Widget _visitorPage() {
    final facts = _facts;
    return Scaffold(
      key: const Key('profile-visitor'),
      backgroundColor: Colors.white,
      body: _loading || facts == null
          ? const SafeArea(child: ProfileSkeleton())
          : HomiziReveal(
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 390),
                  child: Column(
                    children: [
                      Expanded(
                        child: ListView(
                          padding: const EdgeInsets.only(bottom: 28),
                          children: [
                            _head(facts),
                            Padding(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 20,
                              ),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                children: _viewBody(facts),
                              ),
                            ),
                          ],
                        ),
                      ),
                      _visitorBar(facts),
                    ],
                  ),
                ),
              ),
            ),
    );
  }

  /// The round back button over the hero photo.
  Widget _bar(_ProfileFacts facts) {
    return Row(
      children: [
        HzBackButton(
          key: const Key('profile-back'),
          onPressed: () {
            if (context.canPop()) {
              context.pop();
            } else {
              context.go(RoutePaths.home);
            }
          },
        ),
        const Spacer(),
      ],
    );
  }

  /// The canvas hero: the person's photos edge to edge, a dark fade, the
  /// name and age in white, and the white sheet's rounded lip.
  Widget _head(_ProfileFacts facts) {
    final urls = _photoUrls(facts);
    final photos = urls.isNotEmpty
        ? urls
        : [if (facts.avatarUrl.isNotEmpty) facts.avatarUrl];
    final top = MediaQuery.paddingOf(context).top;
    final years = RegExp(r'\d+').stringMatch(facts.age) ?? '';
    final title = [
      if (facts.name.trim().isNotEmpty) facts.name.trim(),
      if (years.isNotEmpty) years,
    ].join(', ');
    final line = [
      facts.subtitle,
      facts.city,
    ].where((part) => part.trim().isNotEmpty).join(' · ');
    return SizedBox(
      height: 330 + top,
      child: Stack(
        children: [
          Positioned.fill(child: _HeroPhotos(urls: photos)),
          const Positioned.fill(
            child: IgnorePointer(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [
                      Color(0x4D172033),
                      Color(0x00172033),
                      Color(0x00172033),
                      Color(0xBF172033),
                    ],
                    stops: [0, 0.3, 0.55, 1],
                  ),
                ),
              ),
            ),
          ),
          Positioned(top: top + 10, left: 20, right: 20, child: _bar(facts)),
          Positioned(
            left: 20,
            right: 20,
            bottom: 40,
            child: IgnorePointer(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (title.isNotEmpty)
                    Text(
                      title,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: Hz.display.copyWith(
                        color: Colors.white,
                        fontSize: 28,
                        height: 1.15,
                      ),
                    ),
                  if (line.isNotEmpty)
                    Padding(
                      padding: const EdgeInsets.only(top: 4),
                      child: Text(
                        line,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: Color(0xE6FFFFFF),
                          fontSize: 14,
                        ),
                      ),
                    ),
                  if (facts.roleNames.isNotEmpty)
                    Padding(
                      key: const Key('profile-role-chips'),
                      padding: const EdgeInsets.only(top: 8),
                      child: Wrap(
                        spacing: 6,
                        runSpacing: 6,
                        children: [
                          for (final name in facts.roleNames)
                            _rolePill(name, dark: true),
                        ],
                      ),
                    ),
                ],
              ),
            ),
          ),
          Positioned(
            left: 0,
            right: 0,
            bottom: -1,
            height: 25,
            child: Container(
              decoration: const BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
              ),
            ),
          ),
        ],
      ),
    );
  }

  List<String> _photoUrls(_ProfileFacts facts) {
    final store = ProfileMediaStore.tryLive();
    if (store == null) {
      return const [];
    }
    return [for (final photo in facts.media.photos) ?store.urlFor(photo.path)];
  }

  /// How complete your profile is, and the next thing to add.
  /// Each step of a complete profile: done, what to do, its short name.
  List<(bool, String, String)> _stepsOf(_ProfileFacts facts) {
    final photos = facts.media.photos.length;
    final answered = facts.media.prompts
        .where((prompt) => prompt.answer.trim().isNotEmpty)
        .length;
    return [
      (facts.name.trim().isNotEmpty, 'Add your name', 'Name'),
      (
        photos > 0 || facts.avatarUrl.isNotEmpty,
        'Add a profile photo',
        'Photo',
      ),
      (photos >= 3, 'Add at least 3 photos', 'Photos'),
      // Only tenants and owners have an About me field to fill in.
      if (facts.role.wire == 'tenant' || facts.role.wire == 'owner')
        (facts.about.trim().isNotEmpty, 'Fill in About me', 'About'),
      if (facts.role.wire == 'tenant') ...[
        (answered > 0, 'Answer one profile question', 'Answers'),
        (facts.habitRows.isNotEmpty, 'Add your habits', 'Habits'),
      ],
    ];
  }

  (int, String?) _strengthOf(_ProfileFacts facts) {
    final steps = _stepsOf(facts);
    final done = steps.where((step) => step.$1).length;
    final percent = steps.isEmpty ? 100 : (done * 100 / steps.length).round();
    final next = steps.where((step) => !step.$1).map((step) => step.$2);
    return (percent, next.isEmpty ? null : next.first);
  }

  /// "Finish your profile" as the canvas: a ring, a big italic percent,
  /// the steps with ticks, and the next thing to add.
  Widget _strength(_ProfileFacts facts) {
    final (percent, next) = _strengthOf(facts);
    final steps = _stepsOf(facts);
    final firstOpen = steps.indexWhere((step) => !step.$1);
    return Padding(
      key: const Key('profile-strength'),
      padding: const EdgeInsets.only(bottom: 16),
      child: DecoratedBox(
        decoration: Hz.card(),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  HomiziWaterScore(percent: percent, size: 52),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          next == null
                              ? 'Your profile is complete'
                              : 'Finish your profile',
                          style: Hz.display.copyWith(fontSize: 16),
                        ),
                        Text(
                          profileStrengthLine(facts.role.wire),
                          key: const Key('profile-strength-line'),
                          style: const TextStyle(color: Hz.muted, fontSize: 12),
                        ),
                      ],
                    ),
                  ),
                  Text('$percent%', style: Hz.serif.copyWith(fontSize: 26)),
                ],
              ),
              const SizedBox(height: 14),
              Row(
                children: [
                  for (var i = 0; i < steps.length; i++) ...[
                    if (i > 0)
                      Expanded(
                        child: Container(
                          height: 2,
                          margin: const EdgeInsets.only(bottom: 18),
                          color: steps[i].$1
                              ? const Color(0xFFFFC9B3)
                              : const Color(0xFFF0EAE4),
                        ),
                      ),
                    Column(
                      children: [
                        Container(
                          width: 26,
                          height: 26,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: steps[i].$1 ? Hz.accent : Colors.white,
                            border: Border.all(
                              color: steps[i].$1 || i == firstOpen
                                  ? Hz.accent
                                  : Hz.line,
                              width: 2,
                            ),
                          ),
                          child: steps[i].$1
                              ? const Icon(
                                  Icons.check_rounded,
                                  size: 15,
                                  color: Colors.white,
                                )
                              : i == firstOpen
                              ? Center(
                                  child: Container(
                                    width: 8,
                                    height: 8,
                                    decoration: const BoxDecoration(
                                      color: Hz.accent,
                                      shape: BoxShape.circle,
                                    ),
                                  ),
                                )
                              : null,
                        ),
                        const SizedBox(height: 4),
                        Text(
                          steps[i].$3,
                          style: TextStyle(
                            fontSize: 10.5,
                            fontWeight: FontWeight.w700,
                            color: i == firstOpen ? Hz.accent : Hz.ink,
                          ),
                        ),
                      ],
                    ),
                  ],
                ],
              ),
              if (next != null) ...[
                const SizedBox(height: 12),
                Material(
                  color: const Color(0xFFFFF3EC),
                  borderRadius: BorderRadius.circular(16),
                  child: InkWell(
                    key: const Key('profile-strength-next'),
                    borderRadius: BorderRadius.circular(16),
                    onTap: () => setState(() => _edit = true),
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(14, 12, 10, 12),
                      child: Row(
                        children: [
                          const HzArt('step_photo', size: 40),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  next,
                                  style: const TextStyle(
                                    fontSize: 14,
                                    fontWeight: FontWeight.w800,
                                    color: Hz.ink,
                                  ),
                                ),
                                Text(
                                  'Next: $next.',
                                  style: const TextStyle(
                                    fontSize: 12,
                                    color: Hz.muted,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          Container(
                            width: 34,
                            height: 34,
                            decoration: const BoxDecoration(
                              color: Hz.accent,
                              shape: BoxShape.circle,
                            ),
                            child: const Icon(
                              Icons.chevron_right_rounded,
                              color: Colors.white,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ] else
                const Padding(
                  padding: EdgeInsets.only(top: 10),
                  child: Text(
                    'Nothing left to add.',
                    style: TextStyle(color: Hz.muted, fontSize: 12.5),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  /// The menu card under your profile: needs, payments, settings, help.
  Widget _myMenu(_ProfileFacts facts) {
    final seeker = facts.role.wire == 'tenant' || facts.role.wire.isEmpty;
    final rows = <(String, String, IconData, String)>[
      if (seeker)
        (
          'My home needs',
          [
            if (facts.budget.isNotEmpty) 'Up to ${facts.budget}',
            if (facts.moveIn.isNotEmpty) facts.moveIn,
          ].join(' · '),
          Icons.home_outlined,
          '${RoutePaths.requirement}?kind=tenant',
        ),
      (
        'Payments',
        'Plans, receipts and payment history',
        Icons.credit_card_outlined,
        RoutePaths.payments,
      ),
      (
        'Settings',
        'Account, notifications, privacy',
        Icons.settings_outlined,
        RoutePaths.settings,
      ),
      (
        'Help and safety',
        'FAQs, report a problem, safety tips',
        Icons.info_outline_rounded,
        RoutePaths.help,
      ),
    ];
    return Padding(
      key: const Key('profile-me-menu'),
      padding: const EdgeInsets.only(bottom: 16),
      child: DecoratedBox(
        decoration: Hz.card(),
        child: Column(
          children: [
            for (var i = 0; i < rows.length; i++) ...[
              if (i > 0)
                const Divider(
                  height: 1,
                  indent: 66,
                  endIndent: 16,
                  color: Color(0xFFF0EBE6),
                ),
              InkWell(
                key: Key('profile-menu-$i'),
                onTap: () => context.push(rows[i].$4),
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 12, 12, 12),
                  child: Row(
                    children: [
                      Container(
                        width: 36,
                        height: 36,
                        decoration: BoxDecoration(
                          color: const Color(0xFFFFF1EB),
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Icon(rows[i].$3, size: 19, color: Hz.accent),
                      ),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              rows[i].$1,
                              style: const TextStyle(
                                fontSize: 15,
                                fontWeight: FontWeight.w700,
                                color: Hz.ink,
                              ),
                            ),
                            if (rows[i].$2.isNotEmpty)
                              Text(
                                rows[i].$2,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontSize: 12.5,
                                  color: Hz.muted,
                                ),
                              ),
                          ],
                        ),
                      ),
                      const Icon(Icons.chevron_right_rounded, color: Hz.muted),
                    ],
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  /// Your own page, as the canvas: a white hero with floating home
  /// pictures, your photo in a ring that fills as your profile does, your
  /// name in Fraunces, your details, and your roles as a switch.
  Widget _myHead(_ProfileFacts facts) {
    final photo = facts.avatarUrl.isNotEmpty
        ? facts.avatarUrl
        : facts.media.photos.isEmpty
        ? null
        : ProfileMediaStore.tryLive()?.urlFor(facts.media.photos.first.path);
    final letter = facts.name.trim().isEmpty
        ? '?'
        : facts.name.trim().substring(0, 1).toUpperCase();
    final (percent, _) = _strengthOf(facts);
    final details = [
      if (facts.age.isNotEmpty) facts.age,
      if (facts.gender.isNotEmpty) facts.gender,
      if (facts.city.isNotEmpty) facts.city,
    ].join(' · ');
    final looking = _lookingLine(facts);
    return Padding(
      key: const Key('profile-me-head'),
      padding: const EdgeInsets.only(bottom: 16),
      child: Container(
        decoration: const BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.vertical(bottom: Radius.circular(30)),
          border: Border(
            bottom: BorderSide(color: Color(0xFFFFE1D3), width: 3),
          ),
        ),
        clipBehavior: Clip.antiAlias,
        child: Stack(
          children: [
            const Positioned(
              top: 0,
              left: 0,
              right: 0,
              height: 4,
              child: ColoredBox(color: Color(0x8CF75620)),
            ),
            Positioned(
              top: 70,
              left: 0,
              right: 0,
              child: Center(
                child: Container(
                  width: 160,
                  height: 160,
                  decoration: const BoxDecoration(
                    color: Color(0xFFFFF1EB),
                    shape: BoxShape.circle,
                  ),
                ),
              ),
            ),
            const _FloatArt(
              'home_house',
              left: 30,
              top: 90,
              size: 52,
              delay: 0,
            ),
            const _FloatArt(
              'glass_flatmates',
              right: 30,
              top: 104,
              size: 52,
              delay: 0.4,
            ),
            const _FloatArt(
              'home_room',
              left: 16,
              top: 182,
              size: 48,
              delay: 0.7,
            ),
            const _FloatArt(
              'am_balcony',
              right: 18,
              top: 190,
              size: 46,
              delay: 0.2,
            ),
            const _FloatArt(
              'scene_chat',
              left: 66,
              top: 14,
              size: 36,
              delay: 0.5,
            ),
            const _FloatArt(
              'glass_2bhk',
              left: 214,
              top: 14,
              size: 38,
              delay: 0.9,
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 12, 16, 20),
              child: Column(
                children: [
                  Row(
                    children: [
                      const Spacer(),
                      _glassButton(
                        key: const Key('profile-me-view'),
                        icon: Icons.visibility_outlined,
                        label: 'See my public page',
                        onTap: () => setState(() => _edit = false),
                      ),
                      const SizedBox(width: 8),
                      _glassButton(
                        key: const Key('profile-me-settings'),
                        icon: Icons.settings_outlined,
                        label: 'Settings',
                        onTap: () => context.push(RoutePaths.settings),
                      ),
                    ],
                  ),
                  _avatarTap(
                    SizedBox(
                      width: 116,
                      height: 116,
                      child: Stack(
                        alignment: Alignment.center,
                        children: [
                          Positioned.fill(
                            child: TweenAnimationBuilder<double>(
                              tween: Tween(begin: 0, end: percent / 100),
                              duration: const Duration(milliseconds: 1400),
                              curve: const Cubic(0.65, 0, 0.35, 1),
                              builder: (context, value, _) => CustomPaint(
                                key: const Key('profile-me-ring'),
                                painter: _RingPainter(value),
                              ),
                            ),
                          ),
                          Container(
                            width: 102,
                            height: 102,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              border: Border.all(
                                color: HomiziColors.white,
                                width: 3,
                              ),
                            ),
                            child: ClipOval(
                              child: photo == null
                                  ? DecoratedBox(
                                      decoration: const BoxDecoration(
                                        gradient: LinearGradient(
                                          begin: Alignment.topLeft,
                                          end: Alignment.bottomRight,
                                          colors: [
                                            HomiziColors.logoOrange,
                                            HomiziColors.brandRedOrange,
                                          ],
                                        ),
                                      ),
                                      child: Center(
                                        child: Text(
                                          letter,
                                          style: Hz.serifName.copyWith(
                                            fontSize: 40,
                                            color: HomiziColors.white,
                                          ),
                                        ),
                                      ),
                                    )
                                  : Image.network(
                                      photo,
                                      fit: BoxFit.cover,
                                      frameBuilder: homiziPhotoFade,
                                    ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    size: 116,
                  ),
                  Transform.translate(
                    offset: const Offset(0, -14),
                    child: DecoratedBox(
                      key: const Key('profile-me-percent'),
                      decoration: BoxDecoration(
                        color: Hz.accent,
                        borderRadius: BorderRadius.circular(999),
                        border: Border.all(color: HomiziColors.white, width: 2),
                      ),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 4,
                        ),
                        child: Text(
                          percent >= 100
                              ? '$percent% complete'
                              : '$percent% complete · finish',
                          style: const TextStyle(
                            color: HomiziColors.white,
                            fontWeight: FontWeight.w800,
                            fontSize: 11,
                          ),
                        ),
                      ),
                    ),
                  ),
                  Text(
                    facts.name.isEmpty ? 'Add your name' : facts.name,
                    textAlign: TextAlign.center,
                    style: Hz.serifName.copyWith(fontSize: 30, height: 1.1),
                  ),
                  if (details.isNotEmpty || facts.subtitle.isNotEmpty)
                    Padding(
                      padding: const EdgeInsets.only(top: 4),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          const Icon(
                            Icons.verified_user_outlined,
                            size: 14,
                            color: Hz.orange,
                          ),
                          const SizedBox(width: 6),
                          Flexible(
                            child: Text(
                              details.isNotEmpty ? details : facts.subtitle,
                              textAlign: TextAlign.center,
                              style: const TextStyle(
                                color: Hz.ink,
                                fontSize: 13,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  if (facts.roleNames.isNotEmpty)
                    Container(
                      key: const Key('profile-role-chips'),
                      margin: const EdgeInsets.only(top: 16),
                      padding: const EdgeInsets.all(4),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(15),
                        border: Border.all(color: const Color(0xFFF0E2D8)),
                      ),
                      child: Row(
                        children: [
                          for (var i = 0; i < facts.roleNames.length; i++)
                            Expanded(
                              child: _rolePill(facts.roleNames[i], on: i == 0),
                            ),
                          if (facts.roleNames.length < 3)
                            Expanded(
                              child: InkWell(
                                key: const Key('profile-add-role'),
                                borderRadius: BorderRadius.circular(11),
                                onTap: () => unawaited(_switchRole()),
                                child: const SizedBox(
                                  height: 38,
                                  child: Center(
                                    child: Text(
                                      '+ Add role',
                                      style: TextStyle(
                                        fontSize: 13.5,
                                        fontWeight: FontWeight.w600,
                                        color: Hz.muted,
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            ),
                        ],
                      ),
                    ),
                  if (looking.isNotEmpty)
                    Padding(
                      padding: const EdgeInsets.only(top: 10),
                      child: Text(
                        looking,
                        key: const Key('profile-looking'),
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w600,
                          color: Hz.muted,
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// "Looking for …" from your own saved needs, never made up.
  String _lookingLine(_ProfileFacts facts) {
    switch (facts.role.wire) {
      case 'owner':
        return facts.listings.isEmpty
            ? 'List your home and meet verified tenants'
            : '${facts.listings.length} home'
                  '${facts.listings.length == 1 ? '' : 's'} listed';
      case 'broker':
        return 'Briefs, leads and visits';
      case 'pg':
        return 'Beds, enquiries and residents';
    }
    final parts = [
      if (facts.city.isNotEmpty) 'in ${facts.city}',
      if (facts.budget.isNotEmpty) profileBudgetPart(facts.budget),
    ];
    if (parts.isEmpty) {
      return '';
    }
    return 'Looking for a home ${parts.join(' · ')}';
  }

  Widget _glassButton({
    required Key key,
    required IconData icon,
    required String label,
    required VoidCallback onTap,
  }) {
    return Semantics(
      container: true,
      button: true,
      label: label,
      excludeSemantics: true,
      child: InkResponse(
        key: key,
        onTap: onTap,
        radius: 24,
        child: Container(
          width: 40,
          height: 40,
          decoration: const BoxDecoration(
            color: HomiziColors.white,
            shape: BoxShape.circle,
            boxShadow: [BoxShadow(color: HomiziColors.shadow, blurRadius: 10)],
          ),
          child: Icon(icon, size: 19, color: HomiziColors.ink),
        ),
      ),
    );
  }

  /// Four picture tiles with your real counts. Each opens its list.
  Widget _myStats(_ProfileFacts facts) {
    final seeker = facts.role.wire == 'tenant' || facts.role.wire.isEmpty;
    // Liked homes come from the same live likes graph as the Likes page's
    // Liked list, so the tile and that list never disagree. The older
    // profile_activity saved_count (interests 'save' rows) is only the
    // fallback before the graph loads.
    final graph = ref.watch(socialGraphProvider).asData?.value;
    final likedHomes = graph != null && graph.live
        ? graph.outgoingHomes(ref.watch(feedCityProvider)).length
        : null;
    return FutureBuilder<(ProfileActivity, ProfileTileLines?)>(
      future: _tilesFuture(),
      builder: (context, snapshot) {
        final a = snapshot.data?.$1 ?? ProfileActivity.empty;
        final lines = snapshot.data?.$2;
        final replies = lines?.likedHomeReplies ?? 0;
        final writer = lines?.latestWriter;
        final next = lines?.nextVisitAt;
        final tiles = <_StatTile>[
          if (seeker)
            _StatTile(
              'likes',
              'home_flat',
              likedHomes ?? a.savedCount,
              'Liked homes',
              RoutePaths.likes,
              replies <= 0
                  ? null
                  : '$replies new ${replies == 1 ? 'reply' : 'replies'}',
            )
          else
            _StatTile(
              'listings',
              'home_flat',
              facts.listings.length,
              'My listings',
              null,
            ),
          _StatTile(
            'matches',
            'home_flatmate',
            a.matchCount,
            'Matches',
            RoutePaths.matches,
            writer == null ? null : '$writer messaged you',
          ),
          _StatTile(
            'visits',
            'who_family',
            a.visitCount,
            'Visits',
            seeker ? RoutePaths.tenantVisits : null,
            next == null ? null : '${visitTimeLabel(next)} next',
          ),
          _StatTile(
            'requests',
            'work_home',
            a.requestCount,
            'Requests',
            RoutePaths.profileInquiries,
          ),
        ];
        return Padding(
          key: const Key('profile-me-stats'),
          padding: const EdgeInsets.only(bottom: 14),
          child: GridView.count(
            crossAxisCount: 2,
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            mainAxisSpacing: 10,
            crossAxisSpacing: 10,
            // Room for the sub-line under each label, so nothing is cut off.
            childAspectRatio: 1.12,
            children: [
              for (var i = 0; i < tiles.length; i++)
                _statTile(tiles[i], snapshot.hasData, i),
            ],
          ),
        );
      },
    );
  }

  /// "Who asked about you", as the canvas: your real request and view
  /// counts, opening the list of who asked. Hidden until the counts load.
  Widget _whoAsked() {
    return FutureBuilder<(ProfileActivity, ProfileTileLines?)>(
      future: _tilesFuture(),
      builder: (context, snapshot) {
        final a = snapshot.data?.$1;
        if (a == null) {
          return const SizedBox.shrink();
        }
        // Views of YOUR profile in the last 7 days and people who liked
        // you, from profile_tile_lines(). Homes you opened are not views of
        // you, so without the server counts only the requests show.
        final lines = snapshot.data?.$2;
        final line = lines == null
            ? (a.requestCount == 0
                  ? 'No requests yet'
                  : '${a.requestCount} ${a.requestCount == 1 ? 'request' : 'requests'}')
            : [
                '${lines.viewsWeek} ${lines.viewsWeek == 1 ? 'view' : 'views'} this week',
                if (lines.likedYou > 0) '${lines.likedYou} liked you',
              ].join(' · ');
        return Padding(
          padding: const EdgeInsets.only(bottom: 14),
          child: Material(
            color: Colors.transparent,
            child: InkWell(
              key: const Key('profile-who-asked'),
              borderRadius: BorderRadius.circular(20),
              onTap: () => context.push(RoutePaths.profileInquiries),
              child: Ink(
                padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(color: const Color(0xFFF3E4D9)),
                  gradient: const LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [Color(0xFFFFF3EA), Colors.white],
                    stops: [0, 0.7],
                  ),
                ),
                child: Row(
                  children: [
                    const HzArt('visit_common', size: 40),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            homiziText(context, 'Who asked about you'),
                            style: Hz.display.copyWith(fontSize: 14.5),
                          ),
                          const SizedBox(height: 2),
                          Row(
                            children: [
                              Container(
                                width: 7,
                                height: 7,
                                decoration: const BoxDecoration(
                                  color: Color(0xFF1E9E55),
                                  shape: BoxShape.circle,
                                ),
                              ),
                              const SizedBox(width: 6),
                              Expanded(
                                child: Text(
                                  homiziText(context, line),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    fontSize: 12,
                                    color: Hz.muted,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                    if (a.requestCount > 0)
                      Container(
                        key: const Key('profile-who-asked-count'),
                        constraints: const BoxConstraints(minWidth: 24),
                        height: 24,
                        padding: const EdgeInsets.symmetric(horizontal: 7),
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          color: Hz.accent,
                          borderRadius: BorderRadius.circular(99),
                        ),
                        child: Text(
                          '${a.requestCount}',
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 12,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      )
                    else
                      const Icon(Icons.chevron_right_rounded, color: Hz.muted),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }

  /// "How you live", as the canvas: your saved habits as pictures with a
  /// short answer under each. Only habits that have a picture show here.
  Widget _howYouLive(_ProfileFacts facts) {
    final rows = [
      for (final (label, value) in facts.habitRows)
        if (choicePhotoAsset(value, group: label) case final asset?)
          (label, value, asset),
    ];
    if (rows.isEmpty) {
      return const SizedBox.shrink();
    }
    return Padding(
      key: const Key('profile-how-you-live'),
      padding: const EdgeInsets.only(bottom: 14),
      child: Container(
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
        decoration: Hz.card(),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    homiziText(context, 'How you live'),
                    style: Hz.display.copyWith(
                      fontSize: 16.5,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                GestureDetector(
                  key: const Key('profile-how-you-live-edit'),
                  onTap: () => setState(() => _edit = true),
                  child: Text(
                    homiziText(context, 'Edit'),
                    style: const TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w700,
                      color: Hz.ink,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: [
                  for (final (label, value, asset) in rows)
                    SizedBox(
                      width: 66,
                      child: Column(
                        children: [
                          SizedBox(
                            width: 52,
                            height: 52,
                            child: Center(
                              child: Image.asset(
                                asset,
                                width: 38,
                                height: 36,
                                fit: BoxFit.contain,
                                excludeFromSemantics: true,
                                errorBuilder: (_, _, _) =>
                                    const SizedBox.shrink(),
                              ),
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            homiziText(context, habitPictureLine(label, value)),
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            textAlign: TextAlign.center,
                            style: const TextStyle(
                              fontSize: 10.5,
                              height: 1.2,
                              fontWeight: FontWeight.w700,
                              color: Hz.ink,
                            ),
                          ),
                        ],
                      ),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _statTile(_StatTile tile, bool ready, int index) {
    final route = tile.route;
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: Duration(milliseconds: 420 + index * 90),
      curve: Curves.easeOutBack,
      builder: (context, t, child) => Opacity(
        opacity: t.clamp(0.0, 1.0),
        child: Transform.translate(
          offset: Offset(0, (1 - t) * 14),
          child: child,
        ),
      ),
      child: Material(
        color: HomiziColors.white,
        borderRadius: BorderRadius.circular(20),
        child: InkWell(
          key: Key('profile-me-stat-${tile.id}'),
          borderRadius: BorderRadius.circular(20),
          onTap: route == null ? null : () => context.push(route),
          child: Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: const Color(0xFFF0EAE4)),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                HzArt(tile.picture, size: 50),
                const Spacer(),
                Text(
                  ready ? '${tile.count}' : '–',
                  style: Hz.display.copyWith(fontSize: 22),
                ),
                Text(
                  tile.label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontWeight: FontWeight.w700,
                    fontSize: 13,
                    color: HomiziColors.ink,
                  ),
                ),
                if (tile.line case final line?)
                  Text(
                    homiziText(context, line),
                    key: Key('profile-me-stat-${tile.id}-line'),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 11.5, color: Hz.muted),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _tabs() {
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: HomiziColors.field,
          borderRadius: BorderRadius.circular(12),
        ),
        child: Row(
          children: [
            _tab('Edit', _edit, const Key('profile-tab-edit'), () {
              setState(() => _edit = true);
            }),
            _tab('View', !_edit, const Key('profile-tab-view'), () {
              setState(() => _edit = false);
            }),
          ],
        ),
      ),
    );
  }

  Widget _tab(String label, bool on, Key key, VoidCallback tap) {
    return Expanded(
      child: GestureDetector(
        key: key,
        onTap: tap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 160),
          margin: const EdgeInsets.all(3),
          padding: const EdgeInsets.symmetric(vertical: 10),
          decoration: BoxDecoration(
            color: on ? HomiziColors.white : null,
            borderRadius: BorderRadius.circular(9),
            boxShadow: on
                ? const [
                    BoxShadow(
                      color: HomiziColors.glassShadowSoft,
                      blurRadius: 6,
                      offset: Offset(0, 2),
                    ),
                  ]
                : null,
          ),
          alignment: Alignment.center,
          child: Text(
            label,
            style: TextStyle(
              fontFamily: 'PlusJakartaSans',
              fontWeight: on ? FontWeight.w700 : FontWeight.w500,
              color: on ? HomiziColors.ink : HomiziColors.muted,
            ),
          ),
        ),
      ),
    );
  }

  List<Widget> _editBody(_ProfileFacts facts) {
    final reply = repliesInAboutMinutes(facts.media.replyMinutes);
    return [
      if (reply != null) _reply(reply),
      _section('My photos'),
      _photoGrid(facts, editing: true),
      if (facts.role.wire == 'tenant') ...[
        _section('My answers'),
        _prompts(facts, editing: true),
        _section('About me'),
        _aboutEditor(facts),
        _card([
          for (final row in facts.aboutRows)
            if (row.$1 != 'About me') row,
        ]),
        if (facts.habitRows.isNotEmpty) ...[
          _section('My habits'),
          _card(facts.habitRows),
        ],
        // A room-sharer's own posts, so they can open and edit them.
        if (facts.listings.isNotEmpty) ...[
          _section('My listings'),
          for (final home in facts.listings) _home(home),
        ],
      ],
      if (facts.role.wire == 'owner' || facts.role.wire == 'broker') ...[
        _section('About me'),
        if (facts.role.wire == 'owner') _aboutEditor(facts),
        _card([
          for (final row in facts.aboutRows)
            if (row.$1 != 'About me' || facts.role.wire != 'owner') row,
        ]),
        _section('My listings'),
        for (final home in facts.listings) _home(home),
        _addListing(facts.role.wire),
        if (facts.role.wire == 'owner' && facts.ownerPrefRows.isNotEmpty) ...[
          _section('Preference of owner'),
          _card(facts.ownerPrefRows),
        ],
        if (facts.role.wire == 'broker' && facts.brokerRows.isNotEmpty) ...[
          _section('Broker details'),
          _card(facts.brokerRows),
        ],
      ],
      if (facts.role.wire == 'pg') ...[
        if (facts.aboutRows.isNotEmpty) ...[
          _section('About me'),
          _card(facts.aboutRows),
        ],
        if (facts.pgRows.isNotEmpty) ...[
          _section('My PG'),
          _card(facts.pgRows),
        ],
        _section('My listings'),
        for (final home in facts.listings) _home(home),
        _addListing(facts.role.wire),
      ],
      // A flatmate-only seeker can add a flat search here. The Roommate
      // page itself shows people only.
      const AlsoSearchFlatsCard(),
      _section('Account · only you see this'),
      _card([
        if (facts.email.isNotEmpty) ('Email', _maskEmail(facts.email)),
        if (facts.phone.isNotEmpty) ('Phone', _maskPhone(facts.phone)),
        (
          'Switch role',
          facts.role.label.isEmpty
              ? 'Choose a role'
              : 'Now: ${facts.role.label}',
        ),
        ('Settings', 'Language, alerts, privacy'),
        ('Help and support', 'Questions, safety, contact'),
        ('Delete account', 'Removes this account, then signs out'),
        ('Log out', ''),
      ]),
      const SizedBox(height: 8),
    ];
  }

  Widget _rolePill(String name, {bool dark = false, bool on = false}) {
    return InkWell(
      key: Key('profile-role-${name.toLowerCase().replaceAll(' ', '-')}'),
      borderRadius: BorderRadius.circular(11),
      onTap: on || dark ? null : () => unawaited(_switchRole()),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 220),
        height: 38,
        alignment: Alignment.center,
        padding: const EdgeInsets.symmetric(horizontal: 8),
        decoration: BoxDecoration(
          color: dark
              ? const Color(0x24FFFFFF)
              : on
              ? const Color(0xFFFFEDE4)
              : Colors.transparent,
          borderRadius: BorderRadius.circular(11),
        ),
        child: Text(
          name,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            color: dark
                ? HomiziColors.white
                : on
                ? Hz.accent
                : Hz.muted,
            fontWeight: on ? FontWeight.w700 : FontWeight.w600,
            fontSize: 13.5,
          ),
        ),
      ),
    );
  }

  List<Widget> _viewBody(_ProfileFacts facts) {
    if (widget.visitor) {
      return _visitorBody(facts);
    }
    final reply = repliesInAboutMinutes(facts.media.replyMinutes);
    final chips = [
      if (facts.age.isNotEmpty) facts.age,
      if (facts.gender.isNotEmpty) facts.gender,
      if (facts.city.isNotEmpty) facts.city,
      if (facts.office.isNotEmpty) facts.office,
      if (facts.moveIn.isNotEmpty) facts.moveIn,
      if (facts.listings.isNotEmpty)
        '${facts.listings.length} listing${facts.listings.length == 1 ? '' : 's'}',
    ];
    var shown = 0;
    return [
      if (!widget.visitor)
        const Padding(
          padding: EdgeInsets.only(bottom: 8),
          child: Text(
            'Exactly what visitors see: no edit options, no account settings',
            style: TextStyle(color: HomiziColors.muted, fontSize: 12),
          ),
        ),
      if (facts.role.wire != 'tenant' && _photoUrls(facts).isNotEmpty)
        Padding(
          key: facts.media.photos.length > 1
              ? const Key('profile-more-photos')
              : const Key('profile-photos'),
          padding: const EdgeInsets.only(bottom: 12),
          child: ProfilePhotoGrid(urls: _photoUrls(facts)),
        ),
      if (chips.isNotEmpty) _chips(chips),
      if (reply != null) _reply(reply),
      if (facts.about.trim().isNotEmpty)
        _FactReveal(
          key: const Key('profile-about-card'),
          index: shown++,
          child: _aboutCard(facts.about.trim()),
        ),
      ..._interleaved(facts, () => shown++),
      if (facts.listings.isNotEmpty) ...[
        _section('Listings'),
        for (final home in facts.listings) _home(home),
      ],
    ];
  }

  /// Tenant profile order: photo 1 + prompt 1, Habits, photo 2 + prompt 2,
  /// Work and languages, photo 3 + prompt 3, Looking for, then the rest.
  /// Other roles keep their sections, then their answered prompts.
  List<Widget> _interleaved(_ProfileFacts facts, int Function() next) {
    final urls = _photoUrls(facts);
    final prompts = [
      for (final prompt in facts.media.prompts)
        if (prompt.answer.trim().isNotEmpty) prompt,
    ];
    final sections = [...facts.sections];
    Widget sectionCard(_FactSection section) => _FactReveal(
      key: Key('profile-section-${section.title.toLowerCase()}'),
      index: next(),
      child: _factCard(section),
    );
    List<Widget> take(String title) {
      final at = sections.indexWhere((s) => s.title == title);
      if (at < 0) {
        return const [];
      }
      return [sectionCard(sections.removeAt(at))];
    }

    Widget? pair(int i) {
      final photo = i < urls.length ? urls[i] : null;
      final prompt = i < prompts.length ? prompts[i] : null;
      if (photo == null && prompt == null) {
        return null;
      }
      return _PhotoPromptCard(
        key: Key('profile-pair-$i'),
        photo: photo,
        photos: urls,
        photoIndex: i,
        question: prompt?.question ?? '',
        answer: prompt?.answer.trim() ?? '',
      );
    }

    if (facts.role.wire != 'tenant') {
      return [
        for (final section in sections) sectionCard(section),
        for (final prompt in prompts)
          _PhotoPromptCard(
            photo: null,
            photos: const [],
            photoIndex: -1,
            question: prompt.question,
            answer: prompt.answer.trim(),
          ),
      ];
    }
    final out = <Widget>[
      ?pair(0),
      ...take('Habits'),
      ?pair(1),
      ...take('Work and languages'),
      ?pair(2),
      ...take('Looking for'),
      for (final section in sections) sectionCard(section),
    ];
    // Anything past the third photo or prompt.
    final extra = urls.length > prompts.length ? urls.length : prompts.length;
    for (var i = 3; i < extra; i++) {
      final card = pair(i);
      if (card != null) {
        out.add(card);
      }
    }
    return out;
  }

  Widget _aboutCard(String about) {
    return Container(
      margin: const EdgeInsets.only(top: 12),
      padding: const EdgeInsets.all(14),
      decoration: glassCardDecoration(radius: 16),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const _IconDisc(Icons.format_quote_rounded),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'About',
                  style: TextStyle(
                    fontFamily: 'PlusJakartaSans',
                    fontWeight: FontWeight.w800,
                    color: HomiziColors.ink,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  about,
                  style: const TextStyle(color: HomiziColors.ink, height: 1.35),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _factCard(_FactSection section) {
    // Habits show as studio pictures, like the sign-up choices.
    final pictures = section.title == 'Habits';
    final pictured = [
      if (pictures)
        for (final row in section.rows)
          if (_habitPicture(row) != null) row,
    ];
    final plain = [
      for (final row in section.rows)
        if (!pictured.contains(row)) row,
    ];
    return Container(
      margin: const EdgeInsets.only(top: 12),
      padding: const EdgeInsets.all(14),
      decoration: glassCardDecoration(radius: 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              _IconDisc(section.icon),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  section.title,
                  style: const TextStyle(
                    fontFamily: 'PlusJakartaSans',
                    fontWeight: FontWeight.w800,
                    color: HomiziColors.ink,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          if (pictured.isNotEmpty) ...[
            const SizedBox(height: 4),
            GridView.count(
              key: Key('profile-pictures-${section.title.toLowerCase()}'),
              crossAxisCount: 3,
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              mainAxisSpacing: 8,
              crossAxisSpacing: 8,
              childAspectRatio: 0.95,
              children: [for (final row in pictured) _HabitTile(row: row)],
            ),
            const SizedBox(height: 6),
          ],
          for (final row in plain)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 6),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(
                    _rowIcon(row.label),
                    size: 18,
                    color: HomiziColors.logoOrange,
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    flex: 4,
                    child: Text(
                      row.label,
                      style: const TextStyle(
                        color: HomiziColors.muted,
                        fontSize: 13,
                      ),
                    ),
                  ),
                  Expanded(
                    flex: 6,
                    child: Text(
                      row.value,
                      textAlign: TextAlign.end,
                      style: const TextStyle(
                        color: HomiziColors.ink,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }

  /// The white sheet under a visited profile's hero, in canvas order.
  List<Widget> _visitorBody(_ProfileFacts facts) {
    final reply = repliesInAboutMinutes(facts.media.replyMinutes);
    final first = facts.name.trim().split(' ').first;
    final sections = [...facts.sections];
    final habitsAt = sections.indexWhere((s) => s.title == 'Habits');
    final habits = habitsAt < 0 ? null : sections.removeAt(habitsAt);
    final looking = sections.where((s) => s.title == 'Looking for').firstOrNull;
    final savedBudget =
        looking?.rows
            .where((row) => row.label == 'Budget')
            .firstOrNull
            ?.value ??
        '';
    final budget = savedBudget.isNotEmpty ? savedBudget : facts.budget;
    final move = facts.moveIn.startsWith('Move-in ')
        ? 'From ${facts.moveIn.substring(8)}'
        : facts.moveIn;
    final fit = _visitorFit(facts);
    final pills = <Widget>[
      if (fit?.score case final score?)
        Container(
          key: const Key('profile-match-pill'),
          height: 28,
          alignment: Alignment.center,
          padding: const EdgeInsets.symmetric(horizontal: 10),
          decoration: BoxDecoration(
            color: const Color(0xFFFFF1EB),
            borderRadius: BorderRadius.circular(99),
          ),
          child: Text(
            homiziText(context, '$score% match'),
            style: const TextStyle(
              color: Color(0xFFCC3015),
              fontWeight: FontWeight.w700,
              fontSize: 12.5,
            ),
          ),
        ),
      for (final text in [budget, move, facts.gender, facts.office])
        if (text.trim().isNotEmpty) _softChip(text.trim()),
    ];
    final pictured = [
      if (habits != null)
        for (final row in habits.rows)
          if (_habitPicture(row) != null) row,
    ];
    final plainHabits = [
      if (habits != null)
        for (final row in habits.rows)
          if (!pictured.contains(row)) row,
    ];
    // "Same as you" / "You: x" under each habit, from both people's saved
    // answers (flatmate_habit_compare). Hidden until both answered.
    final compare = habits == null
        ? const <String, HabitCompare>{}
        : ref
                  .watch(flatmateHabitCompareProvider(widget.userId ?? ''))
                  .asData
                  ?.value ??
              const <String, HabitCompare>{};
    final prompts = [
      for (final prompt in facts.media.prompts)
        if (prompt.answer.trim().isNotEmpty) prompt,
    ];
    final urls = _photoUrls(facts);
    var shown = 0;
    return [
      if (pills.isNotEmpty)
        Padding(
          padding: const EdgeInsets.only(top: 2),
          child: Wrap(spacing: 10, runSpacing: 8, children: pills),
        ),
      if (reply != null)
        Padding(
          padding: const EdgeInsets.only(top: 12),
          child: Row(
            children: [
              Container(
                width: 7,
                height: 7,
                decoration: const BoxDecoration(
                  color: Color(0xFF22A55B),
                  shape: BoxShape.circle,
                ),
              ),
              const SizedBox(width: 7),
              Expanded(
                child: Text(
                  reply,
                  key: const Key('profile-reply-minutes'),
                  style: const TextStyle(
                    color: Hz.muted,
                    fontSize: 12.5,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
          ),
        ),
      if (facts.about.trim().isNotEmpty)
        _FactReveal(
          key: const Key('profile-about-card'),
          index: shown++,
          child: Padding(
            padding: const EdgeInsets.only(top: 14),
            child: Text(
              facts.about.trim(),
              style: const TextStyle(
                color: Hz.ink,
                fontSize: 14.5,
                height: 1.5,
              ),
            ),
          ),
        ),
      if (habits != null)
        _FactReveal(
          key: const Key('profile-section-habits'),
          index: shown++,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _visitorHeading(
                first.isEmpty ? 'How they live' : 'How $first lives',
              ),
              if (pictured.isNotEmpty)
                GridView(
                  key: const Key('profile-pictures-habits'),
                  shrinkWrap: true,
                  padding: EdgeInsets.zero,
                  physics: const NeverScrollableScrollPhysics(),
                  gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: 3,
                    mainAxisSpacing: 8,
                    crossAxisSpacing: 8,
                    mainAxisExtent: 100,
                  ),
                  children: [
                    for (final row in pictured)
                      _LivesTile(row: row, note: _sameAsYou(row, compare)),
                  ],
                ),
              if (plainHabits.isNotEmpty)
                _factRowsCard(plainHabits, top: pictured.isEmpty ? 0 : 10),
            ],
          ),
        ),
      if (fit != null) _fits(facts, fit, first),
      if (prompts.isNotEmpty) ...[
        _visitorHeading(first.isEmpty ? 'In their words' : 'In $first’s words'),
        for (var i = 0; i < prompts.length; i++)
          _VisitorPrompt(
            key: Key('profile-pair-$i'),
            art: const ['social_quiet', 'tidy_very', 'step_rules'][i % 3],
            question: prompts[i].question,
            answer: prompts[i].answer.trim(),
          ),
      ],
      if (urls.length > 1) ...[
        _visitorHeading('Photos'),
        GridView.builder(
          key: const Key('profile-more-photos'),
          shrinkWrap: true,
          padding: EdgeInsets.zero,
          physics: const NeverScrollableScrollPhysics(),
          itemCount: urls.length - 1,
          gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: 2,
            mainAxisSpacing: 10,
            crossAxisSpacing: 10,
            childAspectRatio: 4 / 5,
          ),
          itemBuilder: (context, i) => GestureDetector(
            key: Key('profile-photo-view-${i + 1}'),
            onTap: () => unawaited(
              openProfilePhotoViewer(context, urls: urls, start: i + 1),
            ),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(18),
              child: ProfilePhoto(url: urls[i + 1]),
            ),
          ),
        ),
      ],
      for (final section in sections)
        _FactReveal(
          key: Key('profile-section-${section.title.toLowerCase()}'),
          index: shown++,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _visitorHeading(section.title),
              _factRowsCard(section.rows),
            ],
          ),
        ),
      if (facts.listings.isNotEmpty) ...[
        _visitorHeading('Listings'),
        for (final home in facts.listings) _home(home),
      ],
    ];
  }

  /// The orange line under a habit picture: "Same as you", the viewer's
  /// own answer, or null to keep the habit's name.
  String? _sameAsYou(_FactRow row, Map<String, HabitCompare> compare) {
    final key = habitCompareKeys[row.label];
    final hit = key == null ? null : compare[key];
    if (hit == null) {
      return null;
    }
    if (hit.same) {
      return 'Same as you';
    }
    final clean = int.tryParse(hit.mine);
    final mine = key == 'cleanliness' && clean != null
        ? '$clean of 5'
        : _sentence(hit.mine);
    return mine.isEmpty ? null : 'You: $mine';
  }

  Widget _visitorHeading(String text) {
    return Padding(
      padding: const EdgeInsets.only(top: 22, bottom: 10),
      child: Text(
        homiziText(context, text),
        style: Hz.display.copyWith(fontSize: 16.5, fontWeight: FontWeight.w700),
      ),
    );
  }

  /// `.chip` at 28px: a white pill with a hairline.
  Widget _softChip(String text) {
    return Container(
      height: 28,
      alignment: Alignment.center,
      padding: const EdgeInsets.symmetric(horizontal: 12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: Hz.line),
      ),
      child: Text(
        text,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: const TextStyle(
          color: Hz.ink,
          fontSize: 13,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }

  /// Saved answers as rows on a canvas card: icon, label, answer.
  Widget _factRowsCard(List<_FactRow> rows, {double top = 0}) {
    return Container(
      margin: EdgeInsets.only(top: top),
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
      decoration: Hz.card(),
      child: Column(
        children: [
          for (var i = 0; i < rows.length; i++)
            Container(
              padding: const EdgeInsets.symmetric(vertical: 11),
              decoration: BoxDecoration(
                border: i == 0
                    ? null
                    : const Border(top: BorderSide(color: Color(0xFFEEE9E4))),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(_rowIcon(rows[i].label), size: 18, color: Hz.orange),
                  const SizedBox(width: 10),
                  Expanded(
                    flex: 4,
                    child: Text(
                      rows[i].label,
                      style: const TextStyle(color: Hz.muted, fontSize: 13),
                    ),
                  ),
                  Expanded(
                    flex: 6,
                    child: Text(
                      rows[i].value,
                      textAlign: TextAlign.end,
                      style: const TextStyle(
                        color: Hz.ink,
                        fontWeight: FontWeight.w600,
                        fontSize: 13.5,
                      ),
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }

  /// The rules-engine fit for a visited seeker: the owner's home score
  /// when the viewer hosts, else the flatmate score. Null hides it.
  _VisitorFit? _visitorFit(_ProfileFacts facts) {
    if (facts.role.wire != 'tenant') {
      return null;
    }
    final id = widget.userId ?? '';
    // An owner sees the seeker's score on the owner's own home, the same
    // number the seeker sees on that home card.
    final host = ref.watch(seekerHostFitProvider(id));
    if (host.isLoading) {
      return null;
    }
    final asHost = host.asData?.value;
    if (asHost != null) {
      // The owner's homes are not in this seeker's city: the database has
      // no score, so none is shown (never a 0% stand-in).
      if (!asHost.result.hasScore) {
        return null;
      }
      final result = asHost.result;
      final rows = [
        for (final f in result.factors)
          if (f.state != 'gap') f,
        for (final f in result.factors)
          if (f.state == 'gap') f,
      ];
      if ((result.score ?? 0) <= 0 && rows.isEmpty) {
        return null;
      }
      return _VisitorFit(
        score: result.score,
        rows: rows,
        forHome: asHost.listingTitle.trim(),
        result: result,
        host: true,
      );
    }
    final fit = watchFlatmateFit(ref, id);
    if (fit == null) {
      return null;
    }
    final shown =
        [
          for (final factor in fit.factors)
            if (factor.state == 'full' ||
                factor.state == 'partial' ||
                factor.state == 'miss')
              factor,
        ]..sort((a, b) {
          final aHit = a.state == 'miss' ? 1 : 0;
          final bHit = b.state == 'miss' ? 1 : 0;
          return aHit.compareTo(bHit);
        });
    final score = fit.hasScore ? fit.score : null;
    if (shown.isEmpty && (score ?? 0) <= 0) {
      return null;
    }
    return _VisitorFit(score: score, rows: shown, result: fit);
  }

  /// "Why they fit": the water score, then each rule as a row with a tick.
  Widget _fits(_ProfileFacts facts, _VisitorFit fit, String first) {
    final result = fit.result;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _visitorHeading(first.isEmpty ? 'Why they fit' : 'Why $first fits'),
        Container(
          key: Key(fit.host ? 'host-fit-card' : 'profile-fit-card'),
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 6),
          decoration: Hz.card(),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  HomiziWaterScore(
                    percent: fit.score,
                    size: 64,
                    caption: 'fit',
                    labelKey: const Key('profile-fit-score'),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          homiziText(context, 'HOMIZI fit'),
                          style: Hz.display.copyWith(fontSize: 16),
                        ),
                        if (fit.forHome.isNotEmpty)
                          Text(
                            homiziText(
                              context,
                              'For your home: ${fit.forHome}',
                            ),
                            key: const Key('profile-fit-for-home'),
                            style: const TextStyle(
                              color: Hz.muted,
                              fontSize: 12.5,
                            ),
                          ),
                        if (fit.host && result.mustMissLine != null)
                          Text(
                            homiziText(context, result.mustMissLine!),
                            key: const Key('host-fit-rule-miss'),
                            style: const TextStyle(
                              color: Hz.danger,
                              fontWeight: FontWeight.w700,
                              fontSize: 12.5,
                            ),
                          ),
                        if (fit.host && result.estimateNote != null)
                          Text(
                            homiziText(context, result.estimateNote!),
                            style: const TextStyle(
                              color: Hz.muted,
                              fontSize: 12.5,
                            ),
                          ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              for (final factor in fit.rows)
                Container(
                  padding: const EdgeInsets.symmetric(vertical: 12),
                  decoration: const BoxDecoration(
                    border: Border(top: BorderSide(color: Color(0xFFEEE9E4))),
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              homiziText(context, factor.label),
                              style: const TextStyle(
                                color: Hz.ink,
                                fontWeight: FontWeight.w700,
                                fontSize: 14.5,
                              ),
                            ),
                            if (_factorLine(factor) case final line?)
                              Text(
                                line,
                                style: const TextStyle(
                                  color: Hz.muted,
                                  fontSize: 12.5,
                                ),
                              ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 10),
                      _FitTick(state: factor.state),
                    ],
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  }

  String? _factorLine(FitFactor factor) {
    final parts = [
      if (factor.theirs.trim().isNotEmpty) factor.theirs.trim(),
      if (factor.mine.trim().isNotEmpty) 'You: ${factor.mine.trim()}',
    ];
    return parts.isEmpty ? null : parts.join(' · ');
  }

  Widget _visitorBar(_ProfileFacts facts) {
    final id = widget.userId ?? '';
    final first = facts.name.trim().split(' ').first;
    // After a match there is nothing left to like: the chat is the next step.
    final graph = ref.watch(socialGraphProvider).asData?.value;
    final matched =
        graph != null && graph.live && graph.activeMatchIds.containsKey(id);
    final liked =
        graph != null &&
        graph.likes.any(
          (like) =>
              like.actorId == graph.selfId &&
              like.targetType == 'user' &&
              like.targetId == id,
        );
    void message() => unawaited(
      openProfileChat(context, ref, otherUserId: id, name: facts.name),
    );
    return Container(
      padding: EdgeInsets.fromLTRB(
        20,
        14,
        20,
        14 + MediaQuery.paddingOf(context).bottom,
      ),
      decoration: const BoxDecoration(
        color: Colors.white,
        border: Border(top: BorderSide(color: Color(0xFFEEE9E4))),
      ),
      child: matched
          ? HzCta(
              buttonKey: const Key('profile-message'),
              label: first.isEmpty ? 'Message' : 'Message $first',
              onPressed: message,
            )
          : Row(
              children: [
                Semantics(
                  button: true,
                  label: homiziText(context, 'Message'),
                  child: GestureDetector(
                    key: const Key('profile-message'),
                    onTap: message,
                    child: Container(
                      width: 56,
                      height: 54,
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(color: Hz.line, width: 1.5),
                      ),
                      child: const Icon(
                        Icons.chat_bubble_outline_rounded,
                        color: Hz.ink,
                        size: 22,
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: _LikeButton(
                    key: const Key('profile-like'),
                    liked: liked,
                    label: liked
                        ? 'Liked'
                        : first.isEmpty
                        ? 'Like'
                        : 'Like $first',
                    onPressed: liked
                        ? null
                        : () => unawaited(
                            guardVerifiedAction(
                              context,
                              ref,
                              action: () => _likeVisited(id, graph),
                            ),
                          ),
                  ),
                ),
              ],
            ),
    );
  }

  /// Like from a visited profile, the same as the roommate deck: the
  /// error shows, and a like ends on the sent or match page.
  Future<void> _likeVisited(String id, SocialSnapshot? graph) async {
    final error = await ref.read(socialGraphProvider.notifier).likePerson(id);
    if (!mounted) {
      return;
    }
    if (error != null) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(homiziText(context, error))));
      return;
    }
    final likesMe =
        graph != null &&
        graph.likes.any(
          (like) =>
              like.actorId == id &&
              like.targetType == 'user' &&
              like.targetId == graph.selfId,
        );
    unawaited(
      context.push(
        likesMe ? RoutePaths.roommateMatch(id) : RoutePaths.roommateSent(id),
      ),
    );
  }

  Widget _section(String title) {
    return Padding(
      padding: const EdgeInsets.only(top: 16, bottom: 8),
      child: Text(
        title,
        style: const TextStyle(
          fontFamily: 'PlusJakartaSans',
          fontWeight: FontWeight.w800,
          color: HomiziColors.ink,
        ),
      ),
    );
  }

  Widget _reply(String line) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Text(
        line,
        key: const Key('profile-reply-minutes'),
        style: const TextStyle(color: HomiziColors.success),
      ),
    );
  }

  Widget _card(List<(String, String)> rows) {
    final visible = [
      for (final row in rows)
        if (row.$1 == 'Log out' || row.$2.trim().isNotEmpty) row,
    ];
    if (visible.isEmpty) {
      return const SizedBox.shrink();
    }
    return DecoratedBox(
      decoration: glassCardDecoration(radius: 16),
      child: Column(
        children: [
          for (var i = 0; i < visible.length; i++)
            InkWell(
              onTap: () => _openRow(visible[i].$1),
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 14,
                ),
                decoration: BoxDecoration(
                  border: i == visible.length - 1
                      ? null
                      : const Border(
                          bottom: BorderSide(color: HomiziColors.line),
                        ),
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        visible[i].$1,
                        style: const TextStyle(color: HomiziColors.muted),
                      ),
                    ),
                    Flexible(
                      child: Text(
                        visible[i].$2,
                        textAlign: TextAlign.end,
                        style: const TextStyle(
                          color: HomiziColors.ink,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                    const Icon(Icons.chevron_right, color: HomiziColors.muted),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }

  void _openRow(String label) {
    switch (label) {
      case 'Log out':
        unawaited(confirmLogOut(context, ref));
      case 'Delete account':
        unawaited(confirmAndDeleteAccount(context, ref));
      case 'Switch role' || 'Role':
        unawaited(_switchRole());
      case 'Settings':
        unawaited(context.push(RoutePaths.settings));
      case 'Help and support':
        unawaited(context.push(RoutePaths.help));
      default:
        final role = _facts?.role.wire ?? 'tenant';
        final wire = role == 'owner'
            ? 'owner'
            : role == 'broker'
            ? 'broker'
            : role == 'pg'
            ? 'pg_owner'
            : 'tenant';
        unawaited(
          context
              .push(
                Uri(
                  path: RoutePaths.registerPlan,
                  queryParameters: {
                    'role': wire,
                    'after': 'profile',
                    'focus': label,
                  },
                ).toString(),
              )
              .then((_) {
                if (mounted) {
                  setState(() => _loading = true);
                  unawaited(_load());
                }
              }),
        );
    }
  }

  /// Picks another role. The account role changes on the server, then the
  /// role's own sign-up questions open; saved answers are not asked again.
  Future<void> _switchRole() async {
    final current = _facts?.role.wire ?? 'tenant';
    const options = <(String, String, String, String)>[
      ('tenant', 'Tenant', 'Find a flat, room or PG', 'home_flat'),
      ('owner', 'Owner', 'List your home, meet tenants', 'home_house'),
      ('pg', 'PG owner', 'Beds, enquiries and residents', 'home_pg'),
      ('broker', 'Broker', 'Briefs, leads and visits', 'work_office'),
    ];
    final picked = await showHomiziSheet<String>(
      context: context,
      useRootNavigator: true,
      backgroundColor: HomiziColors.soft,
      builder: (context) => SafeArea(
        child: SingleChildScrollView(
          child: Column(
            key: const Key('profile-switch-role-sheet'),
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 16, 20, 2),
                child: Text(
                  homiziText(context, 'Switch role'),
                  style: const TextStyle(
                    fontFamily: 'PlusJakartaSans',
                    color: HomiziColors.ink,
                    fontWeight: FontWeight.w800,
                    fontSize: 19,
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 0, 20, 12),
                child: Text(
                  homiziText(context, 'Your profile and chats stay the same'),
                  style: const TextStyle(
                    color: HomiziColors.muted,
                    fontSize: 12.5,
                  ),
                ),
              ),
              for (final option in options)
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
                  child: _RoleCard(
                    key: Key('profile-switch-role-${option.$1}'),
                    title: homiziText(context, option.$2),
                    line: homiziText(context, option.$3),
                    picture: option.$4,
                    selected: option.$1 == current,
                    onTap: () => Navigator.pop(context, option.$1),
                  ),
                ),
              Container(
                margin: const EdgeInsets.fromLTRB(16, 4, 16, 12),
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 12,
                ),
                decoration: BoxDecoration(
                  color: HomiziColors.field,
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Row(
                  children: [
                    const Icon(
                      Icons.info_outline,
                      size: 18,
                      color: HomiziColors.muted,
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        homiziText(
                          context,
                          'Switching changes your home screen. Your saved answers are kept.',
                        ),
                        style: const TextStyle(
                          color: HomiziColors.muted,
                          fontSize: 12.5,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
    if (picked == null || picked == current || !mounted) {
      return;
    }
    final wire = switch (picked) {
      'owner' || 'pg' => 'host',
      'broker' => 'broker',
      _ => 'tenant',
    };
    var error = await ref
        .read(sessionProvider.notifier)
        .selectPrimaryRole(wire);
    if (error == null && picked == 'pg') {
      // The page reads the active role from the database, so a PG owner is
      // saved there too, not only on this device.
      try {
        await RegistrationRepository.activateRole('pg_owner');
      } on Object {
        error = 'The PG owner role was not saved. Try again.';
      }
    }
    if (!mounted) {
      return;
    }
    if (error != null) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(homiziText(context, error))));
      return;
    }
    // The PG bar follows the saved role only.
    final pgMode = ref.read(pgOwnerModeProvider.notifier);
    if (picked == 'pg') {
      await pgMode.enable();
    } else {
      await pgMode.disable();
    }
    if (!mounted) {
      return;
    }
    final plan = switch (picked) {
      'owner' => 'owner',
      'pg' => 'pg_owner',
      'broker' => 'broker',
      _ => 'tenant',
    };
    await context.push('${RoutePaths.registerPlan}?role=$plan&after=profile');
    if (mounted) {
      setState(() => _loading = true);
      unawaited(_load());
    }
  }

  var _photoBusy = false;

  /// Shows [message] under the photos when something went wrong.
  void _photoNote(String? message) {
    if (message == null || !mounted) {
      return;
    }
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(message)));
  }

  /// Runs one photo change with a progress bar, then reloads the profile.
  Future<void> _photoWork(Future<String?> Function() job) async {
    setState(() => _photoBusy = true);
    String? error;
    try {
      error = await job();
    } on Object {
      error = 'That photo could not be saved.';
    }
    if (!mounted) {
      return;
    }
    setState(() => _photoBusy = false);
    _photoNote(error);
    if (error == null) {
      // The tab bar, Home header and match screens read this; refresh it so
      // they show the new photo without a reload.
      ref.invalidate(currentUserPhotoProvider);
    }
    await _load();
  }

  Future<void> _addPhoto(int position) async {
    final store = ProfileMediaStore.tryLive();
    if (store == null) {
      return;
    }
    await _photoWork(() => store.chooseAndSave(context, position: position));
  }

  Future<void> _photoMenu(
    ProfileMediaStore store,
    List<ProfilePhotoTile> tiles,
    ProfilePhotoTile tile,
  ) async {
    final index = tiles.indexOf(tile);
    final choice = await showModalBottomSheet<String>(
      context: context,
      showDragHandle: true,
      builder: (sheet) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              key: const Key('photo-menu-edit'),
              leading: const Icon(Icons.crop_rotate),
              title: const Text('Crop, zoom or rotate'),
              onTap: () => Navigator.of(sheet).pop('edit'),
            ),
            ListTile(
              key: const Key('photo-menu-replace'),
              leading: const Icon(Icons.photo_library_outlined),
              title: const Text('Replace with another photo'),
              onTap: () => Navigator.of(sheet).pop('replace'),
            ),
            ListTile(
              key: const Key('photo-menu-avatar'),
              leading: const Icon(Icons.account_circle_outlined),
              title: const Text('Use as my profile photo'),
              onTap: () => Navigator.of(sheet).pop('avatar'),
            ),
            if (index > 0)
              ListTile(
                key: const Key('photo-menu-earlier'),
                leading: const Icon(Icons.arrow_back),
                title: const Text('Move earlier'),
                onTap: () => Navigator.of(sheet).pop('earlier'),
              ),
            if (index >= 0 && index < tiles.length - 1)
              ListTile(
                key: const Key('photo-menu-later'),
                leading: const Icon(Icons.arrow_forward),
                title: const Text('Move later'),
                onTap: () => Navigator.of(sheet).pop('later'),
              ),
            ListTile(
              key: const Key('photo-menu-delete'),
              leading: const Icon(
                Icons.delete_outline,
                color: HomiziColors.error,
              ),
              title: const Text('Delete photo'),
              onTap: () => Navigator.of(sheet).pop('delete'),
            ),
          ],
        ),
      ),
    );
    if (choice == null || !mounted) {
      return;
    }
    switch (choice) {
      case 'edit':
        await _photoWork(() async {
          final bytes = await store.download(tile.path);
          if (bytes == null) {
            return 'That photo could not be opened.';
          }
          if (!mounted) {
            return null;
          }
          return store.editAndSave(
            context,
            bytes,
            position: tile.position,
            replacingPath: tile.path,
          );
        });
      case 'replace':
        await _photoWork(
          () => store.chooseAndSave(
            context,
            position: tile.position,
            replacingPath: tile.path,
          ),
        );
      case 'avatar':
        await _photoWork(() async {
          final bytes = await store.download(tile.path);
          if (bytes == null) {
            return 'That photo could not be opened.';
          }
          return _editAvatar(store, bytes);
        });
      case 'earlier' || 'later':
        final order = [for (final item in tiles) item.position];
        final next = choice == 'earlier' ? index - 1 : index + 1;
        final swap = order[index];
        order[index] = order[next];
        order[next] = swap;
        await _photoWork(() => store.move(order));
      case 'delete':
        await _deletePhoto(store, tile);
    }
  }

  Future<void> _deletePhoto(
    ProfileMediaStore store,
    ProfilePhotoTile tile,
  ) async {
    final sure = await showDialog<bool>(
      context: context,
      builder: (dialog) => AlertDialog(
        title: const Text('Delete this photo?'),
        content: const Text('It is removed from your profile.'),
        actions: [
          TextButton(
            key: const Key('photo-delete-cancel'),
            onPressed: () => Navigator.of(dialog).pop(false),
            child: const Text('Cancel'),
          ),
          TextButton(
            key: const Key('photo-delete-confirm'),
            onPressed: () => Navigator.of(dialog).pop(true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (sure != true || !mounted) {
      return;
    }
    await _photoWork(() => store.remove(tile.position));
  }

  /// Crops [bytes] into the round profile photo and saves it.
  Future<String?> _editAvatar(ProfileMediaStore store, Uint8List bytes) async {
    if (!mounted) {
      return null;
    }
    final edited = await PhotoEditorPage.open(
      context,
      bytes,
      circle: true,
      title: 'Profile photo',
    );
    if (edited == null) {
      return null;
    }
    return store.saveAvatar(edited);
  }

  Future<void> _avatarMenu(_ProfileFacts facts) async {
    final store = ProfileMediaStore.tryLive();
    if (store == null) {
      return;
    }
    final has = facts.avatarUrl.isNotEmpty;
    final choice = await showModalBottomSheet<String>(
      context: context,
      showDragHandle: true,
      builder: (sheet) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              key: const Key('avatar-menu-choose'),
              leading: const Icon(Icons.photo_library_outlined),
              title: Text(has ? 'Choose a new photo' : 'Choose a photo'),
              onTap: () => Navigator.of(sheet).pop('choose'),
            ),
            if (has)
              ListTile(
                key: const Key('avatar-menu-adjust'),
                leading: const Icon(Icons.crop_rotate),
                title: const Text('Adjust current photo'),
                onTap: () => Navigator.of(sheet).pop('adjust'),
              ),
            if (has)
              ListTile(
                key: const Key('avatar-menu-remove'),
                leading: const Icon(
                  Icons.delete_outline,
                  color: HomiziColors.error,
                ),
                title: const Text('Remove profile photo'),
                onTap: () => Navigator.of(sheet).pop('remove'),
              ),
          ],
        ),
      ),
    );
    if (choice == null || !mounted) {
      return;
    }
    await _photoWork(() async {
      switch (choice) {
        case 'choose':
          final bytes = await store.pickPhoto();
          if (bytes == null || !mounted) {
            return null;
          }
          return _editAvatar(store, bytes);
        case 'adjust':
          final bytes = await store.downloadUrl(facts.avatarUrl);
          if (bytes == null) {
            return 'That photo could not be opened.';
          }
          return _editAvatar(store, bytes);
        default:
          return store.removeAvatar();
      }
    });
  }

  /// The profile photo is tappable while editing, with a small camera mark.
  Widget _avatarTap(Widget child, {double size = 92}) {
    final facts = _facts;
    if (widget.visitor || !_edit || facts == null) {
      return child;
    }
    return Semantics(
      // Its own node, so screen readers and taps reach the photo button
      // instead of it merging into the profile strength bar.
      container: true,
      button: true,
      onTap: _photoBusy ? null : () => unawaited(_avatarMenu(facts)),
      label: facts.avatarUrl.isEmpty
          ? 'Add a profile photo'
          : 'Change profile photo',
      child: GestureDetector(
        key: const Key('profile-avatar'),
        behavior: HitTestBehavior.opaque,
        onTap: _photoBusy ? null : () => unawaited(_avatarMenu(facts)),
        child: SizedBox(
          width: size,
          height: size,
          child: Stack(
            clipBehavior: Clip.none,
            children: [
              child,
              Positioned(
                right: size > 100 ? 4 : -2,
                bottom: 0,
                child: Container(
                  key: const Key('profile-avatar-camera'),
                  width: 30,
                  height: 30,
                  decoration: BoxDecoration(
                    color: HomiziColors.logoOrange,
                    shape: BoxShape.circle,
                    border: Border.all(color: HomiziColors.white, width: 2),
                  ),
                  child: const Icon(
                    Icons.photo_camera,
                    size: 15,
                    color: HomiziColors.white,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _photoGrid(_ProfileFacts facts, {required bool editing}) {
    final store = ProfileMediaStore.tryLive();
    final tiles = facts.media.photos;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (_photoBusy)
          const Padding(
            padding: EdgeInsets.only(bottom: 8),
            child: LinearProgressIndicator(
              key: Key('profile-photo-busy'),
              color: HomiziColors.logoOrange,
            ),
          ),
        GridView.count(
          crossAxisCount: 3,
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          mainAxisSpacing: 8,
          crossAxisSpacing: 8,
          children: [
            for (final tile in tiles) _photoTile(store, tiles, tile, editing),
            if (editing && tiles.length < 6)
              OutlinedButton(
                key: const Key('profile-add-photo'),
                onPressed: _photoBusy
                    ? null
                    : () => unawaited(_addPhoto(tiles.length + 1)),
                style: OutlinedButton.styleFrom(
                  side: const BorderSide(color: HomiziColors.logoOrange),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
                child: const Icon(Icons.add, color: HomiziColors.logoOrange),
              ),
          ],
        ),
        if (editing)
          const Padding(
            padding: EdgeInsets.only(top: 8),
            child: Text(
              'Up to 6 photos. Tap one to crop, replace, move or delete it.',
              style: TextStyle(color: HomiziColors.muted, fontSize: 12),
            ),
          ),
      ],
    );
  }

  Widget _photoTile(
    ProfileMediaStore? store,
    List<ProfilePhotoTile> tiles,
    ProfilePhotoTile tile,
    bool editing,
  ) {
    final image = ClipRRect(
      borderRadius: BorderRadius.circular(12),
      child: Image.network(
        store?.urlFor(tile.path) ?? '',
        frameBuilder: homiziPhotoFade,
        fit: BoxFit.cover,
        errorBuilder: (context, error, stack) =>
            const ColoredBox(color: HomiziColors.line),
      ),
    );
    if (!editing || store == null) {
      return image;
    }
    final pos = tile.position;
    return Stack(
      fit: StackFit.expand,
      children: [
        GestureDetector(
          key: Key('profile-photo-$pos'),
          onTap: _photoBusy
              ? null
              : () => unawaited(_photoMenu(store, tiles, tile)),
          child: image,
        ),
        Positioned(
          top: 4,
          right: 4,
          child: GestureDetector(
            key: Key('profile-photo-delete-$pos'),
            onTap: _photoBusy
                ? null
                : () => unawaited(_deletePhoto(store, tile)),
            child: Container(
              width: 26,
              height: 26,
              decoration: const BoxDecoration(
                color: HomiziColors.heroScrim,
                shape: BoxShape.circle,
              ),
              child: const Icon(
                Icons.close,
                size: 16,
                color: HomiziColors.white,
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _prompts(_ProfileFacts facts, {required bool editing}) {
    if (!editing && facts.media.prompts.isEmpty) {
      return const SizedBox.shrink();
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final entry in profilePromptQuestions.entries)
          _promptEditor(facts, entry.key, entry.value),
      ],
    );
  }

  Widget _promptEditor(_ProfileFacts facts, String key, String question) {
    final current = facts.media.prompts
        .where((item) => item.key == key)
        .map((item) => item.answer)
        .firstOrNull;
    if (!widget.visitor && current == null && !_edit) {
      return const SizedBox.shrink();
    }
    final canEdit = !widget.visitor && _edit;
    // The prompt is asked the way visitors see it: its own card, with the
    // photo in the same position (1st prompt, 1st photo, and so on).
    final order = profilePromptQuestions.keys.toList().indexOf(key);
    final urls = _photoUrls(facts);
    final photo = order >= 0 && order < urls.length ? urls[order] : null;
    final answer = (current ?? '').trim();
    return _PhotoPromptCard(
      key: Key('profile-prompt-card-$key'),
      photo: photo,
      photos: urls,
      photoIndex: order,
      question: question,
      answer: answer.isEmpty ? 'Add an answer' : answer,
      placeholder: answer.isEmpty,
      onTap: canEdit
          ? () => unawaited(_editPrompt(key, question, current ?? ''))
          : null,
    );
  }

  /// "About me" in edit mode: always shown, so it can be added or changed.
  Widget _aboutEditor(_ProfileFacts facts) {
    final about = facts.about.trim();
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Material(
        color: HomiziColors.clear,
        child: InkWell(
          key: const Key('profile-about-edit'),
          borderRadius: BorderRadius.circular(16),
          onTap: () => unawaited(_editAbout(facts)),
          child: Ink(
            decoration: glassCardDecoration(radius: 16),
            padding: const EdgeInsets.all(14),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Text(
                    about.isEmpty
                        ? 'Add a few lines about you: what you do, what you enjoy, how you live.'
                        : about,
                    style: TextStyle(
                      color: about.isEmpty
                          ? HomiziColors.muted
                          : HomiziColors.ink,
                      height: 1.35,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Icon(
                  about.isEmpty ? Icons.add : Icons.edit_outlined,
                  size: 18,
                  color: HomiziColors.logoOrange,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _editAbout(_ProfileFacts facts) async {
    final saved = await showHomiziSheet<bool>(
      context: context,
      isScrollControlled: true,
      backgroundColor: HomiziColors.white,
      builder: (_) =>
          _AboutEditorSheet(role: facts.role.wire, current: facts.about.trim()),
    );
    if (saved == true && mounted) {
      setState(() => _loading = true);
      unawaited(_load());
    }
  }

  /// Adds or edits one "My answers" prompt. Saves through the existing
  /// `save_profile_prompt`; closing the sheet returns to this profile.
  Future<void> _editPrompt(String key, String question, String current) async {
    final saved = await showHomiziSheet<bool>(
      context: context,
      useRootNavigator: true,
      isScrollControlled: true,
      backgroundColor: HomiziColors.white,
      builder: (sheetContext) => _PromptEditorSheet(
        promptKey: key,
        question: question,
        initial: current,
      ),
    );
    if (saved == true && mounted) {
      setState(() => _loading = true);
      unawaited(_load());
    }
  }

  /// The other photos, side by side. Each keeps the shape it was cropped to.
  Widget _chips(List<String> labels) {
    return Padding(
      padding: const EdgeInsets.only(top: 10),
      child: Wrap(
        spacing: 8,
        runSpacing: 8,
        children: [
          for (final label in labels)
            if (label.trim().isNotEmpty)
              DecoratedBox(
                decoration: glassCardDecoration(radius: 999),
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 6,
                  ),
                  child: Text(
                    label,
                    style: const TextStyle(
                      color: HomiziColors.ink,
                      fontWeight: FontWeight.w600,
                      fontSize: 12,
                    ),
                  ),
                ),
              ),
        ],
      ),
    );
  }

  Widget _home(_ListingCard home) {
    final open = home.id.isEmpty
        ? null
        : () => context.push(
            home.draft
                ? '${RoutePaths.listingEditor}?id=${home.id}'
                : RoutePaths.listing(home.id),
          );
    return GestureDetector(
      key: Key('profile-listing-${home.id}'),
      behavior: HitTestBehavior.opaque,
      onTap: open,
      child: Container(
        margin: const EdgeInsets.only(bottom: 8),
        padding: const EdgeInsets.all(12),
        decoration: glassCardDecoration(radius: 16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              home.title,
              style: const TextStyle(
                fontFamily: 'PlusJakartaSans',
                fontWeight: FontWeight.w800,
                color: HomiziColors.ink,
              ),
            ),
            if (home.detail.isNotEmpty)
              Text(
                home.detail,
                style: const TextStyle(color: HomiziColors.muted),
              ),
            if (home.meta.isNotEmpty)
              Text(
                home.meta,
                style: const TextStyle(color: HomiziColors.inkSoft),
              ),
            if (home.status.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 6),
                child: Text(
                  home.status,
                  style: const TextStyle(
                    color: HomiziColors.success,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _addListing(String role) {
    return OutlinedButton.icon(
      key: const Key('profile-add-listing'),
      onPressed: () => context.push(switch (role) {
        'broker' => '${RoutePaths.postOwner}?broker=1',
        'pg' => '${RoutePaths.postPg}?list=1',
        _ => RoutePaths.postProperty,
      }),
      icon: const Icon(Icons.add, color: HomiziColors.logoOrange),
      label: Text(
        homiziText(
          context,
          role == 'pg' ? 'Add a PG' : 'What do you want to list?',
        ),
      ),
    );
  }
}

/// Only a web address is a saved profile photo. Sample avatars that ship
/// with the app are not.
String _avatarUrlOf(Object? raw) {
  final text = raw is String ? raw.trim() : '';
  return text.startsWith('http') ? text : '';
}

/// Every role name the database knows for this person, in a fixed order.
const _roleOrder = ['tenant', 'owner', 'pg', 'broker'];

String? _wireOf(Object? dbRole) => switch ('$dbRole') {
  'tenant' => 'tenant',
  'owner' => 'owner',
  'pg_owner' => 'pg',
  'broker' => 'broker',
  _ => null,
};

String _roleName(String wire) => switch (wire) {
  'owner' => 'Owner',
  'pg' => 'PG owner',
  'broker' => 'Broker',
  _ => 'Tenant',
};

List<String> _sortedWires(Iterable<String> wires) {
  final set = wires.toSet();
  return [
    for (final wire in _roleOrder)
      if (set.contains(wire)) wire,
  ];
}

/// `member_profile.active_roles`: the roles this person has finished.
List<String> _wiresFromCard(Object? raw) {
  return _sortedWires([
    if (raw is List)
      for (final item in raw) ?_wireOf(item),
  ]);
}

Future<List<Map<String, dynamic>>> _ownRoleRows(
  SupabaseClient client,
  String id,
) async {
  try {
    final rows = await client
        .from('account_roles')
        .select('role, status, is_active_role')
        .eq('user_id', id);
    return [for (final row in rows) Map<String, dynamic>.from(row)];
  } catch (_) {
    return const [];
  }
}

Future<_ProfileFacts> _readFacts(String? userId) async {
  final store = ProfileMediaStore.tryLive();
  // Started now and awaited below, so photos load alongside the rows.
  final mediaRead =
      store?.load(userId: userId) ?? Future.value(const ProfileMedia());
  const noRole = _ProfileRole('tenant', '');
  if (!supabaseReady()) {
    final media = await mediaRead;
    return _ProfileFacts(role: noRole, name: '', subtitle: '', media: media);
  }
  final client = Supabase.instance.client;
  final self = client.auth.currentUser?.id;
  final id = (userId == null || userId.isEmpty) ? self : userId;
  if (id == null) {
    final media = await mediaRead;
    return _ProfileFacts(role: noRole, name: '', subtitle: '', media: media);
  }
  final own = id == self;
  Map<String, dynamic> identity = const {};
  Map<String, dynamic> contacts = const {};
  Map<String, dynamic> tenant = const {};
  Map<String, dynamic> lifestyle = const {};
  Map<String, dynamic> owner = const {};
  // All reads run at the same time. One after another took 15-20 seconds.
  final homesRead = _homes(client, id, own: own);
  final cardRead = _one(client, 'member_profile', id);
  final roleRowsRead = own
      ? _ownRoleRows(client, id)
      : Future.value(const <Map<String, dynamic>>[]);
  if (own) {
    final rows = await Future.wait<Map<String, dynamic>?>([
      RegistrationRepository.ownIdentity(),
      RegistrationRepository.ownContacts(),
      RegistrationRepository.ownTenant(),
      _one(client, 'role_tenant_lifestyle', id),
      _one(client, 'role_owner', id),
    ]);
    identity = rows[0] ?? const {};
    contacts = rows[1] ?? const {};
    tenant = rows[2] ?? const {};
    lifestyle = rows[3] ?? const {};
    owner = rows[4] ?? const {};
  }
  final card = await cardRead;
  if (!own) {
    identity = card;
  }
  final roleRows = await roleRowsRead;
  final homes = await homesRead;
  final media = await mediaRead;
  final name =
      _text(identity['public_name']) ??
      _text(identity['display_name']) ??
      [
        _text(identity['first_name']),
        _text(identity['surname']),
      ].whereType<String>().join(' ').trim();

  // Roles come from the database only: `account_roles.is_active_role` for
  // the signed-in person, `member_profile.active_roles` for a visitor.
  final List<String> roles;
  final String main;
  if (own) {
    String? active;
    for (final row in roleRows) {
      if (row['is_active_role'] == true) {
        active = _wireOf(row['role']);
      }
    }
    final live = _sortedWires([
      for (final row in roleRows)
        if (row['status'] == 'active' || row['status'] == 'submitted')
          ?_wireOf(row['role']),
    ]);
    roles = active != null ? [active] : live;
    main = active ?? (live.isEmpty ? 'tenant' : live.first);
  } else {
    roles = _wiresFromCard(card['active_roles']);
    main = roles.isEmpty || roles.contains('tenant') ? 'tenant' : roles.first;
  }
  final roleNames = [for (final wire in roles) _roleName(wire)];
  final roleLabel = roles.isEmpty ? '' : _roleName(main);

  final cardTenant = _map(card['tenant']);
  final budget = tenant['budget_max_inr'];
  final minBudget = tenant['budget_min_inr'];
  final moveRaw = _text(tenant['move_in_date']);
  final moveDay = moveRaw == null ? null : DateTime.tryParse(moveRaw);
  final move = moveDay == null ? moveRaw : formatHomiziDay(moveDay);
  final cardMove = _text(cardTenant['move_in']);
  final cardMoveDay = cardMove == null ? null : DateTime.tryParse(cardMove);
  final cardMoveText = cardMoveDay == null
      ? cardMove
      : formatHomiziDay(cardMoveDay);
  final city =
      _text(identity['current_city']) ?? _text(tenant['search_city']) ?? '';
  final looksFor = own ? tenant['looking_for'] : cardTenant['looking_for'];
  final about =
      _text(tenant['about_me']) ??
      _text(owner['bio']) ??
      _text(card['about']) ??
      '';
  // "Let other seekers find me as a flatmate": the saved answer, or a plain
  // "Not answered" when the sign-up asked it and the person has not replied.
  final asked =
      looksFor is List &&
      looksFor
          .map((e) => '$e')
          .any((e) => e == 'entire_home' || e == 'flatmate');
  final saved = tenant['discoverable_as_flatmate'];
  final optIn = saved is bool
      ? (saved ? 'Yes' : 'No')
      : (asked ? 'Not answered' : '');
  final isTenant = main == 'tenant';
  final sections = _sectionsFor(card, roles);
  final age = card['age'];
  final listingLine = homes.isEmpty
      ? ''
      : '${homes.length} listing${homes.length == 1 ? '' : 's'}';
  final subtitle = switch (main) {
    'tenant' => _lookingForLine(looksFor),
    'owner' || 'broker' => listingLine,
    _ => '',
  };
  final pgOwnerRows = _pgRows(_map(card['pg_owner']));
  return _ProfileFacts(
    role: _ProfileRole(main, roleLabel),
    roleNames: roleNames,
    name: name,
    subtitle: roles.isEmpty ? '' : subtitle,
    email: isStagingPhoneTestMailbox(_text(contacts['email']))
        ? ''
        : _text(contacts['email']) ?? '',
    phone: _text(contacts['mobile']) ?? '',
    gender: _genderOf(identity['gender'] ?? tenant['gender']),
    age: age is num && age > 0 ? '${age.round()} yrs' : '',
    city: city,
    office: isTenant
        ? _text(card['organisation_name']) ?? _text(card['office_area']) ?? ''
        : '',
    moveIn: !isTenant || (cardMoveText ?? move) == null
        ? ''
        : 'Move-in ${cardMoveText ?? move}',
    budget: !isTenant || budget is! num
        ? ''
        : 'Up to ${formatInr(budget.round())}',
    about: about,
    aboutRows: _filled([
      ('Full name', name),
      ('Gender', _genderOf(identity['gender'])),
      // Tenant answers show only on a tenant profile. A broker, owner or PG
      // owner sees the fields of the role they are in.
      if (isTenant) ...[
        ('Office or college', _text(tenant['organisation_name']) ?? ''),
      ],
      ('City', city),
      if (isTenant) ...[
        ('Move-in date', move ?? ''),
        ('Min budget', minBudget is num ? formatInr(minBudget.round()) : ''),
        ('Max budget', budget is num ? formatInr(budget.round()) : ''),
        ('Household', _label(_text(tenant['household_type']))),
      ],
      ('About me', about),
      ('Role', roleLabel),
      if (own && isTenant && optIn.isNotEmpty) ('Find me as a flatmate', optIn),
    ]),
    habitRows: _filled([
      ('Food', _label(_text(lifestyle['food']))),
      ('Smoking', _label(_text(lifestyle['smoking']))),
      ('Drinking', _label(_text(lifestyle['drinking']))),
      ('Sleep', _label(_text(lifestyle['sleep_schedule']))),
      ('Tidiness', _tidiness(lifestyle['cleanliness'])),
      ('Cooking', _label(_text(lifestyle['cooking']))),
      ('Pets', _label(_text(lifestyle['pets']) ?? _text(tenant['pets']))),
    ]),
    ownerPrefRows: _filled([
      (
        'Accurate matching',
        owner['accurate_matching'] == true
            ? 'Yes'
            : owner['accurate_matching'] == false
            ? 'No'
            : '',
      ),
      ('Looking for', _label(_text(owner['looking_for']))),
      ('Smoker allowed', _yesNo(owner['smoker_allowed'])),
      ('Drinker allowed', _yesNo(owner['drinker_allowed'])),
      ('Late coming allowed', _yesNo(owner['late_coming_allowed'])),
    ]),
    listings: homes,
    pgRows: _filled([
      for (final row in pgOwnerRows) (row.label, row.value),
      for (final home in homes) ('Listing', home.title),
    ]),
    brokerRows: _filled([
      for (final row in _brokerRows(_map(card['broker'])))
        (row.label, row.value),
    ]),
    sections: sections,
    media: media,
    avatarUrl: _avatarUrlOf(identity['avatar_path']),
  );
}

Map<String, dynamic> _map(Object? value) {
  if (value is Map) {
    return Map<String, dynamic>.from(value);
  }
  return const {};
}

List<(String, String)> _filled(List<(String, String)> rows) => [
  for (final row in rows)
    if (row.$2.trim().isNotEmpty) row,
];

List<_FactRow> _factRows(List<(String, String)> rows) => [
  for (final row in rows)
    if (row.$2.trim().isNotEmpty) _FactRow(row.$1, row.$2),
];

String _genderOf(Object? raw) {
  final value = _text(raw);
  if (value == null || value == 'undisclosed') {
    return '';
  }
  return _label(value);
}

/// `snake_case` to "Snake case".
String _sentence(String? value) {
  final text = (value ?? '').trim().replaceAll('_', ' ');
  if (text.isEmpty) {
    return '';
  }
  return '${text[0].toUpperCase()}${text.substring(1)}';
}

String _listOf(Object? raw) {
  if (raw is! List) {
    return '';
  }
  return [
    for (final item in raw)
      if ('$item'.trim().isNotEmpty) _sentence('$item'),
  ].join(', ');
}

/// `2bhk` to "2 BHK".
String _bhkOf(Object? raw) {
  if (raw is! List) {
    return '';
  }
  return [
    for (final item in raw)
      '$item'.toLowerCase().replaceAllMapped(
        RegExp(r'^(\d+)\s*(bhk|rk)$'),
        (m) => '${m[1]} ${m[2]!.toUpperCase()}',
      ),
  ].join(', ');
}

String _inrOf(Object? value) => value is num ? formatInr(value.round()) : '';

String _budgetOf(Object? min, Object? max) {
  if (min is num && max is num) {
    return '${formatInr(min.round())}–${formatInr(max.round())}';
  }
  if (max is num) {
    return 'Up to ${formatInr(max.round())}';
  }
  if (min is num) {
    return 'From ${formatInr(min.round())}';
  }
  return '';
}

String _dayOf(Object? raw) {
  final text = _text(raw);
  if (text == null) {
    return '';
  }
  final day = DateTime.tryParse(text);
  return day == null ? text : formatHomiziDay(day);
}

String _timeOf(Object? raw) {
  final text = _text(raw);
  if (text == null) {
    return '';
  }
  return text.length >= 5 ? text.substring(0, 5) : text;
}

String _countOf(Object? raw, String unit) {
  if (raw is! num) {
    return '';
  }
  final n = raw.round();
  if (n != 1) {
    return '$n $unit';
  }
  final one = switch (unit) {
    'people' => 'person',
    _ => unit.endsWith('s') ? unit.substring(0, unit.length - 1) : unit,
  };
  return '1 $one';
}

String _allowedOf(Object? raw) => raw == true
    ? 'Allowed'
    : raw == false
    ? 'Not allowed'
    : '';

String _lookingForLine(Object? raw) {
  const names = {
    'entire_home': 'a whole home',
    'private_room': 'a private room',
    'shared_room': 'a shared room',
    'pg': 'a PG',
    'flatmate': 'a flatmate',
  };
  final chosen = [
    if (raw is List)
      for (final item in raw)
        if (names.containsKey('$item')) names['$item']!,
  ];
  return chosen.isEmpty ? '' : 'Looking for ${chosen.join(', ')}';
}

List<_FactRow> _pgRows(Map<String, dynamic> pg) {
  if (pg.isEmpty) {
    return const [];
  }
  final rules = _map(pg['rules']);
  final meals = [
    _sentence(_text(pg['meals'])),
    _sentence(_text(pg['meal_type'])),
  ].where((e) => e.isNotEmpty).join(' · ');
  return _factRows([
    ('PG name', _text(pg['business_name']) ?? ''),
    ('Open to', _sentence(_text(pg['pg_for']))),
    ('Number of PGs', _countOf(pg['pg_count'], 'PGs')),
    ('Sharing', _listOf(pg['sharing'])),
    ('Meals', meals),
    ('Services', _listOf(pg['services'])),
    ('Cities', _listOf(pg['cities'])),
    ('Areas', _listOf(pg['localities'])),
    ('Replies', _sentence(_text(pg['response_time']))),
    ('Gate closes', _timeOf(rules['gate_closes'])),
    ('Visitors', _sentence(_text(rules['visitors']))),
    ('Notice period', _countOf(rules['notice_days'], 'days')),
    ('Deposit', _countOf(rules['deposit_months'], 'months')),
    ('Lock-in', _countOf(rules['lock_in_months'], 'months')),
    ('Smoking', _allowedOf(rules['smoking'])),
    ('Drinking', _allowedOf(rules['drinking'])),
  ]);
}

List<_FactRow> _brokerRows(Map<String, dynamic> broker) {
  if (broker.isEmpty) {
    return const [];
  }
  final model = _text(broker['fee_model']);
  final value = broker['fee_value'];
  final paidBy = _text(broker['fee_paid_by']);
  final fee = model == null
      ? ''
      : switch (model) {
          'no_fee' => 'No fee',
          'percent_of_rent' when value is num => '${value.round()}% of rent',
          'fixed_amount' when value is num => _inrOf(value),
          'days_of_rent' when value is num => '${value.round()} days of rent',
          'one_month_rent' => 'One month of rent',
          _ => _sentence(model),
        };
  final rera = _text(broker['rera_number']);
  final verified = broker['rera_verified'] == true;
  return _factRows([
    ('Broker type', _sentence(_text(broker['broker_type']))),
    ('Agency', _text(broker['agency']) ?? ''),
    ('Experience', _countOf(broker['years'], 'years')),
    ('Cities', _listOf(broker['cities'])),
    ('Areas', _listOf(broker['localities'])),
    ('Deals in', _listOf(broker['deals_in'])),
    ('Fee', fee),
    ('Fee paid by', model == 'no_fee' ? '' : _sentence(paidBy)),
    (
      'RERA',
      rera != null
          ? (verified ? '$rera · Verified' : rera)
          : (verified ? 'Verified' : ''),
    ),
  ]);
}

/// The cards a visitor sees, built only from filled `member_profile` fields.
List<_FactSection> _sectionsFor(Map<String, dynamic> card, List<String> roles) {
  if (card.isEmpty) {
    return const [];
  }
  final tenant = _map(card['tenant']);
  final life = _map(card['lifestyle']);
  final owner = _map(card['owner']);
  final out = <_FactSection>[];
  void add(String title, IconData icon, List<_FactRow> rows) {
    if (rows.isNotEmpty) {
      out.add(_FactSection(title, icon, rows));
    }
  }

  add(
    'Work and languages',
    Icons.work_outline,
    _factRows([
      ('Works at', _text(card['organisation_name']) ?? ''),
      ('Office area', _text(card['office_area']) ?? ''),
      ('Occupation', _sentence(_text(card['occupation_type']))),
      ('Languages', _listOf(card['languages'])),
    ]),
  );
  if (roles.contains('tenant')) {
    const looks = {
      'entire_home': 'A whole home',
      'private_room': 'A private room',
      'shared_room': 'A shared room',
      'pg': 'A PG',
      'flatmate': 'A flatmate',
    };
    final looking = tenant['looking_for'];
    add(
      'Looking for',
      Icons.search,
      _factRows([
        (
          'Looking for',
          [
            if (looking is List)
              for (final item in looking)
                if (looks.containsKey('$item')) looks['$item']!,
          ].join(', '),
        ),
        ('City', _text(tenant['city']) ?? ''),
        ('Areas', _listOf(tenant['localities'])),
        ('Home size', _bhkOf(tenant['bhk'])),
        ('Furnishing', _listOf(tenant['furnishing'])),
        ('Budget', _budgetOf(tenant['budget_min'], tenant['budget_max'])),
        ('Move-in', _dayOf(tenant['move_in'])),
        ('Move-in timing', _sentence(_text(tenant['move_in_flexibility']))),
        ('Stay', _sentence(_text(tenant['stay']))),
        ('Household', _sentence(_text(tenant['household']))),
        ('People', _countOf(tenant['occupants'], 'people')),
        ('Pets', _sentence(_text(tenant['pets']))),
      ]),
    );
    final clean = life['cleanliness'];
    add(
      'Habits',
      Icons.favorite_border,
      _factRows([
        ('Food', _sentence(_text(life['food']))),
        ('Smoking', _sentence(_text(life['smoking']))),
        ('Drinking', _sentence(_text(life['drinking']))),
        ('Sleep', _sentence(_text(life['sleep']))),
        ('Social', _sentence(_text(life['social']))),
        ('Work', _sentence(_text(life['wfh']))),
        ('Cooking', _sentence(_text(life['cooking']))),
        (
          'Tidiness',
          clean is num ? '${clean.round()} of 5' : _sentence(_text(clean)),
        ),
        ('Hobbies', _listOf(life['hobbies'])),
      ]),
    );
  }
  if (roles.contains('owner')) {
    add(
      'Owner details',
      Icons.home_work_outlined,
      _factRows([
        ('Owner type', _sentence(_text(owner['owner_type']))),
        ('Company', _text(owner['company']) ?? ''),
        ('Prefers', _listOf(owner['preferred_tenants'])),
        ('Replies', _sentence(_text(owner['response_time']))),
        ('Contact hours', _sentence(_text(owner['contact_hours']))),
      ]),
    );
  }
  if (roles.contains('pg')) {
    final rows = _pgRows(_map(card['pg_owner']));
    const rules = {
      'Gate closes',
      'Visitors',
      'Notice period',
      'Deposit',
      'Lock-in',
      'Smoking',
      'Drinking',
    };
    add('PG details', Icons.apartment_outlined, [
      for (final row in rows)
        if (!rules.contains(row.label)) row,
    ]);
    add('House rules', Icons.rule, [
      for (final row in rows)
        if (rules.contains(row.label)) row,
    ]);
  }
  if (roles.contains('broker')) {
    add(
      'Broker details',
      Icons.badge_outlined,
      _brokerRows(_map(card['broker'])),
    );
  }
  return out;
}

IconData _rowIcon(String label) => switch (label) {
  'Food' || 'Meals' => Icons.restaurant_outlined,
  'Smoking' => Icons.smoking_rooms_outlined,
  'Drinking' => Icons.local_bar_outlined,
  'Sleep' => Icons.bedtime_outlined,
  'Guests' || 'Visitors' => Icons.people_outline,
  'Social' => Icons.groups_outlined,
  'Work' || 'Works at' || 'Occupation' => Icons.work_outline,
  'Cooking' => Icons.soup_kitchen_outlined,
  'Tidiness' => Icons.cleaning_services_outlined,
  'Hobbies' => Icons.interests_outlined,
  'Pets' => Icons.pets_outlined,
  'Languages' => Icons.translate,
  'Office area' || 'Areas' || 'City' || 'Cities' => Icons.place_outlined,
  'Budget' || 'Fee' || 'Deposit' => Icons.currency_rupee,
  'Move-in' ||
  'Move-in timing' ||
  'Stay' ||
  'Notice period' ||
  'Lock-in' => Icons.event_outlined,
  'Looking for' => Icons.search,
  'Home size' || 'Furnishing' => Icons.chair_outlined,
  'Household' || 'People' => Icons.family_restroom_outlined,
  'Gate closes' => Icons.lock_clock_outlined,
  'Services' => Icons.room_service_outlined,
  'Sharing' => Icons.bed_outlined,
  'Replies' || 'Contact hours' => Icons.schedule,
  'RERA' => Icons.verified_outlined,
  'Agency' || 'Company' || 'PG name' => Icons.business_outlined,
  _ => Icons.check_circle_outline,
};

class _IconDisc extends StatelessWidget {
  const _IconDisc(this.icon);

  final IconData icon;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 34,
      height: 34,
      decoration: const BoxDecoration(
        color: HomiziColors.accentWash,
        shape: BoxShape.circle,
      ),
      child: Icon(icon, size: 18, color: HomiziColors.logoOrange),
    );
  }
}

/// Fades and slides a section in, one after the other.
class _FactReveal extends StatelessWidget {
  const _FactReveal({required this.index, required this.child, super.key});

  final int index;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: Duration(milliseconds: 320 + 70 * index.clamp(0, 6)),
      curve: Curves.easeOutCubic,
      builder: (context, value, child) => Opacity(
        opacity: value,
        child: Transform.translate(
          offset: Offset(0, (1 - value) * 14),
          child: child,
        ),
      ),
      child: child,
    );
  }
}

Future<Map<String, dynamic>> _one(
  SupabaseClient client,
  String table,
  String id,
) async {
  try {
    final row = await client
        .from(table)
        .select()
        .eq('user_id', id)
        .maybeSingle();
    if (row == null) {
      return const {};
    }
    return Map<String, dynamic>.from(row);
  } catch (_) {
    return const {};
  }
}

Future<List<_ListingCard>> _homes(
  SupabaseClient client,
  String id, {
  required bool own,
}) async {
  try {
    const columns =
        'id, title, locality, city, rent_inr, status, property_type';
    final rows = own
        ? await client
              .from('properties')
              .select(columns)
              .eq('host_user_id', id)
              .neq('status', 'removed')
        : await client
              .from('properties')
              .select(columns)
              .eq('host_user_id', id)
              .eq('status', 'published');
    return [
      for (final raw in rows)
        _ListingCard(
          id: _text(raw['id']) ?? '',
          draft: _text(raw['status']) == 'draft',
          title: _text(raw['title']) ?? 'Listing',
          detail: [
            _text(raw['locality']),
            if (raw['rent_inr'] is num)
              formatInr((raw['rent_inr'] as num).round()),
          ].whereType<String>().join(' · '),
          status: _readable(_text(raw['status']) ?? ''),
          meta: _readable(_text(raw['property_type']) ?? ''),
        ),
    ];
  } catch (_) {
    return const [];
  }
}

String? _text(Object? value) {
  if (value is! String) {
    return null;
  }
  final trimmed = value.trim();
  return trimmed.isEmpty ? null : trimmed;
}

String _label(String? value) {
  if (value == null || value.isEmpty) {
    return '';
  }
  return value
      .split('_')
      .where((part) => part.isNotEmpty)
      .map((part) => '${part[0].toUpperCase()}${part.substring(1)}')
      .join(' ');
}

/// Cleanliness is saved as a 1-5 rating, or as a word on older rows.
String _tidiness(Object? value) {
  if (value is num) {
    return '${value.round()} of 5';
  }
  return _label(_text(value));
}

String _yesNo(Object? value) {
  if (value == true) {
    return 'Yes';
  }
  if (value == false) {
    return 'No';
  }
  return '';
}

String _maskEmail(String email) {
  final at = email.indexOf('@');
  if (at <= 1) {
    return email;
  }
  return '${email[0]}***${email.substring(at)}';
}

String _maskPhone(String phone) {
  final digits = phone.replaceAll(RegExp(r'\D'), '');
  if (digits.length < 6) {
    return phone;
  }
  return '+${digits.substring(0, 2)} ${digits.substring(2, 4)}•••• ${digits.substring(digits.length - 4)}';
}

/// `independent_house` → `Independent house`; `published` → `Live`.
String _readable(String wire) {
  final value = wire.trim();
  if (value.isEmpty) {
    return '';
  }
  if (value == 'published') {
    return 'Live';
  }
  if (value == 'pg') {
    return 'PG';
  }
  final words = value.replaceAll('_', ' ');
  return '${words[0].toUpperCase()}${words.substring(1)}';
}

/// The sheet that adds or edits one profile prompt. It owns its text
/// controller, so the controller lives as long as the sheet is on screen.
class _PromptEditorSheet extends StatefulWidget {
  const _PromptEditorSheet({
    required this.promptKey,
    required this.question,
    required this.initial,
  });

  final String promptKey;
  final String question;
  final String initial;

  @override
  State<_PromptEditorSheet> createState() => _PromptEditorSheetState();
}

class _PromptEditorSheetState extends State<_PromptEditorSheet> {
  late final TextEditingController _controller = TextEditingController(
    text: widget.initial,
  );
  String? _note;
  var _saving = false;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    setState(() => _saving = true);
    final error =
        await (ProfileMediaStore.tryLive()?.savePrompt(
              widget.promptKey,
              _controller.text,
            ) ??
            Future<String?>.value('That answer could not be saved.'));
    if (!mounted) {
      return;
    }
    if (error != null) {
      setState(() {
        _saving = false;
        _note = error;
      });
      return;
    }
    Navigator.of(context).pop(true);
  }

  @override
  Widget build(BuildContext context) {
    final key = widget.promptKey;
    final question = widget.question;
    final note = _note;
    return SafeArea(
      child: Padding(
        padding: EdgeInsets.fromLTRB(
          20,
          16,
          20,
          16 + MediaQuery.viewInsetsOf(context).bottom,
        ),
        child: Column(
          key: Key('profile-prompt-sheet-$key'),
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              question,
              style: const TextStyle(
                color: HomiziColors.ink,
                fontWeight: FontWeight.w800,
                fontSize: 18,
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              key: Key('profile-prompt-input-$key'),
              controller: _controller,
              autofocus: true,
              maxLength: 150,
              minLines: 2,
              maxLines: 4,
              decoration: InputDecoration(
                hintText: homiziText(context, 'Add an answer'),
              ),
            ),
            if (note != null) ...[
              Text(
                note,
                style: const TextStyle(color: HomiziColors.logoOrange),
              ),
              const SizedBox(height: 8),
            ],
            FilledButton(
              key: Key('profile-prompt-save-$key'),
              onPressed: _saving ? null : () => unawaited(_save()),
              child: Text(homiziText(context, 'Save')),
            ),
          ],
        ),
      ),
    );
  }
}

/// One photo and one prompt answer as a single card. The question is set
/// at twice the size of the answer.
class _PhotoPromptCard extends StatelessWidget {
  const _PhotoPromptCard({
    required this.photo,
    required this.photos,
    required this.photoIndex,
    required this.question,
    required this.answer,
    this.placeholder = false,
    this.onTap,
    super.key,
  });

  final String? photo;
  final List<String> photos;
  final int photoIndex;
  final String question;
  final String answer;
  final bool placeholder;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final hasText = question.trim().isNotEmpty || answer.trim().isNotEmpty;
    final body = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (photo != null)
          GestureDetector(
            onTap: onTap != null
                ? null
                : () => unawaited(
                    openProfilePhotoViewer(
                      context,
                      urls: photos,
                      start: photoIndex,
                    ),
                  ),
            child: ClipRRect(
              borderRadius: BorderRadius.vertical(
                top: const Radius.circular(18),
                bottom: Radius.circular(hasText ? 0 : 18),
              ),
              child: AspectRatio(
                aspectRatio: 4 / 5,
                child: ProfilePhoto(url: photo!),
              ),
            ),
          ),
        if (hasText)
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 18),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (question.trim().isNotEmpty)
                  Text(
                    question,
                    style: const TextStyle(
                      fontFamily: 'PlusJakartaSans',
                      fontWeight: FontWeight.w800,
                      fontSize: 26,
                      height: 1.2,
                      color: HomiziColors.ink,
                    ),
                  ),
                if (answer.trim().isNotEmpty) ...[
                  const SizedBox(height: 8),
                  Text(
                    answer,
                    style: TextStyle(
                      fontSize: 13,
                      height: 1.4,
                      color: placeholder
                          ? HomiziColors.muted
                          : HomiziColors.ink,
                    ),
                  ),
                ],
              ],
            ),
          ),
      ],
    );
    return Padding(
      padding: const EdgeInsets.only(top: 12),
      child: Material(
        color: HomiziColors.clear,
        child: InkWell(
          borderRadius: BorderRadius.circular(18),
          onTap: onTap,
          child: Ink(decoration: glassCardDecoration(radius: 18), child: body),
        ),
      ),
    );
  }
}

/// Adds or edits "About me". Saves to the person's own role row.
class _AboutEditorSheet extends StatefulWidget {
  const _AboutEditorSheet({required this.role, required this.current});

  final String role;
  final String current;

  @override
  State<_AboutEditorSheet> createState() => _AboutEditorSheetState();
}

class _AboutEditorSheetState extends State<_AboutEditorSheet> {
  late final TextEditingController _text = TextEditingController(
    text: widget.current,
  );
  var _busy = false;
  String? _error;

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final text = _text.text.trim();
    final limit = widget.role == 'owner' ? 280 : 500;
    if (text.length > limit) {
      setState(() => _error = 'Keep it under $limit characters.');
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    final error = await RegistrationRepository.saveAbout(widget.role, text);
    if (!mounted) {
      return;
    }
    if (error != null) {
      setState(() {
        _busy = false;
        _error = error;
      });
      return;
    }
    Navigator.of(context).pop(true);
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.fromLTRB(
        20,
        20,
        20,
        20 + MediaQuery.viewInsetsOf(context).bottom,
      ),
      child: Column(
        key: const Key('profile-about-sheet'),
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Text(
            'About me',
            style: TextStyle(
              fontFamily: 'PlusJakartaSans',
              fontWeight: FontWeight.w800,
              fontSize: 20,
              color: HomiziColors.ink,
            ),
          ),
          const SizedBox(height: 4),
          const Text(
            'No phone numbers, emails or links.',
            style: TextStyle(color: HomiziColors.muted, fontSize: 12),
          ),
          const SizedBox(height: 12),
          TextField(
            key: const Key('profile-about-input'),
            controller: _text,
            maxLines: 5,
            maxLength: widget.role == 'owner' ? 280 : 500,
            autofocus: true,
            decoration: InputDecoration(
              hintText:
                  'Software engineer, early riser, love cooking on weekends.',
              errorText: _error,
            ),
          ),
          const SizedBox(height: 12),
          FilledButton(
            key: const Key('profile-about-save'),
            onPressed: _busy ? null : () => unawaited(_save()),
            child: Text(_busy ? 'Saving…' : 'Save'),
          ),
        ],
      ),
    );
  }
}

String? _habitPicture(_FactRow row) =>
    choicePhotoAsset(row.value, group: row.label);

/// One habit as a studio picture, its answer and what it is about.
class _HabitTile extends StatelessWidget {
  const _HabitTile({required this.row});

  final _FactRow row;

  @override
  Widget build(BuildContext context) {
    final asset = _habitPicture(row);
    return Semantics(
      label: '${row.label}: ${row.value}',
      excludeSemantics: true,
      child: Column(
        children: [
          Expanded(
            child: asset == null
                ? const SizedBox.shrink()
                : Image.asset(
                    asset,
                    fit: BoxFit.contain,
                    excludeFromSemantics: true,
                    errorBuilder: (_, _, _) => const SizedBox.shrink(),
                  ),
          ),
          const SizedBox(height: 4),
          Text(
            row.value,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            textAlign: TextAlign.center,
            style: const TextStyle(
              fontWeight: FontWeight.w700,
              fontSize: 12.5,
              color: HomiziColors.ink,
            ),
          ),
          Text(
            row.label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            textAlign: TextAlign.center,
            style: const TextStyle(
              fontWeight: FontWeight.w600,
              fontSize: 10.5,
              color: HomiziColors.primary,
            ),
          ),
        ],
      ),
    );
  }
}

class _StatTile {
  const _StatTile(
    this.id,
    this.picture,
    this.count,
    this.label,
    this.route, [
    this.line,
  ]);

  final String id;
  final String picture;
  final int count;
  final String label;
  final String? route;

  /// Real sub-line from profile_tile_lines(), such as "Sun 11 AM next".
  final String? line;
}

/// Orange arc around your photo, filled to how complete your profile is.
class _RingPainter extends CustomPainter {
  const _RingPainter(this.value);

  final double value;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    final stroke = size.width * 0.055;
    final arc = rect.deflate(stroke / 2);
    canvas
      ..drawArc(
        arc,
        0,
        math.pi * 2,
        false,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = stroke
          ..color = const Color(0x2EF75620),
      )
      ..drawArc(
        arc,
        -math.pi / 2,
        math.pi * 2 * value.clamp(0.0, 1.0),
        false,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = stroke
          ..strokeCap = StrokeCap.round
          ..color = HomiziColors.logoOrange,
      );
  }

  @override
  bool shouldRepaint(_RingPainter oldDelegate) => oldDelegate.value != value;
}

/// One role to pick: its picture, name, a line on what it is for, and an
/// orange tick on the role you have now.
class _RoleCard extends StatelessWidget {
  const _RoleCard({
    required this.title,
    required this.line,
    required this.picture,
    required this.selected,
    required this.onTap,
    super.key,
  });

  final String title;
  final String line;
  final String picture;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      selected: selected,
      child: Material(
        color: HomiziColors.white,
        borderRadius: BorderRadius.circular(20),
        child: InkWell(
          borderRadius: BorderRadius.circular(20),
          onTap: onTap,
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 220),
            padding: const EdgeInsets.fromLTRB(10, 10, 14, 10),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(20),
              border: Border.all(
                color: selected ? HomiziColors.logoOrange : HomiziColors.line,
                width: selected ? 1.6 : 1,
              ),
            ),
            child: Row(
              children: [
                AnimatedScale(
                  scale: selected ? 1.08 : 1,
                  duration: const Duration(milliseconds: 320),
                  curve: Curves.easeOutBack,
                  child: Image.asset(
                    'assets/images/choice/$picture.webp',
                    width: 72,
                    height: 60,
                    fit: BoxFit.contain,
                    excludeFromSemantics: true,
                    errorBuilder: (context, error, stack) =>
                        const SizedBox(width: 72, height: 60),
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title,
                        style: const TextStyle(
                          fontFamily: 'PlusJakartaSans',
                          fontWeight: FontWeight.w700,
                          fontSize: 15.5,
                          color: HomiziColors.ink,
                        ),
                      ),
                      Text(
                        line,
                        style: const TextStyle(
                          color: HomiziColors.muted,
                          fontSize: 12.5,
                        ),
                      ),
                    ],
                  ),
                ),
                AnimatedContainer(
                  duration: const Duration(milliseconds: 220),
                  width: 24,
                  height: 24,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: selected
                        ? HomiziColors.logoOrange
                        : HomiziColors.clear,
                    border: Border.all(
                      color: selected
                          ? HomiziColors.logoOrange
                          : HomiziColors.line,
                      width: 2,
                    ),
                  ),
                  child: selected
                      ? const Icon(
                          Icons.check,
                          size: 14,
                          color: HomiziColors.white,
                        )
                      : null,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// A HOMIZI picture that bobs gently around the profile photo.
class _FloatArt extends StatefulWidget {
  const _FloatArt(
    this.name, {
    required this.top,
    required this.size,
    required this.delay,
    this.left,
    this.right,
  });

  final String name;
  final double top;
  final double? left;
  final double? right;
  final double size;

  /// 0 to 1: where in the loop this picture starts.
  final double delay;

  @override
  State<_FloatArt> createState() => _FloatArtState();
}

class _FloatArtState extends State<_FloatArt>
    with SingleTickerProviderStateMixin {
  late final AnimationController _loop = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 4200),
  );

  @override
  void initState() {
    super.initState();
    _loop.value = widget.delay;
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (handoffMotionOff(context)) {
      _loop.stop();
    } else if (!_loop.isAnimating) {
      unawaited(_loop.repeat(reverse: true));
    }
  }

  @override
  void dispose() {
    _loop.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Positioned(
      top: widget.top,
      left: widget.left,
      right: widget.right,
      child: IgnorePointer(
        child: AnimatedBuilder(
          animation: _loop,
          builder: (context, child) => Transform.translate(
            offset: Offset(0, -6 * Curves.easeInOut.transform(_loop.value)),
            child: child,
          ),
          child: HzArt(widget.name, size: widget.size),
        ),
      ),
    );
  }
}

/// The fit shown on a visited seeker's page.
class _VisitorFit {
  const _VisitorFit({
    required this.score,
    required this.rows,
    required this.result,
    this.forHome = '',
    this.host = false,
  });

  final int? score;
  final List<FitFactor> rows;
  final FitResult result;
  final String forHome;
  final bool host;
}

/// The hero photos of a visited profile: swipe through them, tap to open
/// the viewer. A brand gradient when there are none.
class _HeroPhotos extends StatefulWidget {
  const _HeroPhotos({required this.urls});

  final List<String> urls;

  @override
  State<_HeroPhotos> createState() => _HeroPhotosState();
}

class _HeroPhotosState extends State<_HeroPhotos> {
  final _pages = PageController();
  var _page = 0;

  @override
  void dispose() {
    _pages.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final urls = widget.urls;
    if (urls.isEmpty) {
      return const DecoratedBox(
        key: Key('profile-cover'),
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [Color(0xFFE04A1A), Color(0xFFD63E12), Color(0xFFA82F0C)],
          ),
        ),
      );
    }
    return Stack(
      fit: StackFit.expand,
      children: [
        PageView.builder(
          key: const Key('profile-hero-photos'),
          controller: _pages,
          itemCount: urls.length,
          onPageChanged: (page) => setState(() => _page = page),
          itemBuilder: (context, index) => GestureDetector(
            onTap: () => unawaited(
              openProfilePhotoViewer(context, urls: urls, start: index),
            ),
            child: ProfilePhoto(url: urls[index]),
          ),
        ),
        if (urls.length > 1)
          Positioned(
            left: 0,
            right: 0,
            bottom: 34,
            child: IgnorePointer(
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  for (var i = 0; i < urls.length; i++)
                    AnimatedContainer(
                      duration: const Duration(milliseconds: 200),
                      margin: const EdgeInsets.symmetric(horizontal: 3),
                      width: i == _page ? 18 : 6,
                      height: 6,
                      decoration: BoxDecoration(
                        color: i == _page
                            ? Colors.white
                            : const Color(0x80FFFFFF),
                        borderRadius: BorderRadius.circular(3),
                      ),
                    ),
                ],
              ),
            ),
          ),
      ],
    );
  }
}

/// One habit in "How they live": its picture, the answer, what it is about.
class _LivesTile extends StatelessWidget {
  const _LivesTile({required this.row, this.note});

  final _FactRow row;

  /// "Same as you" or "You: …" from both people's answers. Null shows the
  /// habit's name instead.
  final String? note;

  @override
  Widget build(BuildContext context) {
    final asset = _habitPicture(row);
    return Semantics(
      label: note == null
          ? '${row.label}: ${row.value}'
          : '${row.label}: ${row.value}. $note',
      excludeSemantics: true,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(4, 4, 4, 6),
        child: Column(
          children: [
            SizedBox(
              width: 62,
              height: 50,
              child: asset == null
                  ? null
                  : Image.asset(
                      asset,
                      fit: BoxFit.contain,
                      excludeFromSemantics: true,
                      errorBuilder: (_, _, _) => const SizedBox.shrink(),
                    ),
            ),
            const SizedBox(height: 4),
            Text(
              row.value,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontWeight: FontWeight.w700,
                fontSize: 12.5,
                color: Hz.ink,
              ),
            ),
            Text(
              note ?? row.label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontWeight: FontWeight.w600,
                fontSize: 10.5,
                color: Color(0xFFCC3015),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// A prompt answer on a visited profile: a picture, the question in small
/// orange capitals, the answer in italic serif.
class _VisitorPrompt extends StatelessWidget {
  const _VisitorPrompt({
    required this.art,
    required this.question,
    required this.answer,
    super.key,
  });

  final String art;
  final String question;
  final String answer;

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.fromLTRB(14, 14, 16, 14),
      decoration: Hz.card(radius: 18),
      child: Row(
        children: [
          HzArt(art, size: 54),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (question.trim().isNotEmpty)
                  Text(
                    question.trim().toUpperCase(),
                    style: Hz.label.copyWith(
                      color: const Color(0xFFCC3015),
                      letterSpacing: 0.6,
                    ),
                  ),
                const SizedBox(height: 4),
                Text(
                  answer,
                  style: Hz.serif.copyWith(
                    color: Hz.ink,
                    fontSize: 16,
                    height: 1.35,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// `.ck`: a green tick for a met rule, amber for part, red for a miss.
class _FitTick extends StatelessWidget {
  const _FitTick({required this.state});

  final String state;

  @override
  Widget build(BuildContext context) {
    final (IconData icon, Color fg, Color bg) = switch (state) {
      'full' => (
        Icons.check_rounded,
        const Color(0xFF1F8A4C),
        const Color(0xFFE5F5EC),
      ),
      'partial' => (
        Icons.check_rounded,
        const Color(0xFFB7791F),
        const Color(0xFFFFF4DE),
      ),
      'miss' => (Icons.close_rounded, Hz.danger, Hz.dangerWash),
      _ => (Icons.remove_rounded, Hz.muted, const Color(0xFFF1EEEA)),
    };
    return Container(
      width: 26,
      height: 26,
      decoration: BoxDecoration(color: bg, shape: BoxShape.circle),
      child: Icon(icon, size: 16, color: fg),
    );
  }
}

/// The Like button: the HOMIZI gradient with a heart, soft once liked.
class _LikeButton extends StatelessWidget {
  const _LikeButton({
    required this.liked,
    required this.label,
    required this.onPressed,
    super.key,
  });

  final bool liked;
  final String label;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    const radius = BorderRadius.all(Radius.circular(16));
    return Semantics(
      button: true,
      enabled: onPressed != null,
      child: GestureDetector(
        onTap: onPressed,
        child: Container(
          height: 54,
          decoration: liked
              ? const BoxDecoration(
                  color: Color(0xFFFFF1EB),
                  borderRadius: radius,
                )
              : const BoxDecoration(
                  borderRadius: radius,
                  gradient: LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [
                      Color(0xFFE04A1A),
                      Color(0xFFD63E12),
                      Color(0xFFA82F0C),
                    ],
                    stops: [0, 0.45, 1],
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: Color(0x47D63E12),
                      blurRadius: 18,
                      offset: Offset(0, 8),
                    ),
                  ],
                ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(
                liked ? Icons.favorite_rounded : Icons.favorite_border_rounded,
                color: liked ? Hz.accent : Colors.white,
                size: 20,
              ),
              const SizedBox(width: 8),
              Flexible(
                child: Text(
                  homiziText(context, label),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: liked ? Hz.accent : Colors.white,
                    fontSize: 17,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// "up to ₹50,000". A budget already saved as "Up to ₹50,000" is not
/// given a second "up to".
String profileBudgetPart(String budget) {
  final text = budget.trim();
  if (text.toLowerCase().startsWith('up to')) {
    return 'up to ${text.substring(5).trim()}';
  }
  return 'up to $text';
}

/// The answer under a "How you live" picture. A bare "No" or "Yes" says
/// what it answers ("Smoking: No"); a full answer like "Veg" stands alone.
String habitPictureLine(String label, String value) {
  final answer = value.trim();
  final topic = label.trim();
  const bare = {'yes', 'no', 'sometimes', 'never', 'flexible', 'prefer not'};
  if (topic.isNotEmpty && bare.contains(answer.toLowerCase())) {
    return '$topic: $answer';
  }
  return answer;
}
