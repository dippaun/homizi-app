// The previous editors stay in this file for the Edit flow and tests.
// ignore_for_file: unused_element

import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:homizi/core/backend/registration_repository.dart';
import 'package:homizi/core/format/inr.dart';
import 'package:homizi/core/l10n/translate.dart';
import 'package:homizi/core/location/city_locality_field.dart';
import 'package:homizi/core/location/location_models.dart';
import 'package:homizi/core/location/place_autocomplete_field.dart';
import 'package:homizi/core/routing/route_paths.dart';
import 'package:homizi/core/storage/device_string_store.dart';
import 'package:homizi/core/theme/homizi_colors.dart';
import 'package:homizi/core/widgets/engagement_row.dart';
import 'package:homizi/core/widgets/homizi_date_field.dart';
import 'package:homizi/core/widgets/listing_widgets.dart';
import 'package:homizi/features/account/account_gateway.dart';
import 'package:homizi/features/account/account_providers.dart';
import 'package:homizi/features/account/live_account_sync.dart';
import 'package:homizi/features/account/profile_records.dart';
import 'package:homizi/features/auth/demo_login.dart';
import 'package:homizi/features/browse/browse_place.dart';
import 'package:homizi/features/discovery/discovery_controller.dart';
import 'package:homizi/features/discovery/domain/listing.dart';
import 'package:homizi/features/discovery/listing_match_providers.dart';
import 'package:homizi/features/likes/social_graph_controller.dart';
import 'package:homizi/features/listings/domain/listing_wizard.dart';
import 'package:homizi/features/office/office_repository.dart';
import 'package:homizi/features/office/saved_office_field.dart';
import 'package:homizi/features/owner/demo_listing_memory.dart';
import 'package:homizi/features/owner/owner_gateway.dart';
import 'package:homizi/features/owner/owner_models.dart';
import 'package:homizi/features/owner/owner_providers.dart';
import 'package:homizi/features/post_property/pg_owner_mode.dart';
import 'package:homizi/features/premium/premium_providers.dart';
import 'package:homizi/features/priorities/priority_preferences.dart';
import 'package:homizi/features/profile/animated_profile_photo.dart';
import 'package:homizi/features/profile/avatar_actions.dart';
import 'package:homizi/features/profile/domain/profile_activity.dart';
import 'package:homizi/features/profile/edit_profile_screen.dart';
import 'package:homizi/features/profile/occupation_picker.dart';
import 'package:homizi/features/profile/profile_dashboard_model.dart';
import 'package:homizi/features/profile/profile_deep_page.dart';
import 'package:homizi/features/profile/profile_gaps_screen.dart';
import 'package:homizi/features/profile/profile_hub_gateway.dart';
import 'package:homizi/features/profile/profile_hub_providers.dart';
import 'package:homizi/features/profile/profile_photo_viewer.dart';
import 'package:homizi/features/profile/profile_section_page.dart';
import 'package:homizi/features/profile/profile_view_role.dart';
import 'package:homizi/features/profile/shared_answers.dart';
import 'package:homizi/features/profile/verification_panel.dart';
import 'package:homizi/features/profile_create/profile_create_draft.dart';
import 'package:homizi/features/profile_create/profile_create_store.dart';
import 'package:homizi/features/profile_create/profile_create_widgets.dart';
import 'package:homizi/features/profile_create/profile_image_source.dart';
import 'package:homizi/features/profile_create/profile_role_select.dart';
import 'package:homizi/features/publish/published_activity.dart';
import 'package:homizi/features/registration/registration_plan.dart';
import 'package:homizi/features/roles/role_provider.dart';
import 'package:homizi/features/roommates/finder/finder_controller.dart';
import 'package:homizi/features/roommates/finder/roommate_ask.dart';
import 'package:homizi/features/roommates/finder/roommate_finder_screen.dart';
import 'package:homizi/features/roommates/roomie/roomie_store.dart';
import 'package:homizi/features/session/session_controller.dart';
import 'package:homizi/features/verification/domain/kyc_rules.dart';
import 'package:homizi/features/verification/kyc_providers.dart';
import 'package:homizi/ui/kit/kit.dart';

/// Signed-in profile dashboard. The Profile tab and `/profile/me`.
class ProfileMeScreen extends ConsumerStatefulWidget {
  const ProfileMeScreen({super.key});

  @override
  ConsumerState<ProfileMeScreen> createState() => _ProfileMeScreenState();
}

class _ProfileMeScreenState extends ConsumerState<ProfileMeScreen> {
  TenantProfile _profile = const TenantProfile();
  ProfileActivity _activity = ProfileActivity.empty;
  KycSnapshot _kyc = KycSnapshot.notStarted;
  List<OwnerListing> _listings = const [];
  ProfileCreateDraft _draft = const ProfileCreateDraft();
  String? _error;
  String? _loadedUserId;

  /// False until the first full load ends. The completion ring stays hidden
  /// meanwhile, because each late answer moved the percentage up and down.
  var _settled = false;
  var _tab = 0;
  var _manage = false;
  var _slide = 0;
  var _switching = false;
  var _hostCreated = false;
  var _hasOffice = false;
  var _seeingPublic = false;
  String? _roleChoice;

  @override
  void initState() {
    super.initState();
    _roleChoice = peekProfileViewRole(ref.read(sessionProvider).userId);
    unawaited(_load());
  }

  bool _sameUser(String? uid) {
    return mounted && ref.read(sessionProvider).userId == uid;
  }

  Future<void> _load() async {
    final uid = ref.read(sessionProvider).userId;
    if (_loadedUserId != uid) {
      _loadedUserId = uid;
      _settled = false;
      _draft = const ProfileCreateDraft();
      _profile = const TenantProfile();
      _roleChoice = peekProfileViewRole(uid);
    }
    if (!_sameUser(uid)) {
      return;
    }
    setState(() => _error = null);
    final store = ref.read(profileCreateStoreProvider);
    await store.restoreDevice();
    if (!_sameUser(uid)) {
      return;
    }
    final hydrated = await store.hydrate(store.draft);
    if (!_sameUser(uid)) {
      return;
    }
    _draft = hydrated;
    try {
      final profile = await ref
          .read(accountGatewayProvider)
          .loadTenantProfile();
      if (!_sameUser(uid)) {
        return;
      }
      setState(() => _profile = profile);
    } on AccountFailure catch (error) {
      if (!_sameUser(uid)) {
        return;
      }
      setState(() => _error = error.message);
    }
    try {
      final activity = await ref.read(profileHubGatewayProvider).loadActivity();
      if (mounted) {
        setState(() => _activity = activity);
      }
    } on ProfileHubFailure {
      if (mounted) {
        setState(() => _activity = ProfileActivity.empty);
      }
    } on Object {
      if (mounted) {
        setState(() => _activity = ProfileActivity.empty);
      }
    }
    try {
      final kyc = await ref.read(kycGatewayProvider).current();
      if (mounted) {
        setState(() => _kyc = kyc);
      }
    } on Object {
      if (mounted) {
        setState(() => _kyc = KycSnapshot.comingSoon);
      }
    }
    try {
      await ref.read(officeRepositoryProvider).load();
      if (mounted) {
        setState(() {
          _hasOffice = ref.read(officeRepositoryProvider).offices.isNotEmpty;
        });
      }
    } on Object {
      if (mounted) {
        setState(() => _hasOffice = false);
      }
    }
    try {
      final hostProfile = await ref
          .read(accountGatewayProvider)
          .loadHostProfile();
      if (_sameUser(uid)) {
        _draft = await adoptSharedAnswers(
          ref,
          _draft,
          hostCompany: hostProfile.companyName,
        );
        if (!_sameUser(uid)) {
          return;
        }
        setState(() => _hostCreated = hostProfile.created);
      }
    } on Object {
      if (_sameUser(uid)) {
        _draft = await adoptSharedAnswers(ref, _draft);
        if (!_sameUser(uid)) {
          return;
        }
        setState(() => _hostCreated = false);
      }
    }
    try {
      final listings = await ref.read(ownerGatewayProvider).myListings();
      if (mounted) {
        setState(() => _listings = listings);
      }
    } on OwnerFailure {
      if (mounted) {
        setState(() => _listings = const []);
      }
    } on Object {
      if (mounted) {
        setState(() => _listings = const []);
      }
    }
    final storedRole = await readProfileViewRole(uid);
    if (_sameUser(uid) && storedRole != null && storedRole != _roleChoice) {
      setState(() => _roleChoice = storedRole);
    }
    if (_sameUser(uid)) {
      setState(() => _settled = true);
    }
  }

  Future<void> _createHostProfile() async {
    await context.push(RoutePaths.hostProfile);
    if (!mounted) {
      return;
    }
    await _load();
  }

