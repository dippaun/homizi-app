import 'package:flutter/material.dart';
import 'package:homizi/core/widgets/homizi_back.dart';
import 'package:homizi/ui/design/hz.dart';
import 'package:homizi/ui/design/hz_social.dart';

/// The broker desk page on the canvas: white, a "My *briefs*" title with
/// a round back button and the page's actions on the right.
class BrokerPage extends StatelessWidget {
  const BrokerPage({
    required this.screenKey,
    required this.title,
    required this.children,
    this.actions,
    super.key,
  });

  final Key screenKey;
  final String title;
  final List<Widget> children;
  final List<Widget>? actions;

  /// "Requirement brief" → ("Requirement", "brief").
  static (String, String) splitTitle(String title) {
    final words = title.trim().split(' ');
    if (words.length < 2) {
      return ('', title.trim());
    }
    return (
      words.sublist(0, words.length - 1).join(' '),
      words.last,
    );
  }

  @override
  Widget build(BuildContext context) {
    final (plain, italic) = splitTitle(title);
    return Scaffold(
      key: screenKey,
      backgroundColor: Colors.white,
      body: SafeArea(
        bottom: false,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            HzTitleBar(
              plain: plain,
              italic: italic,
              onBack: () => HomiziBackButton.leave(context),
              trailing: actions == null || actions!.isEmpty
                  ? null
                  : Row(mainAxisSize: MainAxisSize.min, children: actions!),
            ),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(20, 8, 20, 110),
                children: children,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// A canvas card that opens something.
class BrokerTapCard extends StatelessWidget {
  const BrokerTapCard({
    required this.cardKey,
    required this.onTap,
    required this.child,
    super.key,
  });

  final Key cardKey;
  final VoidCallback onTap;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Container(
      key: cardKey,
      margin: const EdgeInsets.only(bottom: 14),
      decoration: Hz.card(),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(20),
          onTap: onTap,
          child: Padding(padding: const EdgeInsets.all(16), child: child),
        ),
      ),
    );
  }
}
