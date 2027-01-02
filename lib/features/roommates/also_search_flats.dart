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
import 'package:homizi/ui/design/hz.dart';
import 'package:homizi/ui/design/hz_filters.dart';
import 'package:homizi/ui/kit/homizi_confirm_dialog.dart';
import 'package:homizi/ui/kit/homizi_sheet.dart';

/// The four homes, each with its HOMIZI picture.
const _homeOptions = <(String, String, String)>[
  ('entire_home', 'home_flat', 'A whole home'),
  ('private_room', 'home_room', 'A private room'),
  ('shared_room', 'home_shared_room', 'A shared room'),
  ('pg', 'home_pg', 'A PG'),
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
      builder: (dialog) => const HomiziConfirmDialog(
        key: Key('also-search-flats-dialog'),
        icon: Icons.home_rounded,
        art: 'home_flat',
        title: 'Do you want to search for flats too?',
        italic: 'flats',
        body:
            'Homes in your city show up next to your flatmate matches. '
            'Your flatmate search stays as it is.',
        confirmLabel: 'Yes',
        cancelLabel: 'No',
        confirmKey: Key('also-search-flats-yes'),
        cancelKey: Key('also-search-flats-no'),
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
    // The canvas row card: a HOMIZI picture, a bold line and a chevron.
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
      child: Container(
        key: const Key('also-search-flats-card'),
        decoration: Hz.card(radius: 18),
        child: Material(
          color: HomiziColors.clear,
          child: InkWell(
            key: const Key('also-search-flats-open'),
            borderRadius: BorderRadius.circular(18),
            onTap: _busy ? null : () => unawaited(_ask()),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
              child: Row(
                children: [
                  const HzArt('home_flat', size: 44),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      homiziText(context, 'Search for flats too'),
                      style: Hz.display.copyWith(fontSize: 15),
                    ),
                  ),
                  const Icon(Icons.chevron_right_rounded, color: Hz.muted),
                ],
              ),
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

  void _toggle(String value) {
    setState(() {
      _picked = {..._picked};
      if (!_picked.remove(value)) {
        _picked.add(value);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    // Canvas sheet: the question with its italic word, one line, the home
    // pictures (tick the ones you want), then Continue.
    return SafeArea(
      child: Padding(
        padding: EdgeInsets.fromLTRB(
          20,
          12,
          20,
          20 + MediaQuery.viewInsetsOf(context).bottom,
        ),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Center(
                child: Container(
                  width: 40,
                  height: 4,
                  decoration: BoxDecoration(
                    color: Hz.line,
                    borderRadius: BorderRadius.circular(4),
                  ),
                ),
              ),
              const SizedBox(height: 16),
              Text.rich(
                TextSpan(
                  children: [
                    TextSpan(text: '${homiziText(context, 'What kind of')} '),
                    TextSpan(
                      text: homiziText(context, 'home'),
                      style: Hz.serif.copyWith(fontSize: 23),
                    ),
                    TextSpan(
                      text: ' ${homiziText(context, 'are you looking for?')}',
                    ),
                  ],
                ),
                style: Hz.display.copyWith(fontSize: 21),
              ),
              const SizedBox(height: 6),
              Text(
                homiziText(context, 'Pick one or more.'),
                style: const TextStyle(fontSize: 14, color: Hz.muted),
              ),
              const SizedBox(height: 18),
              Row(
                children: [
                  for (final (value, art, label) in _homeOptions)
                    Expanded(
                      child: HzArtPick(
                        pickKey: Key('flat-search-type-$value'),
                        art: art,
                        label: label,
                        selected: _picked.contains(value),
                        tick: true,
                        onTap: () => _toggle(value),
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 22),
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
