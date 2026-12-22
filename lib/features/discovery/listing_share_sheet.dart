import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:homizi/core/l10n/translate.dart';
import 'package:homizi/core/theme/homizi_colors.dart';
import 'package:homizi/features/discovery/listing_share_web.dart'
    if (dart.library.io) 'package:homizi/features/discovery/listing_share_stub.dart';
import 'package:homizi/ui/design/hz.dart';
import 'package:homizi/ui/design/hz_batch6.dart';
import 'package:homizi/ui/kit/homizi_sheet.dart';
import 'package:url_launcher/url_launcher.dart';

/// Public listing link. Hash routing matches the GitHub Pages app.
String listingShareLink(String listingId) {
  final base = Uri.base;
  final origin = base.hasScheme && base.host.isNotEmpty
      ? base.origin
      : 'https://dippaun.github.io';
  var path = base.path;
  if (path.isEmpty) {
    path = '/homizi-app/';
  }
  if (!path.endsWith('/')) {
    path = '$path/';
  }
  return '$origin$path#/listing/$listingId';
}

Future<void> showListingShareSheet({
  required BuildContext context,
  required String listingId,
  required String title,
  required String place,
}) async {
  final link = listingShareLink(listingId);
  final text = '$title\n$place\n$link';
  await showHomiziSheet<void>(
    context: context,
    backgroundColor: HomiziColors.clear,
    isScrollControlled: true,
    builder: (context) {
      return _ShareSheet(
        title: title,
        place: place,
        text: text,
        link: link,
      );
    },
  );
}

class _ShareSheet extends StatelessWidget {
  const _ShareSheet({
    required this.title,
    required this.place,
    required this.text,
    required this.link,
  });

  final String title;
  final String place;
  final String text;
  final String link;

  Future<void> _open(BuildContext context, Uri uri) async {
    final opened = await launchUrl(uri, mode: LaunchMode.externalApplication);
    if (!opened && context.mounted) {
      await _copy(context);
    }
  }

