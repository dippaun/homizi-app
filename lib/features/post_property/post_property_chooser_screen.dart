import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:homizi/core/l10n/translate.dart';
import 'package:homizi/core/routing/route_paths.dart';
import 'package:homizi/core/widgets/homizi_back.dart';
import 'package:homizi/features/post_property/partner_application.dart';
import 'package:homizi/features/post_property/pg_owner_mode.dart';
import 'package:homizi/features/post_property/post_property_choice.dart';
import 'package:homizi/features/post_property/saved_post_draft.dart';
import 'package:homizi/features/roles/role_provider.dart';
import 'package:homizi/ui/kit/kit.dart';

class PostPropertyChooserScreen extends ConsumerStatefulWidget {
  const PostPropertyChooserScreen({super.key});

  @override
  ConsumerState<PostPropertyChooserScreen> createState() =>
      _PostPropertyChooserScreenState();
}

class _PostPropertyChooserScreenState
    extends ConsumerState<PostPropertyChooserScreen> {
  PostPropertyChoice? _choice;
  var _tapped = false;

  @override
  void initState() {
    super.initState();
    _choice = choiceForRole(ref.read(currentRoleProvider));
    unawaited(_showSavedChoice());
  }

  /// An unfinished listing keeps the type it was started as, so the first
  /// step shows it picked instead of asking again.
  Future<void> _showSavedChoice() async {
    final draft = await ref.read(savedPostDraftProvider.future);
    if (!mounted || _tapped || draft == null) {
      return;
    }
    final saved = postChoiceOfDraft(draft);
    if (saved != null) {
      setState(() => _choice = saved);
    }
  }

  void _pick(PostPropertyChoice choice) {
    _tapped = true;
    setState(() => _choice = choice);
  }

  Future<void> _continue() async {
    final choice = _choice;
    if (choice == null) {
      return;
    }
    if (choice == PostPropertyChoice.pg) {
      await ref.read(pgOwnerModeProvider.notifier).enable();
    }
    if (!mounted) {
      return;
    }
    final path = switch (choice) {
      PostPropertyChoice.owner => RoutePaths.postOwner,
      // A broker who already applied posts a listing. Sending them back to
      // the partner form looped them through the application again.
      PostPropertyChoice.partner =>
        _partnerReady()
            ? '${RoutePaths.postOwner}?broker=1'
            : RoutePaths.postPartner,
      PostPropertyChoice.shared => RoutePaths.postShared,
      PostPropertyChoice.pg => '${RoutePaths.postPg}?list=1',
    };
    unawaited(context.push(path));
  }

  bool _partnerReady() {
    if (ref.read(currentRoleProvider) == HomiziRole.broker) {
      return true;
    }
    final application = ref.read(partnerApplicationProvider);
    return application.savedOnServer ||
        application.applicationId.trim().isNotEmpty;
  }

  @override
  Widget build(BuildContext context) {
    final tenant = ref.watch(currentRoleProvider) == HomiziRole.tenant;
    return HandoffScaffold(
      scaffoldKey: const Key('post-property-chooser'),
      bar: HandoffBar(
        title: 'List a property',
        onBack: () => HomiziBackButton.leave(context),
        backKey: const Key('post-property-back'),
        trailing: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              '1 of 4',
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
        child: HandoffCta(
          buttonKey: const Key('post-property-continue'),
          label: 'Continue',
          onPressed: _choice == null ? null : () => unawaited(_continue()),
        ),
      ),
      body: HandoffPage(
        children: [
          Text(
            homiziText(context, 'What do you want to list?'),
            style: handoffHeadline.copyWith(fontSize: 23),
          ),
          if (tenant)
            _ChoiceCard(
              cardKey: const Key('post-choice-requirement'),
              icon: Icons.search,
              meaning: IconTileMeaning.home,
              title: 'Looking for a place',
              description:
                  'Tell owners the city, budget, and move-in you already chose.',
              selected: false,
              onTap: () =>
                  context.push('${RoutePaths.requirement}?kind=tenant'),
            ),
          if (!tenant)
            _ChoiceCard(
              cardKey: const Key('post-choice-owner'),
              icon: Icons.home_outlined,
              meaning: IconTileMeaning.home,
              title: 'Post as Owner',
              description: 'Whole home. 1RK to 4BHK, rent the full flat.',
              selected: _choice == PostPropertyChoice.owner,
              onTap: () => _pick(PostPropertyChoice.owner),
            ),
          if (!tenant)
            _ChoiceCard(
              cardKey: const Key('post-choice-partner'),
              icon: Icons.apartment_outlined,
              meaning: IconTileMeaning.location,
              title: 'Post as Property Partner',
              description:
                  'List properties on behalf of a builder, developer or real-estate agency.',
              selected: _choice == PostPropertyChoice.partner,
              onTap: () => _pick(PostPropertyChoice.partner),
            ),
          _ChoiceCard(
            cardKey: const Key('post-choice-shared'),
            icon: Icons.groups_outlined,
            meaning: IconTileMeaning.people,
            title: 'Post as Shared Room / Full House',
            description: 'A room in my home. I live here and want a flatmate.',
            selected: _choice == PostPropertyChoice.shared,
            onTap: () => _pick(PostPropertyChoice.shared),
          ),
          _ChoiceCard(
            cardKey: const Key('post-choice-pg'),
            icon: Icons.bedroom_parent_outlined,
            meaning: IconTileMeaning.home,
            title: 'Post as PG Owner',
            description: 'PG or hostel. Beds, meals and rules.',
            selected: _choice == PostPropertyChoice.pg,
            onTap: () => _pick(PostPropertyChoice.pg),
          ),
          const HandoffBanner(
            text:
                'Your name, mobile and ID come from your profile. Nothing to type again.',
            tone: HandoffTone.success,
            icon: Icons.verified_user_outlined,
          ),
        ],
      ),
    );
  }
}

class _ChoiceCard extends StatelessWidget {
  const _ChoiceCard({
    required this.cardKey,
    required this.icon,
    required this.meaning,
    required this.title,
    required this.description,
    required this.selected,
    required this.onTap,
  });

  final Key cardKey;
  final IconData icon;
  final IconTileMeaning meaning;
  final String title;
  final String description;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return HandoffChoice(
      choiceKey: cardKey,
      title: homiziText(context, title),
      subtitle: homiziText(context, description),
      selected: selected,
      onTap: onTap,
      leading: IconTile(icon: icon, meaning: meaning, label: title),
    );
  }
}
