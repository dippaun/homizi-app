import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:homizi/core/config/app_config_provider.dart';
import 'package:homizi/core/l10n/translate.dart';
import 'package:homizi/core/routing/route_paths.dart';
import 'package:homizi/core/theme/homizi_colors.dart';
import 'package:homizi/ui/design/hz.dart';
import 'package:homizi/ui/design/hz_social.dart';

/// True while the staging demo is skipping login.
bool demoModeOn(WidgetRef ref) {
  return ref.read(appConfigProvider).demoSkipLogin;
}

/// Same check for a widget that is not a [Consumer].
bool demoModeHere(BuildContext context) {
  try {
    return ProviderScope.containerOf(
      context,
      listen: false,
    ).read(appConfigProvider).demoSkipLogin;
  } on Object {
    return false;
  }
}

/// Opens the confirmation page, then that role's home.
void openDemoSuccess(
  BuildContext context, {
  required String title,
  required String detail,
}) {
  final router = GoRouter.maybeOf(context);
  if (router != null) {
    router.push(
      Uri(
        path: RoutePaths.demoDone,
        queryParameters: {'title': title, 'detail': detail},
      ).toString(),
    );
    return;
  }
  Navigator.of(context).push(
    MaterialPageRoute<void>(
      builder: (context) => DemoSuccessScreen(title: title, detail: detail),
    ),
  );
}

/// Leaves the confirmation for the role home. `/home` picks the role layout.
void leaveDemoSuccess(BuildContext context) {
  final router = GoRouter.maybeOf(context);
  if (router != null) {
    router.go(RoutePaths.home);
    return;
  }
  Navigator.of(context).popUntil((route) => route.isFirst);
}

class DemoSuccessScreen extends StatelessWidget {
  const DemoSuccessScreen({
    required this.title,
    required this.detail,
    super.key,
  });

  final String title;
  final String detail;

  @override
  Widget build(BuildContext context) {
    // Canvas confirmation (NoticeDone.dc.html): white page, one round Back
    // button, the picture with a green tick, then the Home button.
    return Scaffold(
      key: const Key('demo-success-screen'),
      backgroundColor: HomiziColors.white,
      body: SafeArea(
        child: Align(
          alignment: Alignment.topCenter,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 480),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 12, 20, 0),
                  child: Align(
                    alignment: Alignment.centerLeft,
                    child: HzBackButton(
                      onPressed: () => leaveDemoSuccess(context),
                    ),
                  ),
                ),
                Expanded(
                  child: DemoSuccessBody(title: title, detail: detail),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// The confirmation body: the HOMIZI picture with a green tick, the title
/// with its last word in italic Fraunces, one line, and the Home button.
class DemoSuccessBody extends StatelessWidget {
  const DemoSuccessBody({required this.title, required this.detail, super.key});

  final String title;
  final String detail;

  @override
  Widget build(BuildContext context) {
    final words = homiziText(context, title).trim().split(' ');
    final italic = words.length > 1 ? words.removeLast() : '';
    final plain = words.join(' ');
    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 28, 20, 32),
      children: [
        Center(
          child: TweenAnimationBuilder<double>(
            tween: Tween(begin: 0.6, end: 1),
            duration: const Duration(milliseconds: 420),
            curve: Curves.easeOutBack,
            builder: (context, scale, child) =>
                Transform.scale(scale: scale, child: child),
            child: Stack(
              clipBehavior: Clip.none,
              children: [
                const HzArt('visit_no', size: 150),
                Positioned(
                  right: -18,
                  top: -10,
                  child: Container(
                    width: 56,
                    height: 56,
                    decoration: const BoxDecoration(
                      color: HomiziColors.success,
                      shape: BoxShape.circle,
                      boxShadow: [
                        BoxShadow(
                          color: Color(0x332E9E5B),
                          blurRadius: 14,
                          offset: Offset(0, 6),
                        ),
                      ],
                    ),
                    child: const Icon(
                      Icons.check_rounded,
                      size: 32,
                      color: HomiziColors.white,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 20),
        Text.rich(
          TextSpan(
            children: [
              TextSpan(
                text: italic.isEmpty ? plain : '$plain ',
                style: Hz.display.copyWith(fontSize: 26),
              ),
              if (italic.isNotEmpty)
                TextSpan(text: italic, style: Hz.serif.copyWith(fontSize: 26)),
            ],
          ),
          key: const Key('demo-success-title'),
          textAlign: TextAlign.center,
        ),
        const SizedBox(height: 10),
        Text(
          homiziText(context, detail),
          textAlign: TextAlign.center,
          style: const TextStyle(fontSize: 15, height: 1.5, color: Hz.muted),
        ),
        const SizedBox(height: 40),
        HzCta(
          buttonKey: const Key('demo-success-home'),
          label: 'Home',
          onPressed: () => leaveDemoSuccess(context),
        ),
      ],
    );
  }
}
