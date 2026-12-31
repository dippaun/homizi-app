import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:homizi/core/backend/registration_repository.dart';
import 'package:homizi/core/config/app_config_provider.dart';
import 'package:homizi/core/l10n/translate.dart';
import 'package:homizi/core/location/location_models.dart';
import 'package:homizi/core/location/place_autocomplete_field.dart';
import 'package:homizi/core/location/place_chip_field.dart';
import 'package:homizi/core/routing/route_paths.dart';
import 'package:homizi/features/account/account_providers.dart';
import 'package:homizi/features/auth/otp/indian_phone.dart';
import 'package:homizi/features/auth/otp/indian_phone_field.dart';
import 'package:homizi/features/auth/otp/otp_messages.dart';
import 'package:homizi/features/listings/photo_file_picker.dart';
import 'package:homizi/features/personalize/personalization.dart';
import 'package:homizi/features/post_property/owner_extras.dart';
import 'package:homizi/features/post_property/partner_application.dart';
import 'package:homizi/features/post_property/post_contact.dart';
import 'package:homizi/features/post_property/post_property_chrome.dart';
import 'package:homizi/features/profile_create/profile_create_draft.dart';
import 'package:homizi/features/publish/publish_gate.dart';
import 'package:homizi/features/registration/registration_plan.dart';
import 'package:homizi/ui/design/hz.dart';
import 'package:homizi/ui/design/hz_audit_broker.dart';
import 'package:homizi/ui/design/hz_batch2.dart';
import 'package:homizi/ui/design/hz_signup.dart';
import 'package:homizi/ui/design/hz_social.dart';

class PartnerFlowScreen extends ConsumerStatefulWidget {
  const PartnerFlowScreen({super.key});

  @override
  ConsumerState<PartnerFlowScreen> createState() => _PartnerFlowScreenState();
}

class _PartnerFlowScreenState extends ConsumerState<PartnerFlowScreen> {
  var _page = 0;
  var _busy = false;
  String? _note;
  late final TextEditingController _name;
  late final TextEditingController _mobile;
  late final TextEditingController _email;
  late final TextEditingController _business;
  late final TextEditingController _address;
  late final TextEditingController _area;
  late final TextEditingController _about;
  var _areas = const <String>[];
  final _nameKey = GlobalKey();
  final _mobileKey = GlobalKey();
  final _emailKey = GlobalKey();
  final _addressKey = GlobalKey();
  final _areaKey = GlobalKey();
  final _nameFocus = FocusNode();
  final _mobileFocus = FocusNode();
  final _emailFocus = FocusNode();
  final _addressFocus = FocusNode();

  @override
  void initState() {
    super.initState();
    final draft = ref.read(partnerApplicationProvider);
    final contact = ref.read(postContactProvider);
    _name = TextEditingController(
      text: contact.fullName.isEmpty
          ? draft.contact.fullName
          : contact.fullName,
    );
    _mobile = TextEditingController(
      text: contact.mobile.isEmpty ? draft.contact.mobile : contact.mobile,
    );
    _email = TextEditingController(
      text: contact.email.isEmpty ? draft.contact.email : contact.email,
    );
    _business = TextEditingController(text: draft.businessName);
    _address = TextEditingController(text: draft.address);
    final storedAreas = draft.operatingArea.trim();
    final chips = storedAreas.contains(' · ')
        ? [
            for (final part in storedAreas.split(' · '))
              if (part.trim().isNotEmpty) part.trim(),
          ]
        : const <String>[];
    _areas = chips;
    _area = TextEditingController(text: chips.isEmpty ? storedAreas : '');
    _about = TextEditingController(text: draft.about);
    for (final field in [
      _name,
      _mobile,
      _email,
      _business,
      _address,
      _area,
      _about,
    ]) {
      _clearNoteOnEdit(field);
    }
    unawaited(_prefillContact());
  }

  /// Typing in any field clears the last error or notice line. A cursor
  /// move does not.
  void _clearNoteOnEdit(TextEditingController field) {
    var seen = field.text;
    field.addListener(() {
      if (field.text == seen) {
        return;
      }
      seen = field.text;
      _clearNote();
    });
  }

  void _clearNote() {
    if (_note != null && mounted) {
      setState(() => _note = null);
    }
  }

