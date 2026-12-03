import 'package:flutter/material.dart';
import 'package:homizi/core/theme/homizi_colors.dart';
import 'package:homizi/ui/kit/handoff_widgets.dart';

/// Maps an existing icon to a handoff gradient tile.
IconTileMeaning iconMeaning(IconData icon) {
  if (icon == Icons.chat_bubble_outline ||
      icon == Icons.forum_outlined ||
      icon == Icons.description_outlined ||
      icon == Icons.receipt_long_outlined) {
    return IconTileMeaning.chat;
  }
  if (icon == Icons.verified ||
      icon == Icons.verified_outlined ||
      icon == Icons.verified_user_outlined ||
      icon == Icons.shield_outlined ||
      icon == Icons.health_and_safety_outlined ||
      icon == Icons.lock_outline ||
      icon == Icons.privacy_tip_outlined) {
    return IconTileMeaning.safety;
  }
  if (icon == Icons.favorite ||
      icon == Icons.favorite_border ||
      icon == Icons.bookmark ||
      icon == Icons.bookmark_border ||
      icon == Icons.handshake_outlined) {
    return IconTileMeaning.likes;
  }
  if (icon == Icons.notifications_none ||
      icon == Icons.notifications_outlined ||
      icon == Icons.star_outline ||
      icon == Icons.warning_amber_outlined) {
    return IconTileMeaning.alerts;
  }
  if (icon == Icons.payments_outlined ||
      icon == Icons.account_balance_wallet_outlined ||
      icon == Icons.savings_outlined ||
      icon == Icons.calculate_outlined) {
    return IconTileMeaning.money;
  }
  if (icon == Icons.place_outlined ||
      icon == Icons.location_on_outlined ||
      icon == Icons.map_outlined ||
      icon == Icons.work_outline) {
    return IconTileMeaning.location;
  }
  if (icon == Icons.groups_outlined ||
      icon == Icons.person_outline ||
      icon == Icons.badge_outlined ||
      icon == Icons.alternate_email) {
    return IconTileMeaning.people;
  }
  return IconTileMeaning.home;
}

/// White handoff card with a staggered fade-up.
class HandoffCard extends StatelessWidget {
  const HandoffCard({
    required this.child,
    this.index = 0,
    this.padding = const EdgeInsets.all(14),
    this.onTap,
    super.key,
  });

  final Widget child;
  final int index;
  final EdgeInsets padding;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final radius = BorderRadius.circular(16);
    return FadeUp(
      delay: Duration(milliseconds: 60 * index.clamp(0, 5)),
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: HomiziColors.white,
          borderRadius: radius,
          border: Border.all(color: HomiziColors.line),
          boxShadow: const [
            BoxShadow(
              color: Color(0x0A171A21),
              blurRadius: 2,
              offset: Offset(0, 1),
            ),
          ],
        ),
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            onTap: onTap,
            borderRadius: radius,
            child: Padding(padding: padding, child: child),
          ),
        ),
      ),
    );
  }
}

/// Uppercase section label used above grouped rows.
class HandoffHeading extends StatelessWidget {
  const HandoffHeading(this.text, {super.key});

  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(4, 18, 4, 8),
      child: Text(
        text,
        style: const TextStyle(
          color: HomiziColors.muted,
          fontSize: 12,
          fontWeight: FontWeight.w700,
          letterSpacing: 0.5,
        ),
      ),
    );
  }
}
