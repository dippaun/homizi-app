import 'package:flutter/material.dart';
import 'package:homizi/core/l10n/translate.dart';
import 'package:homizi/core/widgets/homizi_back.dart';
import 'package:homizi/core/widgets/water_score.dart';
import 'package:homizi/features/profile/profile_dashboard_model.dart';
import 'package:homizi/ui/design/hz.dart';
import 'package:homizi/ui/design/hz_social.dart';

/// Lists only the profile fields that are still empty.
///
/// Each tile opens the editor for that field. Saved values stay put; this
/// page rebuilds from [readScore] after the editor closes.
class ProfileGapsScreen extends StatefulWidget {
  const ProfileGapsScreen({
    required this.readScore,
    required this.onOpen,
    super.key,
  });

  final ProfileCompleteness Function() readScore;
  final Future<void> Function(ProfileGap gap) onOpen;

  @override
  State<ProfileGapsScreen> createState() => _ProfileGapsScreenState();
}

class _ProfileGapsScreenState extends State<ProfileGapsScreen> {
  var _busy = false;

  Future<void> _open(ProfileGap gap) async {
    if (_busy) {
      return;
    }
    setState(() => _busy = true);
    await widget.onOpen(gap);
    if (!mounted) {
      return;
    }
    setState(() => _busy = false);
  }

  @override
  Widget build(BuildContext context) {
    final score = widget.readScore();
    final gaps = score.gaps;
    return Scaffold(
      key: const Key('profile-gaps-screen'),
      backgroundColor: Colors.white,
      body: SafeArea(
        bottom: false,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            HzTitleBar(
              plain: 'Finish your',
              italic: 'profile',
              subtitle: 'These are the only details still missing',
              onBack: () => HomiziBackButton.leave(context),
            ),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(20, 12, 20, 110),
                children: [
                  Container(
                    padding: const EdgeInsets.all(18),
                    decoration: Hz.card(),
                    child: Row(
                      children: [
                        HomiziWaterScore(percent: score.percent, size: 88),
                        const SizedBox(width: 18),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text.rich(
                                TextSpan(
                                  children: [
                                    TextSpan(
                                      text:
                                          '${homiziText(context, 'Profile')} ',
                                    ),
                                    TextSpan(
                                      text: '${score.percent}%',
                                      style: const TextStyle(color: Hz.orange),
                                    ),
                                    TextSpan(
                                      text: ' ${homiziText(context, 'done')}',
                                    ),
                                  ],
                                ),
                                key: const Key('profile-gaps-percent'),
                                style: Hz.display.copyWith(fontSize: 18),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                homiziText(
                                  context,
                                  score.complete
                                      ? 'Profile complete ✓'
                                      : gaps.length == 1
                                      ? '1 step left'
                                      : '${gaps.length} steps left',
                                ),
                                style: const TextStyle(
                                  fontSize: 13.5,
                                  color: Hz.muted,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),
                  if (gaps.isEmpty)
                    Container(
                      key: const Key('profile-gaps-done'),
                      padding: const EdgeInsets.all(16),
                      decoration: Hz.card(),
                      child: Row(
                        children: [
                          const Icon(
                            Icons.check_circle_rounded,
                            color: Color(0xFF15803D),
                          ),
                          const SizedBox(width: 12),
                          Text(
                            homiziText(context, 'Profile complete ✓'),
                            style: const TextStyle(
                              fontFamily: 'PlusJakartaSans',
                              fontWeight: FontWeight.w700,
                              color: Hz.ink,
                            ),
                          ),
                        ],
                      ),
                    )
                  else
                    Container(
                      decoration: Hz.card(),
                      clipBehavior: Clip.antiAlias,
                      child: Column(
                        children: [
                          for (var i = 0; i < gaps.length; i++) ...[
                            if (i > 0)
                              const Divider(
                                height: 1,
                                thickness: 1,
                                color: Color(0xFFF1EDE9),
                              ),
                            _GapRow(
                              gap: gaps[i],
                              onTap: _busy ? null : () => _open(gaps[i]),
                            ),
                          ],
                        ],
                      ),
                    ),
                  const SizedBox(height: 16),
                  Container(
                    padding: const EdgeInsets.fromLTRB(14, 14, 14, 14),
                    decoration: BoxDecoration(
                      color: const Color(0xFFF3EFEA),
                      borderRadius: BorderRadius.circular(16),
                    ),
                    child: Row(
                      children: [
                        const Icon(
                          Icons.check_rounded,
                          size: 18,
                          color: Hz.muted,
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            homiziText(
                              context,
                              'Saved answers stay as they are.',
                            ),
                            style: const TextStyle(
                              fontSize: 13.5,
                              color: Hz.muted,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _GapRow extends StatelessWidget {
  const _GapRow({required this.gap, required this.onTap});

  final ProfileGap gap;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final field = gap.field.toLowerCase();
    final art = field.contains('photo') || field.contains('avatar')
        ? 'step_photo'
        : field.contains('office') ||
              field.contains('work') ||
              field.contains('occupation') ||
              field.contains('company')
        ? 'job_working'
        : field.contains('city') || field.contains('area')
        ? 'step_areas'
        : 'step_rules';
    return InkWell(
      key: Key('profile-gap-${gap.field}'),
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 14, 12, 14),
        child: Row(
          children: [
            Container(
              width: 24,
              height: 24,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                border: Border.all(color: const Color(0xFFD8D1CA), width: 2),
              ),
            ),
            const SizedBox(width: 12),
            HzArt(art, size: 44),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    homiziText(context, profileGapTitle(gap)),
                    style: const TextStyle(
                      fontFamily: 'PlusJakartaSans',
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                      color: Hz.ink,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    homiziText(context, profileGapDetail(gap)),
                    style: const TextStyle(fontSize: 12.5, color: Hz.muted),
                  ),
                ],
              ),
            ),
            const Icon(Icons.chevron_right_rounded, color: Hz.muted),
          ],
        ),
      ),
    );
  }
}