  void _pickType(String type) {
    _clearNote();
    ref.read(partnerApplicationProvider.notifier).setType(type);
  }

  var _profileContact = false;

  Future<void> _prefillContact() async {
    final identity = await RegistrationRepository.ownIdentity();
    final contacts = await RegistrationRepository.ownContacts();
    if (!mounted) {
      return;
    }
    final public = identity?['public_name']?.toString().trim() ?? '';
    final mobile = contacts?['mobile']?.toString().trim() ?? '';
    final email = contacts?['email']?.toString().trim() ?? '';
    if (_name.text.trim().isEmpty && public.length >= 2) {
      _name.text = public;
    }
    if (_mobile.text.trim().isEmpty && mobile.length >= 10) {
      _mobile.text = mobile;
    }
    if (_email.text.trim().isEmpty && email.contains('@')) {
      _email.text = email;
    }
    _syncContact();
    final ready =
        _name.text.trim().length >= 2 &&
        _mobile.text.replaceAll(RegExp(r'\D'), '').length >= 10 &&
        _email.text.contains('@');
    if (ready) {
      setState(() => _profileContact = true);
    }
  }

  @override
  void dispose() {
    _nameFocus.dispose();
    _mobileFocus.dispose();
    _emailFocus.dispose();
    _addressFocus.dispose();
    _name.dispose();
    _mobile.dispose();
    _email.dispose();
    _business.dispose();
    _address.dispose();
    _area.dispose();
    _about.dispose();
    super.dispose();
  }

  void _syncContact() {
    ref
        .read(postContactProvider.notifier)
        .replace(
          ref
              .read(postContactProvider)
              .copyWith(
                fullName: _name.text.trim(),
                mobile: _mobile.text.trim(),
                email: _email.text.trim(),
              ),
        );
  }

  void _back() {
    if (_page > 0) {
      setState(() {
        _page -= 1;
        _note = null;
      });
      return;
    }
    if (context.canPop()) {
      context.pop();
      return;
    }
    context.go(RoutePaths.postProperty);
  }

  void _continueType() {
    setState(() {
      _page = _profileContact ? 2 : 1;
      _note = null;
    });
  }

  String? _pageBlocker() {
    switch (_page) {
      case 1:
        if (_name.text.trim().length < 2) {
          return 'Enter your full name.';
        }
        if (indianMobileE164(_mobile.text) == null) {
          return indianMobileInvalidMessage;
        }
        return validateEmailAddress(_email.text);
      case 2:
        if (_address.text.trim().length < 3) {
          return 'Add a business address.';
        }
        final pending = _area.text.trim();
        final areas = [
          ..._areas,
          if (pending.isNotEmpty && !_areas.contains(pending)) pending,
        ];
        if (areas.isEmpty) {
          return 'Add the city or locality you operate in.';
        }
        return null;
      default:
        return null;
    }
  }

