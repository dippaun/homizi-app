import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:homizi/core/l10n/translate.dart';
import 'package:homizi/core/routing/route_paths.dart';
import 'package:homizi/core/routing/sign_in_gate.dart';
import 'package:homizi/core/theme/homizi_colors.dart';
import 'package:homizi/features/activity/activity_chip.dart';
import 'package:homizi/features/fit/match_badge.dart';
import 'package:homizi/features/roommates/finder/finder_models.dart';
import 'package:homizi/features/roommates/finder/roommate_ask.dart';
import 'package:homizi/features/roommates/finder/roommate_deck_card.dart';
import 'package:homizi/features/session/sign_in_source.dart';
import 'package:homizi/ui/design/hz_social.dart';

/// Full-screen roommate deck: right is interested, left is skip. Both are
/// saved on the account.
class RoommateSwipeDeck extends ConsumerStatefulWidget {
  const RoommateSwipeDeck({
    required this.people,
    required this.requirements,
    required this.ask,
    required this.requirementsSaved,
    required this.noPeople,
    required this.onSkip,
    required this.onInterested,
    required this.onOpen,
    required this.onReview,
    required this.onPreferences,
    this.viewerCity = '',
    super.key,
  });

  final List<FinderPerson> people;
  final FinderRequirements requirements;
  final RoommateAsk ask;
  final bool requirementsSaved;
  final bool noPeople;
  final Future<void> Function(FinderPerson person) onSkip;
  final Future<void> Function(FinderPerson person) onInterested;
  final ValueChanged<FinderPerson> onOpen;
  final VoidCallback onReview;
  final VoidCallback onPreferences;
  final String viewerCity;

  @override
  ConsumerState<RoommateSwipeDeck> createState() => _RoommateSwipeDeckState();
}

enum _Move { skip, interested }

