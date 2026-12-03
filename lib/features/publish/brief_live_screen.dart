import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:homizi/core/l10n/translate.dart';
import 'package:homizi/core/theme/homizi_colors.dart';
import 'package:homizi/features/demo/demo_success.dart';
import 'package:homizi/features/publish/unverified_badge.dart';
import 'package:homizi/features/publish/verify_later_nudge.dart';
import 'package:homizi/ui/kit/kit.dart';

/// End of a roommate or seeker brief. One back control.
class BriefLiveScreen extends StatelessWidget {
  const BriefLiveScreen({
    required this.place,
    required this.onServer,
    required this.verified,
    super.key,
  });

  final String place;
  final bool onServer;
  final bool verified;

  @override
  Widget build(BuildContext context) {
    final where = place.trim();
    final audience = where.isEmpty
        ? 'Verified owners and brokers can now send you homes that fit. Your number stays hidden.'
        : 'Verified owners and brokers near $where can now send you homes that fit. Your number stays hidden.';
    return HandoffScaffold(
      scaffoldKey: const Key('brief-live'),
      backgroundColor: HomiziColors.white,
      bottom: HandoffBottomBar(
        child: HandoffCta(
          buttonKey: const Key('brief-live-done'),
          label: 'Back to home',
          onPressed: () {
            if (GoRouter.maybeOf(context) != null) {
              leaveDemoSuccess(context);
              return;
            }
            Navigator.of(context).pop();
          },
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(24, 24, 24, 24),
        children: [
          const Center(child: _LiveMark()),
          const SizedBox(height: 14),
          Text(
            homiziText(context, 'Your brief is live'),
            key: const Key('brief-live-title'),
            textAlign: TextAlign.center,
            style: handoffHeadline.copyWith(fontSize: 25),
          ),
          const SizedBox(height: 8),
          Text(
            homiziText(
              context,
              onServer ? audience : 'It shows in My activity on this device.',
            ),
            textAlign: TextAlign.center,
            style: handoffLabel.copyWith(fontSize: 15),
          ),
          if (!verified) ...[
            const SizedBox(height: 16),
            const Center(child: UnverifiedBadge()),
            const SizedBox(height: 16),
            const VerifyLaterNudge(),
          ],
        ],
      ),
    );
  }
}

class _LiveMark extends StatelessWidget {
  const _LiveMark();

  @override
  Widget build(BuildContext context) {
    return HandoffPop(
      child: RepeatingAnimation(
        builder: (context, t) {
          final wave = (t < 0.5 ? t : 1 - t) * 2;
          final spread = wave * 7;
          return Container(
            width: 96,
            height: 96,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: HomiziColors.successWash,
              shape: BoxShape.circle,
              boxShadow: [
                BoxShadow(
                  color: HomiziColors.accent.withValues(
                    alpha: 0.45 * (1 - wave),
                  ),
                  spreadRadius: spread,
                ),
              ],
            ),
            child: const Icon(
              Icons.check,
              size: 42,
              color: HomiziColors.success,
            ),
          );
        },
      ),
    );
  }
}
