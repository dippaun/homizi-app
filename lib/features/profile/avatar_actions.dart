import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:homizi/core/l10n/translate.dart';
import 'package:homizi/core/theme/homizi_colors.dart';
import 'package:homizi/core/widgets/current_user_avatar.dart';
import 'package:homizi/core/widgets/listing_widgets.dart';
import 'package:homizi/features/account/account_gateway.dart';
import 'package:homizi/features/profile/photo_cropper.dart';
import 'package:homizi/ui/design/hz.dart';
import 'package:homizi/ui/kit/homizi_sheet.dart';
import 'package:image_picker/image_picker.dart';

/// Picks a camera or gallery image and lets the person frame a square.
Future<Uint8List?> pickSquareAvatar(
  BuildContext context, {
  required ImageSource source,
}) async {
  final picker = ImagePicker();
  final file = await picker.pickImage(
    source: source,
    maxWidth: 3200,
    imageQuality: 90,
  );
  if (file == null || !context.mounted) {
    return null;
  }
  final bytes = await file.readAsBytes();
  if (!context.mounted) {
    return null;
  }
  final framed = await framePhoto(
    context: context,
    bytes: bytes,
    aspects: const [PhotoAspectPreset.square],
    circular: true,
    saveKey: const Key('avatar-save'),
  );
  if (!context.mounted) {
    return null;
  }
  if (framed.unreadable) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(homiziText(context, 'The photo could not be cropped.')),
      ),
    );
    return null;
  }
  return framed.bytes;
}

class ProfilePhotoRow extends StatelessWidget {
  const ProfilePhotoRow({
    required this.name,
    required this.photoRef,
    required this.gateway,
    required this.onSaved,
    this.centered = false,
    super.key,
  });

  final String name;
  final String? photoRef;
  final AccountGateway gateway;
  final ValueChanged<String?> onSaved;

  /// Round portrait with a camera badge. The badge opens camera, gallery,
  /// and remove. The row of buttons stays for the tenant and host editors.
  final bool centered;

  @override
  Widget build(BuildContext context) {
    if (centered) {
      return _CenteredPhoto(row: this);
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        HostAvatar(
          name: name.isEmpty ? 'You' : name,
          photoRef: photoRef,
          radius: 36,
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            if (!kIsWeb)
              _PillButton(
                buttonKey: const Key('avatar-camera'),
                icon: Icons.photo_camera_outlined,
                label: 'Camera',
                onPressed: () => unawaited(_pick(context, ImageSource.camera)),
              ),
            _PillButton(
              buttonKey: const Key('avatar-gallery'),
              icon: Icons.photo_library_outlined,
              label: kIsWeb ? 'Choose photo' : 'Gallery',
              onPressed: () => unawaited(_pick(context, ImageSource.gallery)),
            ),
            if (photoRef != null && photoRef!.isNotEmpty)
              TextButton(
                key: const Key('avatar-remove'),
                onPressed: () => unawaited(_remove(context)),
                style: TextButton.styleFrom(foregroundColor: Hz.danger),
                child: Text(homiziText(context, 'Remove photo')),
              ),
          ],
        ),
      ],
    );
  }

  Future<void> _openPhotoMenu(BuildContext context) {
    return chooseProfilePhoto(
      context: context,
      gateway: gateway,
      photoRef: photoRef,
      onSaved: onSaved,
    );
  }

  Future<void> _pick(BuildContext context, ImageSource source) {
    return pickAndSaveProfilePhoto(
      context: context,
      gateway: gateway,
      source: source,
      onSaved: onSaved,
    );
  }

  Future<void> _remove(BuildContext context) {
    return removeSavedProfilePhoto(
      context: context,
      gateway: gateway,
      onSaved: onSaved,
    );
  }
}

/// Camera, gallery, or remove. The same sheet the profile photo row opens.
Future<void> chooseProfilePhoto({
  required BuildContext context,
  required AccountGateway gateway,
  required String? photoRef,
  required ValueChanged<String?> onSaved,
}) {
  return showHomiziSheet<void>(
    context: context,
    backgroundColor: Colors.white,
    showDragHandle: true,
    builder: (sheetContext) {
      final hasPhoto = photoRef != null && photoRef.isNotEmpty;
      void pick(ImageSource source) {
        Navigator.pop(sheetContext);
        unawaited(
          pickAndSaveProfilePhoto(
            context: context,
            gateway: gateway,
            source: source,
            onSaved: onSaved,
          ),
        );
      }

      return SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Center(child: HzArt('step_photo', size: 96)),
              const SizedBox(height: 10),
              Text.rich(
                TextSpan(
                  children: [
                    TextSpan(text: '${homiziText(sheetContext, 'Change')} '),
                    TextSpan(
                      text: homiziText(sheetContext, 'photo'),
                      style: Hz.serif.copyWith(fontSize: 22),
                    ),
                  ],
                ),
                textAlign: TextAlign.center,
                style: Hz.display.copyWith(fontSize: 21),
              ),
              const SizedBox(height: 4),
              Text(
                homiziText(
                  sheetContext,
                  'A clear face photo gets 2x more replies',
                ),
                textAlign: TextAlign.center,
                style: const TextStyle(fontSize: 13, color: Hz.muted),
              ),
              const SizedBox(height: 16),
              HzCardList(
                children: [
                  if (!kIsWeb)
                    HzRow(
                      rowKey: const Key('avatar-camera'),
                      leading: const _RoundIcon(Icons.photo_camera_outlined),
                      title: 'Camera',
                      subtitle: 'Take a new photo',
                      onTap: () => pick(ImageSource.camera),
                    ),
                  HzRow(
                    rowKey: const Key('avatar-gallery'),
                    leading: const _RoundIcon(Icons.photo_library_outlined),
                    title: kIsWeb ? 'Choose photo' : 'Gallery',
                    subtitle: 'Pick one you already have',
                    onTap: () => pick(ImageSource.gallery),
                  ),
                  if (hasPhoto)
                    HzRow(
                      rowKey: const Key('avatar-remove'),
                      leading: const _RoundIcon(
                        Icons.delete_outline_rounded,
                        danger: true,
                      ),
                      title: 'Remove photo',
                      titleColor: Hz.danger,
                      onTap: () {
                        Navigator.pop(sheetContext);
                        unawaited(
                          removeSavedProfilePhoto(
                            context: context,
                            gateway: gateway,
                            onSaved: onSaved,
                          ),
                        );
                      },
                    ),
                ],
              ),
            ],
          ),
        ),
      );
    },
  );
}

