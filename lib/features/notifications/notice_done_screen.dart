import 'package:flutter/material.dart';
import 'package:homizi/core/l10n/translate.dart';
import 'package:homizi/ui/design/hz.dart';
import 'package:homizi/ui/design/hz_social.dart';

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
    final words = homiziText(context, title).trim().split(' ');
    final italic = words.length > 1 ? words.removeLast() : '';
    final plain = words.join(' ');
    return Scaffold(
      key: const Key('notice-done-screen'),
      backgroundColor: Colors.white,
      body: SafeArea(
        child: Align(
          alignment: Alignment.topCenter,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 480),
            child: LayoutBuilder(
              builder: (context, box) => SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
                child: ConstrainedBox(
                  constraints: BoxConstraints(minHeight: box.maxHeight - 36),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Align(
                        alignment: Alignment.centerLeft,
                        child: HzBackButton(onPressed: back),
                      ),
                      const SizedBox(height: 16),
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
                                    color: Color(0xFF2E9E5B),
                                    shape: BoxShape.circle,
                                    boxShadow: [
                                      BoxShadow(
                                        color: Color(0x332E9E5B),
                                        blurRadius: 14,
                                        offset: Offset(0, 6),
                                      ),
                                    ],
                                  ),
                                  child: Icon(
                                    icon,
                                    size: 32,
                                    color: Colors.white,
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
                              TextSpan(
                                text: italic,
                                style: Hz.serif.copyWith(fontSize: 26),
                              ),
                          ],
                        ),
                        key: const Key('notice-done-title'),
                        textAlign: TextAlign.center,
                      ),
                      const SizedBox(height: 10),
                      Text(
                        homiziText(context, detail),
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                          fontSize: 15,
                          height: 1.5,
                          color: Hz.muted,
                        ),
                      ),
                      const SizedBox(height: 40),
                      HzCta(
                        buttonKey: const Key('notice-done-back'),
                        label: 'Back to notifications',
                        onPressed: back,
                      ),
                    ],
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
