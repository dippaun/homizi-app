import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:homizi/core/backend/registration_repository.dart';
import 'package:homizi/core/l10n/translate.dart';
import 'package:homizi/core/routing/route_paths.dart';
import 'package:homizi/core/theme/homizi_colors.dart';
import 'package:homizi/features/registration/registration_plan.dart';
import 'package:homizi/features/roles/flatmate_mode.dart';
import 'package:homizi/features/roles/role_provider.dart';
import 'package:homizi/features/roles/spec_role_flow.dart';
import 'package:homizi/features/session/sign_in_source.dart';
import 'package:homizi/features/shared_home/shared_home_widgets.dart';
import 'package:homizi/ui/kit/homizi_sheet.dart';
import 'package:homizi/ui/kit/kit_choice.dart';

const _homeOptions = <KitOption<String>>[
  KitOption(
    value: 'entire_home',
    label: 'A whole home',
    icon: Icons.home_outlined,
    key: Key('flat-search-type-entire_home'),
  ),
  KitOption(
    value: 'private_room',
    label: 'A private room',
    icon: Icons.bed_outlined,
    key: Key('flat-search-type-private_room'),
  ),
  KitOption(
    value: 'shared_room',
    label: 'A shared room',
    icon: Icons.meeting_room_outlined,
    key: Key('flat-search-type-shared_room'),
  ),
  KitOption(
    value: 'pg',
    label: 'A PG',
    icon: Icons.apartment_outlined,
    key: Key('flat-search-type-pg'),
  ),
];

/// "Search for flats too". Shown on the Roommate page to a person who looks
/// only for a flatmate. Tapping it asks "Do you want to search for flats
/// too?". No changes nothing. Yes asks which homes, saves them next to
/// "flatmate", and opens the existing question steps for the flat
/// requirements, which end on the confirmation screen. After that the home
/// search shows next to the Roommate page.
class AlsoSearchFlatsCard extends ConsumerStatefulWidget {
  const AlsoSearchFlatsCard({super.key});

  @override
  ConsumerState<AlsoSearchFlatsCard> createState() =>
      _AlsoSearchFlatsCardState();
}

class _AlsoSearchFlatsCardState extends ConsumerState<AlsoSearchFlatsCard> {
  var _busy = false;

  void _say(String message) {
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _ask() async {
    final yes = await showDialog<bool>(
      context: context,
      builder: (dialog) => AlertDialog(
        key: const Key('also-search-flats-dialog'),
        title: Text(homiziText(dialog, 'Do you want to search for flats too?')),
        actions: [
          TextButton(
            key: const Key('also-search-flats-no'),
            onPressed: () => Navigator.of(dialog).pop(false),
            child: Text(homiziText(dialog, 'No')),
          ),
          TextButton(
            key: const Key('also-search-flats-yes'),
            onPressed: () => Navigator.of(dialog).pop(true),
            child: Text(homiziText(dialog, 'Yes')),
          ),
        ],
      ),
    );
    if (yes != true || !mounted) {
      return;
    }
    final picked = await showHomiziSheet<Set<String>>(
      context: context,
      isScrollControlled: true,
      backgroundColor: HomiziColors.white,
      builder: (_) => const _HomeTypeSheet(),
    );
    if (picked == null || picked.isEmpty || !mounted) {
      return;
    }
    setState(() => _busy = true);
    try {
      await RegistrationRepository.saveFlatSearch(picked.toList());
      ref
        ..invalidate(ownLookingForProvider)
        ..invalidate(flatmateSearchAnswerProvider);
      // The flat questions that are still open, asked by the existing steps.
      final raw = await RegistrationRepository.plan('tenant', refresh: true);
      final open = raw != null && !registrationPlanFromJson(raw).finished;
      if (!mounted) {
        return;
      }
      setState(() => _busy = false);
      if (open) {
        await context.push(
          '${RoutePaths.registerPlan}?role=tenant&after=flats',
        );
      } else {
        context.go('${RoutePaths.registerFinish}?ready=1');
      }
    } on RegistrationSaveException catch (error) {
      if (mounted) {
        _say(error.message);
      }
    } finally {
      if (mounted && _busy) {
        setState(() => _busy = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    if (!ref.watch(signedInProvider)) {
      return const SizedBox.shrink();
    }
    final role = ref.watch(currentRoleProvider);
    if (role != null &&
        role != HomiziRole.tenant &&
        role != HomiziRole.roommate) {
      return const SizedBox.shrink();
    }
    // Only a person who looks for a flatmate and nothing else.
    if (!specFlatmateSearch(ref.watch(ownLookingForProvider).asData?.value)) {
      return const SizedBox.shrink();
    }
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
      child: Material(
        key: const Key('also-search-flats-card'),
        color: HomiziColors.accentWash,
        borderRadius: BorderRadius.circular(16),
        child: InkWell(
          key: const Key('also-search-flats-open'),
          borderRadius: BorderRadius.circular(16),
          onTap: _busy ? null : () => unawaited(_ask()),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
            child: Row(
              children: [
                const Icon(Icons.home_outlined, color: HomiziColors.logoOrange),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    homiziText(context, 'Search for flats too'),
                    style: const TextStyle(
                      color: HomiziColors.ink,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
                const Icon(Icons.chevron_right, color: HomiziColors.ink),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Which homes to search for. Nothing is picked to begin with.
class _HomeTypeSheet extends StatefulWidget {
  const _HomeTypeSheet();

  @override
  State<_HomeTypeSheet> createState() => _HomeTypeSheetState();
}

class _HomeTypeSheetState extends State<_HomeTypeSheet> {
  var _picked = <String>{};

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: Padding(
        padding: EdgeInsets.fromLTRB(
          20,
          20,
          20,
          20 + MediaQuery.viewInsetsOf(context).bottom,
        ),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              KitMultiChoice(
                label: 'What kind of home are you looking for?',
                options: _homeOptions,
                selected: _picked,
                onChanged: (next) => setState(() => _picked = next),
              ),
              ShGradientButton(
                buttonKey: const Key('also-search-flats-confirm'),
                label: 'Continue',
                onPressed: _picked.isEmpty
                    ? null
                    : () => Navigator.of(context).pop(_picked),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
