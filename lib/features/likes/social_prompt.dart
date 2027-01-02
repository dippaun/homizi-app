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
import 'package:homizi/ui/kit/homizi_confirm_dialog.dart';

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
) async {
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
  // The DialogLogout.dc.html card: the person's photo or initials, a title
  // with one orange italic word, one line, Message and View.
  final leading = prompt.match
      ? Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            const _YouCircle(),
            Transform.translate(
              offset: const Offset(-14, 0),
              child: _Ring(
                child: PersonPhoto(
                  name: prompt.personName,
                  photoRef: prompt.photoRef,
                  diameter: 72,
                ),
              ),
            ),
          ],
        )
      : _Ring(
          child: PersonPhoto(
            name: prompt.personName,
            photoRef: prompt.photoRef,
            diameter: 80,
          ),
        );
  final message = await showDialog<bool>(
    context: context,
    barrierColor: homiziDialogBarrier,
    builder: (dialogContext) => HomiziConfirmDialog(
      key: Key(prompt.match ? 'match-popup' : 'interest-popup'),
      icon: Icons.favorite_rounded,
      leading: leading,
      title: title,
      italic: prompt.match ? 'match' : 'interested',
      body: detail,
      confirmLabel: 'Message',
      cancelLabel: 'View',
      confirmKey: const Key('social-prompt-message'),
      cancelKey: const Key('social-prompt-view'),
    ),
  );
  if (message == null) {
    return;
  }
  final nav = homiziNavigatorKey.currentContext;
  if (nav == null || !nav.mounted) {
    return;
  }
  if (!message) {
    if (!prompt.match && listingId.isNotEmpty) {
      unawaited(GoRouter.of(nav).push(RoutePaths.listing(listingId)));
      return;
    }
    unawaited(
      GoRouter.of(nav).push(RoutePaths.roommatePerson(prompt.personId)),
    );
    return;
  }
  await openProfileChat(
    nav,
    ref,
    otherUserId: prompt.personId,
    name: prompt.personName,
    avatarUrl: prompt.photoRef,
    listingId: prompt.listingId,
    listingTitle: prompt.listingTitle,
    profilePath: RoutePaths.roommatePerson(prompt.personId),
  );
}

/// White ring round a photo, as on the canvas match avatars.
class _Ring extends StatelessWidget {
  const _Ring({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(3),
      decoration: const BoxDecoration(
        color: HomiziColors.white,
        shape: BoxShape.circle,
        boxShadow: [
          BoxShadow(
            color: Color(0x24172033),
            blurRadius: 14,
            offset: Offset(0, 6),
          ),
        ],
      ),
      child: child,
    );
  }
}

/// The "You" initials circle of the canvas match card.
class _YouCircle extends StatelessWidget {
  const _YouCircle();

  @override
  Widget build(BuildContext context) {
    return _Ring(
      child: Container(
        width: 72,
        height: 72,
        alignment: Alignment.center,
        decoration: const BoxDecoration(
          shape: BoxShape.circle,
          gradient: RadialGradient(
            center: Alignment(-0.36, -0.48),
            colors: [HomiziColors.white, Color(0xFFFFE4D6), Color(0xFFF3E6DE)],
            stops: [0, 0.7, 1],
          ),
        ),
        child: Text(
          homiziText(context, 'You'),
          style: const TextStyle(
            fontFamily: 'PlusJakartaSans',
            fontWeight: FontWeight.w800,
            fontSize: 18,
            color: HomiziColors.ink,
          ),
        ),
      ),
    );
  }
}
