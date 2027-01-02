import 'package:flutter/material.dart';
import 'package:homizi/core/l10n/translate.dart';
import 'package:homizi/ui/design/hz.dart';
import 'package:homizi/ui/kit/homizi_loader.dart';
import 'package:homizi/ui/kit/homizi_reveal.dart';

/// Parts of the flatmate sign-up canvas pages (FlatmateRoom and
/// FlatmatePhoto).

/// `.blk`: a white section card with 20px corners and a soft shadow.
class HzSectionCard extends StatelessWidget {
  const HzSectionCard({required this.child, super.key});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        boxShadow: const [
          BoxShadow(
            color: Color(0x0F172033),
            blurRadius: 2,
            offset: Offset(0, 1),
          ),
          BoxShadow(
            color: Color(0x0D172033),
            blurRadius: 18,
            offset: Offset(0, 6),
          ),
        ],
      ),
      child: child,
    );
  }
}

/// `.q`: a question title, with an optional muted `· hint`.
class HzQuestionTitle extends StatelessWidget {
  const HzQuestionTitle(this.title, {this.hint, super.key});

  final String title;
  final String? hint;

  @override
  Widget build(BuildContext context) {
    return Text.rich(
      TextSpan(
        text: homiziText(context, title),
        style: const TextStyle(
          fontFamily: 'PlusJakartaSans',
          color: Hz.ink,
          fontSize: 15,
          fontWeight: FontWeight.w700,
        ),
        children: [
          if (hint != null)
            TextSpan(
              text: ' · ${homiziText(context, hint!)}',
              style: const TextStyle(
                fontFamily: 'Inter',
                color: Hz.muted,
                fontSize: 12.5,
                fontWeight: FontWeight.w500,
              ),
            ),
        ],
      ),
    );
  }
}

/// The rent-share card: the amount, "a month" and a range slider with an
/// orange track and white thumbs.
class HzRentRangeCard extends StatelessWidget {
  const HzRentRangeCard({
    required this.amount,
    required this.slider,
    this.set = true,
    super.key,
  });

  /// "₹10,000 – ₹15,000", or a prompt when nothing is set yet.
  final String amount;
  final bool set;
  final Widget slider;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 8),
      decoration: Hz.card(radius: 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  homiziText(context, amount),
                  style: Hz.display.copyWith(
                    fontSize: 17,
                    color: set ? Hz.ink : Hz.muted,
                  ),
                ),
              ),
              Text(
                homiziText(context, 'a month'),
                style: const TextStyle(color: Hz.muted, fontSize: 12),
              ),
            ],
          ),
          SliderTheme(
            data: SliderTheme.of(context).copyWith(
              trackHeight: 6,
              activeTrackColor: Hz.accent,
              inactiveTrackColor: const Color(0xFFEEE9E4),
              thumbColor: Colors.white,
              overlayColor: Hz.accent.withValues(alpha: 0.08),
              rangeThumbShape: const RoundRangeSliderThumbShape(
                enabledThumbRadius: 11,
                elevation: 3,
                pressedElevation: 5,
              ),
              thumbShape: const RoundSliderThumbShape(
                enabledThumbRadius: 11,
                elevation: 3,
                pressedElevation: 5,
              ),
              rangeTrackShape: const RoundedRectRangeSliderTrackShape(),
              trackShape: const RoundedRectSliderTrackShape(),
              showValueIndicator: ShowValueIndicator.never,
              activeTickMarkColor: Colors.transparent,
              inactiveTickMarkColor: Colors.transparent,
            ),
            child: slider,
          ),
        ],
      ),
    );
  }
}

/// `.op`: a 40px pill. Chosen ones are dark navy with white text.
class HzAreaChip extends StatelessWidget {
  const HzAreaChip({
    required this.label,
    required this.selected,
    required this.onTap,
    this.leadingPlus = false,
    super.key,
  });

  final String label;
  final bool selected;
  final VoidCallback? onTap;

