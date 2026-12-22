import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:homizi/core/l10n/translate.dart';
import 'package:homizi/ui/design/hz.dart';

/// Canvas section title: "Inside the home", "Nearby places" with an
/// optional muted or underlined link on the right.
class HzSectionTitle extends StatelessWidget {
  const HzSectionTitle({
    required this.title,
    this.trailing,
    this.onTrailing,
    this.trailingKey,
    this.size = 17,
    super.key,
  });

  final String title;
  final String? trailing;
  final VoidCallback? onTrailing;
  final Key? trailingKey;
  final double size;

  @override
  Widget build(BuildContext context) {
    final link = trailing;
    return Row(
      children: [
        Expanded(
          child: Text(
            homiziText(context, title),
            style: Hz.display.copyWith(fontSize: size),
          ),
        ),
        if (link != null)
          GestureDetector(
            key: trailingKey,
            behavior: HitTestBehavior.opaque,
            onTap: onTrailing,
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 6),
              child: Text(
                homiziText(context, link),
                style: onTrailing == null
                    ? const TextStyle(fontSize: 12.5, color: Hz.muted)
                    : const TextStyle(
                        fontSize: 13.5,
                        fontWeight: FontWeight.w800,
                        color: Hz.ink,
                        decoration: TextDecoration.underline,
                      ),
              ),
            ),
          ),
      ],
    );
  }
}

/// An amenity from ListingMore: the picture with a small green tick and
/// its name below.
class HzAmenityTile extends StatelessWidget {
  const HzAmenityTile({
    required this.art,
    required this.label,
    this.width = 80,
    super.key,
  });

  final String art;
  final String label;
  final double width;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: width,
      child: Column(
        children: [
          SizedBox(
            width: 62,
            height: 50,
            child: Stack(
              clipBehavior: Clip.none,
              children: [
                Center(child: HzArt(art, size: 46)),
                const Positioned(
                  right: 0,
                  top: 0,
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      color: Color(0xFF16A34A),
                      shape: BoxShape.circle,
                    ),
                    child: Padding(
                      padding: EdgeInsets.all(2),
                      child: Icon(Icons.check, size: 10, color: Colors.white),
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 6),
          Text(
            homiziText(context, label),
            textAlign: TextAlign.center,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: Hz.ink,
              height: 1.25,
            ),
          ),
        ],
      ),
    );
  }
}

/// A house rule card from ListingMore: a big picture, the rule in bold and
/// a muted line.
class HzRuleCard extends StatelessWidget {
  const HzRuleCard({
    required this.art,
    required this.title,
    this.subtitle,
    super.key,
  });

  final String art;
  final String title;
  final String? subtitle;

  @override
  Widget build(BuildContext context) {
    final line = subtitle;
    return Container(
      width: 112,
      padding: const EdgeInsets.fromLTRB(8, 10, 8, 12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: Hz.line),
      ),
      child: Column(
        children: [
          HzArt(art, size: 68),
          const SizedBox(height: 8),
          Text(
            homiziText(context, title),
            textAlign: TextAlign.center,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              fontSize: 12.5,
              fontWeight: FontWeight.w800,
              color: Hz.ink,
              height: 1.25,
            ),
          ),
          if (line != null) ...[
            const SizedBox(height: 3),
            Text(
              homiziText(context, line),
              textAlign: TextAlign.center,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontSize: 11, color: Hz.muted),
            ),
          ],
        ],
      ),
    );
  }
}

/// A nearby place tile from ListingPlaces: a warm box with the picture,
/// the kind, the place's name and its distance in orange.
class HzPlaceTile extends StatelessWidget {
  const HzPlaceTile({
    required this.art,
    required this.kind,
    this.name = '',
    this.distance = '',
    super.key,
  });

  final Widget art;
  final String kind;
  final String name;
  final String distance;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(4, 6, 4, 8),
      decoration: BoxDecoration(
        color: Hz.wash,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Column(
        children: [
          SizedBox(height: 50, child: Center(child: art)),
          const SizedBox(height: 4),
          Text(
            homiziText(context, kind),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              fontSize: 12.5,
              fontWeight: FontWeight.w800,
              color: Hz.ink,
            ),
          ),
          if (name.trim().isNotEmpty)
            Text(
              homiziText(context, name),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontSize: 11, color: Hz.muted),
            ),
          if (distance.isNotEmpty)
            Text(
              distance,
              style: const TextStyle(
                fontSize: 11.5,
                fontWeight: FontWeight.w800,
                color: Hz.accent,
              ),
            ),
        ],
      ),
    );
  }
}

/// Canvas money box from WizardDetails: a capital label above a white
/// rounded box with "₹" and a big bold amount.
class HzMoneyField extends StatelessWidget {
  const HzMoneyField({
    required this.label,
    required this.controller,
    this.fieldKey,
    this.focusNode,
    this.inputFormatters = const [],
    this.hint = '0',
    super.key,
  });

  final String label;
  final TextEditingController controller;
  final Key? fieldKey;
  final FocusNode? focusNode;
  final List<TextInputFormatter> inputFormatters;
  final String hint;

  @override
  Widget build(BuildContext context) {
    OutlineInputBorder border(Color color, double width) => OutlineInputBorder(
      borderRadius: BorderRadius.circular(16),
      borderSide: BorderSide(color: color, width: width),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(homiziText(context, label).toUpperCase(), style: Hz.label),
        const SizedBox(height: 8),
        TextField(
          key: fieldKey,
          controller: controller,
          focusNode: focusNode,
          keyboardType: TextInputType.number,
          inputFormatters: inputFormatters,
          style: Hz.display.copyWith(fontSize: 19),
          decoration: InputDecoration(
            hintText: hint,
            hintStyle: Hz.display.copyWith(fontSize: 19, color: Hz.line),
            prefixIcon: Padding(
              padding: const EdgeInsets.only(left: 14, right: 6),
              child: Text(
                '₹',
                style: Hz.display.copyWith(fontSize: 19, color: Hz.muted),
              ),
            ),
            prefixIconConstraints: const BoxConstraints(minWidth: 0),
            filled: true,
            fillColor: Colors.white,
            contentPadding: const EdgeInsets.symmetric(
              horizontal: 12,
              vertical: 15,
            ),
            enabledBorder: border(Hz.line, 1.2),
            border: border(Hz.line, 1.2),
            focusedBorder: border(Hz.orange, 1.8),
          ),
        ),
      ],
    );
  }
}

/// A plain canvas card around a section: white, 20px corners, soft shadow.
class HzPanel extends StatelessWidget {
  const HzPanel({
    required this.child,
    this.padding = const EdgeInsets.all(16),
    super.key,
  });

  final Widget child;
  final EdgeInsets padding;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: padding,
      decoration: Hz.card(),
      child: child,
    );
  }
}