  Future<void> _switchRole() async {
    final current = ref.read(currentRoleProvider)?.name;
    final next = profileSwitchTarget(current);
    setState(() => _switching = true);
    final message = await ref
        .read(sessionProvider.notifier)
        .selectPrimaryRole(next);
    if (!mounted) {
      return;
    }
    setState(() => _switching = false);
    if (message != null) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(message)));
    }
  }

  Future<void> _save(ProfileCreateDraft next) async {
    setState(() => _draft = next);
    await ref.read(profileCreateStoreProvider).save(next);
  }

  Future<void> _commit(ProfileCreateDraft next) async {
    await _save(next);
    if (!mounted) {
      return;
    }
    try {
      await RegistrationRepository.saveAskedAnswers(
        role: registrationRoleForGoals(
          next.roles,
          pg: ref.read(pgOwnerModeProvider).value == true,
        ),
        fields: RegistrationRepository.profileRegistrationFields(next),
      );
    } on RegistrationSaveException catch (error) {
      if (!mounted) {
        return;
      }
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(error.message),
          behavior: SnackBarBehavior.floating,
        ),
      );
      return;
    }
    if (!mounted) {
      return;
    }
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(homiziText(context, 'Saved')),
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  /// Turns a goal on later. Fields already on the profile stay filled.
  Future<void> _editGoals() async {
    final selected = goalsFromProfile(roles: _draft.roles, tags: _draft.tags);
    final saved = await _openSection(
      title: 'Your goals',
      child: StatefulBuilder(
        builder: (context, setLocal) {
          return ProfileRoleSelect(
            goals: firstLoginGoals,
            heading: 'What do you want to do?',
            selected: selected,
            onToggle: (id) {
              setLocal(() {
                if (!selected.add(id)) {
                  selected.remove(id);
                }
              });
            },
          );
        },
      ),
    );
    if (saved != true || !mounted || selected.isEmpty) {
      return;
    }
    final tags = [
      for (final tag in _draft.tags)
        if (!tag.startsWith('goal:')) tag,
      ...goalTagsFor(selected),
    ];
    await _commit(_draft.copyWith(roles: rolesForGoals(selected), tags: tags));
    if (!mounted) {
      return;
    }
    if (goalsPublishRoommate(selected, tags)) {
      final ask = ref
          .read(finderProvider)
          .ask
          .copyWith(profilePosted: true, postAsked: true);
      ref.read(finderProvider.notifier).saveAsk(ask);
      await writeDeviceString('roommate_finder_post', 'allow');
      await LiveAccountSync.roommateBrief(ask.toJson());
    }
    if (!mounted) {
      return;
    }
    if (profilePublicName(_draft).length < 2 || _draft.city.trim().isEmpty) {
      await _editBasic(focus: _draft.city.trim().isEmpty ? 'city' : '');
    }
  }

  Future<bool> _openSection({
    required String title,
    required Widget child,
    GlobalKey? revealKey,
  }) async {
    final saved = await Navigator.of(context).push<bool>(
      MaterialPageRoute<bool>(
        builder: (context) => ProfileSectionPage(
          title: title,
          revealKey: revealKey,
          child: child,
        ),
      ),
    );
    return saved == true;
  }

  String _viewRole() {
    final uid = ref.read(sessionProvider).userId;
    final choice = _loadedUserId == uid
        ? _roleChoice
        : peekProfileViewRole(uid);
    if (choice == profileViewHost || choice == profileViewTenant) {
      return choice!;
    }
    final wire =
        ref.read(currentRoleProvider)?.name ?? profilePrimaryWire(_draft);
    return profileViewRoleDefault(
      wire: wire,
      pgOwner: pgOwnerActive(ref.read(pgOwnerModeProvider)),
    );
  }

  void _chooseViewRole(String id) {
    final next = profileViewIsHost(id) ? profileViewHost : profileViewTenant;
    setState(() => _roleChoice = next);
    unawaited(writeProfileViewRole(ref.read(sessionProvider).userId, next));
    unawaited(_persistViewRole(next));
  }

  /// The profile Tenant / Host switch is the app role, not just this page.
  /// Host mode uses the host nav and host home; tenant mode keeps tenant nav.
  Future<void> _persistViewRole(String view) async {
    final current = ref.read(currentRoleProvider);
    if (view == profileViewHost &&
        (current == HomiziRole.host || current == HomiziRole.broker)) {
      return;
    }
    if (view == profileViewTenant && current == HomiziRole.tenant) {
      return;
    }
    final wire = view == profileViewHost ? 'host' : 'tenant';
    setState(() => _switching = true);
    final message = await ref
        .read(sessionProvider.notifier)
        .selectPrimaryRole(wire);
    if (!mounted) {
      return;
    }
    setState(() => _switching = false);
    if (message != null) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(message)));
    }
  }

  ProfileCompleteness _score() {
    final session = ref.read(sessionProvider);
    final requirement = ref.read(savedRequirementProvider).asData?.value;
    final signedInEmail = session.contact.contains('@')
        ? session.contact.trim()
        : '';
    final draft = _draft.email.trim().isEmpty && signedInEmail.isNotEmpty
        ? _draft.copyWith(email: signedInEmail)
        : _draft;
    final priorities = ref.read(hostTenantPrioritiesProvider);
    return profileViewCompleteness(
      viewRole: _viewRole(),
      draft: draft,
      profile: _profile,
      aadhaarVerified: _aadhaarVerified,
      phoneVerified: session.phoneVerified || _draft.mobileVerified,
      emailVerified: session.emailVerified || _draft.emailVerified,
      hasOffice: _hasOffice || _draft.companyName.trim().isNotEmpty,
      prioritiesSaved: ref.read(searchPrioritiesProvider).saved,
      roommateSaved: requirement != null,
      hasListing: profileHasListing(_listings),
      preferredTenantReady: profilePreferredTenantReady(
        tags: draft.tags,
        priorities: priorities,
      ),
    );
  }

  Future<void> _openMissing() async {
    final score = _score();
    if (score.gaps.isEmpty) {
      return;
    }
    await Navigator.of(context).push<void>(
      MaterialPageRoute<void>(
        builder: (context) => ProfileGapsScreen(
          readScore: _score,
          onOpen: (gap) async {
            await _openGap(gap);
          },
        ),
      ),
    );
    if (mounted) {
      setState(() {});
    }
  }

  Future<void> _openGap(ProfileGap? gap) async {
    final missing = gap;
    if (missing == null) {
      return;
    }
    switch (missing.field) {
      case 'photo':
        await _changePhoto();
      case 'bio':
        await _editAbout();
      case 'phone':
        await context.push('${RoutePaths.verifyContact}?channel=phone');
      case 'email':
        await _editEmail();
      case 'office':
        await context.push(RoutePaths.office);
        await ref.read(officeRepositoryProvider).load();
        if (mounted) {
          setState(() {
            _hasOffice = ref.read(officeRepositoryProvider).offices.isNotEmpty;
          });
        }
      case 'priorities':
        await context.push(RoutePaths.priorities);
      case 'roommate':
        await _editRequirements();
      case 'listings':
      case 'property':
        if (mounted) {
          await context.push(RoutePaths.postProperty);
        }
      case 'preferred':
        if (mounted) {
          await context.push(RoutePaths.hostPriorities);
        }
      case 'name':
        await _editNickname();
      case 'smoking':
        await _editLifestyle();
      case 'languages':
        await _editLifestyle();
      default:
        await _editBasic(focus: missing.field);
    }
  }

  Future<void> _editEmail() async {
    final sessionEmail = ref.read(sessionProvider).contact.trim();
    final email = TextEditingController(
      text: _draft.email.trim().isNotEmpty
          ? _draft.email
          : (sessionEmail.contains('@') ? sessionEmail : ''),
    );
    final saved = await _openSection(
      title: 'Email',
      child: KitTextField(
        fieldKey: const Key('profile-edit-email'),
        label: 'Email',
        controller: email,
        hint: 'you@email.com',
        icon: RealLifeIcons.badge,
        autofocus: true,
        keyboardType: TextInputType.emailAddress,
      ),
    );
    if (saved == true) {
      await _commit(_draft.copyWith(email: email.text.trim()));
    }
    email.dispose();
  }

  bool get _aadhaarVerified => _kyc.aadhaarVerified || _draft.aadhaarVerified;

  @override
  Widget build(BuildContext context) {
    reloadWhenUserChanges(ref, () => unawaited(_load()));
    ref.watch(sessionProvider);
    ref.watch(searchPrioritiesProvider);
    ref.watch(savedRequirementProvider);
    ref.watch(officeRevisionProvider);
    ref.watch(currentRoleProvider);
    ref.watch(pgOwnerModeProvider);
    final hostPriorities = ref.watch(hostTenantPrioritiesProvider);
    final stats = profileDashboardStats(_activity);
    final graph = ref.watch(socialGraphProvider).asData?.value;
    final live = graph != null && graph.live ? graph : null;
    final viewerCity = ref.watch(feedCityProvider);
    final liveMatches = live?.activeMatches(viewerCity);
    final matchCount = liveMatches?.length ?? stats.matches;
    final inquiryCount =
        live?.incomingInterests(viewerCity).length ?? stats.inquiries;
    final score = _score();
    final name = _displayName();
    final media = ref.watch(profileMediaProvider);
    final office = ref.watch(officeRepositoryProvider).primary;
    final city = _profile.preferences.city.trim().isNotEmpty
        ? _profile.preferences.city.trim()
        : _draft.city.trim();
    final role = _viewRole();
    final propertyDetails = profilePropertyDetailLines(
      homes: _listings,
      tags: _draft.tags,
      companyName: _draft.companyName,
    );
    final preferredTenants = profilePreferredTenantLines(tags: _draft.tags);
    final hostPriorityLines = profileHostPriorityLines(hostPriorities);
    final life = <String>[
      if ((_draft.food ?? '').trim().isNotEmpty) _draft.food!.trim(),
      if ((_draft.smoking ?? '').trim().isNotEmpty) _draft.smoking!.trim(),
      if ((_draft.drinking ?? '').trim().isNotEmpty) _draft.drinking!.trim(),
      if ((_draft.cooking ?? '').trim().isNotEmpty) _draft.cooking!.trim(),
      for (final tag in _profile.preferences.lifestyle)
        tenantLifestyleLabel(tag),
    ];
    final budgetMin = _draft.budgetMin ?? _profile.preferences.budgetMinInr;
    final budgetMax = _draft.budgetMax ?? _profile.preferences.budgetMaxInr;
    final areas = [
      ..._draft.localities,
      ..._profile.preferences.localities,
    ].where((item) => item.trim().isNotEmpty).toSet().join(', ');
    final types = [
      ..._draft.lookingFor,
      ..._profile.preferences.propertyTypes.map(tenantPropertyTypeLabel),
    ].where((item) => item.trim().isNotEmpty).toSet().join(', ');
    return RepaintBoundary(
      key: const Key('profile-me-shot'),
      child: Scaffold(
        key: const Key('profile-me-screen'),
        backgroundColor: HomiziColors.soft,
        body: RefreshIndicator(
          onRefresh: _load,
          child: ProfileDeepPage(
            own: true,
            seeingPublic: _seeingPublic,
            onSeePublic: (value) => setState(() => _seeingPublic = value),
            name: name,
            occupation: (_draft.occupation ?? _profile.occupation).trim(),
            city: city,
            office: office?.label.trim() ?? '',
            photoRef: _photoRef,
            photoBytes: media.photo,
            idVerified: _aadhaarVerified,
            phoneOnFile:
                ref.watch(sessionProvider).phoneVerified ||
                _draft.mobileVerified ||
                _draft.mobile.trim().isNotEmpty,
            emailOnFile:
                ref.watch(sessionProvider).emailVerified ||
                _draft.emailVerified ||
                _draft.email.trim().isNotEmpty,
            numberPrivate: _draft.mobile.trim().isNotEmpty,
            role: role,
            percent: !_settled || score.total == 0 ? null : score.percent,
            gaps: [for (final gap in score.gaps) profileGapTitle(gap)],
            onAnswer: () => unawaited(_openMissing()),
            budgetMin: budgetMin,
            budgetMax: budgetMax,
            moveIn: _draft.moveInLabel.trim(),
            commute: office == null
                ? ''
                : '${office.maxCommuteMinutes} min · ${office.transport.label}',
            homeType: types,
            areas: areas,
            homes: _listings,
            propertyDetails: propertyDetails,
            preferredTenants: preferredTenants,
            hostPriorityLines: hostPriorityLines,
            leadLines: profileLeadLines(_listings),
            life: life,
            quote: _aboutText,
            ageLabel: _draft.age == null ? '' : '${_draft.age}',
            moving: _draft.moveInLabel.trim(),
            budgetLabel: budgetMin == null && budgetMax == null
                ? ''
                : _money(budgetMin, budgetMax),
            matches: matchCount,
            saved: stats.saved,
            views: stats.views,
            inquiries: inquiryCount,
            error: _error,
            onEdit: () => unawaited(_openEdit()),
            onBell: () => context.push(RoutePaths.notifications),
            onRole: _chooseViewRole,
            onListHome: () => context.push(RoutePaths.postProperty),
            onDashboard: () => context.push(
              ref.read(currentRoleProvider) == HomiziRole.broker
                  ? RoutePaths.partnerHome
                  : RoutePaths.ownerDashboard,
            ),
            broker: ref.watch(currentRoleProvider) == HomiziRole.broker,
            hostLabel: ref.watch(currentRoleProvider) == HomiziRole.broker
                ? 'Broker'
                : pgOwnerActive(ref.watch(pgOwnerModeProvider))
                ? 'PG owner'
                : 'Host',
            onMenu: (id) {
              final path = switch (id) {
                'answers' => RoutePaths.priorities,
                'visits' => RoutePaths.tenantVisits,
                'saved' => RoutePaths.savedSearches,
                'tools' => RoutePaths.tools,
                'privacy' => RoutePaths.settings,
                'premium' => RoutePaths.premium,
                'settings' => RoutePaths.settings,
                'language' => RoutePaths.settings,
                'partner' => RoutePaths.partnerHome,
                'help' => RoutePaths.help,
                _ => RoutePaths.profileMe,
              };
              context.push(path);
            },
          ),
        ),
      ),
    );
  }

  String _money(int? min, int? max) {
    if (min != null && max != null) {
      return '${formatInr(min)}–${formatInr(max)}';
    }
    if (max != null) {
      return 'Up to ${formatInr(max)}';
    }
    if (min != null) {
      return 'From ${formatInr(min)}';
    }
    return '';
  }

  Widget _modeBar() {
    Widget mode(
      String label,
      IconData icon,
      bool selected,
      VoidCallback onTap,
    ) {
      return Expanded(
        child: GestureDetector(
          key: Key(selected ? 'profile-mode-on-$label' : 'profile-mode-$label'),
          onTap: onTap,
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 180),
            height: 40,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: selected ? HomiziColors.white : Colors.transparent,
              borderRadius: BorderRadius.circular(10),
              boxShadow: selected
                  ? const [
                      BoxShadow(
                        color: Color(0x14172033),
                        blurRadius: 8,
                        offset: Offset(0, 2),
                      ),
                    ]
                  : null,
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(icon, size: 16, color: HomiziColors.ink),
                const SizedBox(width: 6),
                Text(
                  homiziText(context, label),
                  style: TextStyle(
                    fontWeight: FontWeight.w700,
                    fontSize: 13.5,
                    color: selected ? HomiziColors.ink : HomiziColors.muted,
                  ),
                ),
              ],
            ),
          ),
        ),
      );
    }

    return Row(
      children: [
        Expanded(
          child: DecoratedBox(
            decoration: BoxDecoration(
              color: HomiziColors.line,
              borderRadius: BorderRadius.circular(14),
            ),
            child: Padding(
              padding: const EdgeInsets.all(4),
              child: Row(
                children: [
                  mode('Preview', Icons.visibility_outlined, !_manage, () {
                    setState(() => _manage = false);
                  }),
                  mode('Manage', Icons.work_outline, _manage, () {
                    setState(() => _manage = true);
                  }),
                ],
              ),
            ),
          ),
        ),
        const SizedBox(width: 10),
        IconButton(
          key: const Key('profile-me-settings'),
          tooltip: homiziText(context, 'Settings'),
          onPressed: () => context.push(RoutePaths.settings),
          icon: const Icon(Icons.settings_outlined),
        ),
        IconButton(
          key: const Key('profile-me-bell'),
          tooltip: homiziText(context, 'Notifications'),
          onPressed: () => context.push(RoutePaths.notifications),
          icon: const Icon(Icons.notifications_none),
        ),
      ],
    );
  }

  Widget _previewBody({
    required String name,
    required String? wire,
    required bool host,
    required Uint8List? photo,
    required ProfileDashboardStats stats,
    required ProfileCompleteness score,
    required bool pgOwner,
  }) {
    final about = _aboutText.trim();
    final occupation = (_draft.occupation ?? _profile.occupation).trim();
    final city = _draft.city.trim();
    final facts = <String>[
      if (occupation.isNotEmpty) occupation,
      if (city.isNotEmpty) city,
    ];
    final live = <(IconData, String)>[
      if ((_draft.food ?? '').trim().isNotEmpty)
        (Icons.eco_outlined, _draft.food!.trim()),
      if ((_draft.smoking ?? '').trim().isNotEmpty)
        (Icons.smoke_free, _draft.smoking!.trim()),
      if ((_draft.cleaning ?? '').trim().isNotEmpty)
        (Icons.auto_awesome_outlined, _draft.cleaning!.trim()),
    ];
    final looking = <(IconData, String)>[
      if (_draft.moveInLabel.trim().isNotEmpty)
        (Icons.calendar_today_outlined, _draft.moveInLabel.trim()),
      if (city.isNotEmpty) (Icons.place_outlined, city),
    ];
    final slides = <Widget>[
      _heroIntro(name, photo, facts),
      if (live.isNotEmpty)
        _heroFacts('How I live', live, HomiziColors.successWash),
      if (looking.isNotEmpty)
        _heroFacts('Looking for', looking, HomiziColors.roommate),
    ];
    final index = _slide.clamp(0, slides.length - 1);
    final office = ref.watch(officeRepositoryProvider).offices;
    final officeLabel = office.isEmpty ? '' : office.first.label.trim();
    final languages = _draft.languages.where((item) => item.trim().isNotEmpty);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        FadeUp(
          child: ClipRRect(
            borderRadius: BorderRadius.circular(26),
            child: SizedBox(
              height: 290,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  slides[index],
                  if (slides.length > 1) ...[
                    Positioned(
                      left: 4,
                      top: 0,
                      bottom: 0,
                      child: Center(
                        child: IconButton(
                          tooltip: homiziText(context, 'Previous slide'),
                          onPressed: () => setState(() {
                            _slide =
                                (index - 1 + slides.length) % slides.length;
                          }),
                          icon: const Icon(
                            Icons.chevron_left,
                            color: HomiziColors.white,
                          ),
                        ),
                      ),
                    ),
                    Positioned(
                      right: 4,
                      top: 0,
                      bottom: 0,
                      child: Center(
                        child: IconButton(
                          tooltip: homiziText(context, 'Next slide'),
                          onPressed: () => setState(() {
                            _slide = (index + 1) % slides.length;
                          }),
                          icon: const Icon(
                            Icons.chevron_right,
                            color: HomiziColors.white,
                          ),
                        ),
                      ),
                    ),
                  ],
                  Positioned(
                    left: 16,
                    top: 12,
                    child: Text(
                      homiziText(
                        context,
                        'My profile · ${index + 1}/${slides.length}',
                      ),
                      style: const TextStyle(
                        color: HomiziColors.white,
                        fontWeight: FontWeight.w700,
                        fontSize: 12,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
        const SizedBox(height: 12),
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    AnimatedProfilePhoto(
                      key: const Key('profile-photo'),
                      name: name,
                      bytes: photo,
                      photoRef: _photoRef,
                      heroTag: ownProfilePhotoHero,
                      onTap: _openOwnPhoto,
                    ),
                    const SizedBox(width: 8),
                    Flexible(
                      child: Text(
                        name,
                        key: const Key('profile-name'),
                        style: const TextStyle(
                          fontFamily: 'PlusJakartaSans',
                          fontSize: 20,
                          fontWeight: FontWeight.w800,
                          color: HomiziColors.ink,
                        ),
                      ),
                    ),
                    if (_aadhaarVerified) ...[
                      const SizedBox(width: 6),
                      const Icon(
                        Icons.verified,
                        key: Key('profile-me-verified'),
                        color: HomiziColors.success,
                        size: 18,
                      ),
                    ],
                  ],
                ),
                const SizedBox(height: 6),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    Container(
                      key: const Key('profile-me-role'),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 4,
                      ),
                      decoration: const BoxDecoration(
                        color: HomiziColors.cautionWash,
                        borderRadius: BorderRadius.all(Radius.circular(20)),
                      ),
                      child: Text(
                        homiziText(
                          context,
                          pgOwner ? 'PG owner' : profileRoleChip(wire),
                        ),
                        style: const TextStyle(
                          color: HomiziColors.caution,
                          fontWeight: FontWeight.w700,
                          fontSize: 12,
                        ),
                      ),
                    ),
                    TextButton(
                      key: const Key('profile-role-switch'),
                      onPressed: _switching
                          ? null
                          : () => unawaited(
                              !host && !_hostCreated
                                  ? _createHostProfile()
                                  : _switchRole(),
                            ),
                      child: Text(
                        homiziText(context, 'Role'),
                        style: const TextStyle(
                          color: HomiziColors.ink,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
            const SizedBox(height: 8),
            _stats(stats),
          ],
        ),
        const SizedBox(height: 8),
        _completeness(score),
        if (about.isNotEmpty) ...[
          const SizedBox(height: 12),
          FadeUp(
            child: DecoratedBox(
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(22),
                border: Border.all(color: const Color(0xFFE4E2DE)),
              ),
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'About',
                      style: TextStyle(
                        color: HomiziColors.muted,
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      about,
                      key: const Key('profile-bio'),
                      style: const TextStyle(
                        fontFamily: 'PlusJakartaSans',
                        fontSize: 18,
                        fontWeight: FontWeight.w700,
                        height: 1.3,
                        color: HomiziColors.ink,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
        if (officeLabel.isNotEmpty || languages.isNotEmpty) ...[
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              if (officeLabel.isNotEmpty)
                _factChip(Icons.work_outline, officeLabel),
              if (languages.isNotEmpty)
                _factChip(Icons.language, languages.join(' · ')),
            ],
          ),
        ],
        const SizedBox(height: 12),
        TextButton(
          key: const Key('profile-edit-basic'),
          onPressed: () => unawaited(_openEdit()),
          child: Text(homiziText(context, 'Edit profile')),
        ),
        TextButton(
          key: const Key('profile-edit-goals'),
          onPressed: () => unawaited(_editGoals()),
          child: Text(homiziText(context, 'Your goals')),
        ),
      ],
    );
  }

  Widget _heroIntro(String name, Uint8List? photo, List<String> facts) {
    return Stack(
      fit: StackFit.expand,
      children: [
        ColoredBox(
          color: HomiziColors.ink,
          child: photo == null
              ? const SizedBox.expand()
              : Image.memory(photo, fit: BoxFit.cover),
        ),
        const DecoratedBox(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [Color(0x00171A21), Color(0xCC171A21)],
              stops: [0.45, 1],
            ),
          ),
        ),
        Positioned(
          left: 18,
          bottom: 16,
          right: 18,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                homiziText(context, "Hi, I'm $name"),
                style: const TextStyle(
                  fontFamily: 'PlusJakartaSans',
                  color: HomiziColors.white,
                  fontSize: 28,
                  fontWeight: FontWeight.w800,
                ),
              ),
              if (facts.isNotEmpty)
                Text(
                  facts.join(' · '),
                  style: const TextStyle(
                    color: HomiziColors.white,
                    fontSize: 14,
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _heroFacts(
    String title,
    List<(IconData, String)> rows,
    Color background,
  ) {
    return ColoredBox(
      color: background,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(18, 34, 18, 16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              homiziText(context, title),
              style: const TextStyle(
                fontFamily: 'PlusJakartaSans',
                fontSize: 26,
                fontWeight: FontWeight.w800,
                color: HomiziColors.ink,
              ),
            ),
            const SizedBox(height: 14),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [for (final row in rows) _factChip(row.$1, row.$2)],
            ),
          ],
        ),
      ),
    );
  }

  Widget _factChip(IconData icon, String label) {
    return DecoratedBox(
      decoration: BoxDecoration(
        color: HomiziColors.white,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 18, color: HomiziColors.ink),
            const SizedBox(width: 8),
            Text(
              label,
              style: const TextStyle(
                fontWeight: FontWeight.w600,
                fontSize: 13,
                color: HomiziColors.ink,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _manageIntro(ProfileCompleteness score) {
    return FadeUp(
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: HomiziColors.ink,
          borderRadius: BorderRadius.circular(22),
        ),
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Row(
            children: [
              SizedBox(
                width: 64,
                height: 64,
                child: Stack(
                  alignment: Alignment.center,
                  children: [
                    HandoffRing(progress: score.percent / 100, size: 64),
                    Text(
                      '${score.percent}%',
                      style: const TextStyle(
                        fontFamily: 'PlusJakartaSans',
                        color: HomiziColors.brandYellow,
                        fontSize: 14,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  homiziText(context, score.line),
                  style: const TextStyle(
                    color: HomiziColors.white,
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

  String _displayName() {
    final fromDraft = profilePublicName(_draft).trim();
    if (fromDraft.length >= 2) {
      return fromDraft;
    }
    final stored = _profile.displayName.trim();
    if (stored.isNotEmpty) {
      return stored;
    }
    return 'Your profile';
  }

  String? get _photoRef {
    final own = _profile.avatarUrl?.trim() ?? '';
    if (own.isNotEmpty && !isListingPhotoPath(own)) {
      return own;
    }
    final sample = _draft.sampleAvatar?.trim() ?? '';
    if (sample.isNotEmpty && !isListingPhotoPath(sample)) {
      return sample;
    }
    return null;
  }

  String get _aboutText {
    final draft = _draft.about.trim();
    if (draft.isNotEmpty) {
      return draft;
    }
    return _profile.bio.trim();
  }

  void _applyPhoto(String? next) {
    setState(() {
      _profile = _profile.copyWith(avatarUrl: next, clearAvatar: next == null);
    });
  }

  Future<void> _changePhoto() {
    return chooseProfilePhoto(
      context: context,
      gateway: ref.read(accountGatewayProvider),
      photoRef: _photoRef,
      onSaved: _applyPhoto,
    );
  }

  void _openOwnPhoto() {
    openProfilePhotoViewer(
      context: context,
      heroTag: ownProfilePhotoHero,
      name: _displayName(),
      bytes: ref.read(profileMediaProvider).photo,
      photoRef: _photoRef,
      onChangePhoto: () => unawaited(_changePhoto()),
    );
  }

  Future<void> _openEdit() async {
    final next = await Navigator.of(context).push<ProfileCreateDraft>(
      MaterialPageRoute<ProfileCreateDraft>(
        builder: (context) => EditProfileScreen(
          draft: _draft,
          name: _displayName(),
          photoBytes: ref.read(profileMediaProvider).photo,
          photoRef: _photoRef,
          verified: _aadhaarVerified,
          onPhotoSaved: _applyPhoto,
        ),
      ),
    );
    if (next == null) {
      return;
    }
    await _commit(next);
  }

  Widget _stats(ProfileDashboardStats stats) {
    final viewsReal = _activity.viewedAvailable;
    final tiles = <Widget>[
      _StatTile(
        label: 'Matches',
        value: stats.matches,
        statKey: 'profile-stat-matches',
        icon: Icons.favorite,
        tint: HomiziColors.homiziLavender,
        accent: HomiziColors.homiziPurple,
        onTap: () => context.push(RoutePaths.matches),
      ),
      _StatTile(
        label: 'Saved',
        value: stats.saved,
        statKey: 'profile-stat-saved',
        icon: Icons.bookmark,
        tint: HomiziColors.accentWash,
        accent: HomiziColors.logoOrange,
        onTap: () => context.push(RoutePaths.saved),
      ),
      if (viewsReal)
        _StatTile(
          label: 'Views',
          value: stats.views,
          statKey: 'profile-stat-views',
          icon: Icons.visibility_outlined,
          tint: HomiziColors.successWash,
          accent: HomiziColors.success,
          onTap: () => context.push(RoutePaths.recentlyViewed),
        ),
      _StatTile(
        label: 'Inquiries',
        value: stats.inquiries,
        statKey: 'profile-stat-inquiries',
        icon: Icons.forum_outlined,
        tint: const Color(0xFFFFF1E8),
        accent: HomiziColors.brandDeepOrange,
        onTap: () => context.push(RoutePaths.profileInquiries),
      ),
    ];
    return Wrap(spacing: 6, runSpacing: 6, children: tiles);
  }

  Widget _completeness(ProfileCompleteness score) {
    final done = score.complete;
    final color = done ? HomiziColors.success : HomiziColors.logoOrange;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        HandoffSection(
          padding: const EdgeInsets.all(12),
          child: Row(
            children: [
              SizedBox(
                width: 56,
                height: 56,
                child: Stack(
                  alignment: Alignment.center,
                  children: [
                    HandoffRing(
                      progress: score.percent / 100,
                      size: 56,
                      color: color,
                    ),
                    Text(
                      '${score.percent}%',
                      key: const Key('profile-completeness'),
                      style: TextStyle(
                        color: color,
                        fontWeight: FontWeight.w800,
                        fontSize: 12,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      homiziText(
                        context,
                        done ? 'Profile complete' : 'Profile almost done',
                      ),
                      style: handoffBody.copyWith(fontWeight: FontWeight.w800),
                    ),
                    Text(
                      homiziText(context, score.line),
                      key: done ? const Key('profile-complete-state') : null,
                      style: handoffLabel,
                    ),
                  ],
                ),
              ),
              if (done)
                const Icon(
                  Icons.check_circle,
                  color: HomiziColors.success,
                  size: 18,
                  key: Key('profile-complete-mark'),
                )
              else
                TextButton(
                  key: const Key('profile-complete-now'),
                  onPressed: () => unawaited(_openMissing()),
                  style: TextButton.styleFrom(
                    visualDensity: VisualDensity.compact,
                    foregroundColor: HomiziColors.accent,
                  ),
                  child: Text(
                    homiziText(context, 'Complete Now'),
                    style: const TextStyle(
                      color: HomiziColors.accent,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _tabs(bool host) {
    final tabs = <(String, IconData)>[
      ('My Profile', Icons.person_outline),
      (
        host ? 'My Listings' : 'Saved',
        host ? Icons.apartment_outlined : Icons.favorite_border,
      ),
      ('Activity', Icons.history),
      ('Verification', Icons.verified_outlined),
    ];
    return DecoratedBox(
      decoration: BoxDecoration(
        color: HomiziColors.line,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Padding(
        padding: const EdgeInsets.all(4),
        child: Row(
          children: [
            for (var i = 0; i < tabs.length; i++)
              Expanded(
                child: Tooltip(
                  message: homiziText(context, tabs[i].$1),
                  child: GestureDetector(
                    key: Key('profile-tab-${tabs[i].$1}'),
                    behavior: HitTestBehavior.opaque,
                    onTap: () => setState(() => _tab = i),
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 180),
                      height: 44,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: _tab == i
                            ? HomiziColors.white
                            : Colors.transparent,
                        borderRadius: BorderRadius.circular(10),
                        boxShadow: _tab == i
                            ? const [
                                BoxShadow(
                                  color: Color(0x14172033),
                                  blurRadius: 8,
                                  offset: Offset(0, 2),
                                ),
                              ]
                            : null,
                      ),
                      child: Icon(
                        tabs[i].$2,
                        size: 20,
                        color: _tab == i
                            ? HomiziColors.ink
                            : HomiziColors.muted,
                      ),
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _myProfile(bool host, {bool pgOwner = false}) {
    final birth = profileBirthLabel(_draft) ?? 'Add your date of birth';
    final occupation = (_draft.occupation ?? _profile.occupation).trim();
    final about = _draft.about.trim().isNotEmpty
        ? _draft.about.trim()
        : _profile.bio.trim();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const Text('ABOUT YOU', style: handoffLabel),
        const SizedBox(height: 8),
        _accountCard(),
        _section(
          title: 'Basic Information',
          editKey: 'profile-edit-basic-card',
          onEdit: () => unawaited(_editBasic()),
          child: Column(
            children: [
              _row('Full Name', _legalOrPrivate()),
              _row('Date of Birth', birth),
              _row(
                'Occupation',
                occupation.isEmpty ? 'Add your occupation' : occupation,
              ),
              _row(
                'Company',
                _draft.companyName.trim().isEmpty
                    ? 'Add your company'
                    : _draft.companyName.trim(),
              ),
              _row(
                'Current City',
                _draft.city.trim().isEmpty ? 'Add your city' : _draft.city,
              ),
              const SavedOfficeField(compact: true),
            ],
          ),
        ),
        _section(
          title: 'About Me',
          editKey: 'profile-edit-about',
          onEdit: () => unawaited(_editAbout()),
          child: about.isEmpty
              ? Text(
                  homiziText(context, 'Tell people a little about you.'),
                  key: const Key('profile-about-empty'),
                )
              : Text(about),
        ),
        if (_draft.tags.any(
          (tag) => !profileTagIsInternal(tag) || profileGoalLabel(tag) != null,
        ))
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final tag in _draft.tags)
                  if (profileGoalLabel(tag) != null)
                    Chip(
                      avatar: Icon(_goalIcon(tag), size: 18),
                      label: Text(homiziText(context, profileGoalLabel(tag)!)),
                    )
                  else if (!profileTagIsInternal(tag))
                    Chip(label: Text(tag)),
              ],
            ),
          ),
        _lifestyleCard(),
        const Text('TRUST AND ROLES', style: handoffLabel),
        const SizedBox(height: 8),
        _prioritiesEntry(),
        _premiumEntry(),
        if (pgOwner)
          const SizedBox.shrink()
        else if (host)
          _hostNote()
        else
          _requirements(),
        _documents(),
      ],
    );
  }

  Widget _listingsPane(bool host) {
    if (!host) {
      final discovery = ref.watch(discoveryProvider);
      final homes = <Listing>[
        for (final id in discovery.likedIds) ?discovery.byId(id),
      ];
      if (homes.isEmpty) {
        return _panel(
          child: Text(
            homiziText(context, 'Homes you like show up here.'),
            key: const Key('profile-saved-homes-empty'),
          ),
        );
      }
      return Column(
        children: [
          for (final home in homes)
            EngagementRow(
              title: home.title,
              subtitle: '${home.locality}, ${home.city}',
              price: formatInr(home.rentInr),
              photoRef: home.hostAvatarUrl,
              thumbnailRef: home.photoAssets.isEmpty
                  ? null
                  : home.photoAssets.first,
              person: true,
              highlights: homeHighlightIcons(
                bhk: home.bhkLabel,
                furnishing: home.furnishingLabel,
                parking: home.parking,
                pets: home.petsAllowed,
                vegOnly: !home.nonVegAllowed,
              ),
              onTap: () => context.push('/listing/${home.id}'),
            ),
        ],
      );
    }
    if (_listings.isEmpty) {
      return _panel(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              homiziText(context, 'You have no listings yet.'),
              key: const Key('profile-listings-empty'),
            ),
            const SizedBox(height: 8),
            Text(
              homiziText(context, 'Add a home when you are ready to list it.'),
            ),
            TextButton(
              key: const Key('profile-add-listing'),
              onPressed: () => context.push(RoutePaths.listingEditor),
              child: Text(
                homiziText(context, 'Add a listing'),
                style: const TextStyle(
                  color: HomiziColors.logoOrange,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ],
        ),
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Align(
          alignment: Alignment.centerRight,
          child: TextButton(
            key: const Key('profile-add-listing'),
            onPressed: () => context.push(RoutePaths.listingEditor),
            child: Text(
              homiziText(context, 'Add a listing'),
              style: const TextStyle(
                color: HomiziColors.logoOrange,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ),
        _ListingGrid(listings: _listings, coverFor: _listingCover),
      ],
    );
  }

  String? _listingCover(OwnerListing listing) {
    final photos = ref
        .read(demoListingMemoryProvider)
        .byId(listing.id)
        ?.draft
        .photos;
    if (photos == null || photos.isEmpty) {
      return null;
    }
    return assetForPhoto(photos.first);
  }

  Widget _activityPane(bool host) {
    if (host) {
      final views = _listings.fold<int>(0, (sum, row) => sum + row.views);
      final word = views == 1
          ? 'seeker viewed your listing'
          : 'seekers viewed your listing';
      return _panel(
        child: _StatTile(
          label: word,
          value: views,
          statKey: 'profile-activity-seeker-views',
          icon: Icons.visibility_outlined,
          tint: HomiziColors.successWash,
          accent: HomiziColors.success,
          onTap: () {},
        ),
      );
    }
    final published = ref.watch(publishedActivityProvider);
    final graph = ref.watch(socialGraphProvider).asData?.value;
    final live = graph != null && graph.live ? graph : null;
    final viewerCity = ref.watch(feedCityProvider);
    final liveMatches = live?.activeMatches(viewerCity) ?? const [];
    final liveInquiries = live == null
        ? _activity.requestCount
        : live.incomingInterests(viewerCity).length;
    if ((live == null ? _activity.matchCount : liveMatches.length) == 0 &&
        _activity.savedCount == 0 &&
        _activity.viewedCount == 0 &&
        liveInquiries == 0 &&
        published.isEmpty) {
      return _panel(
        child: Text(
          homiziText(context, 'No activity yet.'),
          key: const Key('profile-activity-empty'),
        ),
      );
    }
    return _panel(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const PublishedActivitySection(),
          if ((live == null ? _activity.matchCount : liveMatches.length) > 0 ||
              (live == null && _activity.matches.isNotEmpty)) ...[
            _StatTile(
              label: 'Matches',
              value: live == null ? _activity.matchCount : liveMatches.length,
              statKey: 'profile-activity-matches',
              icon: Icons.favorite,
              tint: HomiziColors.homiziLavender,
              accent: HomiziColors.homiziPurple,
              onTap: () => context.push(RoutePaths.matches),
            ),
            for (final name
                in live == null
                    ? [for (final match in _activity.matches) match.name]
                    : [for (final match in liveMatches) match.name])
              Padding(
                padding: const EdgeInsets.only(top: 6),
                child: Text(
                  name,
                  style: const TextStyle(
                    color: HomiziColors.ink,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            const SizedBox(height: 10),
          ],
          if (_activity.savedCount > 0 || _activity.saved.isNotEmpty) ...[
            _StatTile(
              label: 'Saved',
              value: _activity.savedCount,
              statKey: 'profile-activity-saved',
              icon: Icons.bookmark,
              tint: HomiziColors.accentWash,
              accent: HomiziColors.logoOrange,
              onTap: () => context.push(RoutePaths.saved),
            ),
            for (final place in _activity.saved) _SavedMiniCard(place: place),
            const SizedBox(height: 10),
          ],
          if (_activity.viewedAvailable && _activity.viewedCount > 0)
            _StatTile(
              label: 'Views',
              value: _activity.viewedCount,
              statKey: 'profile-activity-views',
              icon: Icons.visibility_outlined,
              tint: HomiziColors.successWash,
              accent: HomiziColors.success,
              onTap: () => context.push(RoutePaths.recentlyViewed),
            ),
          if (liveInquiries > 0) ...[
            const SizedBox(height: 10),
            _StatTile(
              label: 'Inquiries',
              value: liveInquiries,
              statKey: 'profile-activity-inquiries',
              icon: Icons.forum_outlined,
              tint: const Color(0xFFFFF1E8),
              accent: HomiziColors.brandDeepOrange,
              onTap: () => context.push(RoutePaths.profileInquiries),
            ),
          ],
        ],
      ),
    );
  }

  Widget _verification() {
    final session = ref.watch(sessionProvider);
    return VerificationPanel(
      emailVerified: session.emailVerified || _draft.emailVerified,
      phoneVerified: session.phoneVerified || _draft.mobileVerified,
      aadhaarVerified: _aadhaarVerified,
      onEmail: session.emailVerified
          ? null
          : () => context.push('${RoutePaths.verifyContact}?channel=email'),
      onPhone: session.phoneVerified
          ? null
          : () => context.push('${RoutePaths.verifyContact}?channel=phone'),
      onAadhaar: () => context.push(RoutePaths.verifyIdentity),
    );
  }

  String _sleepLabel(String id) => switch (id) {
    'night' => 'Night owl',
    'flexible' => 'Flexible',
    _ => 'Early bird',
  };

  String _sleepId(String? label) => switch (label) {
    'Night owl' => 'night',
    'Flexible' => 'flexible',
    _ => 'early',
  };

  String _guestLabel(String id) => switch (id) {
    'often' => 'Often',
    'sometimes' => 'Sometimes',
    _ => 'Rarely',
  };

  String _guestId(String? label) => switch (label) {
    'Often' => 'often',
    'Sometimes' => 'sometimes',
    _ => 'rare',
  };

  String _workLabel(String id) => switch (id) {
    'home' => 'Work from home',
    'office' => 'Office',
    _ => 'Hybrid',
  };

  String _workId(String? label) => switch (label) {
    'Work from home' => 'home',
    'Office' => 'office',
    _ => 'hybrid',
  };

  String _savedAsk(RoommateAskId id) {
    final snapshot = ref.watch(finderProvider);
    if (!snapshot.requirementsSaved) {
      return 'Add';
    }
    return roommateAskValue(snapshot.ask, id);
  }

  Widget _lifestyleCard() {
    return _section(
      title: 'Lifestyle & Preferences',
      editKey: 'profile-edit-lifestyle',
      onEdit: () => unawaited(_editLifestyle()),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              if ((_draft.smoking ?? '').trim().isNotEmpty)
                _HabitTile('Smoking', _draft.smoking!.trim(), Icons.smoke_free),
              if ((_draft.drinking ?? '').trim().isNotEmpty)
                _HabitTile(
                  'Drinking',
                  _draft.drinking!.trim(),
                  Icons.local_bar_outlined,
                ),
              if ((_draft.food ?? '').trim().isNotEmpty)
                _HabitTile(
                  'Food',
                  _draft.food!.trim(),
                  Icons.restaurant_outlined,
                ),
              if ((_draft.cooking ?? '').trim().isNotEmpty)
                _HabitTile(
                  'Cooking',
                  _draft.cooking!.trim(),
                  Icons.soup_kitchen_outlined,
                ),
              if ((_draft.cleaning ?? '').trim().isNotEmpty)
                _HabitTile(
                  'Cleaning',
                  _draft.cleaning!.trim(),
                  Icons.cleaning_services_outlined,
                ),
              if ((_draft.pets ?? '').trim().isNotEmpty)
                _HabitTile('Pets', _draft.pets!.trim(), Icons.pets_outlined),
              if (_draft.languages.any((item) => item.trim().isNotEmpty))
                _HabitTile(
                  'Languages',
                  _draft.languages
                      .where((item) => item.trim().isNotEmpty)
                      .join(', '),
                  Icons.translate,
                ),
              if (_savedAsk(RoommateAskId.sleep) != 'Add')
                _HabitTile(
                  'Sleep',
                  _savedAsk(RoommateAskId.sleep),
                  Icons.bedtime_outlined,
                ),
              if (_savedAsk(RoommateAskId.guests) != 'Add')
                _HabitTile(
                  'Guests',
                  _savedAsk(RoommateAskId.guests),
                  Icons.groups_outlined,
                ),
              if (_savedAsk(RoommateAskId.schedule) != 'Add')
                _HabitTile(
                  'Work style',
                  _savedAsk(RoommateAskId.schedule),
                  Icons.laptop_mac_outlined,
                ),
            ],
          ),
          if (ref.watch(finderProvider).ask.postAsked)
            Material(
              color: HomiziColors.white,
              child: SwitchListTile(
                key: const Key('profile-roommate-post'),
                contentPadding: EdgeInsets.zero,
                title: Text(
                  homiziText(context, 'List me as a roommate seeker'),
                ),
                value: ref.watch(finderProvider).ask.profilePosted,
                onChanged: (value) {
                  unawaited(
                    writeDeviceString(
                      roommatePostChoiceKey,
                      value ? 'allow' : 'decline',
                    ),
                  );
                  final ask = ref
                      .read(finderProvider)
                      .ask
                      .copyWith(profilePosted: value, postAsked: true);
                  ref.read(finderProvider.notifier).saveAsk(ask);
                  unawaited(LiveAccountSync.roommateBrief(ask.toJson()));
                },
              ),
            ),
        ],
      ),
    );
  }

  Widget _requirements() {
    final budget = _budgetLabel();
    final places = _draft.localities.isNotEmpty
        ? _draft.localities.join(', ')
        : _profile.preferences.localities.join(', ');
    final looking = _draft.lookingFor.isEmpty
        ? 'Add what you are looking for'
        : _draft.lookingFor.map(tenantPropertyTypeLabel).join(' / ');
    return _section(
      title: 'My Requirements as Tenant',
      editKey: 'profile-edit-requirements',
      onEdit: () => unawaited(_editRequirements()),
      child: Column(
        children: [
          _row('Looking for', looking),
          _row('Budget', budget),
          _row(
            'Preferred Location',
            places.isEmpty ? 'Add localities' : places,
          ),
          _row(
            'Move-in Date',
            _draft.moveInLabel.trim().isEmpty
                ? 'Add a move-in date'
                : _draft.moveInLabel,
          ),
        ],
      ),
    );
  }

  Widget _prioritiesEntry() {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Material(
        color: HomiziColors.white,
        child: ListTile(
          key: const Key('profile-my-priorities'),
          title: Text(
            homiziText(
              context,
              ref.watch(searchPrioritiesProvider).saved
                  ? 'Edit priorities'
                  : 'My Priorities',
            ),
            style: Theme.of(
              context,
            ).textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w800),
          ),
          subtitle: Text(
            homiziText(context, 'Set the order that decides your matches.'),
          ),
          trailing: const Icon(Icons.chevron_right),
          onTap: () => context.push(RoutePaths.priorities),
        ),
      ),
    );
  }

  Widget _premiumEntry() {
    final active = ref.watch(premiumStatusProvider).value?.isActive ?? false;
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Material(
        color: HomiziColors.white,
        child: ListTile(
          key: const Key('profile-premium-entry'),
          leading: const DecoratedBox(
            decoration: BoxDecoration(
              color: HomiziColors.accentWash,
              shape: BoxShape.circle,
            ),
            child: SizedBox(
              width: 40,
              height: 40,
              child: Icon(Icons.workspace_premium, color: HomiziColors.ink),
            ),
          ),
          title: Text(
            homiziText(context, 'HOMIZI Premium'),
            style: Theme.of(
              context,
            ).textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w800),
          ),
          subtitle: Text(
            homiziText(
              context,
              active
                  ? 'Active. Tap to see your plan.'
                  : 'Unlimited contacts, boosted listing, priority matches.',
            ),
          ),
          trailing: const Icon(Icons.chevron_right),
          onTap: () => context.push(RoutePaths.premium),
        ),
      ),
    );
  }

  String _budgetLabel() {
    final min = _draft.budgetMin ?? _profile.preferences.budgetMinInr;
    final max = _draft.budgetMax ?? _profile.preferences.budgetMaxInr;
    if (min == null && max == null) {
      return 'Add a budget';
    }
    String rupee(int? value) => value == null ? '' : '₹ $value';
    if (min != null && max != null) {
      return '${rupee(min)} – ${rupee(max)} / month';
    }
    return '${rupee(min ?? max)} / month';
  }

  Widget _hostNote() {
    return _panel(
      child: Text(
        homiziText(
          context,
          'For Property Owner / Host / Property Partner: Profile setup is complete after verification.',
        ),
      ),
    );
  }

  Widget _documents() {
    final aadhaar = _aadhaarVerified;
    return _section(
      title: 'Documents',
      editKey: 'profile-add-document',
      onEdit: () => unawaited(_addDocument()),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (aadhaar)
            const ProfileCheckLine(
              label: 'Aadhaar Card',
              color: profileVerifiedGreen,
              iconKey: Key('profile-doc-aadhaar'),
            )
          else
            Text(
              homiziText(
                context,
                'Aadhaar stays unverified until Digio confirms it.',
              ),
            ),
          for (final name in _draft.documents)
            Padding(padding: const EdgeInsets.only(top: 6), child: Text(name)),
          if (_draft.documents.isEmpty && !aadhaar)
            Text(
              homiziText(context, 'No documents yet.'),
              key: const Key('profile-documents-empty'),
            ),
        ],
      ),
    );
  }

  IconData _goalIcon(String tag) {
    return switch (tag) {
      tenantGoalTag => Icons.search,
      sharerGoalTag => Icons.door_front_door_outlined,
      roommateGoalTag => Icons.people_outline,
      hostGoalTag => Icons.home_outlined,
      _ => Icons.label_outline,
    };
  }

  String _shownEmail(String sessionContact) {
    final raw = sessionContact.contains('@')
        ? sessionContact.trim()
        : _draft.email.trim();
    final alias = RegExp(r'^qa\+d\d+@homizi\.in$').hasMatch(raw.toLowerCase());
    final demo = ref.watch(demoLoginActiveProvider);
    if (!demo && !alias) {
      return raw;
    }
    final typed = ref.watch(demoEnteredContactProvider).trim();
    if (typed.isNotEmpty) {
      return typed;
    }
    return demoLoginEmail;
  }

  Widget _accountCard() {
    final session = ref.watch(sessionProvider);
    final email = _shownEmail(session.contact);
    final phone = session.phoneE164.trim().isNotEmpty
        ? session.phoneE164.trim()
        : _draft.mobile.trim();
    final emailVerified = session.emailVerified || _draft.emailVerified;
    final phoneVerified = session.phoneVerified || _draft.mobileVerified;
    return _section(
      title: 'Account details',
      editKey: 'profile-edit-account',
      onEdit: () => unawaited(_editNickname()),
      child: Column(
        children: [
          _locked('First name', _draft.firstName),
          _locked('Last name', _draft.lastName),
          _locked('Email', email, verified: emailVerified && email.isNotEmpty),
          _locked('Phone', phone, verified: phoneVerified && phone.isNotEmpty),
          _nicknameRow(),
        ],
      ),
    );
  }

  /// Same 110px label column and value style as the locked rows above,
  /// so Nickname lines up with them. Empty shows a tappable
  /// "Add a nickname" link that opens the nickname editor.
  Widget _nicknameRow() {
    final nickname = _draft.nickname.trim();
    final empty = nickname.isEmpty;
    final color = empty ? HomiziColors.brandRedOrange : HomiziColors.ink;
    return Padding(
      key: const Key('profile-nickname-row'),
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(
        children: [
          SizedBox(
            width: 110,
            child: Text(
              homiziText(context, 'Nickname'),
              style: const TextStyle(color: HomiziColors.muted),
            ),
          ),
          Expanded(
            child: Align(
              alignment: Alignment.centerLeft,
              child: InkWell(
                key: const Key('profile-nickname-value'),
                borderRadius: BorderRadius.circular(6),
                onTap: () => unawaited(_editNickname()),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Flexible(
                      child: Text(
                        empty
                            ? homiziText(context, 'Add a nickname')
                            : nickname,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontFamily: 'PlusJakartaSans',
                          color: color,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                    if (empty) ...[
                      const SizedBox(width: 4),
                      Icon(Icons.add_circle_outline, size: 16, color: color),
                    ],
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _locked(String label, String value, {bool verified = false}) {
    final shown = value.trim().isEmpty ? 'Not added' : value.trim();
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(
        children: [
          SizedBox(
            width: 110,
            child: Text(
              homiziText(context, label),
              style: const TextStyle(color: HomiziColors.muted),
            ),
          ),
          Expanded(
            child: Text(
              homiziText(context, shown),
              style: const TextStyle(
                fontFamily: 'PlusJakartaSans',
                color: HomiziColors.ink,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
          if (verified)
            const Icon(Icons.verified, color: HomiziColors.success, size: 18),
        ],
      ),
    );
  }

  String _legalOrPrivate() {
    final legal = [
      _draft.firstName.trim(),
      _draft.lastName.trim(),
    ].where((part) => part.isNotEmpty).join(' ');
    if (legal.isEmpty) {
      return 'Full name stays private. Add it in Edit Profile.';
    }
    return legal;
  }

  Future<void> _editNickname() async {
    final nick = TextEditingController(text: _draft.nickname);
    final saved = await _openSection(
      title: 'Account details',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _locked('First name', _draft.firstName),
          _locked('Last name', _draft.lastName),
          Text(
            homiziText(
              context,
              'First name, last name, and verified contact stay read-only.',
            ),
            style: const TextStyle(color: HomiziColors.muted),
          ),
          const SizedBox(height: 12),
          KitTextField(
            fieldKey: const Key('profile-edit-nick'),
            label: 'Nickname',
            controller: nick,
            hint: 'Asha',
            icon: RealLifeIcons.badge,
            autofocus: true,
            textCapitalization: TextCapitalization.words,
          ),
        ],
      ),
    );
    if (saved == true) {
      await _commit(_draft.copyWith(nickname: nick.text.trim()));
    }
    nick.dispose();
  }

  Future<void> _editBasic({String focus = ''}) async {
    final company = TextEditingController(text: _draft.companyName);
    final city = TextEditingController(text: _draft.city);
    final day = TextEditingController(
      text: _draft.birthDay == null ? '' : '${_draft.birthDay}',
    );
    final month = TextEditingController(
      text: _draft.birthMonth == null ? '' : '${_draft.birthMonth}',
    );
    final year = TextEditingController(
      text: _draft.birthYear == null ? '' : '${_draft.birthYear}',
    );
    var occupation = _draft.occupation;
    var gender = _draft.gender;
    var pickedCity = _draft.city.trim();
    final reveal = GlobalKey();
    Widget pin(String field, Widget child) {
      if (focus != field) {
        return child;
      }
      return KeyedSubtree(key: reveal, child: child);
    }

    final saved = await _openSection(
      title: 'Basic Information',
      revealKey: focus.isEmpty ? null : reveal,
      child: StatefulBuilder(
        builder: (context, setLocal) {
          return Column(
            children: [
              pin(
                'birth',
                Row(
                  children: [
                    Expanded(
                      child: KitTextField(
                        label: 'Day',
                        controller: day,
                        hint: 'DD',
                        autofocus: focus == 'birth',
                        keyboardType: TextInputType.number,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: KitTextField(
                        label: 'Month',
                        controller: month,
                        hint: 'MM',
                        keyboardType: TextInputType.number,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: KitTextField(
                        label: 'Year',
                        controller: year,
                        hint: 'YYYY',
                        keyboardType: TextInputType.number,
                      ),
                    ),
                  ],
                ),
              ),
              pin(
                'gender',
                KitChoiceField<String>(
                  label: 'Gender',
                  selected: gender,
                  options: [
                    for (final option in profileGenderOptions)
                      KitOption(value: option, label: option),
                  ],
                  onChanged: (value) => setLocal(() => gender = value),
                ),
              ),
              pin(
                'occupation',
                OccupationPicker(
                  selected: occupation,
                  onSelected: (value) => setLocal(() => occupation = value),
                ),
              ),
              KitTextField(
                label: 'Company',
                controller: company,
                hint: 'Homizi Studio',
                icon: RealLifeIcons.briefcase,
                textCapitalization: TextCapitalization.words,
              ),
              pin(
                'city',
                PlaceAutocompleteField(
                  fieldKey: const Key('profile-edit-city'),
                  controller: city,
                  labelText: 'Current City',
                  hintText: 'Bengaluru',
                  prefixIcon: const Icon(
                    RealLifeIcons.pin,
                    color: HomiziColors.logoOrange,
                  ),
                  stackedLabel: true,
                  pickOnly: true,
                  includedPrimaryTypes: const ['(cities)'],
                  biasPoint: cityCentreFor(_draft.city),
                  biasRadiusMeters: 2000000,
                  nearbyLocalities: catalogCitySuggestions(),
                  textCapitalization: TextCapitalization.words,
                  onSelected: (place) {
                    if (place.manual) {
                      return;
                    }
                    final name = (place.city ?? place.label).trim();
                    if (name.isEmpty) {
                      return;
                    }
                    pickedCity = name;
                    city.text = name;
                    if (place.hasCoordinates) {
                      unawaited(
                        writeDeviceString(
                          'flutter.homizi.profile_place',
                          jsonEncode({
                            'label': place.label,
                            'latitude': place.latitude,
                            'longitude': place.longitude,
                          }),
                        ),
                      );
                    }
                  },
                ),
              ),
            ],
          );
        },
      ),
    );
    if (saved == true) {
      if (pickedCity.isEmpty) {
        final typed = closestCatalogPlace(city.text, catalogCitySuggestions());
        if (typed != null) {
          pickedCity = (typed.city ?? typed.label).trim();
        }
      }
      int? part(TextEditingController controller, int? current) {
        final parsed = int.tryParse(controller.text.trim());
        return parsed ?? current;
      }

      await _commit(
        _draft.copyWith(
          companyName: company.text.trim(),
          city: pickedCity,
          occupation: occupation,
          gender: gender,
          birthDay: part(day, _draft.birthDay),
          birthMonth: part(month, _draft.birthMonth),
          birthYear: part(year, _draft.birthYear),
        ),
      );
    }
    company.dispose();
    city.dispose();
    day.dispose();
    month.dispose();
    year.dispose();
  }

  Future<void> _editAbout() async {
    final about = TextEditingController(text: _aboutText);
    final tags = TextEditingController(text: _draft.tags.join(', '));
    final saved = await _openSection(
      title: 'About Me',
      child: Column(
        children: [
          KitTextField(
            fieldKey: const Key('profile-edit-about-field'),
            label: 'Bio',
            controller: about,
            hint: 'Quiet on weeknights. I cook most evenings.',
            icon: RealLifeIcons.lifestyle,
            maxLines: 4,
            textCapitalization: TextCapitalization.sentences,
          ),
          KitTextField(
            label: 'Tags',
            controller: tags,
            hint: 'Early riser, cook, reader',
            helper: 'Separate tags with commas.',
            icon: RealLifeIcons.badge,
            textCapitalization: TextCapitalization.sentences,
          ),
        ],
      ),
    );
    if (saved == true) {
      await _commit(
        _draft.copyWith(
          about: about.text.trim(),
          tags: [
            for (final tag in tags.text.split(','))
              if (tag.trim().isNotEmpty) tag.trim(),
          ],
        ),
      );
    }
  }

  Future<void> _editLifestyle() async {
    var smoking = _draft.smoking;
    var drinking = _draft.drinking;
    var food = _draft.food;
    var cooking = _draft.cooking;
    var cleaning = _draft.cleaning;
    var pets = _draft.pets;
    final selectedLanguages = {..._draft.languages};
    final ask = ref.read(finderProvider).ask;
    var sleep = ask.sleep;
    var guests = ask.guests;
    var work = ask.schedule;
    final saved = await _openSection(
      title: 'Lifestyle & Preferences',
      child: StatefulBuilder(
        builder: (context, setLocal) {
          Widget menu(
            String label,
            String? value,
            List<String> options,
            ValueChanged<String?> onChanged,
          ) {
            return KitChoiceField<String>(
              label: label,
              icon: iconForChoice(label),
              selected: value,
              options: [
                for (final option in options)
                  KitOption(
                    value: option,
                    label: option,
                    icon: iconForChoice(option),
                  ),
              ],
              onChanged: (next) => setLocal(() => onChanged(next)),
            );
          }

          return Column(
            children: [
              menu('Smoking', smoking, profileSmokingOptions, (v) {
                smoking = v;
              }),
              menu('Drinking', drinking, profileDrinkingOptions, (v) {
                drinking = v;
              }),
              menu('Food', food, profileFoodOptions, (v) => food = v),
              menu('Cooking', cooking, profileCookingOptions, (v) {
                cooking = v;
              }),
              menu('Cleaning', cleaning, profileCleaningOptions, (v) {
                cleaning = v;
              }),
              menu('Pets', pets, profilePetOptions, (v) => pets = v),
              menu('Sleep', _sleepLabel(sleep), const [
                'Early bird',
                'Flexible',
                'Night owl',
              ], (v) => sleep = _sleepId(v)),
              menu('Guests', _guestLabel(guests), const [
                'Rarely',
                'Sometimes',
                'Often',
              ], (v) => guests = _guestId(v)),
              menu('Work style', _workLabel(work), const [
                'Office',
                'Hybrid',
                'Work from home',
              ], (v) => work = _workId(v)),
              KitMultiChoice(
                label: 'Languages you know',
                icon: RealLifeIcons.language,
                selected: selectedLanguages,
                options: [
                  for (final language in profileWizardLanguages)
                    KitOption(
                      value: language,
                      label: language,
                      icon: RealLifeIcons.language,
                      key: Key('profile-edit-language-$language'),
                    ),
                ],
                onChanged: (next) => setLocal(() {
                  selectedLanguages
                    ..clear()
                    ..addAll(next);
                }),
              ),
            ],
          );
        },
      ),
    );
    if (saved == true) {
      await _commit(
        _draft.copyWith(
          smoking: smoking,
          drinking: drinking,
          food: food,
          cooking: cooking,
          cleaning: cleaning,
          pets: pets,
          languages: selectedLanguages.toList(),
        ),
      );
      final nextAsk = ref
          .read(finderProvider)
          .ask
          .copyWith(sleep: sleep, guests: guests, schedule: work);
      ref.read(finderProvider.notifier).saveAsk(nextAsk);
      await LiveAccountSync.roommateBrief(nextAsk.toJson());
    }
  }

  Future<void> _editRequirements() async {
    final min = TextEditingController(text: _draft.budgetMin?.toString() ?? '');
    final max = TextEditingController(text: _draft.budgetMax?.toString() ?? '');
    final places = TextEditingController();
    final chosen = [..._draft.localities];
    final move = TextEditingController(text: _draft.moveInLabel);
    final looking = {..._draft.lookingFor};
    final saved = await _openSection(
      title: 'My Requirements',
      child: StatefulBuilder(
        builder: (context, setLocal) {
          return Column(
            children: [
              KitTextField(
                fieldKey: const Key('profile-edit-budget-min'),
                label: 'Budget min',
                controller: min,
                hint: '15000',
                icon: RealLifeIcons.wallet,
                keyboardType: TextInputType.number,
              ),
              KitTextField(
                label: 'Budget max',
                controller: max,
                hint: '35000',
                icon: RealLifeIcons.wallet,
                keyboardType: TextInputType.number,
              ),
              if (chosen.isNotEmpty)
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (final name in chosen)
                      InputChip(
                        label: Text(name),
                        onDeleted: () => setLocal(() => chosen.remove(name)),
                      ),
                  ],
                ),
              PlaceAutocompleteField(
                fieldKey: const Key('profile-edit-localities'),
                controller: places,
                labelText: 'Add locality',
                hintText: 'Search a locality',
                prefixIcon: const Icon(
                  RealLifeIcons.pin,
                  color: HomiziColors.logoOrange,
                ),
                stackedLabel: true,
                pickOnly: true,
                commitLabel: false,
                includedPrimaryTypes: const ['sublocality', 'neighborhood'],
                textCapitalization: TextCapitalization.words,
                onSelected: (place) {
                  final name = (place.locality ?? place.label.split(',').first)
                      .trim();
                  places.clear();
                  if (name.isEmpty || chosen.contains(name)) {
                    return;
                  }
                  setLocal(() => chosen.add(name));
                  if (place.hasCoordinates) {
                    unawaited(
                      writeDeviceString(
                        'flutter.homizi.profile_place',
                        jsonEncode({
                          'label': place.label,
                          'latitude': place.latitude,
                          'longitude': place.longitude,
                        }),
                      ),
                    );
                  }
                },
              ),
              HomiziDateField(
                fieldKey: const Key('profile-edit-move-in'),
                controller: move,
                label: 'Move-in',
                firstDate: DateTime.now(),
                lastDate: DateTime.now().add(const Duration(days: 365 * 3)),
              ),
              KitMultiChoice(
                label: 'Looking for',
                icon: RealLifeIcons.house,
                selected: looking,
                options: [
                  for (final type in ['private_room', 'shared_room'])
                    KitOption(
                      value: type,
                      label: tenantPropertyTypeLabel(type),
                      icon: type == 'shared_room'
                          ? RealLifeIcons.sharedRoom
                          : RealLifeIcons.privateRoom,
                    ),
                ],
                onChanged: (next) => setLocal(() {
                  looking
                    ..clear()
                    ..addAll(next);
                }),
              ),
            ],
          );
        },
      ),
    );
    if (saved == true) {
      await _commit(
        _draft.copyWith(
          budgetMin: int.tryParse(min.text.trim()),
          budgetMax: int.tryParse(max.text.trim()),
          localities: [...chosen],
          moveInLabel: move.text.trim(),
          lookingFor: looking.toList(),
        ),
      );
    }
  }

  Future<void> _addDocument() async {
    final name = TextEditingController();
    final saved = await _openSection(
      title: 'Add Document',
      child: KitTextField(
        fieldKey: const Key('profile-document-name'),
        label: 'Document name',
        controller: name,
        hint: 'PAN Card',
        icon: RealLifeIcons.document,
        textCapitalization: TextCapitalization.words,
      ),
    );
    final label = name.text.trim();
    if (saved == true && label.isNotEmpty) {
      await _commit(_draft.copyWith(documents: [..._draft.documents, label]));
    }
  }

  Widget _section({
    required String title,
    required String editKey,
    required VoidCallback onEdit,
    required Widget child,
  }) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: HandoffCard(
        padding: const EdgeInsets.fromLTRB(14, 8, 8, 14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                IconTile(
                  icon: Icons.person_outline,
                  meaning: iconMeaning(Icons.person_outline),
                  label: title,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    homiziText(context, title),
                    style: Theme.of(context).textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
                IconButton(
                  key: Key(editKey),
                  tooltip: homiziText(context, 'Edit'),
                  onPressed: onEdit,
                  icon: const Icon(Icons.edit_outlined),
                ),
              ],
            ),
            child,
          ],
        ),
      ),
    );
  }

  Widget _panel({required Widget child}) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: HandoffCard(child: child),
    );
  }

  Widget _row(String label, String value) {
    final shown = value.trim();
    if (shown.isEmpty || shown.startsWith('Add your ')) {
      return const SizedBox.shrink();
    }
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 120,
            child: Text(
              homiziText(context, label),
              style: Theme.of(
                context,
              ).textTheme.bodyMedium?.copyWith(color: HomiziColors.muted),
            ),
          ),
          Expanded(child: Text(value)),
        ],
      ),
    );
  }
}

class _HabitTile extends StatelessWidget {
  const _HabitTile(this.label, this.value, this.icon);

  final String label;
  final String value;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        color: HomiziColors.accentWash,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 16, color: HomiziColors.logoOrange),
            const SizedBox(width: 6),
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  homiziText(context, label),
                  style: const TextStyle(
                    color: HomiziColors.muted,
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                Text(
                  value,
                  style: const TextStyle(
                    color: HomiziColors.ink,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _StatTile extends StatelessWidget {
  const _StatTile({
    required this.label,
    required this.value,
    required this.statKey,
    required this.icon,
    required this.tint,
    required this.accent,
    required this.onTap,
  });

  final String label;
  final int value;
  final String statKey;
  final IconData icon;
  final Color tint;
  final Color accent;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      key: Key('$statKey-open'),
      onTap: onTap,
      borderRadius: BorderRadius.circular(14),
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: tint,
          borderRadius: BorderRadius.circular(14),
        ),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(10, 8, 10, 8),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, size: 16, color: accent),
              const SizedBox(height: 4),
              TweenAnimationBuilder<double>(
                tween: Tween(
                  begin: MediaQuery.disableAnimationsOf(context)
                      ? value.toDouble()
                      : 0,
                  end: value.toDouble(),
                ),
                duration: MediaQuery.disableAnimationsOf(context)
                    ? Duration.zero
                    : const Duration(milliseconds: 700),
                builder: (context, shown, _) {
                  return Text(
                    '${shown.round()}',
                    key: Key(statKey),
                    style: TextStyle(
                      color: accent,
                      fontWeight: FontWeight.w800,
                      fontSize: 19,
                      fontFamily: 'PlusJakartaSans',
                    ),
                  );
                },
              ),
              Text(
                homiziText(context, label),
                style: TextStyle(
                  color: accent,
                  fontSize: 11,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _SavedMiniCard extends StatelessWidget {
  const _SavedMiniCard({required this.place});

  final ActivityPlace place;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: 8),
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: HomiziColors.white,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: HomiziColors.line),
        ),
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Row(
            children: [
              const DecoratedBox(
                decoration: BoxDecoration(
                  color: HomiziColors.accentWash,
                  shape: BoxShape.circle,
                ),
                child: Padding(
                  padding: EdgeInsets.all(8),
                  child: Icon(
                    Icons.apartment,
                    color: HomiziColors.logoOrange,
                    size: 18,
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      place.title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontFamily: 'PlusJakartaSans',
                        color: HomiziColors.ink,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    Text(
                      place.place,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: HomiziColors.inkSoft,
                        fontSize: 12,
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
  }
}

class _ListingGrid extends StatelessWidget {
  const _ListingGrid({required this.listings, required this.coverFor});

  final List<OwnerListing> listings;
  final String? Function(OwnerListing listing) coverFor;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        const gap = 2.0;
        final tile = (constraints.maxWidth - gap * 2) / 3;
        return Wrap(
          key: const Key('profile-listings-grid'),
          spacing: gap,
          runSpacing: gap,
          children: [
            for (final listing in listings)
              Semantics(
                label: listing.title,
                child: SizedBox(
                  key: Key('profile-listing-${listing.id}'),
                  width: tile,
                  height: tile,
                  child: coverFor(listing) == null
                      ? const ColoredBox(
                          color: HomiziColors.soft,
                          child: Icon(
                            Icons.apartment_outlined,
                            color: HomiziColors.ink,
                          ),
                        )
                      : ListingPhoto(asset: coverFor(listing)),
                ),
              ),
          ],
        );
      },
    );
  }
}
