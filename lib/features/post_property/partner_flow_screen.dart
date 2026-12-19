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
import 'package:homizi/core/theme/homizi_colors.dart';
import 'package:homizi/features/account/account_providers.dart';
import 'package:homizi/features/auth/otp/indian_phone.dart';
import 'package:homizi/features/auth/otp/indian_phone_field.dart';
import 'package:homizi/features/auth/otp/otp_messages.dart';
import 'package:homizi/features/listings/photo_file_picker.dart';
import 'package:homizi/features/post_property/owner_extras.dart';
import 'package:homizi/features/post_property/partner_application.dart';
import 'package:homizi/features/post_property/post_contact.dart';
import 'package:homizi/features/post_property/post_property_chrome.dart';
import 'package:homizi/features/profile_create/profile_create_draft.dart';
import 'package:homizi/features/publish/publish_gate.dart';
import 'package:homizi/features/registration/registration_plan.dart';
import 'package:homizi/ui/kit/kit.dart';

const partnerSteps = ['Basic Info', 'Business Details', 'Verification'];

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

  @override
  Widget build(BuildContext context) {
    final draft = ref.watch(partnerApplicationProvider);
    final stepper = _page == 0 ? null : _page - 1;
    final blocker = _pageBlocker();
    final pg = draft.partnerType == 'pg';
    return HandoffScaffold(
      scaffoldKey: Key(_page == 0 ? 'post-partner-type' : 'post-partner-step'),
      bar: HandoffBar(
        title: pg ? 'List your PG' : 'List a property',
        onBack: _back,
        backKey: const Key('post-property-back'),
        trailing: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              '${_page + 1} of 4',
              style: handoffLabel.copyWith(fontWeight: FontWeight.w600),
            ),
            HandoffIconButton(
              buttonKey: const Key('post-property-home'),
              label: 'Home',
              icon: Icons.home_outlined,
              onPressed: () => context.go(RoutePaths.home),
            ),
          ],
        ),
      ),
      bottom: HandoffBottomBar(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (blocker != null)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Text(
                  homiziText(context, blocker),
                  key: const Key('post-partner-note'),
                  style: const TextStyle(
                    color: HomiziColors.error,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            HandoffCta(
              buttonKey: Key(
                _page == 3 ? 'post-submit' : 'post-partner-continue',
              ),
              label: _page == 3 ? 'Submit for review' : 'Continue',
              busy: _busy,
              onPressed: _busy
                  ? null
                  : () {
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
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 140),
        children: [
          if (stepper != null) ...[
            PostStepper(labels: partnerSteps, index: stepper),
            const SizedBox(height: 16),
          ],
          if (_page == 0) _typePage(draft.partnerType),
          if (_page == 1) _basicPage(),
          if (_page == 2) _businessPage(draft.partnerType),
          if (_page == 3) ...[
            _verifyPage(draft),
            const SizedBox(height: 12),
            const HandoffBanner(
              text:
                  'We check documents within a day. You can prepare listings meanwhile.',
              icon: Icons.schedule,
            ),
          ],
          if (blocker == null && _note != null) ...[
            const SizedBox(height: 12),
            Text(
              homiziText(context, _note!),
              style: const TextStyle(color: HomiziColors.inkSoft),
            ),
          ],
        ],
      ),
    );
  }

  bool _documentsMissing(PartnerApplication draft) {
    return !draft.ownership.picked;
  }

  Widget _typePage(String selected) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          homiziText(context, 'Become a Property Partner'),
          style: const TextStyle(
            fontFamily: 'PlusJakartaSans',
            color: HomiziColors.ink,
            fontWeight: FontWeight.w800,
            fontSize: 26,
            height: 1.15,
          ),
        ),
        const SizedBox(height: 6),
        Text(
          homiziText(context, 'Select Partner Type'),
          style: const TextStyle(
            color: HomiziColors.ink,
            fontWeight: FontWeight.w700,
            fontSize: 16,
          ),
        ),
        const SizedBox(height: 12),
        _TypeTile(
          tileKey: const Key('post-partner-individual'),
          icon: Icons.person_outline,
          title: 'Individual Owner',
          detail: 'List homes you manage for private owners.',
          selected: selected == 'individual',
          onTap: () => _pickType('individual'),
        ),
        const SizedBox(height: 10),
        _TypeTile(
          tileKey: const Key('post-partner-builder'),
          icon: Icons.domain_outlined,
          title: 'Builder-Developer',
          detail: 'List projects for a builder or developer.',
          selected: selected == 'builder',
          onTap: () => _pickType('builder'),
        ),
        const SizedBox(height: 10),
        _TypeTile(
          tileKey: const Key('post-partner-agency'),
          icon: Icons.storefront_outlined,
          title: 'Real Estate Agency',
          detail: 'List inventory for an agency.',
          selected: selected == 'agency',
          onTap: () => _pickType('agency'),
        ),
        const SizedBox(height: 10),
        _TypeTile(
          tileKey: const Key('post-partner-pg'),
          icon: Icons.apartment_outlined,
          title: 'PG owner',
          detail: 'Run a paying-guest or hostel building.',
          selected: selected == 'pg',
          onTap: () => _pickType('pg'),
        ),
        const SizedBox(height: 16),
        const PostTrustPill(text: 'Trusted by verified users across India.'),
      ],
    );
  }

  Widget _basicPage() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          homiziText(context, 'Basic Info'),
          style: const TextStyle(
            fontFamily: 'PlusJakartaSans',
            color: HomiziColors.ink,
            fontWeight: FontWeight.w800,
            fontSize: 22,
          ),
        ),
        const SizedBox(height: 12),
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
            style: const TextStyle(
              color: HomiziColors.ink,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
      ],
    );
  }

  Widget _businessPage(String type) {
    final label = switch (type) {
      'builder' => 'Builder-Developer',
      'agency' => 'Real Estate Agency',
      'pg' => 'PG owner',
      _ => 'Individual Owner',
    };
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          homiziText(context, 'Business Details'),
          style: const TextStyle(
            fontFamily: 'PlusJakartaSans',
            color: HomiziColors.ink,
            fontWeight: FontWeight.w800,
            fontSize: 22,
          ),
        ),
        const SizedBox(height: 12),
        Text(
          homiziText(context, 'Partner type'),
          style: const TextStyle(color: HomiziColors.inkSoft),
        ),
        const SizedBox(height: 6),
        PostChip(label: label),
        const SizedBox(height: 12),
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
              color: HomiziColors.logoOrange,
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
            style: const TextStyle(color: HomiziColors.muted, fontSize: 12),
          ),
        ),
      ],
    );
  }

  Widget _verifyPage(PartnerApplication draft) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          homiziText(context, 'Verification'),
          style: const TextStyle(
            fontFamily: 'PlusJakartaSans',
            color: HomiziColors.ink,
            fontWeight: FontWeight.w800,
            fontSize: 22,
          ),
        ),
        const SizedBox(height: 8),
        Text(
          homiziText(
            context,
            'Documents are optional. You can publish and verify later.',
          ),
          style: const TextStyle(color: HomiziColors.inkSoft, height: 1.35),
        ),
        const SizedBox(height: 12),
        const PostChannelOtp(),
        const SizedBox(height: 12),
        _DocRow(
          rowKey: const Key('post-doc-ownership'),
          title: 'Property ownership / authorisation (optional)',
          done: draft.ownership.picked,
          stored: draft.ownership.storagePath.isNotEmpty,
          onTap: () => unawaited(_pickOwnership()),
        ),
        const SizedBox(height: 16),
        OutlinedButton(
          key: const Key('post-verify-later'),
          onPressed: _busy ? null : () => unawaited(_submit(verifyLater: true)),
          child: Text(homiziText(context, 'Verify later')),
        ),
      ],
    );
  }
}

class _TypeTile extends StatelessWidget {
  const _TypeTile({
    required this.tileKey,
    required this.icon,
    required this.title,
    required this.detail,
    required this.selected,
    required this.onTap,
  });

  final Key tileKey;
  final IconData icon;
  final String title;
  final String detail;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return HandoffChoice(
      choiceKey: tileKey,
      title: homiziText(context, title),
      subtitle: homiziText(context, detail),
      selected: selected,
      onTap: onTap,
      leading: IconTile(icon: icon, meaning: iconMeaning(icon), label: title),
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
    return HandoffSection(
      padding: EdgeInsets.zero,
      child: HandoffRow(
        rowKey: rowKey,
        onTap: onTap,
        divider: false,
        leading: IconTile(
          icon: done ? Icons.verified : Icons.upload_file_outlined,
          meaning: done ? IconTileMeaning.safety : IconTileMeaning.alerts,
          label: title,
        ),
        title: homiziText(context, title),
        subtitle: done
            ? (stored ? 'Uploaded · being checked' : 'Added')
            : 'Tap to upload',
        trailing: HandoffPill(
          label: done ? 'Uploaded' : 'Upload',
          tone: done ? HandoffTone.success : HandoffTone.accent,
        ),
      ),
    );
  }
}