  /// `+ Gujarati`: an option that is not picked yet, in a "more" row.
  final bool leadingPlus;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      selected: selected,
      child: Material(
        color: selected ? Hz.ink : Colors.white,
        shape: StadiumBorder(
          side: BorderSide(color: selected ? Hz.ink : Hz.line),
        ),
        child: InkWell(
          customBorder: const StadiumBorder(),
          onTap: onTap,
          child: Container(
            height: 40,
            padding: const EdgeInsets.symmetric(horizontal: 15),
            alignment: Alignment.center,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (leadingPlus && !selected) ...[
                  const Icon(Icons.add_rounded, size: 16, color: Hz.ink),
                  const SizedBox(width: 6),
                ],
                Text(
                  homiziText(context, label),
                  style: TextStyle(
                    color: selected ? Colors.white : Hz.ink,
                    fontSize: 13.5,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// "Profile strength" with five bars; filled bars are green.
class HzStrengthMeter extends StatelessWidget {
  const HzStrengthMeter({required this.filled, this.total = 5, super.key});

  final int filled;
  final int total;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: homiziText(context, 'Profile strength'),
      value: '$filled / $total',
      child: Row(
        children: [
          Text(
            homiziText(context, 'Profile strength').toUpperCase(),
            style: Hz.label.copyWith(fontSize: 10.5),
          ),
          const SizedBox(width: 10),
          for (var i = 0; i < total; i++) ...[
            if (i > 0) const SizedBox(width: 4),
            Expanded(
              child: Container(
                height: 6,
                decoration: BoxDecoration(
                  color: i < filled
                      ? const Color(0xFF1E6B3A)
                      : const Color(0xFFE2DCD6),
                  borderRadius: BorderRadius.circular(9),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

/// `.pc`: the live profile card. A peach-to-white photo area with the
/// "Main photo" pill and camera button, then the name, the place, small
/// pills and the chosen prompt.
class HzFlatmatePreviewCard extends StatelessWidget {
  const HzFlatmatePreviewCard({
    required this.photo,
    required this.caption,
    this.name,
    this.place,
    this.pills = const [],
    this.promptTitle,
    this.promptAnswer,
    this.onPhoto,
    this.camera,
    this.cardKey,
    super.key,
  });

  /// The photo or the "add photo" picture, centred in the 226px area.
  final Widget photo;

  /// "Tap to add your real photo" or "Change photo".
  final String caption;
  final String? name;
  final String? place;
  final List<String> pills;
  final String? promptTitle;
  final String? promptAnswer;
  final VoidCallback? onPhoto;

  /// The orange camera button, top right.
  final Widget? camera;
  final Key? cardKey;

  @override
  Widget build(BuildContext context) {
    final hasName = (name ?? '').trim().isNotEmpty;
    final hasPlace = (place ?? '').trim().isNotEmpty;
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: const Color(0xFFF0E4DC)),
        boxShadow: const [
          BoxShadow(
            color: Color(0x0F172033),
            blurRadius: 2,
            offset: Offset(0, 1),
          ),
          BoxShadow(
            color: Color(0x12172033),
            blurRadius: 28,
            offset: Offset(0, 10),
          ),
        ],
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SizedBox(
            height: 226,
            child: Stack(
              children: [
                Positioned.fill(
                  child: Material(
                    color: Colors.transparent,
                    child: InkWell(
                      key: cardKey,
                      onTap: onPhoto,
                      child: Ink(
                        decoration: const BoxDecoration(
                          gradient: LinearGradient(
                            begin: Alignment.topCenter,
                            end: Alignment.bottomCenter,
                            colors: [Hz.wash, Colors.white],
                          ),
                        ),
                        child: Column(
                          children: [
                            const SizedBox(height: 26),
                            SizedBox(
                              width: 200,
                              height: 166,
                              child: Center(child: photo),
                            ),
                            const SizedBox(height: 6),
                            Text(
                              homiziText(context, caption),
                              style: const TextStyle(
                                color: Hz.muted,
                                fontSize: 12.5,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
                Positioned(
                  left: 12,
                  top: 12,
                  child: IgnorePointer(
                    child: Container(
                      height: 24,
                      padding: const EdgeInsets.symmetric(horizontal: 9),
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(999),
                      ),
                      child: Text(
                        homiziText(context, 'Main photo'),
                        style: const TextStyle(
                          color: Hz.ink,
                          fontSize: 11.5,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ),
                ),
                if (camera != null)
                  Positioned(right: 12, top: 12, child: camera!),
              ],
            ),
          ),
          if (hasName || hasPlace || pills.isNotEmpty)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 14, 16, 4),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: hasName
                            ? Text(
                                name!.trim(),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: Hz.display.copyWith(fontSize: 24),
                              )
                            : const SizedBox.shrink(),
                      ),
                      if (hasPlace) ...[
                        const SizedBox(width: 8),
                        const Icon(
                          Icons.location_on_outlined,
                          size: 14,
                          color: Hz.muted,
                        ),
                        const SizedBox(width: 4),
                        Flexible(
                          child: Text(
                            place!.trim(),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              color: Hz.muted,
                              fontSize: 12.5,
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                  if (pills.isNotEmpty) ...[
                    const SizedBox(height: 10),
                    Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children: [
                        for (final pill in pills)
                          Container(
                            height: 26,
                            padding: const EdgeInsets.symmetric(horizontal: 10),
                            alignment: Alignment.center,
                            decoration: BoxDecoration(
                              color: const Color(0xFFF4F1EE),
                              borderRadius: BorderRadius.circular(999),
                            ),
                            child: Text(
                              homiziText(context, pill),
                              style: const TextStyle(
                                color: Hz.ink,
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                      ],
                    ),
                  ],
                ],
              ),
            ),
          if (promptTitle != null)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 10,
                ),
                decoration: BoxDecoration(
                  color: Hz.wash,
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      homiziText(context, promptTitle!),
                      style: const TextStyle(
                        color: Color(0xFFB3330F),
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      (promptAnswer ?? '').trim().isEmpty
                          ? homiziText(context, 'Your answer shows here')
                          : promptAnswer!.trim(),
                      style: const TextStyle(
                        color: Hz.muted,
                        fontSize: 13,
                        height: 1.45,
                      ),
                    ),
                  ],
                ),
              ),
            )
          else
            const SizedBox(height: 12),
        ],
      ),
    );
  }
}

/// `.thumbs .add`: an 88px dashed slot for one more photo, or the photo.
class HzPhotoSlot extends StatelessWidget {
  const HzPhotoSlot({
    required this.onTap,
    this.imageUrl,
    this.busy = false,
    super.key,
  });

  final VoidCallback? onTap;
  final String? imageUrl;
  final bool busy;

  @override
  Widget build(BuildContext context) {
    final url = imageUrl;
    return Semantics(
      button: true,
      label: homiziText(context, url == null ? 'Add photo' : 'Change photo'),
      child: GestureDetector(
        onTap: onTap,
        child: CustomPaint(
          foregroundPainter: url == null ? const _DashedBorder() : null,
          child: Container(
            height: 88,
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(18),
            ),
            clipBehavior: Clip.antiAlias,
            alignment: Alignment.center,
            child: busy
                ? const SizedBox(
                    width: 22,
                    height: 22,
                    child: HomiziLoader(size: 20),
                  )
                : url != null
                ? Image.network(
                    url,
                    frameBuilder: homiziPhotoFade,
                    width: double.infinity,
                    height: 88,
                    fit: BoxFit.cover,
                    errorBuilder: (_, _, _) => const Icon(
                      Icons.image_not_supported_outlined,
                      color: Hz.muted,
                    ),
                  )
                : Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(
                        Icons.add_rounded,
                        size: 20,
                        color: Color(0xFF4A5262),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        homiziText(context, 'Add photo'),
                        style: const TextStyle(
                          color: Color(0xFF4A5262),
                          fontSize: 12.5,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
          ),
        ),
      ),
    );
  }
}

class _DashedBorder extends CustomPainter {
  const _DashedBorder();

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = const Color(0xFFD8D1CA)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.5;
    final path = Path()
      ..addRRect(
        RRect.fromRectAndRadius(
          Offset.zero & size,
          const Radius.circular(18),
        ).deflate(0.75),
      );
    for (final metric in path.computeMetrics()) {
      var distance = 0.0;
      while (distance < metric.length) {
        canvas.drawPath(metric.extractPath(distance, distance + 5), paint);
        distance += 9;
      }
    }
  }

  @override
  bool shouldRepaint(_DashedBorder oldDelegate) => false;
}

/// `.prc`: one prompt to pick, with its picture, title, an example line
/// and a round tick.
class HzPromptChoice extends StatelessWidget {
  const HzPromptChoice({
    required this.art,
    required this.title,
    required this.example,
    required this.selected,
    required this.onTap,
    super.key,
  });

  final String art;
  final String title;
  final String example;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      selected: selected,
      child: Material(
        color: selected ? const Color(0xFFFFF8F4) : Colors.white,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: BorderSide(color: selected ? Hz.orange : Hz.line, width: 1.5),
        ),
        child: InkWell(
          customBorder: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
          ),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            child: Row(
              children: [
                HzArt(art, size: 56),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        homiziText(context, title),
                        style: const TextStyle(
                          fontFamily: 'PlusJakartaSans',
                          color: Hz.ink,
                          fontSize: 14.5,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        homiziText(context, example),
                        style: const TextStyle(
                          color: Hz.muted,
                          fontSize: 12.5,
                          height: 1.35,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 10),
                AnimatedContainer(
                  duration: const Duration(milliseconds: 250),
                  width: 24,
                  height: 24,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: selected ? Hz.orange : Colors.transparent,
                    border: Border.all(
                      color: selected ? Hz.orange : const Color(0xFFD8D1CA),
                      width: 2,
                    ),
                  ),
                  child: selected
                      ? const Icon(
                          Icons.check_rounded,
                          size: 14,
                          color: Colors.white,
                        )
                      : null,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// `.ans`: the peach answer box under the prompts. Its title, a two-line
/// text box, idea chips and the 0 / 150 counter.
class HzPromptAnswerBox extends StatelessWidget {
  const HzPromptAnswerBox({
    required this.title,
    required this.field,
    required this.ideas,
    required this.onIdea,
    required this.count,
    this.max = 150,
    super.key,
  });

  final String title;
  final Widget field;
  final List<String> ideas;
  final ValueChanged<String> onIdea;
  final int count;
  final int max;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: const Color(0xFFFFF8F4),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: const Color(0xFFF6D9CC), width: 1.5),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const HzArt('scene_chat', size: 56),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      homiziText(context, 'Your answer').toUpperCase(),
                      style: Hz.label.copyWith(
                        fontSize: 10.5,
                        color: const Color(0xFFCC3015),
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '${homiziText(context, title)}…',
                      style: Hz.display.copyWith(fontSize: 17),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          field,
          const SizedBox(height: 10),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              for (final idea in ideas)
                Material(
                  color: Colors.white,
                  shape: const StadiumBorder(side: BorderSide(color: Hz.line)),
                  child: InkWell(
                    customBorder: const StadiumBorder(),
                    onTap: () => onIdea(idea),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 7,
                      ),
                      child: Text(
                        homiziText(context, idea),
                        style: const TextStyle(
                          color: Hz.ink,
                          fontSize: 12.5,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              const Icon(Icons.star_border_rounded, size: 15, color: Hz.accent),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  homiziText(context, 'Real details get more replies.'),
                  style: const TextStyle(color: Hz.muted, fontSize: 12),
                ),
              ),
              Text(
                '$count / $max',
                style: const TextStyle(
                  color: Color(0xFF4A5262),
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