  void _reveal(String message) {
    final (key, node) = switch (message) {
      'Enter your full name.' => (_nameKey, _nameFocus),
      indianMobileInvalidMessage => (_mobileKey, _mobileFocus),
      'Add a business address.' => (_addressKey, _addressFocus),
      'Add the city or locality you operate in.' => (_areaKey, null),
      _ => (_emailKey, _emailFocus),
    };
    setState(() => _note = message);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) {
        return;
      }
      final target = key.currentContext;
      if (target != null && target.mounted) {
        Scrollable.ensureVisible(
          target,
          alignment: 0.2,
          duration: const Duration(milliseconds: 280),
          curve: Curves.easeOut,
        );
      }
      if (node != null && node.context != null) {
        node.requestFocus();
      }
    });
  }

  void _continueBasic() {
    _syncContact();
    final block = _pageBlocker();
    if (block != null) {
      _reveal(block);
      return;
    }
    setState(() {
      _page = 2;
      _note = null;
    });
  }

  void _onAreaPlace(PlaceSuggestion place) {
    if (!place.hasCoordinates) {
      return;
    }
    ref
        .read(partnerApplicationProvider.notifier)
        .setBusiness(
          addressLatitude: place.latitude,
          addressLongitude: place.longitude,
          updatePoint: true,
        );
    final label = place.label.trim();
    if (label.isNotEmpty) {
      // The chip field adds the chip and empties the box right after this
      // call, and that edit clears the form's note. Show this note after it.
      scheduleMicrotask(() {
        if (mounted) {
          setState(() => _note = '$label set from maps.');
        }
      });
    }
  }

  void _onBusinessPlace(PlaceSuggestion place) {
    final label = place.label.trim();
    if (label.isNotEmpty) {
      _address.text = label;
    }
    ref
        .read(partnerApplicationProvider.notifier)
        .setBusiness(
          address: label.isEmpty ? _address.text.trim() : label,
          addressLatitude: place.latitude,
          addressLongitude: place.longitude,
          updatePoint: place.hasCoordinates,
        );
    if (label.isEmpty) {
      return;
    }
    setState(() => _note = '$label set from maps.');
  }

  void _continueBusiness() {
    final block = _pageBlocker();
    if (block != null) {
      _reveal(block);
      return;
    }
    final pending = _area.text.trim();
    final areas = [
      ..._areas,
      if (pending.isNotEmpty && !_areas.contains(pending)) pending,
    ];
    ref
        .read(partnerApplicationProvider.notifier)
        .setBusiness(
          businessName: _business.text.trim(),
          address: _address.text.trim(),
          operatingArea: areas.join(' · '),
          about: _about.text.trim(),
        );
    setState(() {
      _page = 3;
      _note = null;
    });
  }

  /// Ownership or authorisation proof only. ID cards are never uploaded:
  /// Aadhaar is checked through Digio.
  Future<void> _pickOwnership() async {
    try {
      final picked = await ref.read(photoFilePickerProvider).pick();
      if (picked == null || !mounted) {
        return;
      }
      if (picked.bytes.length > partnerDocumentMaxBytes) {
        setState(() => _note = 'That file is over 10MB.');
        return;
      }
      final type = picked.contentType ?? '';
      if (type != 'image/jpeg' && type != 'image/png' && type != 'image/webp') {
        setState(() => _note = 'Use a JPG or PNG.');
        return;
      }
      final id = ref.read(partnerApplicationProvider).applicationId;
      final path = await storePartnerDocument(
        ref: ref,
        applicationId: id.isEmpty ? 'pending' : id,
        kind: 'ownership',
        bytes: picked.bytes,
        contentType: type,
      );
      if (!mounted) {
        return;
      }
      final live =
          ref.read(appConfigProvider).connectsToSupabase &&
          !ref.read(forceDemoModeProvider);
      if (live && path == null) {
        setState(
          () => _note =
              'The document did not upload. Check the connection '
              'and try again.',
        );
        return;
      }
      ref
          .read(partnerApplicationProvider.notifier)
          .setOwnershipDocument(
            PartnerDocument(
              label: 'Ownership or authorisation',
              storagePath: path ?? '',
            ),
          );
      setState(() => _note = null);
    } on PhotoPickUnavailable catch (error) {
      if (mounted) {
        setState(() => _note = error.toString());
      }
    }
  }

  Future<void> _submit({required bool verifyLater}) async {
    if (!await requireSignedInToPublish(context, ref)) {
      return;
    }
    if (!mounted) {
      return;
    }
    setState(() {
      _busy = true;
      _note = null;
    });
    try {
      await ref
          .read(partnerApplicationProvider.notifier)
          .submit(verifyLater: verifyLater);
    } on PartnerSaveFailure catch (error) {
      if (mounted) {
        setState(() {
          _busy = false;
          _note = error.message;
        });
      }
      return;
    }
    if (!mounted) {
      return;
    }
    setState(() => _busy = false);
    // Only a saved application reaches the confirmation.
    context.go(RoutePaths.postPartnerDone);
  }

  static const _stepLabels = [
    'Partner type',
    'Your details',
    'Business details',
    'Verification',
  ];

  @override
  Widget build(BuildContext context) {
    final draft = ref.watch(partnerApplicationProvider);
    final blocker = _pageBlocker();
    final type = _typeFor(draft.partnerType);
    final cta = switch (_page) {
      0 => 'Continue as ${type.short}',
      3 => 'Submit for review',
      _ => 'Continue',
    };
    return Scaffold(
      key: Key(_page == 0 ? 'post-partner-type' : 'post-partner-step'),
      backgroundColor: Colors.white,
      body: SafeArea(
        child: Column(
          children: [
            HzStepHeader(
              onBack: _back,
              backKey: const Key('post-property-back'),
              label: _stepLabels[_page],
              step: _page,
              total: _stepLabels.length,
            ),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(20, 18, 20, 24),
                children: [
                  if (_page == 0) _typePage(draft.partnerType),
                  if (_page == 1) _basicPage(),
                  if (_page == 2) _businessPage(draft.partnerType),
                  if (_page == 3) ...[
                    _verifyPage(draft),
                    const SizedBox(height: 14),
                    const HzNote(
                      'We check documents within a day. You can prepare '
                      'listings meanwhile.',
                      art: 'step_rules',
                    ),
                  ],
                  if (blocker == null && _note != null) ...[
                    const SizedBox(height: 12),
                    Text(
                      homiziText(context, _note!),
                      style: const TextStyle(
                        fontFamily: 'Inter',
                        fontSize: 13,
                        height: 1.4,
                        color: Hz.muted,
                      ),
                    ),
                  ],
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 16),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (blocker != null && _page > 0)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: Text(
                        homiziText(context, blocker),
                        key: const Key('post-partner-note'),
                        style: const TextStyle(
                          fontFamily: 'Inter',
                          fontSize: 13,
                          color: Hz.danger,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  HzSignupButton(
                    buttonKey: Key(
                      _page == 3 ? 'post-submit' : 'post-partner-continue',
                    ),
                    label: cta,
                    busy: _busy,
                    onPressed: () {
                      final block = _pageBlocker();
                      if (block != null) {
                        _reveal(block);
                        return;
                      }
                      switch (_page) {
                        case 0:
                          _continueType();
                        case 1:
                          _continueBasic();
                        case 2:
                          _continueBusiness();
                        default:
                          unawaited(
                            _submit(verifyLater: _documentsMissing(draft)),
                          );
                      }
                    },
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _pageTitle(String plain, String italic, String line) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        HzHeadline(plain: plain, italic: italic),
        const SizedBox(height: 6),
        Text(
          homiziText(context, line),
          style: const TextStyle(
            fontFamily: 'Inter',
            fontSize: 14,
            height: 1.45,
            color: Hz.muted,
          ),
        ),
        const SizedBox(height: 18),
      ],
    );
  }

  bool _documentsMissing(PartnerApplication draft) {
    return !draft.ownership.picked;
  }

  Widget _typePage(String selected) {
    final city = ref.watch(personalizationProvider).city.trim();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const _PartnerHero(),
        const HzSectionHead('Who are you?', note: 'Pick one'),
        for (final type in _partnerTypes) ...[
          _TypeTile(
            type: type,
            selected: selected == type.value,
            onTap: () => _pickType(type.value),
          ),
          const SizedBox(height: 12),
        ],
        const HzSectionHead('Your partner desk', note: 'Included'),
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const _DeskItem(
              art: 'who_friends',
              title: 'Seeker demand',
              line: 'Briefs near you',
            ),
            const _DeskItem(
              art: 'scene_chat',
              title: 'Direct chats',
              line: 'No middle step',
            ),
            _DeskItem(
              art: 'step_areas',
              title: 'Your areas',
              line: city.isEmpty ? 'Where you work' : '$city to start',
            ),
          ],
        ),
        const HzBkNote(
          'We check documents within a day. You can prepare listings '
          'meanwhile.',
          margin: EdgeInsets.only(top: 18),
        ),
      ],
    );
  }

  Widget _basicPage() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _pageTitle(
          'Your',
          'details',
          'Seekers and our team reach you on these.',
        ),
        KeyedSubtree(
          key: _nameKey,
          child: TextField(
            key: const Key('post-full-name'),
            focusNode: _nameFocus,
            controller: _name,
            onChanged: (_) => setState(() {}),
            textCapitalization: TextCapitalization.words,
            decoration: postFieldDecoration(
              context,
              'Full Name',
              Icons.badge_outlined,
              hint: 'Meera Krishnan',
            ),
          ),
        ),
        const SizedBox(height: 12),
        KeyedSubtree(
          key: _mobileKey,
          child: IndianPhoneField(
            controller: _mobile,
            focusNode: _mobileFocus,
            fieldKey: const Key('post-mobile'),
          ),
        ),
        const SizedBox(height: 12),
        KeyedSubtree(
          key: _emailKey,
          child: TextField(
            key: const Key('post-email'),
            focusNode: _emailFocus,
            controller: _email,
            onChanged: (_) => setState(() {}),
            keyboardType: TextInputType.emailAddress,
            decoration: postFieldDecoration(
              context,
              'Email',
              Icons.mail_outline,
              hint: 'meera@example.com',
            ),
          ),
        ),
        const SizedBox(height: 8),
        TextButton(
          key: const Key('post-sign-in'),
          onPressed: () => context.push(RoutePaths.login),
          child: Text(
            homiziText(context, 'Already have an account? Sign in'),
            style: const TextStyle(color: Hz.ink, fontWeight: FontWeight.w700),
          ),
        ),
      ],
    );
  }

  Widget _businessPage(String type) {
    final picked = _typeFor(type);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _pageTitle('Your', 'business', 'Where you work and what you list.'),
        Container(
          padding: const EdgeInsets.fromLTRB(12, 10, 14, 10),
          decoration: BoxDecoration(
            color: const Color(0xFFFFF6F1),
            borderRadius: BorderRadius.circular(18),
          ),
          child: Row(
            children: [
              HzArt(picked.art),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  homiziText(context, picked.title),
                  style: Hz.display.copyWith(fontSize: 15),
                ),
              ),
              InkWell(
                onTap: () => setState(() {
                  _page = 0;
                  _note = null;
                }),
                child: Padding(
                  padding: const EdgeInsets.all(6),
                  child: Text(
                    homiziText(context, 'Change'),
                    style: const TextStyle(
                      fontFamily: 'Inter',
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                      color: Hz.accent,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        TextField(
          key: const Key('post-business-name'),
          controller: _business,
          textCapitalization: TextCapitalization.words,
          decoration: postFieldDecoration(
            context,
            'Business name (optional)',
            Icons.business_outlined,
            hint: 'Krishnan Estates',
          ),
        ),
        const SizedBox(height: 12),
        KeyedSubtree(
          key: _addressKey,
          child: PlaceAutocompleteField(
            controller: _address,
            fieldKey: const Key('post-business-address'),
            labelText: homiziText(context, 'Address'),
            hintText: homiziText(
              context,
              '12, 4th Cross, Indiranagar, Bengaluru',
            ),
            textCapitalization: TextCapitalization.sentences,
            prefixIcon: const Icon(
              Icons.location_on_outlined,
              color: Hz.orange,
            ),
            onSelected: (place) => _onBusinessPlace(place),
          ),
        ),
        const SizedBox(height: 12),
        KeyedSubtree(
          key: _areaKey,
          child: PlaceChipField(
            controller: _area,
            fieldKey: const Key('post-operating-area'),
            labelText: homiziText(context, 'Operating areas'),
            hintText: homiziText(context, 'Koramangala, Bengaluru'),
            selected: _areas,
            onPlace: _onAreaPlace,
            onSelectedPlaces: (places) {
              setState(() {
                _areas = places;
                _note = null;
              });
              ref
                  .read(partnerApplicationProvider.notifier)
                  .setBusiness(operatingArea: places.join(' · '));
            },
          ),
        ),
        const SizedBox(height: 12),
        TextField(
          key: const Key('post-about'),
          controller: _about,
          maxLength: 500,
          maxLines: 4,
          onChanged: (_) => setState(() {}),
          decoration: postFieldDecoration(
            context,
            'About',
            Icons.notes_outlined,
            hint: 'Homes we list across Bengaluru and Pune.',
          ).copyWith(counterText: ''),
        ),
        if (type == 'pg')
          Align(
            alignment: Alignment.centerLeft,
            child: TextButton(
              key: const Key('pg-plan-questions'),
              onPressed: () => context.push(
                '${RoutePaths.registerPlan}?role=${registrationRoleForGoals(const ['pg'], pg: true)}',
              ),
              child: Text(homiziText(context, 'PG questions')),
            ),
          ),
        Align(
          alignment: Alignment.centerRight,
          child: Text(
            '${_about.text.length}/500',
            key: const Key('post-about-count'),
            style: const TextStyle(color: Hz.muted, fontSize: 12),
          ),
        ),
      ],
    );
  }

  Widget _verifyPage(PartnerApplication draft) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _pageTitle(
          'Verify and',
          'submit',
          'Documents are optional. You can publish and verify later.',
        ),
        const PostChannelOtp(),
        const SizedBox(height: 14),
        _DocRow(
          rowKey: const Key('post-doc-ownership'),
          title: 'Property ownership / authorisation (optional)',
          done: draft.ownership.picked,
          stored: draft.ownership.storagePath.isNotEmpty,
          onTap: () => unawaited(_pickOwnership()),
        ),
        const SizedBox(height: 16),
        HzOutlineButton(
          buttonKey: const Key('post-verify-later'),
          label: 'Verify later',
          onPressed: _busy ? null : () => unawaited(_submit(verifyLater: true)),
        ),
      ],
    );
  }
}

