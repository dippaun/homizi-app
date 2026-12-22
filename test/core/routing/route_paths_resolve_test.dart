import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:homizi/core/routing/app_router.dart';
import 'package:homizi/core/routing/route_paths.dart';
import 'package:homizi/features/session/session_controller.dart';
import 'package:homizi/features/session/session_state.dart';

class _SignedOut extends SessionController {
  @override
  SessionState build() {
    return const SessionState(
      phase: SessionPhase.signedOut,
      policyVersion: '2026-10-11-draft',
    );
  }
}

/// Every `static const x = '/...'` in route_paths.dart.
List<String> _routePathConstants() {
  final source = File('lib/core/routing/route_paths.dart').readAsStringSync();
  return [
    for (final m in RegExp(
      r"static const \w+ = '(/[^'$]*)';",
    ).allMatches(source))
      m.group(1)!,
  ];
}

/// Every plain '/owner/..', '/broker/..', '/pg/..', '/host/..' or
/// '/partner/..' string literal in lib (no interpolation).
Set<String> _hardCodedPaths() {
  final found = <String>{};
  final pattern = RegExp(r"'(/(?:owner|broker|pg|host|partner)(?:/[\w-]+)*)'");
  for (final entity in Directory('lib').listSync(recursive: true)) {
    if (entity is! File || !entity.path.endsWith('.dart')) {
      continue;
    }
    for (final m in pattern.allMatches(entity.readAsStringSync())) {
      found.add(m.group(1)!);
    }
  }
  return found;
}

/// Constants kept for old sign-in allow-lists but never opened: the match
/// pages were folded into the swipe deck and /plans only has /plans/:kind.
/// Nothing in lib navigates to them (checked below).
const _unrouted = {
  RoutePaths.intelligentMatch,
  RoutePaths.matchPriorities,
  RoutePaths.matchPrioritiesSaved,
  RoutePaths.matchFeed,
  RoutePaths.matchCommute,
  RoutePaths.matchCommuteSaved,
  RoutePaths.matchSignalsReset,
  RoutePaths.plans,
};

void main() {
  testWidgets('every route path and hard-coded path resolves in the router', (
    tester,
  ) async {
    final container = ProviderContainer(
      overrides: [sessionProvider.overrideWith(_SignedOut.new)],
    );
    addTearDown(container.dispose);
    final config = container.read(routerProvider).configuration;

    final paths = {
      ..._routePathConstants(),
      ..._hardCodedPaths(),
    }.difference(_unrouted);
    expect(paths, contains(RoutePaths.brokerRegister));
    final missing = <String>[
      for (final path in paths)
        if (config.findMatch(Uri.parse(path)).isError) path,
    ];
    expect(missing, isEmpty, reason: 'No route for: ${missing.join(', ')}');
  });

  test('unrouted constants are never navigated to', () {
    final names = {
      'intelligentMatch',
      'matchPriorities',
      'matchPrioritiesSaved',
      'matchFeed',
      'matchCommute',
      'matchCommuteSaved',
      'matchSignalsReset',
      'plans',
    };
    final nav = RegExp(
      r'(?:push|go|pushReplacement|replace)(?:Named)?\(\s*RoutePaths\.(\w+)\b(?!\})',
    );
    for (final entity in Directory('lib').listSync(recursive: true)) {
      if (entity is! File || !entity.path.endsWith('.dart')) {
        continue;
      }
      for (final m in nav.allMatches(entity.readAsStringSync())) {
        expect(
          names.contains(m.group(1)),
          isFalse,
          reason: '${entity.path} opens RoutePaths.${m.group(1)}',
        );
      }
    }
  });

  testWidgets('old broker and owner links resolve (QA bugs 2 and 3)', (
    tester,
  ) async {
    final container = ProviderContainer(
      overrides: [sessionProvider.overrideWith(_SignedOut.new)],
    );
    addTearDown(container.dispose);
    final config = container.read(routerProvider).configuration;
    for (final path in const [
      '/broker/profile',
      '/owner/requests',
      '/owner/inquiries',
    ]) {
      expect(config.findMatch(Uri.parse(path)).isError, isFalse, reason: path);
    }
  });
}
