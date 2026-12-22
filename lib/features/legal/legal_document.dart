import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:homizi/core/routing/route_paths.dart';
import 'package:homizi/core/widgets/homizi_back.dart';
import 'package:homizi/ui/design/hz.dart';
import 'package:homizi/ui/design/hz_social.dart';

class LegalSection {
  const LegalSection({required this.heading, required this.body});

  final String heading;
  final String body;
}

/// Public legal page. The banner text is the review marker for every page.
class LegalDocumentPage extends StatelessWidget {
  const LegalDocumentPage({
    super.key,
    required this.title,
    required this.intro,
    required this.sections,
  });

  final String title;
  final String intro;
  final List<LegalSection> sections;

  static const draftBanner = 'Draft, pending legal review';

  static const _art = ['step_rules', 'scene_verified', 'fee_days', 'visit_yes'];

  @override
  Widget build(BuildContext context) {
    final words = title.split(' ');
    final lead = words.length > 1
        ? '${words.sublist(0, words.length - 1).join(' ')} '
        : '';
    final last = words.last;
    return Scaffold(
      backgroundColor: Colors.white,
      body: SafeArea(
        bottom: false,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 10, 20, 6),
              child: Row(
                children: [
                  Tooltip(
                    message: 'Back',
                    child: HzBackButton(
                      onPressed: () => HomiziBackButton.leave(context),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text.rich(
                          TextSpan(
                            children: [
                              TextSpan(text: lead),
                              TextSpan(
                                text: last,
                                style: Hz.serif.copyWith(fontSize: 23),
                              ),
                            ],
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: Hz.display.copyWith(fontSize: 21),
                        ),
                        const Text(
                          'Policy version 2026-10-11-draft',
                          style: TextStyle(fontSize: 12.5, color: Hz.muted),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            Expanded(
              child: SingleChildScrollView(
                padding: EdgeInsets.fromLTRB(
                  20,
                  10,
                  20,
                  32 + MediaQuery.paddingOf(context).bottom,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Container(
                      key: const Key('legal-draft-banner'),
                      padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
                      decoration: BoxDecoration(
                        color: Hz.wash,
                        borderRadius: BorderRadius.circular(16),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            draftBanner,
                            style: TextStyle(
                              fontFamily: 'PlusJakartaSans',
                              fontSize: 14,
                              fontWeight: FontWeight.w800,
                              color: Hz.accent,
                            ),
                          ),
                          const SizedBox(height: 4),
                          const Text(
                            'This page describes the current build. It is not legal advice and it is not approved.',
                            style: TextStyle(
                              fontSize: 12.5,
                              height: 1.4,
                              color: Hz.muted,
                            ),
                          ),
                          const SizedBox(height: 8),
                          Text(
                            intro,
                            style: const TextStyle(
                              fontSize: 13.5,
                              height: 1.5,
                              color: Hz.ink,
                            ),
                          ),
                        ],
                      ),
                    ),
                    for (var i = 0; i < sections.length; i++) ...[
                      const SizedBox(height: 12),
                      Container(
                        decoration: Hz.card(),
                        padding: const EdgeInsets.fromLTRB(14, 16, 16, 16),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            HzArt(_art[i % _art.length], size: 54),
                            const SizedBox(width: 14),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    sections[i].heading,
                                    style: const TextStyle(
                                      fontFamily: 'PlusJakartaSans',
                                      fontSize: 16,
                                      fontWeight: FontWeight.w800,
                                      color: Hz.ink,
                                    ),
                                  ),
                                  const SizedBox(height: 6),
                                  Text(
                                    sections[i].body,
                                    style: const TextStyle(
                                      fontSize: 14,
                                      height: 1.6,
                                      color: Hz.muted,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                    const SizedBox(height: 24),
                    const Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        _Link(label: 'Privacy', path: RoutePaths.privacy),
                        _Link(label: 'Terms', path: RoutePaths.terms),
                        _Link(label: 'Support', path: RoutePaths.support),
                        _Link(
                          label: 'Delete account',
                          path: RoutePaths.deleteAccount,
                        ),
                        _Link(label: 'Open HOMIZI', path: RoutePaths.home),
                      ],
                    ),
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

class _Link extends StatelessWidget {
  const _Link({required this.label, required this.path});

  final String label;
  final String path;

  @override
  Widget build(BuildContext context) {
    return HzChip(
      label: label,
      selected: false,
      onTap: () => context.go(path),
    );
  }
}
