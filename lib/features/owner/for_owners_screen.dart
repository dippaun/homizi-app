import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:homizi/core/l10n/translate.dart';
import 'package:homizi/core/routing/route_paths.dart';
import 'package:homizi/core/widgets/homizi_back.dart';
import 'package:homizi/features/owner/owner_dashboard_screen.dart';
import 'package:homizi/ui/design/hz.dart';
import 'package:homizi/ui/design/hz_social.dart';

/// "For owners": the canvas page that explains HOMIZI to an owner.
class ForOwnersScreen extends ConsumerWidget {
  const ForOwnersScreen({super.key});

  static const _perks = <(String, String)>[
    ('scene_verified', 'Verified tenants'),
    ('scene_chat', 'No spam calls'),
    ('fee_none', 'Free to list'),
  ];

  static const _features = <(String, String, String)>[
    (
      'am_biometric',
      'Every tenant is verified',
      'ID-checked before they can message you',
    ),
    (
      'am_security',
      'Your number stays private',
      'Share only with people you choose',
    ),
    (
      'glass_flatmates_men',
      'Tenants matched by Fit',
      'Budget, lifestyle and commute, checked for you',
    ),
    ('glass_room', 'Free to list', 'No brokerage from you'),
  ];

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final listings = ref.watch(ownerListingsProvider);
    final hasDraft = listings.maybeWhen(
      data: (rows) => rows.any((row) => row.chip == 'draft'),
      orElse: () => false,
    );
    final top = MediaQuery.paddingOf(context).top;
    final bottom = MediaQuery.paddingOf(context).bottom;
    return Scaffold(
      key: const Key('for-owners-screen'),
      backgroundColor: Colors.white,
      body: Stack(
        children: [
          ListView(
            padding: EdgeInsets.only(bottom: 150 + bottom),
            children: [
              _Hero(top: top),
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 14, 20, 0),
                child: Wrap(
                  alignment: WrapAlignment.center,
                  spacing: 16,
                  runSpacing: 8,
                  children: [
                    for (final perk in _perks)
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          HzArt(perk.$1, size: 22),
                          const SizedBox(width: 6),
                          Text(
                            homiziText(context, perk.$2),
                            style: const TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                              color: Color(0xFFB3330F),
                            ),
                          ),
                        ],
                      ),
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 24, 20, 0),
                child: Column(
                  children: [
                    for (var i = 0; i < _features.length; i += 2)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 22),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Expanded(child: _Feature(row: _features[i])),
                            const SizedBox(width: 14),
                            Expanded(
                              child: i + 1 < _features.length
                                  ? _Feature(row: _features[i + 1])
                                  : const SizedBox.shrink(),
                            ),
                          ],
                        ),
                      ),
                  ],
                ),
              ),
              Center(
                child: TextButton(
                  key: const Key('for-owners-dashboard'),
                  onPressed: () => context.push(RoutePaths.ownerDashboard),
                  child: Text(
                    homiziText(context, 'My listings'),
                    style: const TextStyle(
                      fontFamily: 'PlusJakartaSans',
                      fontWeight: FontWeight.w700,
                      fontSize: 14,
                      color: Hz.accent,
                    ),
                  ),
                ),
              ),
            ],
          ),
          Positioned(
            left: 0,
            right: 0,
            bottom: 0,
            child: DecoratedBox(
              decoration: const BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [Color(0x00FFFFFF), Colors.white],
                  stops: [0, 0.3],
                ),
              ),
              child: Padding(
                padding: EdgeInsets.fromLTRB(20, 14, 20, 20 + bottom),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    HzCta(
                      buttonKey: const Key('for-owners-start'),
                      label: 'List my property',
                      onPressed: () => context.push(RoutePaths.postProperty),
                    ),
                    if (hasDraft) ...[
                      const SizedBox(height: 10),
                      _OutlineButton(
                        buttonKey: const Key('for-owners-resume'),
                        label: 'Continue your draft',
                        onPressed: () => context.push(RoutePaths.listingEditor),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _Hero extends StatelessWidget {
  const _Hero({required this.top});

  final double top;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 410 + top * 0.4,
      child: ClipPath(
        clipper: _WaveClipper(),
        child: Stack(
          fit: StackFit.expand,
          children: [
            const DecoratedBox(
              decoration: BoxDecoration(
                gradient: RadialGradient(
                  center: Alignment(0.4, -0.24),
                  radius: 0.9,
                  colors: [Colors.white, Color(0xFFFFF1E7), Color(0xFFFDE2D3)],
                  stops: [0, 0.55, 1],
                ),
              ),
            ),
            Image.asset(
              'assets/images/home/hero_owners_society.webp',
              fit: BoxFit.cover,
              alignment: const Alignment(-1, -0.2),
              excludeFromSemantics: true,
              errorBuilder: (_, _, _) => const SizedBox.shrink(),
            ),
            Positioned(
              top: top + 8,
              left: 20,
              child: HzBackButton(
                onPressed: () => HomiziBackButton.leave(context),
              ),
            ),
            Positioned(
              top: top + 62,
              left: 20,
              child: Container(
                height: 30,
                padding: const EdgeInsets.symmetric(horizontal: 12),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.94),
                  borderRadius: BorderRadius.circular(99),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      width: 8,
                      height: 8,
                      decoration: const BoxDecoration(
                        color: Hz.orange,
                        shape: BoxShape.circle,
                      ),
                    ),
                    const SizedBox(width: 7),
                    Text(
                      homiziText(context, 'Tenants searching now'),
                      style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        color: Hz.ink,
                      ),
                    ),
                  ],
                ),
              ),
            ),
            Positioned(
              left: 20,
              right: 20,
              bottom: 60,
              child: Text(
                homiziText(
                  context,
                  'Rent to verified tenants, without the spam calls',
                ),
                textAlign: TextAlign.center,
                style: Hz.display.copyWith(
                  fontSize: 26,
                  height: 1.15,
                  shadows: const [
                    Shadow(color: Color(0xD9FFFFFF), blurRadius: 12),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Feature extends StatelessWidget {
  const _Feature({required this.row});

  final (String, String, String) row;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        SizedBox(
          height: 76,
          child: Stack(
            alignment: Alignment.bottomCenter,
            clipBehavior: Clip.none,
            children: [
              Positioned(
                bottom: -6,
                child: Container(
                  width: 64,
                  height: 8,
                  decoration: BoxDecoration(
                    color: const Color(0x1A172033),
                    borderRadius: BorderRadius.circular(32),
                  ),
                ),
              ),
              HzArt(row.$1, size: 72),
            ],
          ),
        ),
        const SizedBox(height: 14),
        Text(
          homiziText(context, row.$2),
          textAlign: TextAlign.center,
          style: const TextStyle(
            fontFamily: 'PlusJakartaSans',
            fontWeight: FontWeight.w800,
            fontSize: 13.5,
            height: 1.25,
            color: Hz.ink,
          ),
        ),
        const SizedBox(height: 4),
        ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 150),
          child: Text(
            homiziText(context, row.$3),
            textAlign: TextAlign.center,
            style: const TextStyle(
              fontSize: 11.5,
              height: 1.35,
              fontWeight: FontWeight.w500,
              color: Hz.muted,
            ),
          ),
        ),
      ],
    );
  }
}

class _OutlineButton extends StatelessWidget {
  const _OutlineButton({
    required this.buttonKey,
    required this.label,
    required this.onPressed,
  });

  final Key buttonKey;
  final String label;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.white,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: const BorderSide(color: Hz.line, width: 1.5),
      ),
      child: InkWell(
        key: buttonKey,
        borderRadius: BorderRadius.circular(16),
        onTap: onPressed,
        child: SizedBox(
          height: 54,
          child: Center(
            child: Text(
              homiziText(context, label),
              style: const TextStyle(
                fontFamily: 'PlusJakartaSans',
                fontSize: 16,
                fontWeight: FontWeight.w700,
                color: Hz.ink,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// The white wave at the foot of the hero.
class _WaveClipper extends CustomClipper<Path> {
  @override
  Path getClip(Size size) {
    final w = size.width;
    final h = size.height;
    final path = Path()
      ..lineTo(0, h - 26)
      ..quadraticBezierTo(w * 0.25, h - 50, w * 0.5, h - 26)
      ..quadraticBezierTo(w * 0.75, h - 2, w, h - 26)
      ..lineTo(w, 0)
      ..close();
    return path;
  }

  @override
  bool shouldReclip(covariant CustomClipper<Path> oldClipper) => false;
}
