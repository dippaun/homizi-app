import 'package:flutter/material.dart';
import 'package:homizi/core/l10n/translate.dart';
import 'package:homizi/core/theme/homizi_colors.dart';
import 'package:homizi/ui/design/hz.dart';
import 'package:homizi/ui/design/hz_app_bar.dart';
import 'package:homizi/ui/design/hz_signup.dart';
import 'package:homizi/ui/kit/homizi_animation.dart';

/// End of a seeker action. One back control.
class SeekerConfirmScreen extends StatelessWidget {
  const SeekerConfirmScreen({
    required this.title,
    required this.message,
    this.actionLabel,
    this.onAction,
    super.key,
  });

  final String title;
  final String message;
  final String? actionLabel;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    final label = actionLabel;
    final action = onAction;
    return Scaffold(
      key: const Key('seeker-confirm'),
      backgroundColor: HomiziColors.white,
      appBar: const HzAppBar(),
      body: Align(
        alignment: Alignment.topCenter,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 480),
          child: ListView(
            padding: const EdgeInsets.fromLTRB(24, 16, 24, 32),
            children: [
              const Align(
                alignment: Alignment.centerLeft,
                child: HomiziAnimation(
                  HomiziAnim.successTick,
                  width: 88,
                  height: 88,
                  fallback: Icon(
                    Icons.check_circle,
                    size: 56,
                    color: HomiziColors.success,
                  ),
                ),
              ),
              const SizedBox(height: 16),
              Text(
                homiziText(context, title),
                style: Hz.display.copyWith(fontSize: 28, height: 1.15),
              ),
              const SizedBox(height: 10),
              Text(
                homiziText(context, message),
                style: const TextStyle(
                  color: HomiziColors.muted,
                  fontSize: 15,
                  height: 1.45,
                ),
              ),
              if (label != null && action != null) ...[
                const SizedBox(height: 28),
                HzSignupButton(
                  buttonKey: const Key('seeker-confirm-next'),
                  label: label,
                  onPressed: action,
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