/// One partner type on the canvas: the stored value, its picture and tags.
class _PartnerType {
  const _PartnerType({
    required this.value,
    required this.title,
    required this.short,
    required this.detail,
    required this.art,
    required this.tags,
  });

  final String value;
  final String title;
  final String short;
  final String detail;
  final String art;
  final List<String> tags;
}

const _partnerTypes = [
  _PartnerType(
    value: 'agency',
    title: 'Real estate broker',
    short: 'broker',
    detail: 'Find tenants for owners and earn on each deal',
    art: 'role_broker',
    tags: ['Seeker briefs', 'Leads', 'Visits'],
  ),
  _PartnerType(
    value: 'individual',
    title: 'Property manager',
    short: 'manager',
    detail: 'List and run homes you manage for private owners',
    art: 'broker_individual',
    tags: ['Many owners', 'Rent book'],
  ),
  _PartnerType(
    value: 'builder',
    title: 'Builder or developer',
    short: 'builder',
    detail: 'Show projects and new flats to verified seekers',
    art: 'glass_2bhk',
    tags: ['Projects', 'New flats'],
  ),
];

_PartnerType _typeFor(String value) {
  for (final type in _partnerTypes) {
    if (type.value == value) {
      return type;
    }
  }
  return _partnerTypes[1];
}

