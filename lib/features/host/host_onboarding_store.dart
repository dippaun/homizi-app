import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:homizi/core/backend/registration_repository.dart';
import 'package:homizi/core/config/app_config_provider.dart';
import 'package:homizi/features/account/account_providers.dart';
import 'package:homizi/features/host/host_onboarding.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class HostOnboardingController extends Notifier<HostOnboardingDraft> {
  @override
  HostOnboardingDraft build() => const HostOnboardingDraft();

  void replace(HostOnboardingDraft next) => state = next;

  /// Writes the staging function when a session exists. Demo mode skips it.
  /// Phone, email, and Aadhaar are not parameters.
  Future<void> pushRemote(HostOnboardingDraft next) async {
    state = next;
    final config = ref.read(appConfigProvider);
    final forceDemo = ref.read(forceDemoModeProvider);
    if (!config.connectsToSupabase || forceDemo) {
      return;
    }
    try {
      final client = Supabase.instance.client;
      final userId = client.auth.currentUser?.id;
      if (userId == null || userId.isEmpty) {
        return;
      }
      await RegistrationRepository.startRole('owner');
      await RegistrationRepository.plan('owner', refresh: true);
      await RegistrationRepository.mirrorOwner(
        companyName: next.includesCompany ? next.companyName : '',
        registrationNo: next.includesCompany ? next.registrationNo : '',
        bio: next.bio,
        responseTime: next.responseTime,
        preferredTenants: next.preferredTypes.toList(),
      );
      await RegistrationRepository.mirrorIdentity(
        publicName: next.nickname,
        gender: next.gender,
      );
      await RegistrationRepository.submitRole('owner');
    } on Object {
      // The in-memory draft above is the demo fallback.
    }
  }
}

final hostOnboardingProvider =
    NotifierProvider<HostOnboardingController, HostOnboardingDraft>(
      HostOnboardingController.new,
    );
