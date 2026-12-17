import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:homizi/core/config/app_config_provider.dart';
import 'package:homizi/core/ids/uuid_id.dart';
import 'package:homizi/features/account/account_providers.dart';
import 'package:homizi/features/fit/fit_client.dart';
import 'package:homizi/features/fit/fit_result.dart';
import 'package:homizi/features/session/sign_in_source.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// Bumped after a like, a pass, an undo, or a reset so every card refetches.
class FitEpoch extends Notifier<int> {
  @override
  int build() => 0;

  void bump() => state++;
}

final fitEpochProvider = NotifierProvider<FitEpoch, int>(FitEpoch.new);

void refreshFits(FitEpoch epoch) => epoch.bump();

final fitClientProvider = Provider<FitClient>((ref) {
  final config = ref.watch(appConfigProvider);
  final forceDemo = ref.watch(forceDemoModeProvider);
  final signedIn = ref.watch(signedInProvider);
  if (!config.connectsToSupabase || forceDemo || !signedIn) {
    return const EmptyFitClient();
  }
  return SupabaseFitClient(Supabase.instance.client);
});

final fitBatcherProvider = Provider<FitBatcher>((ref) {
  ref.watch(fitEpochProvider);
  return FitBatcher(ref.watch(fitClientProvider));
});

final listingFitProvider = FutureProvider.family<FitResult?, String>((ref, id) {
  if (!isUuid(id)) {
    return Future<FitResult?>.value();
  }
  return ref.watch(fitBatcherProvider).listing(id);
});

final flatmateFitProvider = FutureProvider.family<FitResult?, String>((
  ref,
  id,
) {
  if (!isUuid(id)) {
    return Future<FitResult?>.value();
  }
  return ref.watch(fitBatcherProvider).flatmate(id);
});

final learnedWeightsProvider = FutureProvider<List<LearnedWeight>>((ref) async {
  ref.watch(fitEpochProvider);
  return ref.watch(fitClientProvider).learnedWeights();
});

/// The home fit for [id], or null until the first answer. While a refetch
/// runs the last score stays on screen, so cards do not flicker after a swipe.
FitResult? watchListingFit(WidgetRef ref, String id) {
  if (!isUuid(id)) {
    return null;
  }
  return ref.watch(listingFitProvider(id)).value;
}

/// The flatmate fit for [id]; keeps the last score while a refetch runs.
FitResult? watchFlatmateFit(WidgetRef ref, String id) {
  if (!isUuid(id)) {
    return null;
  }
  return ref.watch(flatmateFitProvider(id)).value;
}

/// Server scores for a provider. A home still loading is left out, not scored 0.
Map<String, int> listingScores(Ref ref, Iterable<String> ids) {
  final scores = <String, int>{};
  for (final id in ids) {
    if (!isUuid(id)) {
      continue;
    }
    final score = ref.watch(listingFitProvider(id)).value?.score;
    if (score != null) {
      scores[id] = score;
    }
  }
  return scores;
}

/// Server scores for sorting. A home still loading is left out, not scored 0.
Map<String, int> watchListingScores(WidgetRef ref, Iterable<String> ids) {
  final scores = <String, int>{};
  for (final id in ids) {
    final score = watchListingFit(ref, id)?.score;
    if (score != null) {
      scores[id] = score;
    }
  }
  return scores;
}

Map<String, int> watchFlatmateScores(WidgetRef ref, Iterable<String> ids) {
  final scores = <String, int>{};
  for (final id in ids) {
    final score = watchFlatmateFit(ref, id)?.score;
    if (score != null) {
      scores[id] = score;
    }
  }
  return scores;
}