/// `.ph`: the orange "Grow with HOMIZI" card with the glass city.
class _PartnerHero extends StatelessWidget {
  const _PartnerHero();

  @override
  Widget build(BuildContext context) {
    return Container(
      constraints: const BoxConstraints(minHeight: 176),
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
            blurRadius: 18,
            offset: Offset(0, 8),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(24),
        child: Stack(
          children: [
            const Positioned.fill(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: RadialGradient(
                    center: Alignment.topLeft,
                    radius: 1.2,
                    colors: [Color(0x73FFB79C), Color(0x00FFB79C)],
                    stops: [0, 0.55],
                  ),
                ),
              ),
            ),
            Positioned(
              right: -4,
              bottom: -6,
              child: Image.asset(
                'assets/images/choice/hero_glass_city.webp',
                width: 140,
                height: 160,
                fit: BoxFit.contain,
                excludeFromSemantics: true,
                errorBuilder: (_, _, _) => const SizedBox.shrink(),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 20, 140, 20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const HzHeadline(
                    plain: 'Grow with',
                    italic: 'HOMIZI',
                    color: Colors.white,
                    italicColor: Color(0xFFFFE1D3),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    homiziText(
                      context,
                      'List homes for owners and answer real seeker briefs '
                      'in your areas.',
                    ),
                    style: const TextStyle(
                      fontFamily: 'Inter',
                      fontSize: 13.5,
                      height: 1.5,
                      color: Colors.white,
                    ),
                  ),
                  const SizedBox(height: 12),
                  const Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: [
                      _HeroTag('Verified seekers', dot: true),
                      _HeroTag('Free to list'),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _HeroTag extends StatelessWidget {
  const _HeroTag(this.text, {this.dot = false});

  final String text;
  final bool dot;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 26,
      padding: const EdgeInsets.symmetric(horizontal: 10),
      decoration: BoxDecoration(
        color: const Color(0xD9FFFFFF),
        borderRadius: BorderRadius.circular(99),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (dot) ...[
            Container(
              width: 6,
              height: 6,
              decoration: const BoxDecoration(
                color: Color(0xFF1E9E4F),
                shape: BoxShape.circle,
              ),
            ),
            const SizedBox(width: 5),
          ],
          Text(
            homiziText(context, text),
            style: const TextStyle(
              fontFamily: 'Inter',
              fontSize: 11.5,
              fontWeight: FontWeight.w700,
              color: Color(0xFFB3330F),
            ),
          ),
        ],
      ),
    );
  }
}

class _DeskItem extends StatelessWidget {
  const _DeskItem({required this.art, required this.title, required this.line});

  final String art;
  final String title;
  final String line;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Column(
        children: [
          HzArt(art, size: 64),
          const SizedBox(height: 6),
          Text(
            homiziText(context, title),
            textAlign: TextAlign.center,
            style: Hz.display.copyWith(fontSize: 12.5, height: 1.25),
          ),
          const SizedBox(height: 2),
          Text(
            homiziText(context, line),
            textAlign: TextAlign.center,
            style: const TextStyle(
              fontFamily: 'Inter',
              fontSize: 10.5,
              color: Color(0xFF7A8396),
            ),
          ),
        ],
      ),
    );
  }
}

class _TypeTile extends StatelessWidget {
  const _TypeTile({
    required this.type,
    required this.selected,
    required this.onTap,
  });

