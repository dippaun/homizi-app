import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:homizi/core/l10n/translate.dart';
import 'package:homizi/core/routing/app_router.dart';
import 'package:homizi/core/routing/route_paths.dart';
import 'package:homizi/core/theme/homizi_colors.dart';
import 'package:homizi/core/widgets/listing_widgets.dart';
import 'package:homizi/features/chat/open_profile_chat.dart';
import 'package:homizi/ui/kit/homizi_animation.dart';

/// In-app notice for a new interest or a new match.
class SocialPrompt {
  const SocialPrompt({
    required this.dedupeKey,
    required this.match,
    required this.personId,
    required this.personName,
    this.photoRef,
    this.listingId,
    this.listingTitle,
  });

  final String dedupeKey;
  final bool match;
  final String personId;
  final String personName;
  final String? photoRef;
  final String? listingId;
  final String? listingTitle;
}

class SocialPromptController extends Notifier<SocialPrompt?> {
  final List<SocialPrompt> _queue = [];
  final Set<String> _seen = {};

  @override
  SocialPrompt? build() => null;

  void offer(SocialPrompt prompt) {
    if (prompt.personId.isEmpty || !_seen.add(prompt.dedupeKey)) {
      return;
    }
    if (state == null) {
      state = prompt;
      return;
    }
    _queue.add(prompt);
  }

  void dismiss() {
    state = _queue.isEmpty ? null : _queue.removeAt(0);
  }
}

final socialPromptProvider =
    NotifierProvider<SocialPromptController, SocialPrompt?>(
      SocialPromptController.new,
    );

/// Shows the interest or match dialog on the root navigator.
class SocialPromptHost extends ConsumerStatefulWidget {
  const SocialPromptHost({required this.child, super.key});

  final Widget child;

  @override
  ConsumerState<SocialPromptHost> createState() => _SocialPromptHostState();
}

class _SocialPromptHostState extends ConsumerState<SocialPromptHost> {
  var _open = false;

  @override
  Widget build(BuildContext context) {
    ref.listen<SocialPrompt?>(socialPromptProvider, (previous, next) {
      if (next != null) {
        _schedule(next);
      }
    });
    final current = ref.watch(socialPromptProvider);
    if (current != null) {
      _schedule(current);
    }
    return widget.child;
  }

  void _schedule(SocialPrompt prompt) {
    if (_open) {
      return;
    }
    _open = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) {
        _open = false;
        return;
      }
      final nav = homiziNavigatorKey.currentContext;
      if (nav == null) {
        _open = false;
        return;
      }
      showSocialPrompt(nav, ref, prompt).whenComplete(() {
        _open = false;
        if (mounted) {
          ref.read(socialPromptProvider.notifier).dismiss();
        }
      });
    });
  }
}

Future<void> showSocialPrompt(
  BuildContext context,
  WidgetRef ref,
  SocialPrompt prompt,
) {
  if (prompt.match) {
    unawaited(playHomiziAnimation(context, HomiziAnim.itsAMatch, size: 280));
  }
  final listingId = prompt.listingId?.trim() ?? '';
  final listing = prompt.listingTitle?.trim() ?? '';
  final title = prompt.match
      ? "It's a match"
      : listingId.isEmpty
      ? '${prompt.personName} is interested in you'
      : '${prompt.personName} is interested';
  final detail = prompt.match
      ? 'You and ${prompt.personName} liked each other.'
      : listingId.isEmpty
      ? 'They liked your profile.'
      : 'They are interested in ${listing.isEmpty ? 'your listing' : listing}.';
  return showDialog<void>(
    context: context,
    builder: (dialogContext) {
      return AlertDialog(
        key: Key(prompt.match ? 'match-popup' : 'interest-popup'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            PersonPhoto(
              name: prompt.personName,
              photoRef: prompt.photoRef,
              diameter: 72,
            ),
            const SizedBox(height: 12),
            Text(
              homiziText(dialogContext, title),
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontWeight: FontWeight.w800,
                fontSize: 18,
                color: HomiziColors.ink,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              homiziText(dialogContext, detail),
              textAlign: TextAlign.center,
              style: const TextStyle(color: HomiziColors.muted),
            ),
          ],
        ),
        actions: [
          TextButton(
            key: const Key('social-prompt-view'),
            onPressed: () {
              Navigator.of(dialogContext).pop();
              final nav = homiziNavigatorKey.currentContext;
              if (nav == null) {
                return;
              }
              if (!prompt.match && listingId.isNotEmpty) {
                GoRouter.of(nav).push(RoutePaths.listing(listingId));
                return;
              }
              GoRouter.of(nav).push(RoutePaths.roommatePerson(prompt.personId));
            },
            child: Text(homiziText(dialogContext, 'View')),
          ),
          FilledButton(
            key: const Key('social-prompt-message'),
            onPressed: () {
              Navigator.of(dialogContext).pop();
              final nav = homiziNavigatorKey.currentContext;
              if (nav == null) {
                return;
              }
              openProfileChat(
                nav,
                ref,
                otherUserId: prompt.personId,
                name: prompt.personName,
                avatarUrl: prompt.photoRef,
                listingId: prompt.listingId,
                listingTitle: prompt.listingTitle,
                profilePath: RoutePaths.roommatePerson(prompt.personId),
              );
            },
            child: Text(homiziText(dialogContext, 'Message')),
          ),
        ],
      );
    },
  );
}
