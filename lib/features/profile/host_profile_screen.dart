import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:homizi/core/l10n/translate.dart';
import 'package:homizi/core/routing/route_paths.dart';
import 'package:homizi/core/theme/homizi_colors.dart';
import 'package:homizi/core/widgets/homizi_back.dart';
import 'package:homizi/core/widgets/listing_widgets.dart';
import 'package:homizi/core/widgets/state_views.dart';
import 'package:homizi/features/account/account_gateway.dart';
import 'package:homizi/features/account/account_providers.dart';
import 'package:homizi/features/account/profile_records.dart';
import 'package:homizi/features/demo/demo_success.dart';
import 'package:homizi/features/host/host_intent.dart';
import 'package:homizi/features/host/host_navigation.dart';
import 'package:homizi/features/post_property/pg_owner_mode.dart';
import 'package:homizi/features/profile/avatar_actions.dart';
import 'package:homizi/features/profile/profile_me_screen.dart';
import 'package:homizi/features/session/session_controller.dart';
import 'package:homizi/features/shell/min_touch.dart';
import 'package:homizi/features/trust/trust_badge_section.dart';
import 'package:homizi/ui/kit/kit.dart';

class HostProfileScreen extends ConsumerStatefulWidget {
  const HostProfileScreen({super.key});

  @override
  ConsumerState<HostProfileScreen> createState() => _HostProfileScreenState();
}

class _HostProfileScreenState extends ConsumerState<HostProfileScreen> {
  final _company = TextEditingController();
  String _category = 'owner';
  ViewStatus _view = ViewStatus.loading;
  String? _error;
  String? _note;
  String? _companyError;
  String? _categoryError;
  bool _busy = false;
  String? _avatar;
  String _displayName = '';

