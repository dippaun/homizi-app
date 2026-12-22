import 'package:flutter/material.dart';
import 'package:homizi/core/l10n/translate.dart';
import 'package:homizi/core/theme/homizi_colors.dart';

/// The sign-in picture: an orange phone with a code message arriving, the
/// code boxes and a Verified pill, in a soft orange glow. Decoration only.
class SignInPhoneArt extends StatelessWidget {
  const SignInPhoneArt({this.height = 260, super.key});

  final double height;

  @override
  Widget build(BuildContext context) {
    final width = height * 0.52;
    return ExcludeSemantics(
      child: Center(
        key: const Key('sign-in-phone-art'),
        child: Container(
          width: width,
          height: height,
          padding: const EdgeInsets.all(5),
          decoration: BoxDecoration(
            color: HomiziColors.white,
            borderRadius: BorderRadius.circular(30),
            boxShadow: const [
              BoxShadow(
                color: Color(0x47F75620),
                blurRadius: 60,
                spreadRadius: 6,
                offset: Offset(0, 18),
              ),
              BoxShadow(color: Color(0x1A172033), blurRadius: 10),
            ],
          ),
          child: DecoratedBox(
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(26),
              gradient: const LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [
                  Color(0xFFF26A38),
                  Color(0xFFE04A1A),
                  Color(0xFFC23A10),
                ],
              ),
            ),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(8, 8, 8, 10),
              child: FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.topCenter,
                child: SizedBox(
                  width: 122,
                  child: Column(
                    children: [
                      Container(
                        width: 44,
                        height: 9,
                        decoration: BoxDecoration(
                          color: HomiziColors.white.withValues(alpha: 0.85),
                          borderRadius: BorderRadius.circular(6),
                        ),
                      ),
                      const SizedBox(height: 10),
                      const _Message(),
                      const SizedBox(height: 26),
                      Text(
                        homiziText(context, 'Enter the code'),
                        style: const TextStyle(
                          fontFamily: 'Inter',
                          fontSize: 8,
                          fontWeight: FontWeight.w700,
                          color: HomiziColors.white,
                        ),
                      ),
                      const SizedBox(height: 7),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          for (final digit in const [
                            '4',
                            '8',
                            '2',
                            '1',
                            '9',
                            '3',
                          ])
                            Container(
                              width: 14,
                              height: 18,
                              margin: const EdgeInsets.symmetric(horizontal: 2),
                              alignment: Alignment.center,
                              decoration: BoxDecoration(
                                color: HomiziColors.white.withValues(
                                  alpha: 0.22,
                                ),
                                borderRadius: BorderRadius.circular(4),
                                border: Border.all(
                                  color: HomiziColors.white.withValues(
                                    alpha: 0.55,
                                  ),
                                ),
                              ),
                              child: Text(
                                digit,
                                style: const TextStyle(
                                  fontSize: 8,
                                  fontWeight: FontWeight.w800,
                                  color: HomiziColors.white,
                                ),
                              ),
                            ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 9,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: HomiziColors.white,
                          borderRadius: BorderRadius.circular(999),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(
                              Icons.check,
                              size: 9,
                              color: HomiziColors.success,
                            ),
                            const SizedBox(width: 3),
                            Text(
                              homiziText(context, 'Verified'),
                              style: const TextStyle(
                                fontSize: 7,
                                fontWeight: FontWeight.w800,
                                color: HomiziColors.success,
                              ),
                            ),
                          ],
                        ),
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

class _Message extends StatelessWidget {
  const _Message();

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(6),
      decoration: BoxDecoration(
        color: HomiziColors.white.withValues(alpha: 0.94),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 13,
            height: 13,
            decoration: BoxDecoration(
              color: HomiziColors.logoOrange,
              borderRadius: BorderRadius.circular(4),
            ),
          ),
          const SizedBox(width: 5),
          Expanded(
            child: Text(
              homiziText(context, 'Your HOMIZI code is here. Do not share it.'),
              style: const TextStyle(
                fontSize: 6.5,
                height: 1.3,
                fontWeight: FontWeight.w600,
                color: HomiziColors.ink,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