  Future<void> _copy(BuildContext context) async {
    await Clipboard.setData(ClipboardData(text: link));
    if (!context.mounted) {
      return;
    }
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(homiziText(context, 'Link copied'))));
  }

  @override
  Widget build(BuildContext context) {
    final via = <_ShareAction>[
      _ShareAction(
        label: 'Copy link',
        art: 'step_rules',
        onTap: () => _copy(context),
      ),
      _ShareAction(
        label: 'Email',
        art: 'lang_english',
        onTap: () => _open(
          context,
          Uri(
            scheme: 'mailto',
            queryParameters: {'subject': title, 'body': text},
          ),
        ),
      ),
      _ShareAction(
        label: 'More',
        art: 'glass_flatmates',
        onTap: () async {
          final shared = await shareWithDevice(
            title: title,
            text: text,
            url: link,
          );
          if (!shared && context.mounted) {
            await _copy(context);
          }
        },
      ),
    ];
    final apps = <_ShareAction>[
      _ShareAction(
        label: 'WhatsApp',
        icon: Icons.chat_bubble_outline_rounded,
        color: const Color(0xFF1FA855),
        onTap: () => _open(
          context,
          Uri.parse('https://wa.me/?text=${Uri.encodeComponent(text)}'),
        ),
      ),
      _ShareAction(
        label: 'Instagram',
        icon: Icons.photo_camera_outlined,
        color: const Color(0xFFD6336C),
        onTap: () async {
          await _copy(context);
          if (!context.mounted) {
            return;
          }
          await _open(context, Uri.parse('https://www.instagram.com/'));
        },
      ),
      _ShareAction(
        label: 'SMS',
        icon: Icons.sms_outlined,
        color: const Color(0xFF2F6FDE),
        onTap: () =>
            _open(context, Uri(scheme: 'sms', queryParameters: {'body': text})),
      ),
      _ShareAction(
        label: 'Telegram',
        icon: Icons.send_outlined,
        color: const Color(0xFF1E8FC9),
        onTap: () => _open(
          context,
          Uri.parse(
            'https://t.me/share/url?url=${Uri.encodeComponent(link)}&text=${Uri.encodeComponent(title)}',
          ),
        ),
      ),
      _ShareAction(
        label: 'X',
        icon: Icons.tag,
        color: const Color(0xFFEFEAE5),
        onTap: () => _open(
          context,
          Uri.parse(
            'https://twitter.com/intent/tweet?text=${Uri.encodeComponent(text)}',
          ),
        ),
      ),
    ];
    final shortLink = link.replaceFirst(RegExp('^https?://'), '');
    return DecoratedBox(
      decoration: const BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      child: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(22, 10, 22, 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(
                child: Container(
                  width: 40,
                  height: 5,
                  decoration: BoxDecoration(
                    color: const Color(0xFFD9D2CB),
                    borderRadius: BorderRadius.circular(5),
                  ),
                ),
              ),
              const SizedBox(height: 14),
              Row(
                children: [
                  Expanded(
                    child: Text.rich(
                      TextSpan(
                        children: [
                          TextSpan(
                            text: '${homiziText(context, 'Share this')} ',
                          ),
                          TextSpan(
                            text: homiziText(context, 'home'),
                            style: Hz.serif.copyWith(fontSize: 23),
                          ),
                        ],
                      ),
                      key: const Key('listing-share-dialog'),
                      style: Hz.display.copyWith(fontSize: 22),
                    ),
                  ),
                  const HzArt('splash_flatmates', size: 56),
                ],
              ),
              const SizedBox(height: 10),
              DecoratedBox(
                decoration: Hz.card(radius: 18),
                child: Padding(
                  padding: const EdgeInsets.all(10),
                  child: Row(
                    children: [
                      Container(
                        width: 72,
                        height: 64,
                        decoration: BoxDecoration(
                          color: Hz.wash,
                          borderRadius: BorderRadius.circular(14),
                        ),
                        alignment: Alignment.center,
                        child: const HzArt('bhk_2', size: 58),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              title,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: Hz.display.copyWith(fontSize: 15.5),
                            ),
                            if (place.trim().isNotEmpty)
                              Text(
                                place,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontSize: 12.5,
                                  color: Hz.muted,
                                ),
                              ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 12),
              Container(
                padding: const EdgeInsets.fromLTRB(8, 6, 6, 6),
                decoration: BoxDecoration(
                  color: Hz.wash,
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Row(
                  children: [
                    const HzArt('step_rules', size: 34),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        shortLink,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                          color: Hz.ink,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    GestureDetector(
                      key: const Key('listing-share-copy'),
                      onTap: () => unawaited(_copy(context)),
                      child: Container(
                        height: 36,
                        padding: const EdgeInsets.symmetric(horizontal: 18),
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          color: Hz.accent,
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Text(
                          homiziText(context, 'Copy'),
                          style: const TextStyle(
                            color: Colors.white,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),
              _Label(homiziText(context, 'Or share via')),
              const SizedBox(height: 8),
              Row(
                children: [
                  for (final action in via)
                    Expanded(child: _ShareTile(action: action)),
                ],
              ),
              const SizedBox(height: 14),
              _Label(homiziText(context, 'Apps on your phone')),
              const SizedBox(height: 8),
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: [
                    for (final action in apps)
                      SizedBox(width: 72, child: _ShareTile(action: action)),
                  ],
                ),
              ),
              const SizedBox(height: 18),
              HzSecondaryButton(
                label: 'Cancel',
                onPressed: () => Navigator.of(context).maybePop(),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Label extends StatelessWidget {
  const _Label(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    return Text(
      text.toUpperCase(),
      style: Hz.label.copyWith(fontSize: 11),
    );
  }
}

class _ShareAction {
  const _ShareAction({
    required this.label,
    required this.onTap,
    this.art,
    this.icon,
    this.color,
  });

  final String label;
  final String? art;
  final IconData? icon;
  final Color? color;
  final VoidCallback onTap;
}

class _ShareTile extends StatelessWidget {
  const _ShareTile({required this.action});

  final _ShareAction action;

  @override
  Widget build(BuildContext context) {
    final art = action.art;
    final color = action.color ?? Hz.accent;
    final light = color.computeLuminance() > 0.5;
    return InkWell(
      key: Key('listing-share-${action.label.toLowerCase()}'),
      onTap: () {
        final navigator = Navigator.of(context);
        action.onTap();
        if (navigator.canPop()) {
          navigator.pop();
        }
      },
      borderRadius: BorderRadius.circular(16),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: Column(
          children: [
            if (art != null)
              HzArt(art, size: 58)
            else
              Container(
                width: 52,
                height: 52,
                decoration: BoxDecoration(
                  color: color,
                  borderRadius: BorderRadius.circular(16),
                  boxShadow: light
                      ? null
                      : [
                          BoxShadow(
                            color: color.withValues(alpha: 0.3),
                            blurRadius: 12,
                            offset: const Offset(0, 6),
                          ),
                        ],
                ),
                child: Icon(
                  action.icon,
                  color: light ? Hz.ink : Colors.white,
                ),
              ),
            const SizedBox(height: 6),
            Text(
              homiziText(context, action.label),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                color: Hz.ink,
                fontSize: 12,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