Future<void> pickAndSaveProfilePhoto({
  required BuildContext context,
  required AccountGateway gateway,
  required ImageSource source,
  required ValueChanged<String?> onSaved,
}) async {
  try {
    final bytes = await pickSquareAvatar(context, source: source);
    if (bytes == null) {
      return;
    }
    final stored = await gateway.saveProfilePhoto(bytes);
    if (context.mounted) {
      publishSavedAvatar(context, stored, bytes: bytes);
    }
    onSaved(stored);
  } on AccountFailure catch (error) {
    if (!context.mounted) {
      return;
    }
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(homiziText(context, error.message))));
  }
}

Future<void> removeSavedProfilePhoto({
  required BuildContext context,
  required AccountGateway gateway,
  required ValueChanged<String?> onSaved,
}) async {
  try {
    await gateway.removeProfilePhoto();
    if (context.mounted) {
      publishSavedAvatar(context, null);
    }
    onSaved(null);
  } on AccountFailure catch (error) {
    if (!context.mounted) {
      return;
    }
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(homiziText(context, error.message))));
  }
}

class _CenteredPhoto extends StatelessWidget {
  const _CenteredPhoto({required this.row});

  final ProfilePhotoRow row;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return SizedBox(
      width: 116,
      height: 116,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Align(
            child: DecoratedBox(
              decoration: const BoxDecoration(
                color: HomiziColors.white,
                shape: BoxShape.circle,
              ),
              child: Padding(
                padding: const EdgeInsets.all(4),
                child: Theme(
                  data: theme.copyWith(
                    textTheme: theme.textTheme.copyWith(
                      titleSmall: theme.textTheme.headlineSmall?.copyWith(
                        color: HomiziColors.ink,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                  child: HostAvatar(
                    name: row.name.isEmpty ? 'You' : row.name,
                    photoRef: row.photoRef,
                    radius: 44,
                  ),
                ),
              ),
            ),
          ),
          Positioned(
            right: 2,
            bottom: 6,
            child: Semantics(
              button: true,
              label: homiziText(context, 'Choose photo'),
              child: Tooltip(
                message: homiziText(context, 'Choose photo'),
                child: InkWell(
                  key: const Key('avatar-change'),
                  customBorder: const CircleBorder(),
                  onTap: () => unawaited(row._openPhotoMenu(context)),
                  child: Container(
                    width: 40,
                    height: 40,
                    decoration: BoxDecoration(
                      color: Hz.accent,
                      shape: BoxShape.circle,
                      border: Border.all(color: Colors.white, width: 3),
                      boxShadow: const [
                        BoxShadow(
                          color: Color(0x33D63E12),
                          blurRadius: 10,
                          offset: Offset(0, 4),
                        ),
                      ],
                    ),
                    child: const Icon(
                      Icons.photo_camera_rounded,
                      size: 18,
                      color: Colors.white,
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// A 44px peach circle holding a line icon, for the photo menu rows.
class _RoundIcon extends StatelessWidget {
  const _RoundIcon(this.icon, {this.danger = false});

  final IconData icon;
  final bool danger;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 44,
      height: 44,
      decoration: BoxDecoration(
        color: danger ? Hz.dangerWash : Hz.wash,
        shape: BoxShape.circle,
      ),
      child: Icon(icon, size: 21, color: danger ? Hz.danger : Hz.accent),
    );
  }
}

/// A white outlined pill with an icon, as the canvas chips.
class _PillButton extends StatelessWidget {
  const _PillButton({
    required this.buttonKey,
    required this.icon,
    required this.label,
    required this.onPressed,
  });

  final Key buttonKey;
  final IconData icon;
  final String label;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return OutlinedButton.icon(
      key: buttonKey,
      onPressed: onPressed,
      style: OutlinedButton.styleFrom(
        foregroundColor: Hz.ink,
        backgroundColor: Colors.white,
        minimumSize: const Size(0, 40),
        side: const BorderSide(color: Hz.line),
        shape: const StadiumBorder(),
        textStyle: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600),
      ),
      icon: Icon(icon, size: 18, color: Hz.accent),
      label: Text(homiziText(context, label)),
    );
  }
}