class _RoommateSwipeDeckState extends ConsumerState<RoommateSwipeDeck>
    with SingleTickerProviderStateMixin {
  final _focus = FocusNode();
  final _scroll = ScrollController();
  late final AnimationController _motion;
  var _dx = 0.0;
  var _dy = 0.0;
  var _busy = false;
  var _fromPhoto = false;
  var _origin = Offset.zero;

  @override
  void initState() {
    super.initState();
    _motion = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 280),
    );
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        _focus.requestFocus();
      }
    });
  }

  @override
  void didUpdateWidget(covariant RoommateSwipeDeck oldWidget) {
    super.didUpdateWidget(oldWidget);
    final previous = oldWidget.people.isEmpty
        ? null
        : oldWidget.people.first.id;
    final next = widget.people.isEmpty ? null : widget.people.first.id;
    if (previous != next && _scroll.hasClients) {
      _scroll.jumpTo(0);
    }
  }

  @override
  void dispose() {
    _motion.dispose();
    _focus.dispose();
    _scroll.dispose();
    super.dispose();
  }

  FinderPerson? get _current =>
      widget.people.isEmpty ? null : widget.people.first;

  KeyEventResult _onKey(FocusNode node, KeyEvent event) {
    if (event is! KeyDownEvent || _busy) {
      return KeyEventResult.ignored;
    }
    switch (event.logicalKey) {
      case LogicalKeyboardKey.arrowRight:
        unawaited(_commit(_Move.interested));
        return KeyEventResult.handled;
      case LogicalKeyboardKey.arrowLeft:
        unawaited(_commit(_Move.skip));
        return KeyEventResult.handled;
      default:
        return KeyEventResult.ignored;
    }
  }

  void _pointerDown(PointerDownEvent event) {
    if (_busy) {
      return;
    }
    _origin = event.position;
    _fromPhoto = false;
  }

  void _pointerMove(PointerMoveEvent event) {
    if (_busy) {
      return;
    }
    final delta = event.position - _origin;
    setState(() {
      _dx = delta.dx;
      _dy = delta.dy * 0.2;
    });
  }

  void _pointerUp(PointerUpEvent event) {
    if (_busy) {
      return;
    }
    if (_dx.abs() < 16 && _dy.abs() < 16) {
      final box = context.findRenderObject();
      final person = _current;
      var onButtons = false;
      if (box is RenderBox && box.hasSize) {
        final local = box.globalToLocal(event.position);
        onButtons = local.dy > box.size.height - 110;
      }
      if (!onButtons && person != null) {
        widget.onOpen(person);
      }
      setState(() {
        _dx = 0;
        _dy = 0;
      });
      return;
    }
    if (_dx > 110) {
      unawaited(_commit(_Move.interested));
      return;
    }
    if (_dx < -110) {
      unawaited(_commit(_Move.skip));
      return;
    }
    setState(() {
      _dx = 0;
      _dy = 0;
    });
  }

  Future<void> _commit(_Move move) async {
    final person = _current;
    if (_busy || person == null) {
      return;
    }
    setState(() => _busy = true);
    try {
      await _glide(move);
      if (!mounted) {
        return;
      }
      switch (move) {
        case _Move.skip:
          await widget.onSkip(person);
        case _Move.interested:
          await widget.onInterested(person);
      }
    } on Object catch (error, stack) {
      FlutterError.reportError(
        FlutterErrorDetails(
          exception: error,
          stack: stack,
          library: 'roommate deck',
          context: ErrorDescription('while recording a swipe'),
        ),
      );
    } finally {
      // A failed pass or like must not leave the deck locked for good.
      if (mounted) {
        setState(() {
          _dx = 0;
          _dy = 0;
          _busy = false;
          _fromPhoto = false;
        });
      }
    }
    if (!mounted) {
      return;
    }
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scroll.hasClients) {
        _scroll.jumpTo(0);
      }
      if (mounted) {
        _focus.requestFocus();
      }
    });
  }

  Future<void> _glide(_Move move) async {
    if (!mounted || MediaQuery.disableAnimationsOf(context)) {
      return;
    }
    final size = MediaQuery.sizeOf(context);
    final target = switch (move) {
      _Move.interested => Offset(size.width, 0),
      _Move.skip => Offset(-size.width, 0),
    };
    final start = Offset(_dx, _dy);
    void tick() {
      if (!mounted) {
        return;
      }
      final t = Curves.easeIn.transform(_motion.value);
      setState(() {
        _dx = start.dx + (target.dx - start.dx) * t;
        _dy = start.dy + (target.dy - start.dy) * t;
      });
    }

    _motion.addListener(tick);
    await _motion.forward(from: 0);
    _motion.removeListener(tick);
  }

  @override
  Widget build(BuildContext context) {
    final person = _current;
    return Focus(
      focusNode: _focus,
      autofocus: true,
      onKeyEvent: _onKey,
      child: person == null ? _empty(context) : _card(context, person),
    );
  }

  Widget _empty(BuildContext context) {
    // A guest sees no posts because they are signed out, not because the
    // city has none.
    if (!ref.watch(signedInProvider)) {
      return _emptyPage(
        key: const Key('roommate-guest-empty'),
        title: 'Sign in to see',
        italic: 'roommates',
        body:
            'Roommate posts and their match scores show once you sign in. Contact stays hidden until you both like each other.',
        cta: 'Sign in',
        onCta: () => context.push(
          signInGateLogin(returnTo: RoutePaths.roommate, signup: false),
        ),
      );
    }
    if (widget.noPeople) {
      return _emptyPage(
        title: 'No flatmates here',
        italic: 'yet',
        body:
            'No one in your city fits your flatmate preferences yet. Finish your profile so the right people find you first.',
        steps: const [
          ('step_photo', 'Add photos', 'Get seen more'),
          ('paid_tenant', 'Check budget', 'Room and rent'),
          ('step_rules', 'Your habits', 'Better matches'),
        ],
        cta: 'Finish my profile',
        onCta: () => context.push(RoutePaths.profile),
        footnote: 'New flatmates join every day',
      );
    }
    return _emptyPage(
      title: 'You are caught',
      italic: 'up',
      body: 'Likes wait for a mutual match. Contact stays hidden.',
      cta: 'Review again',
      onCta: widget.onReview,
    );
  }

  Widget _emptyPage({
    required String title,
    required String italic,
    required String body,
    required String cta,
    required VoidCallback onCta,
    List<(String, String, String)> steps = const [],
    String? footnote,
    Key? key,
  }) {
    return SingleChildScrollView(
      key: key,
      padding: const EdgeInsets.fromLTRB(12, 8, 12, 24),
      child: HzEmptyPage(
        art: 'glass_flatmates',
        badge: 'Same city only',
        title: title,
        italic: italic,
        body: body,
        steps: steps,
        cta: cta,
        onCta: onCta,
        footnote: footnote,
      ),
    );
  }

  Widget _card(BuildContext context, FinderPerson person) {
    const score = FinderScore(
      percent: null,
      topReasons: [],
      missing: [],
      parts: [],
    );
    final stamp = _stamp(context);
    final reasons = <String>[
      for (final line in score.topReasons)
        if (line.trim().isNotEmpty) line.trim(),
    ];
    return Stack(
      key: const Key('roommate-card'),
      clipBehavior: Clip.none,
      fit: StackFit.expand,
      children: [
        // The next person waits behind, tilted, as on the canvas deck.
        if (widget.people.length > 1)
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 4, 12, 0),
            child: Transform.rotate(
              angle: -0.044,
              child: IgnorePointer(
                child: RoommateDeckCard(
                  person: widget.people[1],
                  percent: null,
                  matchBadge: FlatmateFitBadge(
                    userId: widget.people[1].id,
                    badgeKey: Key('roommate-percent-${widget.people[1].id}'),
                  ),
                  reasons: const [],
                  quiet: true,
                  viewerCity: widget.viewerCity,
                  onOpen: () {},
                  onSkip: () {},
                  onInterested: () {},
                ),
              ),
            ),
          ),
        Listener(
          key: const Key('roommate-swipe-surface'),
          onPointerDown: _pointerDown,
          onPointerMove: _pointerMove,
          onPointerUp: _pointerUp,
          child: Transform.translate(
            offset: Offset(_dx, _dy),
            child: Transform.rotate(
              angle: (_dx / 1800).clamp(-0.12, 0.12),
              child: Stack(
                fit: StackFit.expand,
                children: [
                  RoommateDeckCard(
                    person: person,
                    percent: null,
                    matchBadge: FlatmateFitBadge(
                      userId: person.id,
                      ring: true,
                      badgeKey: Key('roommate-percent-${person.id}'),
                    ),
                    reasons: reasons,
                    viewerCity: widget.viewerCity,
                    activity: PersonActivityChip(userId: person.id),
                    onOpen: () => widget.onOpen(person),
                    onSkip: () => unawaited(_commit(_Move.skip)),
                    onInterested: () => unawaited(_commit(_Move.interested)),
                  ),
                  if (stamp != null)
                    Positioned.fill(child: IgnorePointer(child: stamp)),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget? _stamp(BuildContext context) {
    if (_fromPhoto && _dy < -20) {
      return _Stamp(
        label: homiziText(context, 'LATER'),
        color: HomiziColors.logoOrange,
        foreground: HomiziColors.ink,
        alignment: Alignment.topCenter,
        opacity: (-_dy / 110).clamp(0, 1),
      );
    }
    if (!_fromPhoto && _dx > 20) {
      return _Stamp(
        label: homiziText(context, 'LIKE'),
        color: HomiziColors.success,
        foreground: HomiziColors.onSuccess,
        alignment: Alignment.centerLeft,
        opacity: (_dx / 110).clamp(0, 1),
      );
    }
    if (!_fromPhoto && _dx < -20) {
      return _Stamp(
        label: homiziText(context, 'NOPE'),
        color: HomiziColors.error,
        foreground: HomiziColors.onError,
        alignment: Alignment.centerRight,
        opacity: (-_dx / 110).clamp(0, 1),
      );
    }
    return null;
  }
}

class _Stamp extends StatelessWidget {
  const _Stamp({
    required this.label,
    required this.color,
    required this.foreground,
    required this.alignment,
    required this.opacity,
  });

  final String label;
  final Color color;
  final Color foreground;
  final Alignment alignment;
  final double opacity;

  @override
  Widget build(BuildContext context) {
    return ColoredBox(
      color: color.withValues(alpha: 0.28 * opacity),
      child: Align(
        alignment: alignment,
        child: Padding(
          padding: const EdgeInsets.all(28),
          child: Opacity(
            opacity: opacity,
            child: DecoratedBox(
              decoration: BoxDecoration(
                color: color,
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: foreground, width: 3),
              ),
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 8,
                ),
                child: Text(
                  label,
                  style: TextStyle(
                    color: foreground,
                    fontWeight: FontWeight.w800,
                    fontSize: 22,
                    letterSpacing: 1.1,
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
