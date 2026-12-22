import 'package:flutter/material.dart';
import 'package:homizi/core/l10n/translate.dart';
import 'package:homizi/core/media/photo_source.dart';
import 'package:homizi/features/roommates/domain/roommate_seeker.dart';
import 'package:homizi/features/roommates/domain/roommate_traits.dart';
import 'package:homizi/ui/design/hz.dart';
import 'package:homizi/ui/design/hz_social.dart';
import 'package:homizi/ui/kit/choice_photos.dart';

/// "You and Aditi": how two flatmates would live together, the canvas
/// compatibility sheet. What you share first, then what does not match.
class RoommateBreakdownSheet extends StatelessWidget {
  const RoommateBreakdownSheet({
    required this.seeker,
    required this.score,
    super.key,
  });

  final RoommateSeeker seeker;
  final RoommateScore score;

  @override
  Widget build(BuildContext context) {
    final height = MediaQuery.sizeOf(context).height * 0.86;
    final percent = (seeker.score > 0 ? seeker.score : score.score).clamp(
      0,
      100,
    );
    final shared = [
      for (final row in score.rows)
        if (row.ok) row,
    ];
    final apart = [
      for (final row in score.rows)
        if (!row.ok) row,
    ];
    final first = seeker.name.trim().split(' ').first;
    return SafeArea(
      child: SizedBox(
        key: const Key('compatibility-sheet'),
        height: height,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(20, 12, 20, 16),
                children: [
                  Center(
                    child: Container(
                      width: 36,
                      height: 4,
                      decoration: BoxDecoration(
                        color: Hz.line,
                        borderRadius: BorderRadius.circular(4),
                      ),
                    ),
                  ),
                  const SizedBox(height: 18),
                  Row(
                    children: [
                      HzRing(
                        photo:
                            savedPersonPhoto(photoRef: seeker.photoRef) ?? '',
                        name: seeker.name,
                        size: 48,
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text.rich(
                              TextSpan(
                                children: [
                                  TextSpan(
                                    text: '${homiziText(context, 'You')} ',
                                  ),
                                  TextSpan(
                                    text: homiziText(context, 'and'),
                                    style: Hz.serif.copyWith(fontSize: 21),
                                  ),
                                  TextSpan(text: ' $first'),
                                ],
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: Hz.display.copyWith(fontSize: 20),
                            ),
                            Text(
                              homiziText(
                                context,
                                'How you would live together',
                              ),
                              style: const TextStyle(
                                fontSize: 13,
                                color: Hz.muted,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 8),
                      Semantics(
                        label: homiziText(context, 'Compatibility'),
                        child: Text(
                          '$percent%',
                          style: Hz.display.copyWith(
                            fontSize: 30,
                            color: Hz.accent,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(6),
                    child: LinearProgressIndicator(
                      value: percent / 100,
                      minHeight: 6,
                      color: Hz.accent,
                      backgroundColor: const Color(0xFFF1ECE8),
                    ),
                  ),
                  if (shared.isNotEmpty) ...[
                    const SizedBox(height: 20),
                    Text(homiziText(context, 'IN COMMON'), style: Hz.label),
                    const SizedBox(height: 4),
                    for (final row in shared) _ScoreLine(row: row),
                  ],
                  if (apart.isNotEmpty) ...[
                    const SizedBox(height: 16),
                    Text(homiziText(context, 'NOT A MATCH'), style: Hz.label),
                    const SizedBox(height: 4),
                    for (final row in apart) _ScoreLine(row: row),
                  ],
                  if (score.highlights.isNotEmpty) ...[
                    const SizedBox(height: 16),
                    Text(homiziText(context, 'GOOD TO KNOW'), style: Hz.label),
                    const SizedBox(height: 8),
                    for (final line in score.highlights)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 8),
                        child: Text(
                          homiziText(context, line),
                          style: const TextStyle(
                            fontSize: 14,
                            color: Hz.ink,
                            height: 1.4,
                          ),
                        ),
                      ),
                  ],
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 12),
              child: Semantics(
                button: true,
                child: GestureDetector(
                  key: const Key('compatibility-close'),
                  onTap: () => Navigator.of(context).maybePop(),
                  child: Container(
                    height: 54,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: Hz.line, width: 1.5),
                    ),
                    child: Text(
                      homiziText(context, 'Close'),
                      style: const TextStyle(
                        fontFamily: 'PlusJakartaSans',
                        fontSize: 17,
                        fontWeight: FontWeight.w700,
                        color: Hz.ink,
                      ),
                    ),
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

/// One row: a tick or a cross, the HOMIZI picture for it, the label and
/// what lies behind it.
class _ScoreLine extends StatelessWidget {
  const _ScoreLine({required this.row});

  final RoommateScoreRow row;

  @override
  Widget build(BuildContext context) {
    final photo = choicePhotoAsset(row.label);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(
        children: [
          ExcludeSemantics(
            child: Icon(
              row.ok ? Icons.check_rounded : Icons.close_rounded,
              color: row.ok ? const Color(0xFF14632F) : Hz.accent,
              size: 20,
            ),
          ),
          const SizedBox(width: 10),
          if (photo != null) ...[
            Image.asset(
              photo,
              width: 38,
              height: 36,
              fit: BoxFit.contain,
              excludeFromSemantics: true,
              errorBuilder: (_, _, _) => const SizedBox(width: 38),
            ),
            const SizedBox(width: 10),
          ],
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  homiziText(context, row.label),
                  style: const TextStyle(
                    fontSize: 14.5,
                    fontWeight: FontWeight.w600,
                    color: Hz.ink,
                  ),
                ),
                if (row.detail.trim().isNotEmpty)
                  Text(
                    homiziText(context, row.detail),
                    style: const TextStyle(fontSize: 12.5, color: Hz.muted),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
