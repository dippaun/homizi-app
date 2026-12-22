import 'package:flutter/material.dart';
import 'package:homizi/ui/design/hz_social.dart';

/// A white canvas page: the "Plain *italic*" title bar with a back button,
/// the body, and an optional bar pinned under it with the main button.
class HzPage extends StatelessWidget {
  const HzPage({
    required this.plain,
    required this.italic,
    required this.onBack,
    required this.body,
    this.subtitle = '',
    this.bottom,
    this.trailing,
    this.scaffoldKey,
    super.key,
  });

  final String plain;
  final String italic;
  final String subtitle;
  final VoidCallback onBack;
  final Widget body;
  final Widget? bottom;
  final Widget? trailing;
  final Key? scaffoldKey;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      key: scaffoldKey,
      backgroundColor: Colors.white,
      body: SafeArea(
        bottom: false,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            HzTitleBar(
              plain: plain,
              italic: italic,
              subtitle: subtitle,
              onBack: onBack,
              trailing: trailing,
            ),
            Expanded(child: body),
            if (bottom != null)
              DecoratedBox(
                decoration: const BoxDecoration(
                  color: Colors.white,
                  border: Border(top: BorderSide(color: Color(0xFFEEE9E4))),
                ),
                child: SafeArea(
                  top: false,
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(20, 12, 20, 12),
                    child: bottom,
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
