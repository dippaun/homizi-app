import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:homizi/core/backend/registration_repository.dart';
import 'package:homizi/core/config/app_config_provider.dart';
import 'package:homizi/features/account/account_providers.dart';
import 'package:homizi/features/broker/broker_profile.dart';
import 'package:homizi/features/demo/demo_copy.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

final brokerGatewayProvider = Provider<BrokerGateway>((ref) {
  final config = ref.watch(appConfigProvider);
  final forceDemo = ref.watch(forceDemoModeProvider);
  final local = _DemoBrokerGateway(
    seed: config.demoSkipLogin ? demoBrokerProfile : null,
  );
  if (!config.connectsToSupabase || forceDemo) {
    return local;
  }
  final remote = SupabaseBrokerGateway(Supabase.instance.client);
  if (!config.demoSkipLogin) {
    return remote;
  }
  return _BrokerFallback(remote, local);
});

class _BrokerFallback implements BrokerGateway {
  _BrokerFallback(this._remote, this._local);

  final BrokerGateway _remote;
  final BrokerGateway _local;

  @override
  Future<BrokerProfileDraft?> load() async {
    try {
      final row = await _remote.load();
      if (row != null && row.fullName.trim().isNotEmpty) {
        return row;
      }
    } catch (_) {
      // A missing server profile still uses the demo desk profile.
    }
    return _local.load();
  }

  @override
  Future<List<String>> save(BrokerProfileDraft draft) async {
    try {
      return await _remote.save(draft);
    } catch (error) {
      if (isDemoSignInCopy(error.toString())) {
        return _local.save(draft);
      }
      rethrow;
    }
  }
}

const demoBrokerProfile = BrokerProfileDraft(
  fullName: 'Meenal Deshpande',
  agencyName: 'Deshpande Realty',
  reraNumber: 'PRM/KA/RERA/1251/446/AG/171018/000441',
  cities: ['Bengaluru'],
  localities: ['Koramangala'],
  phone: '9876543210',
  yearsExperience: 6,
);

class _DemoBrokerGateway implements BrokerGateway {
  _DemoBrokerGateway({BrokerProfileDraft? seed}) : _draft = seed;

  BrokerProfileDraft? _draft;

  @override
  Future<BrokerProfileDraft?> load() async => _draft;

  @override
  Future<List<String>> save(BrokerProfileDraft draft) async {
    final issues = draft.errors();
    if (issues.isNotEmpty) {
      throw BrokerFailure(issues.first);
    }
    _draft = draft;
    return const [];
  }
}

class BrokerFailure implements Exception {
  const BrokerFailure(this.message);

  final String message;

  @override
  String toString() => message;
}

class SupabaseBrokerGateway implements BrokerGateway {
  const SupabaseBrokerGateway(this._client);

  final SupabaseClient _client;

  @override
  Future<BrokerProfileDraft?> load() async {
    final user = _client.auth.currentUser;
    if (user == null) {
      return null;
    }
    final identity = await RegistrationRepository.ownIdentity();
    final account = await RegistrationRepository.myAccount();
    Map<String, dynamic>? roleBroker;
    try {
      final roleRow = await _client
          .from('role_broker')
          .select()
          .eq('user_id', user.id)
          .maybeSingle();
      if (roleRow != null) {
        roleBroker = Map<String, dynamic>.from(roleRow);
      }
    } on Object {
      roleBroker = null;
    }
    if (roleBroker == null && identity == null) {
      return null;
    }
    final contacts = account?['contacts'];
    final phone = contacts is Map ? contacts['mobile']?.toString() ?? '' : '';
    return BrokerProfileDraft(
      fullName: _text(identity?['public_name']),
      agencyName: _text(roleBroker?['agency_name']),
      reraNumber: _text(roleBroker?['rera_number']),
      cities: _list(roleBroker?['operating_cities']),
      localities: _list(roleBroker?['operating_localities']),
      phone: phone,
      yearsExperience: roleBroker?['years_experience'] is int
          ? roleBroker!['years_experience'] as int
          : 0,
    );
  }

  @override
  Future<List<String>> save(BrokerProfileDraft draft) async {
    final issues = draft.errors();
    if (issues.isNotEmpty) {
      throw BrokerFailure(issues.first);
    }
    final user = _client.auth.currentUser;
    if (user == null) {
      throw const BrokerFailure('Sign in before saving a broker profile.');
    }
    final phone = draft.phoneE164!;
    final List<String> missing;
    try {
      await RegistrationRepository.startRole('broker');
      await RegistrationRepository.plan('broker', refresh: true);
      await RegistrationRepository.mirrorBroker(
        agencyName: draft.agencyName,
        reraNumber: draft.reraNumber,
        cities: draft.cities,
        localities: draft.localities,
        years: draft.yearsExperience,
        phone: phone,
        fullName: draft.fullName,
        strict: true,
      );
      missing = await RegistrationRepository.submitRole('broker', strict: true);
      // The account now opens as a broker.
      await RegistrationRepository.activateRole('broker');
    } on BrokerFailure {
      rethrow;
    } on Object {
      throw const BrokerFailure(
        'Your broker profile was not saved. Check the connection and try again.',
      );
    }
    return [
      for (final key in registrationAnswerableMissing(missing))
        registrationMissingLabel(key),
    ];
  }

  String _text(Object? value) => value is String ? value : '';

  List<String> _list(Object? value) {
    if (value is! List) {
      return const [];
    }
    return [for (final item in value) item.toString()];
  }
}