  @override
  void initState() {
    super.initState();
    unawaited(_load());
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) {
        return;
      }
      ref.read(hostIntentProvider.notifier).consumeAuth();
    });
  }

  @override
  void dispose() {
    _company.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() => _view = ViewStatus.loading);
    try {
      final gateway = ref.read(accountGatewayProvider);
      final profile = await gateway.loadHostProfile();
      final tenant = await gateway.loadTenantProfile();
      if (!mounted) {
        return;
      }
      _company.text = profile.companyName;
      setState(() {
        _category = profile.category;
        _avatar = tenant.avatarUrl;
        _displayName = tenant.displayName;
        _view = ViewStatus.ready;
        _error = null;
      });
    } on AccountFailure catch (error) {
      if (!mounted) {
        return;
      }
      setState(() {
        _view = ViewStatus.error;
        _error = error.message;
      });
    }
  }

  Future<void> _save() async {
    final profile = HostProfile(
      category: _category,
      companyName: _company.text,
    );
    final demo = demoModeOn(ref);
    final invalid = hostProfileSaveError(profile);
    if (invalid != null) {
      if (demo) {
        openDemoSuccess(
          context,
          title: 'Profile saved',
          detail: 'Your host profile is ready.',
        );
        return;
      }
      setState(() => _applyFormError(invalid));
      return;
    }
    setState(() {
      _busy = true;
      _companyError = null;
      _categoryError = null;
    });
    try {
      await ref.read(accountGatewayProvider).saveHostProfile(profile);
      if (!mounted) {
        return;
      }
      if (demo) {
        setState(() => _busy = false);
        openDemoSuccess(
          context,
          title: 'Profile saved',
          detail: 'Your host profile is ready.',
        );
        return;
      }
      setState(() {
        _busy = false;
        _note =
            'Host profile saved as $_category. No badge is shown, and contact details stay private.';
      });
    } on AccountFailure catch (error) {
      if (!mounted) {
        return;
      }
      if (demo) {
        setState(() => _busy = false);
        openDemoSuccess(
          context,
          title: 'Profile saved',
          detail: 'Your host profile is ready.',
        );
        return;
      }
      setState(() {
        _busy = false;
        _note = error.message;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    if (pgOwnerActive(ref.watch(pgOwnerModeProvider))) {
      return const ProfileMeScreen();
    }
    reloadWhenUserChanges(ref, () => unawaited(_load()));
    return MinTouchScope(
      child: Scaffold(
        backgroundColor: HomiziColors.soft,
        appBar: AppBar(
          automaticallyImplyLeading: false,
          leading: HomiziBackButton(
            key: const Key('host-profile-back'),
            onPressed: () => leaveHostProfile(context, ref),
          ),
          title: Text(homiziText(context, 'Host profile')),
        ),
        body: AsyncStateBody(
          status: _view,
          loadingMessage: 'Loading your host profile',
          emptyTitle: 'No host profile yet',
          emptyMessage: 'Save a category when you are ready to list a home.',
          errorTitle: 'Host profile unavailable',
          errorMessage: _error ?? 'The host profile could not be loaded.',
          onRetry: () => unawaited(_load()),
          child: ContentBody(
            pageId: 'host-profile',
            child: ListView(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 32),
              children: [
                const InfoNote(
                  text:
                      'This is the host profile people see with your listing. Only saved answers are shown.',
                ),
                const SizedBox(height: 12),
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(20),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        ProfilePhotoRow(
                          name: _displayName,
                          photoRef: _avatar,
                          gateway: ref.read(accountGatewayProvider),
                          onSaved: (next) => setState(() => _avatar = next),
                        ),
                        const SizedBox(height: 12),
                        if (_displayName.trim().isNotEmpty)
                          Text(
                            _displayName,
                            style: Theme.of(context).textTheme.titleLarge,
                          ),
                        const SizedBox(height: 8),
                        VerifiedBadge(label: _hostCategoryLabel(_category)),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                Text(
                  homiziText(
                    context,
                    'Host category is a claim you choose. Aadhaar and face badges come from verification. Contact details stay in the private contact record.',
                  ),
                ),
                const SizedBox(height: 8),
                Align(
                  alignment: Alignment.centerLeft,
                  child: TextButton(
                    key: const Key('host-open-onboarding'),
                    onPressed: () => context.push(RoutePaths.listStart),
                    child: Text(homiziText(context, 'Become a Host')),
                  ),
                ),
                const SizedBox(height: 16),
                const TrustBadgeSection(),
                const SizedBox(height: 16),
                KitChoiceField<String>(
                  label: 'Host category',
                  icon: RealLifeIcons.house,
                  error: _categoryError,
                  selected: _category,
                  options: const [
                    KitOption(
                      value: 'owner',
                      label: 'Owner',
                      icon: RealLifeIcons.house,
                    ),
                    KitOption(
                      value: 'broker',
                      label: 'Broker',
                      icon: RealLifeIcons.briefcase,
                    ),
                    KitOption(
                      value: 'company',
                      label: 'Company',
                      icon: RealLifeIcons.office,
                    ),
                    KitOption(
                      value: 'flatmate',
                      label: 'Flatmate',
                      icon: RealLifeIcons.sharedRoom,
                    ),
                    KitOption(
                      value: 'other',
                      label: 'Other',
                      icon: RealLifeIcons.more,
                    ),
                  ],
                  onChanged: (value) => setState(() => _category = value),
                ),
                KitTextField(
                  fieldKey: const Key('host-company'),
                  label: 'Company name (optional)',
                  controller: _company,
                  hint: 'Homizi Studio',
                  error: _companyError,
                  icon: RealLifeIcons.briefcase,
                  maxLength: 120,
                  textCapitalization: TextCapitalization.words,
                ),
                const SizedBox(height: 16),
                FilledButton(
                  key: const Key('save-host-profile'),
                  onPressed: _busy ? null : () => unawaited(_save()),
                  child: Text(
                    homiziText(
                      context,
                      _busy ? 'Saving…' : 'Save host profile',
                    ),
                  ),
                ),
                if (_categoryError != null)
                  LiveLabel(message: homiziText(context, _categoryError!)),
                if (_companyError != null)
                  LiveLabel(message: homiziText(context, _companyError!)),
                if (_note != null) ...[
                  const SizedBox(height: 12),
                  LiveNotice(
                    key: const Key('host-profile-note'),
                    message: homiziText(context, _note!),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }

  void _applyFormError(String message) {
    final lower = message.toLowerCase();
    if (lower.contains('company')) {
      _companyError = message;
      _categoryError = null;
      _note = null;
      return;
    }
    if (lower.contains('choose owner') || lower.contains('category')) {
      _categoryError = message;
      _companyError = null;
      _note = null;
      return;
    }
    _companyError = null;
    _categoryError = null;
    _note = message;
  }
}

String _hostCategoryLabel(String category) {
  return switch (category) {
    'owner' => 'Owner',
    'broker' => 'Broker',
    'company' => 'Company',
    'flatmate' => 'Flatmate',
    _ => 'Other',
  };
}
