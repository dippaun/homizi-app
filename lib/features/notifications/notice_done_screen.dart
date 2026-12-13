import 'package:flutter/material.dart';
import 'package:homizi/core/l10n/translate.dart';
import 'package:homizi/core/theme/homizi_colors.dart';
import 'package:homizi/core/widgets/homizi_back.dart';

/// Confirmation at the end of Renew / Extend from a notice. Back and Done
/// both return to the notifications list, where the flow started.
class NoticeDoneScreen extends StatelessWidget {
  const NoticeDoneScreen({
    required this.title,
    required this.detail,
    this.icon = Icons.check_circle_rounded,
    super.key,
  });

  final String title;
  final String detail;
  final IconData icon;

  static Future<void> open(
    BuildContext context, {
    required String title,
    required String detail,
    IconData icon = Icons.check_circle_rounded,
  }) {
    return Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (context) =>
            NoticeDoneScreen(title: title, detail: detail, icon: icon),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    void back() => Navigator.of(context).maybePop();
    return Scaffold(
      key: const Key('notice-done-screen'),
      backgroundColor: HomiziColors.white,
      appBar: AppBar(
        automaticallyImplyLeading: false,
        backgroundColor: HomiziColors.white,
        surfaceTintColor: HomiziColors.white,
        leading: HomiziBackButton(onPressed: back),
        title: Text(homiziText(context, 'Done')),
      ),
      body: Align(
        alignment: Alignment.topCenter,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 480),
          child: ListView(
            padding: const EdgeInsets.fromLTRB(20, 40, 20, 32),
            children: [
              Center(
                child: TweenAnimationBuilder<double>(
                  tween: Tween(begin: 0.6, end: 1),
                  duration: const Duration(milliseconds: 420),
                  curve: Curves.easeOutBack,
                  builder: (context, scale, child) =>
                      Transform.scale(scale: scale, child: child),
                  child: Container(
                    width: 96,
                    height: 96,
                    decoration: const BoxDecoration(
                      shape: BoxShape.circle,
                      gradient: LinearGradient(
                        colors: [HomiziColors.primaryTint, HomiziColors.white],
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                      ),
                    ),
                    child: Icon(icon, size: 56, color: HomiziColors.logoOrange),
                  ),
                ),
              ),
              const SizedBox(height: 20),
              Text(
                homiziText(context, title),
                key: const Key('notice-done-title'),
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                  color: HomiziColors.ink,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                homiziText(context, detail),
                textAlign: TextAlign.center,
                style: Theme.of(
                  context,
                ).textTheme.bodyLarge?.copyWith(color: HomiziColors.muted),
              ),
              const SizedBox(height: 24),
              FilledButton(
                key: const Key('notice-done-back'),
                onPressed: back,
                child: Text(homiziText(context, 'Back to notifications')),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