  final _PartnerType type;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      selected: selected,
      child: GestureDetector(
        key: Key('post-partner-${type.value}'),
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 300),
          padding: const EdgeInsets.fromLTRB(12, 14, 16, 14),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(22),
            color: Colors.white,
            gradient: selected
                ? const LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [Color(0xFFFFFAF7), Color(0xFFFFF0E7)],
                  )
                : null,
            boxShadow: selected
                ? const [
                    BoxShadow(
                      color: Color(0x24D63E12),
                      blurRadius: 28,
                      offset: Offset(0, 14),
                    ),
                  ]
                : null,
          ),
          child: Row(
            children: [
              AnimatedScale(
                duration: const Duration(milliseconds: 400),
                curve: Curves.easeOutBack,
                scale: selected ? 1.08 : 1,
                child: HzArt(type.art, size: 88),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Padding(
                      padding: const EdgeInsets.only(right: 28),
                      child: Text(
                        homiziText(context, type.title),
                        style: Hz.display.copyWith(fontSize: 15.5),
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      homiziText(context, type.detail),
                      style: const TextStyle(
                        fontFamily: 'Inter',
                        fontSize: 12.5,
                        height: 1.4,
                        color: Hz.muted,
                      ),
                    ),
                    if (type.tags.isNotEmpty) ...[
                      const SizedBox(height: 8),
                      Wrap(
                        spacing: 5,
                        runSpacing: 5,
                        children: [
                          for (final tag in type.tags)
                            HzTag(tag, strong: selected),
                        ],
                      ),
                    ],
                  ],
                ),
              ),
              HzTick(selected: selected),
            ],
          ),
        ),
      ),
    );
  }
}

class _DocRow extends StatelessWidget {
  const _DocRow({
    required this.rowKey,
    required this.title,
    required this.done,
    required this.stored,
    required this.onTap,
  });

  final Key rowKey;
  final String title;
  final bool done;
  final bool stored;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return HzCardList(
      children: [
        HzRow(
          rowKey: rowKey,
          onTap: onTap,
          art: done ? 'scene_verified' : 'step_photo',
          title: title,
          subtitle: done
              ? (stored ? 'Uploaded · being checked' : 'Added')
              : 'Tap to upload',
          trailing: Container(
            height: 24,
            padding: const EdgeInsets.symmetric(horizontal: 9),
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: done ? const Color(0xFFE7F5EC) : const Color(0xFFFFF1EB),
              borderRadius: BorderRadius.circular(99),
            ),
            child: Text(
              homiziText(context, done ? 'Uploaded' : 'Upload'),
              style: TextStyle(
                fontFamily: 'Inter',
                fontSize: 11.5,
                fontWeight: FontWeight.w700,
                color: done ? const Color(0xFF1E6B3A) : const Color(0xFFB3330F),
              ),
            ),
          ),
        ),
      ],
    );
  }
}
