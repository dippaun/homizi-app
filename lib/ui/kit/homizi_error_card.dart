import 'package:flutter/material.dart';
import 'package:homizi/core/l10n/translate.dart';
import 'package:homizi/ui/design/hz.dart';
import 'package:homizi/ui/design/hz_signup.dart';

/// The centred card of Error.dc.html: a HOMIZI picture, a bold title with
/// one orange italic word, a muted line and the main button.
class HomiziErrorCard extends StatelessWidget {
  const HomiziErrorCard({
    required this.art,
    required this.title,
    required this.body,
    this.italic,
    this.actionLabel,
    this.onAction,
    this.actionKey,
    super.key,
  });

  /// File name under assets/images/choice, without `.webp`.
  final String art;
  final String title;
  final String body;

  /// A word of [title] set in orange italic serif ("You're *offline*").
  final String? italic;
  final String? actionLabel;
  final VoidCallback? onAction;
  final Key? actionKey;

  @override
  Widget build(BuildContext context) {
    final still = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: still ? 1 : 0, end: 1),
      duration: const Duration(milliseconds: 550),
      curve: Curves.easeOutBack,
      builder: (context, t, child) => Opacity(
        opacity: t.clamp(0.0, 1.0),
        child: Transform.translate(
          offset: Offset(0, (1 - t) * 18),
          child: Transform.scale(scale: 0.9 + 0.1 * t, child: child),
        ),
      ),
      child: Container(
        padding: const EdgeInsets.fromLTRB(22, 24, 22, 24),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(26),
          boxShadow: const [
            BoxShadow(
              color: Color(0x2E172033),
              blurRadius: 50,
              offset: Offset(0, 24),
              spreadRadius: -10,
            ),
          ],
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            HzArt(art, size: 120),
            const SizedBox(height: 14),
            _title(context),
            const SizedBox(height: 8),
            Text(
              homiziText(context, body),
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontFamily: 'Inter',
                fontSize: 14.5,
                height: 1.4,
                color: Hz.muted,
              ),
            ),
            if (actionLabel != null) ...[
              const SizedBox(height: 18),
              HzSignupButton(
                buttonKey: actionKey,
                label: actionLabel!,
                onPressed: onAction,
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _title(BuildContext context) {
    final text = homiziText(context, title);
    final word = italic == null ? null : homiziText(context, italic!);
    const style = TextStyle(
      fontFamily: 'PlusJakartaSans',
      fontSize: 21,
      fontWeight: FontWeight.w800,
      letterSpacing: -0.3,
      color: Hz.ink,
    );
    final at = word == null ? -1 : text.indexOf(word);
    if (word == null || at < 0) {
      return Text(text, textAlign: TextAlign.center, style: style);
    }
    return Text.rich(
      TextSpan(
        children: [
          TextSpan(text: text.substring(0, at)),
          TextSpan(text: word, style: Hz.serif.copyWith(fontSize: 23)),
          TextSpan(text: text.substring(at + word.length)),
        ],
      ),
      textAlign: TextAlign.center,
      style: style,
    );
  }
}

/// A full white page that holds one [HomiziErrorCard] in the middle, with
/// the one HOMIZI back button above it when there is somewhere to go back.
class HomiziErrorPage extends StatelessWidget {
  const HomiziErrorPage({required this.card, this.back, super.key});

  final HomiziErrorCard card;
  final Widget? back;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      body: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (back != null)
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 12, 20, 0),
                child: Align(alignment: Alignment.centerLeft, child: back),
              ),
            Expanded(
              child: Center(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.all(20),
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 420),
                    child: card,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
