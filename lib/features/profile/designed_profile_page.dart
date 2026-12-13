import 'dart:async';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:homizi/core/backend/registration_codec.dart';
import 'package:homizi/core/backend/registration_repository.dart';
import 'package:homizi/core/format/inr.dart';
import 'package:homizi/core/l10n/translate.dart';
import 'package:homizi/core/routing/route_paths.dart';
import 'package:homizi/core/supabase/supabase_ready.dart';
import 'package:homizi/core/theme/homizi_colors.dart';
import 'package:homizi/core/widgets/glass_surface.dart';
import 'package:homizi/core/widgets/homizi_date_field.dart';
import 'package:homizi/features/account/auth_contact.dart';
import 'package:homizi/features/chat/open_profile_chat.dart';
import 'package:homizi/features/fit/fit_providers.dart';
import 'package:homizi/features/fit/fit_result.dart';
import 'package:homizi/features/fit/seeker_host_fit.dart';
import 'package:homizi/features/likes/social_graph_controller.dart';
import 'package:homizi/features/owner/owner_rules.dart';
import 'package:homizi/features/post_property/pg_owner_mode.dart';
import 'package:homizi/features/profile/photo_editor.dart';
import 'package:homizi/features/profile/profile_extras.dart';
import 'package:homizi/features/session/log_out.dart';
import 'package:homizi/features/session/session_controller.dart';
import 'package:homizi/ui/kit/homizi_sheet.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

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

  final String wire;
  final String label;
}

class _ListingCard {
  const _ListingCard({
    required this.title,
    required this.detail,
    required this.status,
    this.meta = '',
  });

  final String title;
  final String detail;
  final String status;
  final String meta;
}

class _ProfileFacts {
  const _ProfileFacts({
    required this.role,
    required this.name,
    required this.subtitle,
    this.email = '',
    this.phone = '',
    this.gender = '',
    this.office = '',
    this.moveIn = '',
    this.budget = '',
    this.aboutRows = const [],
    this.habitRows = const [],
    this.wantRows = const [],
    this.ownerPrefRows = const [],
    this.listings = const [],
    this.pgRows = const [],
    this.sharingRows = const [],
    this.media = const ProfileMedia(),
    this.avatarUrl = '',
  });

  final _ProfileRole role;
  final String name;
  final String subtitle;
  final String email;
  final String phone;
  final String gender;
  final String office;
  final String moveIn;
  final String budget;
  final List<(String, String)> aboutRows;
  final List<(String, String)> habitRows;
  final List<(String, String)> wantRows;
  final List<(String, String)> ownerPrefRows;
  final List<_ListingCard> listings;
  final List<(String, String)> pgRows;
  final List<(String, String, String)> sharingRows;
  final ProfileMedia media;

  /// The round profile photo other people see. Empty until one is set.
  final String avatarUrl;
}

class _DesignedProfilePageState extends ConsumerState<DesignedProfilePage> {
  var _edit = true;
  var _loading = true;
  _ProfileFacts? _facts;

  @override
  void initState() {
    super.initState();
    _edit = !widget.visitor;
    unawaited(_load());
  }

  Future<void> _load() async {
    final wire = ref.read(sessionProvider).homiziWire;
    final pg = ref.read(pgOwnerModeProvider).value == true;
    final facts = await _readFacts(widget.userId, wire: wire, pg: pg);
    if (!mounted) {
      return;
    }
    setState(() {
      _facts = facts;
      _loading = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    final facts = _facts;
    return Scaffold(
      key: Key(widget.visitor ? 'profile-visitor' : 'profile-me'),
      backgroundColor: HomiziColors.soft,
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 390),
            child: _loading || facts == null
                ? const Center(child: CircularProgressIndicator())
                : Column(
                    children: [
                      _bar(facts),
                      Expanded(
                        child: ListView(
                          padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
                          children: [
                            _head(facts),
                            if (!widget.visitor) _tabs(),
                            if (!widget.visitor && _edit)
                              ..._editBody(facts)
                            else
                              ..._viewBody(facts),
                          ],
                        ),
                      ),
                      if (widget.visitor) _visitorBar(facts),
                    ],
                  ),
          ),
        ),
      ),
    );
  }

  Widget _bar(_ProfileFacts facts) {
    return SizedBox(
      height: 52,
      child: Row(
        children: [
          IconButton(
            key: const Key('profile-back'),
            tooltip: 'Back',
            onPressed: () {
              if (context.canPop()) {
                context.pop();
              } else {
                context.go(RoutePaths.home);
              }
            },
            icon: const Icon(Icons.arrow_back, color: HomiziColors.ink),
          ),
          Expanded(
            child: Text(
              widget.visitor ? facts.name : 'Profile',
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontFamily: 'PlusJakartaSans',
                fontWeight: FontWeight.w700,
                fontSize: 17,
                color: HomiziColors.ink,
              ),
            ),
          ),
          const SizedBox(width: 48),
        ],
      ),
    );
  }

  Widget _head(_ProfileFacts facts) {
    final photo = facts.avatarUrl.isNotEmpty
        ? facts.avatarUrl
        : facts.media.photos.isEmpty
        ? null
        : ProfileMediaStore.tryLive()?.urlFor(facts.media.photos.first.path);
    final letter = facts.name.trim().isEmpty
        ? '?'
        : facts.name.trim().substring(0, 1).toUpperCase();
    // UI kit profile (H1): a room photo banner, the portrait overlapping
    // its bottom-left edge, then the name and role on the left.
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SizedBox(
          height: 186,
          child: Stack(
            clipBehavior: Clip.none,
            children: [
              Positioned.fill(
                bottom: 46,
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(24),
                  child: Image.asset(
                    'assets/images/real/living_b.webp',
                    key: const Key('profile-cover'),
                    fit: BoxFit.cover,
                    excludeFromSemantics: true,
                  ),
                ),
              ),
              Positioned(
                left: 16,
                bottom: 0,
                child: _avatarTap(
                  Container(
                    width: 92,
                    height: 92,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      border: Border.all(color: HomiziColors.white, width: 4),
                      boxShadow: const [
                        BoxShadow(
                          color: HomiziColors.glassShadow,
                          blurRadius: 18,
                          offset: Offset(0, 8),
                        ),
                      ],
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
                                  style: const TextStyle(
                                    fontFamily: 'PlusJakartaSans',
                                    fontSize: 34,
                                    fontWeight: FontWeight.w800,
                                    color: HomiziColors.white,
                                  ),
                                ),
                              ),
                            )
                          : Image.network(photo, fit: BoxFit.cover),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        Text(
          facts.name.isEmpty ? 'Add your name' : facts.name,
          style: const TextStyle(
            fontFamily: 'PlusJakartaSans',
            fontSize: 26,
            height: 1.15,
            letterSpacing: -0.6,
            fontWeight: FontWeight.w800,
            color: HomiziColors.ink,
          ),
        ),
        if (facts.subtitle.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(top: 4),
            child: Text(
              facts.subtitle,
              style: const TextStyle(color: HomiziColors.muted, fontSize: 14),
            ),
          ),
        const SizedBox(height: 16),
      ],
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
        _card(facts.aboutRows),
        if (facts.habitRows.isNotEmpty) ...[
          _section('My habits'),
          _card(facts.habitRows),
        ],
        if (facts.wantRows.isNotEmpty) ...[
          _section('Roommate I want'),
          _card(facts.wantRows),
        ],
      ],
      if (facts.role.wire == 'owner' || facts.role.wire == 'broker') ...[
        _section('About me'),
        _card(facts.aboutRows),
        _section('My listings'),
        for (final home in facts.listings) _home(home),
        _addListing(facts.role.wire),
        if (facts.role.wire == 'owner' && facts.ownerPrefRows.isNotEmpty) ...[
          _section('Preference of owner'),
          _card(facts.ownerPrefRows),
        ],
      ],
      if (facts.role.wire == 'pg') ...[
        _section('My PG'),
        _card(facts.pgRows),
        if (facts.sharingRows.isNotEmpty) ...[
          _section('Sharings and prices'),
          _sharings(facts.sharingRows),
        ],
      ],
      _section('Account · only you see this'),
      _card([
        if (facts.email.isNotEmpty) ('Email', _maskEmail(facts.email)),
        if (facts.phone.isNotEmpty) ('Phone', _maskPhone(facts.phone)),
        (
          'Switch role',
          'Now: ${facts.role.wire == 'pg'
              ? 'PG owner'
              : facts.role.wire == 'broker'
              ? 'Broker'
              : facts.role.wire == 'owner'
              ? 'Owner'
              : 'Tenant'}',
        ),
        ('Privacy', 'Who sees my profile'),
        ('Log out', ''),
      ]),
      const SizedBox(height: 8),
    ];
  }

  List<Widget> _viewBody(_ProfileFacts facts) {
    final reply = repliesInAboutMinutes(facts.media.replyMinutes);
    final chips = [
      if (facts.gender.isNotEmpty) facts.gender,
      if (facts.office.isNotEmpty) facts.office,
      if (facts.moveIn.isNotEmpty) facts.moveIn,
      if (facts.role.wire != 'tenant') facts.role.label,
      if (facts.listings.isNotEmpty)
        '${facts.listings.length} listing${facts.listings.length == 1 ? '' : 's'}',
    ];
    return [
      if (!widget.visitor)
        const Padding(
          padding: EdgeInsets.only(bottom: 8),
          child: Text(
            'Exactly what visitors see: no edit options, no account settings',
            style: TextStyle(color: HomiziColors.muted, fontSize: 12),
          ),
        ),
      if (facts.media.photos.isNotEmpty) _hero(facts),
      if (facts.media.photos.length > 1) _morePhotos(facts),
      if (chips.isNotEmpty) _chips(chips),
      if (reply != null) _reply(reply),
      for (final row in facts.habitRows) _iconRow(row.$1, row.$2),
      if (widget.visitor) _fits(facts),
      for (final prompt in facts.media.prompts) ...[
        if (prompt.answer.trim().isNotEmpty) _promptCard(prompt),
      ],
      if (facts.listings.isNotEmpty) ...[
        _section('Listings'),
        for (final home in facts.listings) _home(home),
      ],
      if (facts.sharingRows.isNotEmpty) ...[
        _section('Sharings and prices'),
        _sharings(facts.sharingRows),
      ],
    ];
  }

  Widget _fits(_ProfileFacts facts) {
    final id = widget.userId ?? '';
    if (facts.role.wire == 'tenant') {
      // An owner sees the seeker's score on the owner's own home, the same
      // number the seeker sees on that home card.
      final host = ref.watch(seekerHostFitProvider(id));
      if (host.isLoading) {
        return const SizedBox.shrink();
      }
      final asHost = host.asData?.value;
      if (asHost != null && asHost.result.hasScore) {
        return _fitShell(
          asHost.result.score ?? 0,
          const [],
          forHome: asHost.listingTitle,
        );
      }
    }
    final fit = facts.role.wire == 'tenant' ? watchFlatmateFit(ref, id) : null;
    final factors = fit?.factors ?? const <FitFactor>[];
    final shown =
        [
          for (final factor in factors)
            if (factor.state == 'full' ||
                factor.state == 'partial' ||
                factor.state == 'miss')
              factor,
        ]..sort((a, b) {
          final aHit = a.state == 'miss' ? 1 : 0;
          final bHit = b.state == 'miss' ? 1 : 0;
          return aHit.compareTo(bHit);
        });
    if (shown.isEmpty || fit == null || !fit.hasScore) {
      final empty =
          fit ??
          const FitResult(
            id: '',
            kind: 'flatmate',
            score: 0,
            band: '',
            estimated: false,
            missesMust: false,
            factors: [],
          );
      if (shown.isEmpty && (fit == null || !fit.hasScore)) {
        return _fitShell(empty.score ?? 0, const []);
      }
    }
    final score = fit?.score ?? 0;
    return _fitShell(score, shown);
  }

  Widget _fitShell(int score, List<FitFactor> rows, {String forHome = ''}) {
    if (rows.isEmpty && score == 0) {
      return const SizedBox.shrink();
    }
    return Container(
      margin: const EdgeInsets.only(top: 12),
      padding: const EdgeInsets.all(14),
      decoration: glassCardDecoration(radius: 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            '$score%  HOMIZI fits',
            style: const TextStyle(
              fontFamily: 'PlusJakartaSans',
              fontWeight: FontWeight.w800,
              color: HomiziColors.ink,
            ),
          ),
          if (forHome.trim().isNotEmpty)
            Text(
              homiziText(context, 'For your home: ${forHome.trim()}'),
              key: const Key('profile-fit-for-home'),
              style: const TextStyle(color: HomiziColors.muted),
            ),
          const SizedBox(height: 8),
          for (final factor in rows)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 4),
              child: Row(
                children: [
                  Icon(
                    factor.state == 'miss' ? Icons.close : Icons.check,
                    size: 18,
                    color: factor.state == 'miss'
                        ? HomiziColors.error
                        : HomiziColors.success,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      factor.label,
                      style: const TextStyle(color: HomiziColors.ink),
                    ),
                  ),
                  Text(
                    '${factor.weight.round()}',
                    style: const TextStyle(
                      color: HomiziColors.muted,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }

  Widget _visitorBar(_ProfileFacts facts) {
    final id = widget.userId ?? '';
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
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
      color: HomiziColors.white,
      child: Row(
        children: [
          Expanded(
            child: OutlinedButton.icon(
              key: const Key('profile-message'),
              onPressed: () => openProfileChat(
                context,
                ref,
                otherUserId: id,
                name: facts.name,
              ),
              icon: const Icon(Icons.mail_outline, color: HomiziColors.ink),
              label: const Text('Message'),
            ),
          ),
          if (!matched) ...[
            const SizedBox(width: 10),
            Expanded(
              child: FilledButton.icon(
                key: const Key('profile-like'),
                style: FilledButton.styleFrom(
                  backgroundColor: HomiziColors.logoOrange,
                  foregroundColor: HomiziColors.white,
                ),
                onPressed: liked
                    ? null
                    : () =>
                          ref.read(socialGraphProvider.notifier).likePerson(id),
                icon: Icon(liked ? Icons.favorite : Icons.favorite_border),
                label: Text(liked ? 'Liked' : 'Like'),
              ),
            ),
          ],
        ],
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
      case 'Switch role':
        unawaited(_switchRole());
      case 'Privacy':
        context.push(RoutePaths.settings);
      case 'Guests':
        // Guests is not a sign-up question any more, so the plan edit
        // cannot open it. Edit it here; closing returns to this profile.
        unawaited(_editGuests());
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
    const options = <(String, String, IconData)>[
      ('tenant', 'Tenant', Icons.search),
      ('owner', 'Owner', Icons.home_outlined),
      ('pg', 'PG owner', Icons.apartment_outlined),
      ('broker', 'Broker', Icons.badge_outlined),
    ];
    final picked = await showHomiziSheet<String>(
      context: context,
      useRootNavigator: true,
      backgroundColor: HomiziColors.white,
      builder: (context) => SafeArea(
        child: Column(
          key: const Key('profile-switch-role-sheet'),
          mainAxisSize: MainAxisSize.min,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 16, 20, 8),
              child: Text(
                homiziText(context, 'Switch role'),
                style: const TextStyle(
                  color: HomiziColors.ink,
                  fontWeight: FontWeight.w800,
                  fontSize: 18,
                ),
              ),
            ),
            for (final option in options)
              ListTile(
                key: Key('profile-switch-role-${option.$1}'),
                leading: Icon(option.$3, color: HomiziColors.logoOrange),
                title: Text(
                  homiziText(context, option.$2),
                  style: const TextStyle(color: HomiziColors.ink),
                ),
                trailing: option.$1 == current
                    ? const Icon(Icons.check, color: HomiziColors.ink)
                    : null,
                onTap: () => Navigator.pop(context, option.$1),
              ),
            const SizedBox(height: 8),
          ],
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
    final pgMode = ref.read(pgOwnerModeProvider.notifier);
    if (picked == 'pg') {
      await pgMode.enable();
    } else {
      await pgMode.disable();
    }
    final error = await ref
        .read(sessionProvider.notifier)
        .selectPrimaryRole(wire);
    if (!mounted) {
      return;
    }
    if (error != null) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(homiziText(context, error))));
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
  Widget _avatarTap(Widget child) {
    final facts = _facts;
    if (widget.visitor || !_edit || facts == null) {
      return child;
    }
    return GestureDetector(
      key: const Key('profile-avatar'),
      behavior: HitTestBehavior.opaque,
      onTap: _photoBusy ? null : () => unawaited(_avatarMenu(facts)),
      child: SizedBox(
        width: 92,
        height: 92,
        child: Stack(
          clipBehavior: Clip.none,
          children: [
            child,
            Positioned(
              right: -2,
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
                color: Colors.black54,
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
    final card = Padding(
      padding: const EdgeInsets.all(12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            question,
            style: const TextStyle(color: HomiziColors.muted, fontSize: 12),
          ),
          const SizedBox(height: 6),
          Text(
            (current ?? '').isEmpty ? 'Add an answer' : current!,
            style: const TextStyle(
              fontFamily: 'PlusJakartaSans',
              fontWeight: FontWeight.w700,
              color: HomiziColors.ink,
            ),
          ),
        ],
      ),
    );
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: DecoratedBox(
        decoration: glassCardDecoration(radius: 16),
        child: canEdit
            ? Material(
                type: MaterialType.transparency,
                child: InkWell(
                  key: Key('profile-prompt-card-$key'),
                  borderRadius: BorderRadius.circular(16),
                  onTap: () =>
                      unawaited(_editPrompt(key, question, current ?? '')),
                  child: card,
                ),
              )
            : card,
      ),
    );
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

  /// Profile > Guests. Saves through the same lifestyle path the priorities
  /// answers use; the sheet closes back to this profile.
  Future<void> _editGuests() async {
    String? shown;
    for (final row in _facts?.habitRows ?? const <(String, String)>[]) {
      if (row.$1 == 'Guests') {
        shown = row.$2;
      }
    }
    final current = RegistrationCodec.guests(shown);
    final saved = await showHomiziSheet<bool>(
      context: context,
      useRootNavigator: true,
      backgroundColor: HomiziColors.white,
      builder: (sheetContext) => _GuestsEditorSheet(initial: current),
    );
    if (saved == true && mounted) {
      setState(() => _loading = true);
      unawaited(_load());
    }
  }

  Widget _promptCard(ProfilePromptAnswer prompt) {
    return Padding(
      padding: const EdgeInsets.only(top: 12),
      child: DecoratedBox(
        decoration: glassCardDecoration(radius: 16),
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                prompt.question,
                style: const TextStyle(color: HomiziColors.muted, fontSize: 12),
              ),
              const SizedBox(height: 6),
              Text(
                prompt.answer,
                style: const TextStyle(
                  fontFamily: 'PlusJakartaSans',
                  fontWeight: FontWeight.w700,
                  fontSize: 16,
                  color: HomiziColors.ink,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// The other photos, side by side. Each keeps the shape it was cropped to.
  Widget _morePhotos(_ProfileFacts facts) {
    final store = ProfileMediaStore.tryLive();
    final rest = facts.media.photos.skip(1).toList();
    return Padding(
      key: const Key('profile-more-photos'),
      padding: const EdgeInsets.only(top: 8),
      child: SizedBox(
        height: 160,
        child: ListView.separated(
          scrollDirection: Axis.horizontal,
          itemCount: rest.length,
          separatorBuilder: (context, index) => const SizedBox(width: 8),
          itemBuilder: (context, index) {
            final url = store?.urlFor(rest[index].path);
            if (url == null) {
              return const SizedBox.shrink();
            }
            return ClipRRect(
              borderRadius: BorderRadius.circular(12),
              child: Image.network(
                url,
                height: 160,
                fit: BoxFit.fitHeight,
                errorBuilder: (context, error, stack) => const SizedBox(
                  width: 120,
                  child: ColoredBox(color: HomiziColors.line),
                ),
              ),
            );
          },
        ),
      ),
    );
  }

  Widget _hero(_ProfileFacts facts) {
    final path = facts.media.photos.first.path;
    final url = ProfileMediaStore.tryLive()?.urlFor(path);
    if (url == null) {
      return const SizedBox.shrink();
    }
    return ClipRRect(
      borderRadius: BorderRadius.circular(16),
      child: AspectRatio(
        aspectRatio: 1,
        child: Image.network(url, fit: BoxFit.cover),
      ),
    );
  }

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

  Widget _iconRow(String label, String value) {
    if (value.trim().isEmpty) {
      return const SizedBox.shrink();
    }
    return Padding(
      padding: const EdgeInsets.only(top: 8),
      child: Row(
        children: [
          const Icon(
            Icons.check_circle_outline,
            color: HomiziColors.success,
            size: 18,
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              '$label · $value',
              style: const TextStyle(color: HomiziColors.ink),
            ),
          ),
        ],
      ),
    );
  }

  Widget _home(_ListingCard home) {
    return Container(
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
    );
  }

  Widget _addListing(String role) {
    return OutlinedButton.icon(
      key: const Key('profile-add-listing'),
      onPressed: () => context.push(
        role == 'broker' ? RoutePaths.postPartner : RoutePaths.postOwner,
      ),
      icon: const Icon(Icons.add, color: HomiziColors.logoOrange),
      label: Text(homiziText(context, 'What do you want to list?')),
    );
  }

  Widget _sharings(List<(String, String, String)> rows) {
    return DecoratedBox(
      decoration: glassCardDecoration(radius: 16),
      child: Column(
        children: [
          for (final row in rows)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      row.$1,
                      style: const TextStyle(fontWeight: FontWeight.w700),
                    ),
                  ),
                  Text(row.$2, style: const TextStyle(color: HomiziColors.ink)),
                  const SizedBox(width: 8),
                  Text(
                    row.$3,
                    style: const TextStyle(color: HomiziColors.muted),
                  ),
                ],
              ),
            ),
        ],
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

Future<_ProfileFacts> _readFacts(
  String? userId, {
  String? wire,
  bool pg = false,
}) async {
  final store = ProfileMediaStore.tryLive();
  // Started now and awaited below, so photos load alongside the rows.
  final mediaRead =
      store?.load(userId: userId) ?? Future.value(const ProfileMedia());
  if (!supabaseReady()) {
    final media = await mediaRead;
    return _ProfileFacts(
      role: const _ProfileRole('tenant', 'Tenant'),
      name: '',
      subtitle: '',
      media: media,
    );
  }
  final client = Supabase.instance.client;
  final self = client.auth.currentUser?.id;
  final id = (userId == null || userId.isEmpty) ? self : userId;
  if (id == null) {
    final media = await mediaRead;
    return _ProfileFacts(
      role: const _ProfileRole('tenant', ''),
      name: '',
      subtitle: '',
      media: media,
    );
  }
  final own = id == self;
  Map<String, dynamic> identity = const {};
  Map<String, dynamic> contacts = const {};
  Map<String, dynamic> tenant = const {};
  Map<String, dynamic> lifestyle = const {};
  Map<String, dynamic> owner = const {};
  // All reads run at the same time. One after another took 15-20 seconds.
  final homesRead = _homes(client, id, own: own);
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
  } else {
    identity = await _one(client, 'member_profile', id);
  }
  final homes = await homesRead;
  final media = await mediaRead;
  final name =
      _text(identity['public_name']) ??
      _text(identity['display_name']) ??
      [
        _text(identity['first_name']),
        _text(identity['surname']),
      ].whereType<String>().join(' ').trim();
  final role = _roleFor(
    wire: own ? wire : null,
    pg: own && pg,
    identity: identity,
    homes: homes,
    owner: owner,
    tenant: tenant,
  );
  final budget = tenant['budget_max_inr'];
  final moveRaw = _text(tenant['move_in_date']);
  final moveDay = moveRaw == null ? null : DateTime.tryParse(moveRaw);
  final move = moveDay == null ? moveRaw : formatHomiziDay(moveDay);
  final minBudget = tenant['budget_min_inr'];
  final city =
      _text(identity['current_city']) ?? _text(tenant['search_city']) ?? '';
  // "Let other seekers find me as a flatmate": the saved answer, or a plain
  // "Not answered" when the sign-up asked it and the person has not replied.
  final looksFor = tenant['looking_for'];
  final asked =
      looksFor is List &&
      looksFor
          .map((e) => '$e')
          .any((e) => e == 'entire_home' || e == 'flatmate');
  final saved = tenant['discoverable_as_flatmate'];
  final optIn = saved is bool
      ? (saved ? 'Yes' : 'No')
      : (asked ? 'Not answered' : '');
  return _ProfileFacts(
    role: role,
    name: name,
    subtitle: role.label,
    email: isStagingPhoneTestMailbox(_text(contacts['email']))
        ? ''
        : _text(contacts['email']) ?? '',
    phone: _text(contacts['mobile']) ?? '',
    gender: _label(_text(identity['gender']) ?? _text(tenant['gender'])),
    office: role.wire != 'tenant'
        ? ''
        : _text(tenant['organisation_name']) ??
              _text(tenant['office_area']) ??
              '',
    moveIn: role.wire != 'tenant' || move == null ? '' : 'Move-in $move',
    budget: role.wire != 'tenant' || budget is! num
        ? ''
        : 'Up to ${formatInr(budget.round())}',
    aboutRows: [
      ('Full name', name),
      ('Gender', _label(_text(identity['gender']))),
      // Tenant answers show only on a tenant profile. A broker, owner or PG
      // owner sees the fields of the role they are in.
      if (role.wire == 'tenant') ...[
        ('Office or college', _text(tenant['organisation_name']) ?? ''),
      ],
      ('City', city),
      if (role.wire == 'tenant') ...[
        ('Move-in date', move ?? ''),
        ('Min budget', minBudget is num ? formatInr(minBudget.round()) : ''),
        ('Max budget', budget is num ? formatInr(budget.round()) : ''),
        ('Household', _label(_text(tenant['household_type']))),
      ],
      ('Role', role.label),
      if (own && role.wire == 'tenant' && optIn.isNotEmpty)
        ('Find me as a flatmate', optIn),
    ],
    habitRows: [
      ('Food', _label(_text(lifestyle['food']))),
      ('Smoking', _label(_text(lifestyle['smoking']))),
      ('Drinking', _label(_text(lifestyle['drinking']))),
      ('Sleep', _label(_text(lifestyle['sleep_schedule']))),
      ('Guests', _label(_text(lifestyle['guests']))),
      ('Tidiness', _tidiness(lifestyle['cleanliness'])),
      ('Cooking', _label(_text(lifestyle['cooking']))),
      ('Pets', _label(_text(lifestyle['pets']) ?? _text(tenant['pets']))),
    ],
    wantRows: [],
    ownerPrefRows: [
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
    ],
    listings: homes,
    pgRows: [for (final home in homes) ('PG name', home.title)],
    sharingRows: [],
    media: media,
    avatarUrl: _avatarUrlOf(identity['avatar_path']),
  );
}

_ProfileRole _roleFor({
  required String? wire,
  required bool pg,
  required Map<String, dynamic> identity,
  required List<_ListingCard> homes,
  required Map<String, dynamic> owner,
  Map<String, dynamic> tenant = const {},
}) {
  if (pg || wire == 'pg_owner') {
    return const _ProfileRole('pg', 'PG owner');
  }
  if (wire == 'broker' || wire == 'partner') {
    return _ProfileRole(
      'broker',
      'Broker · ${homes.length} listing${homes.length == 1 ? '' : 's'}',
    );
  }
  if (wire == 'host' || wire == 'owner') {
    return _ProfileRole(
      'owner',
      'Owner · ${homes.length} listing${homes.length == 1 ? '' : 's'}',
    );
  }
  final kind = (_text(identity['occupation_type']) ?? '').toLowerCase();
  if (kind.contains('pg')) {
    return const _ProfileRole('pg', 'PG owner');
  }
  if (kind.contains('broker')) {
    return const _ProfileRole('broker', 'Broker');
  }
  if (owner.isNotEmpty || homes.isNotEmpty) {
    return _ProfileRole(
      'owner',
      'Owner · ${homes.length} listing${homes.length == 1 ? '' : 's'}',
    );
  }
  // The label is the person's own answer to "What are you looking for?".
  // Nothing is added to it and nothing is guessed.
  final looking = tenant['looking_for'];
  const names = {
    'entire_home': 'a whole home',
    'private_room': 'a private room',
    'shared_room': 'a shared room',
    'pg': 'a PG',
    'flatmate': 'a flatmate',
  };
  final chosen = [
    if (looking is List)
      for (final item in looking)
        if (names.containsKey('$item')) names['$item']!,
  ];
  return _ProfileRole(
    'tenant',
    chosen.isEmpty ? 'Tenant' : 'Tenant · looking for ${chosen.join(', ')}',
  );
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
    final rows = own
        ? await client
              .from('properties')
              .select('title, locality, city, rent_inr, status, property_type')
              .eq('host_user_id', id)
        : await client
              .from('properties')
              .select('title, locality, city, rent_inr, status, property_type')
              .eq('host_user_id', id)
              .eq('status', 'published');
    return [
      for (final raw in rows)
        _ListingCard(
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

/// Picks how often the person has guests. Options match the priorities
/// answers (rarely, occasionally, frequently).
class _GuestsEditorSheet extends StatefulWidget {
  const _GuestsEditorSheet({required this.initial});

  final String? initial;

  @override
  State<_GuestsEditorSheet> createState() => _GuestsEditorSheetState();
}

class _GuestsEditorSheetState extends State<_GuestsEditorSheet> {
  static const _options = [
    ('rarely', 'Rarely'),
    ('occasionally', 'Occasionally'),
    ('frequently', 'Frequently'),
  ];

  late String? _choice = widget.initial;
  String? _note;
  var _saving = false;

  Future<void> _save() async {
    final choice = _choice;
    if (choice == null) {
      setState(() => _note = 'Choose an answer.');
      return;
    }
    setState(() => _saving = true);
    try {
      await RegistrationRepository.mirrorLifestyle(guests: choice);
    } on Object {
      if (!mounted) {
        return;
      }
      setState(() {
        _saving = false;
        _note = 'That answer could not be saved.';
      });
      return;
    }
    if (mounted) {
      Navigator.of(context).pop(true);
    }
  }

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: Padding(
        key: const Key('profile-guests-sheet'),
        padding: const EdgeInsets.fromLTRB(20, 16, 20, 16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Text(
              'Guests',
              style: TextStyle(
                color: HomiziColors.ink,
                fontWeight: FontWeight.w800,
                fontSize: 18,
              ),
            ),
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final (value, label) in _options)
                  ChoiceChip(
                    key: Key('profile-guests-$value'),
                    label: Text(label),
                    selected: _choice == value,
                    onSelected: _saving
                        ? null
                        : (_) => setState(() {
                            _choice = value;
                            _note = null;
                          }),
                  ),
              ],
            ),
            if (_note != null) ...[
              const SizedBox(height: 8),
              Text(
                _note!,
                style: const TextStyle(color: HomiziColors.logoOrange),
              ),
            ],
            const SizedBox(height: 16),
            FilledButton(
              key: const Key('profile-guests-save'),
              onPressed: _saving ? null : _save,
              child: const Text('Save'),
            ),
          ],
        ),
      ),
    );
  }
}
