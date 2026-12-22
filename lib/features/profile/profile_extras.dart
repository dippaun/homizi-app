import 'dart:async';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:homizi/core/backend/registration_repository.dart';
import 'package:homizi/core/l10n/translate.dart';
import 'package:homizi/core/media/photo_source.dart';
import 'package:homizi/core/theme/homizi_colors.dart';
import 'package:homizi/features/owner/owner_rules.dart';
import 'package:homizi/features/profile/photo_editor.dart';
import 'package:http/http.dart' as http;
import 'package:image_picker/image_picker.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// The three prompts the profile stores. Keys match `profile_prompts`.
const profilePromptQuestions = <String, String>{
  'sunday_at_home': 'A perfect Sunday at home looks like',
  'the_flatmate_i_am': 'The flatmate I am',
  'what_i_do_differently': 'House rule I live by',
};

class ProfilePhotoTile {
  const ProfilePhotoTile({required this.position, required this.path});

  final int position;
  final String path;
}

class ProfilePromptAnswer {
  const ProfilePromptAnswer({
    required this.key,
    required this.question,
    required this.answer,
  });

  final String key;
  final String question;
  final String answer;
}

class ProfileMedia {
  const ProfileMedia({
    this.photos = const [],
    this.prompts = const [],
    this.replyMinutes,
  });

  final List<ProfilePhotoTile> photos;
  final List<ProfilePromptAnswer> prompts;
  final int? replyMinutes;

  bool get isEmpty => photos.isEmpty && prompts.isEmpty && replyMinutes == null;
}

ProfileMedia profileMediaFromRpc(Object? raw) {
  if (raw is! Map) {
    return const ProfileMedia();
  }
  final row = Map<String, dynamic>.from(raw);
  if (row['ok'] != true) {
    return const ProfileMedia();
  }
  final photos = <ProfilePhotoTile>[];
  final photoRaw = row['photos'];
  if (photoRaw is List) {
    for (final item in photoRaw) {
      if (item is! Map) {
        continue;
      }
      final map = Map<String, dynamic>.from(item);
      final position = map['position'];
      final path = map['path'];
      if (position is! num || path is! String || path.trim().isEmpty) {
        continue;
      }
      photos.add(ProfilePhotoTile(position: position.toInt(), path: path));
    }
  }
  final prompts = <ProfilePromptAnswer>[];
  final promptRaw = row['prompts'];
  if (promptRaw is List) {
    for (final item in promptRaw) {
      if (item is! Map) {
        continue;
      }
      final map = Map<String, dynamic>.from(item);
      final key = map['key'];
      final answer = map['answer'];
      if (key is! String || answer is! String || answer.trim().isEmpty) {
        continue;
      }
      final question = map['question'];
      prompts.add(
        ProfilePromptAnswer(
          key: key,
          question: question is String && question.trim().isNotEmpty
              ? question
              : (profilePromptQuestions[key] ?? key),
          answer: answer.trim(),
        ),
      );
    }
  }
  return ProfileMedia(photos: photos, prompts: prompts);
}

/// Photos, prompts, and measured reply time. A missing migration or a
/// signed-out session returns empty instead of throwing.
class ProfileMediaStore {
  ProfileMediaStore(this._client);

  final SupabaseClient? _client;

  static ProfileMediaStore? tryLive() {
    try {
      return ProfileMediaStore(Supabase.instance.client);
    } catch (_) {
      return null;
    }
  }

  String? urlFor(String path) {
    final client = _client;
    if (client == null || path.trim().isEmpty) {
      return null;
    }
    return storageImageUrl(
      client.storage.from('profile-photos').getPublicUrl(path),
    );
  }

  Future<ProfileMedia> load({String? userId}) async {
    final client = _client;
    if (client == null || client.auth.currentUser == null) {
      return const ProfileMedia();
    }
    try {
      final raw = await client.rpc<dynamic>(
        'profile_media',
        params: {'p_user': userId},
      );
      final media = profileMediaFromRpc(raw);
      final minutes = await replyMinutes(userId ?? client.auth.currentUser!.id);
      return ProfileMedia(
        photos: media.photos,
        prompts: media.prompts,
        replyMinutes: minutes,
      );
    } catch (_) {
      return const ProfileMedia();
    }
  }

  Future<int?> replyMinutes(String userId) async {
    final client = _client;
    if (client == null) {
      return null;
    }
    try {
      final raw = await client.rpc<dynamic>(
        'reply_about_minutes',
        params: {'p_user': userId},
      );
      if (raw is int) {
        return raw;
      }
      if (raw is num) {
        return raw.round();
      }
      return null;
    } catch (_) {
      return null;
    }
  }

  /// Lets the person choose a photo file. Null when nothing was chosen.
  Future<Uint8List?> pickPhoto() async {
    final picked = await ImagePicker().pickImage(
      source: ImageSource.gallery,
      maxWidth: 2400,
      maxHeight: 2400,
      imageQuality: 92,
    );
    return picked?.readAsBytes();
  }

  /// A saved photo's bytes, so it can be cropped again. Null on any failure.
  Future<Uint8List?> download(String path) async {
    final url = urlFor(path);
    return url == null ? null : downloadUrl(url);
  }

  /// The bytes behind a public photo address. Null on any failure.
  Future<Uint8List?> downloadUrl(String url) async {
    try {
      final response = await http.get(Uri.parse(url));
      return response.statusCode == 200 ? response.bodyBytes : null;
    } on Object {
      return null;
    }
  }

  /// Pick, crop and save one photo. [position] is 1 to 6. A [replacingPath]
  /// is deleted once the new photo is saved. Returns null when saved or when
  /// the person cancelled, otherwise a message to show.
  Future<String?> chooseAndSave(
    BuildContext context, {
    required int position,
    String? replacingPath,
  }) async {
    final Uint8List? bytes;
    try {
      bytes = await pickPhoto();
    } on Object {
      return 'That photo could not be opened.';
    }
    if (bytes == null || !context.mounted) {
      return null;
    }
    return editAndSave(
      context,
      bytes,
      position: position,
      replacingPath: replacingPath,
    );
  }

  /// Crop [bytes] in the photo editor, then save the result.
  Future<String?> editAndSave(
    BuildContext context,
    Uint8List bytes, {
    required int position,
    String? replacingPath,
  }) async {
    final edited = await PhotoEditorPage.open(context, bytes);
    if (edited == null) {
      return null;
    }
    return saveBytes(edited, position: position, replacingPath: replacingPath);
  }

  /// Saves an edited JPEG as photo [position]. Every photo gets its own file
  /// name, so removing or moving one never overwrites another.
  Future<String?> saveBytes(
    Uint8List bytes, {
    required int position,
    String? replacingPath,
  }) async {
    final client = _client;
    final user = client?.auth.currentUser;
    if (client == null || user == null) {
      return 'Sign in to add a photo.';
    }
    if (position < 1 || position > 6) {
      return 'You can keep up to 6 photos.';
    }
    final stamp = DateTime.now().millisecondsSinceEpoch;
    final path = '${user.id.toLowerCase()}/p$stamp.jpg';
    try {
      await client.storage
          .from('profile-photos')
          .uploadBinary(
            path,
            bytes,
            fileOptions: const FileOptions(
              contentType: 'image/jpeg',
              cacheControl: '31536000',
            ),
          );
    } on Object {
      return 'That photo could not be saved.';
    }
    try {
      final raw = await client.rpc<dynamic>(
        'save_profile_photo',
        params: {'p_position': position, 'p_storage_path': path},
      );
      if (raw is Map && raw['ok'] == false) {
        await _discard(path);
        return 'That photo could not be saved.';
      }
    } on Object {
      await _discard(path);
      return 'That photo could not be saved.';
    }
    if (replacingPath != null && replacingPath != path) {
      await _discard(replacingPath);
    }
    return null;
  }

  Future<void> _discard(String path) async {
    try {
      await _client?.storage.from('profile-photos').remove([path]);
    } on Object {
      // A leftover file is never listed, because the row is the source.
    }
  }

  /// Saves a cropped photo as the round profile photo (the avatar other
  /// people see on cards). Returns null when saved, else a message.
  Future<String?> saveAvatar(Uint8List edited) async {
    final client = _client;
    final user = client?.auth.currentUser;
    if (client == null || user == null) {
      return 'Sign in to change your profile photo.';
    }
    final png = await squareAvatarPng(edited);
    if (png == null) {
      return 'That photo could not be saved.';
    }
    final path = '${user.id}/avatar.png';
    try {
      await client.storage
          .from('avatars')
          .uploadBinary(
            path,
            png,
            fileOptions: const FileOptions(
              upsert: true,
              contentType: 'image/png',
              cacheControl: '0',
            ),
          );
      final base = client.storage.from('avatars').getPublicUrl(path);
      final stamp = DateTime.now().millisecondsSinceEpoch;
      final url = '$base?v=$stamp';
      final rows = await client
          .from('account_identity')
          .update({'avatar_path': url})
          .eq('user_id', user.id)
          .select('user_id');
      if (rows.isEmpty) {
        await RegistrationRepository.mirrorIdentity(avatarPath: url);
      }
      return null;
    } on Object {
      return 'That photo could not be saved.';
    }
  }

  /// Clears the round profile photo. Returns null when done.
  Future<String?> removeAvatar() async {
    final client = _client;
    final user = client?.auth.currentUser;
    if (client == null || user == null) {
      return 'Sign in to change your profile photo.';
    }
    try {
      try {
        await client.storage.from('avatars').remove(['${user.id}/avatar.png']);
      } on Object {
        // A missing file still clears the profile column.
      }
      await client
          .from('account_identity')
          .update({'avatar_path': null})
          .eq('user_id', user.id);
      return null;
    } on Object {
      return 'That photo could not be removed.';
    }
  }

  /// Removes photo [position]. Returns null when removed, else a message.
  Future<String?> remove(int position) async {
    final client = _client;
    final user = client?.auth.currentUser;
    if (client == null || user == null) {
      return 'Sign in to change your photos.';
    }
    try {
      final raw = await client.rpc<dynamic>(
        'remove_profile_photo',
        params: {'p_position': position},
      );
      if (raw is Map && raw['ok'] == false) {
        return 'That photo could not be removed. Try again.';
      }
      final path = raw is Map ? raw['path'] : null;
      if (path is String && path.isNotEmpty) {
        await _discard(path);
      }
      return null;
    } on Object {
      return 'That photo could not be removed. Try again.';
    }
  }

  /// Puts the photos in a new order. [order] lists the current positions in
  /// the order wanted. Returns null when done, else a message.
  Future<String?> move(List<int> order) async {
    final client = _client;
    if (client == null || client.auth.currentUser == null) {
      return 'Sign in to change your photos.';
    }
    try {
      final raw = await client.rpc<dynamic>(
        'reorder_profile_photos',
        params: {'p_order': order},
      );
      if (raw is Map && raw['ok'] == false) {
        return 'The photos could not be moved. Try again.';
      }
      return null;
    } on Object {
      return 'The photos could not be moved. Try again.';
    }
  }

  Future<String?> savePrompt(String key, String answer) async {
    final client = _client;
    if (client == null || client.auth.currentUser == null) {
      return 'Sign in to save an answer.';
    }
    if (answer.trim().length > 150) {
      return 'Keep it to 150 characters.';
    }
    try {
      final raw = await client.rpc<dynamic>(
        'save_profile_prompt',
        params: {'p_key': key, 'p_answer': answer.trim()},
      );
      if (raw is Map && raw['ok'] == false) {
        return 'That answer could not be saved.';
      }
      return null;
    } catch (_) {
      return 'That answer could not be saved.';
    }
  }
}

/// Own editor, or the same block a visitor sees. Empty sections stay hidden
/// on a visitor view. The editor always offers the six slots and three prompts.
class ProfileExtrasPanel extends StatefulWidget {
  const ProfileExtrasPanel({this.userId, this.own = false, super.key});

  /// Null loads the signed-in person.
  final String? userId;
  final bool own;

  @override
  State<ProfileExtrasPanel> createState() => _ProfileExtrasPanelState();
}

class _ProfileExtrasPanelState extends State<ProfileExtrasPanel> {
  ProfileMedia _media = const ProfileMedia();
  var _loaded = false;
  String? _note;
  final _answers = <String, TextEditingController>{};

  @override
  void initState() {
    super.initState();
    for (final key in profilePromptQuestions.keys) {
      _answers[key] = TextEditingController();
    }
    unawaited(_load());
  }

  @override
  void didUpdateWidget(ProfileExtrasPanel oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.userId != widget.userId || oldWidget.own != widget.own) {
      unawaited(_load());
    }
  }

  @override
  void dispose() {
    for (final controller in _answers.values) {
      controller.dispose();
    }
    super.dispose();
  }

  Future<void> _load() async {
    final store = ProfileMediaStore.tryLive();
    if (store == null) {
      if (mounted) {
        setState(() => _loaded = true);
      }
      return;
    }
    final media = await store.load(userId: widget.own ? null : widget.userId);
    if (!mounted) {
      return;
    }
    for (final entry in _answers.entries) {
      final match = media.prompts.where((item) => item.key == entry.key);
      entry.value.text = match.isEmpty ? '' : match.first.answer;
    }
    setState(() {
      _media = media;
      _loaded = true;
    });
  }

  @override
  Widget build(BuildContext context) {
    if (!_loaded) {
      return const SizedBox.shrink();
    }
    if (!widget.own && _media.isEmpty) {
      return const SizedBox.shrink();
    }
    final reply = repliesInAboutMinutes(_media.replyMinutes);
    return Column(
      key: const Key('profile-extras'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (reply != null)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Text(
              homiziText(context, reply),
              key: const Key('profile-reply-minutes'),
              style: const TextStyle(color: HomiziColors.inkSoft),
            ),
          ),
        if (widget.own || _media.photos.isNotEmpty) _photos(context),
        if (widget.own || _media.prompts.isNotEmpty) _prompts(context),
        if ((_note ?? '').isNotEmpty)
          Text(
            homiziText(context, _note!),
            style: const TextStyle(color: HomiziColors.error, fontSize: 12),
          ),
      ],
    );
  }

  Widget _photos(BuildContext context) {
    final store = ProfileMediaStore.tryLive();
    final byPosition = {
      for (final photo in _media.photos) photo.position: photo,
    };
    final count = widget.own ? 6 : _media.photos.length;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          homiziText(context, 'Photos'),
          style: const TextStyle(fontWeight: FontWeight.w700),
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (var index = 0; index < count; index++)
              _tile(context, store, index + 1, byPosition[index + 1]),
          ],
        ),
        const SizedBox(height: 12),
      ],
    );
  }

  Widget _tile(
    BuildContext context,
    ProfileMediaStore? store,
    int position,
    ProfilePhotoTile? photo,
  ) {
    final url = photo == null ? null : store?.urlFor(photo.path);
    return SizedBox(
      width: 96,
      child: Column(
        children: [
          InkWell(
            key: Key('profile-photo-$position'),
            onTap: !widget.own
                ? null
                : () async {
                    final error = await store?.chooseAndSave(
                      context,
                      position: position,
                      replacingPath: photo?.path,
                    );
                    if (!mounted) {
                      return;
                    }
                    setState(() => _note = error);
                    if (error == null) {
                      await _load();
                    }
                  },
            child: Container(
              width: 96,
              height: 96,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: HomiziColors.soft,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: HomiziColors.line),
                image: url == null
                    ? null
                    : DecorationImage(
                        image: NetworkImage('$url?v=${photo?.path.hashCode}'),
                        fit: BoxFit.cover,
                      ),
              ),
              child: url == null && widget.own
                  ? const Icon(
                      Icons.add_a_photo_outlined,
                      color: HomiziColors.inkSoft,
                    )
                  : null,
            ),
          ),
          if (widget.own && photo != null)
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                if (position > 1)
                  IconButton(
                    key: Key('profile-photo-earlier-$position'),
                    tooltip: 'Move earlier',
                    onPressed: () => unawaited(_shift(position, -1)),
                    icon: const Icon(Icons.chevron_left),
                  ),
                IconButton(
                  key: Key('profile-photo-remove-$position'),
                  tooltip: 'Remove',
                  onPressed: () async {
                    await store?.remove(position);
                    await _load();
                  },
                  icon: const Icon(Icons.close, size: 18),
                ),
                if (position < _media.photos.length)
                  IconButton(
                    key: Key('profile-photo-later-$position'),
                    tooltip: 'Move later',
                    onPressed: () => unawaited(_shift(position, 1)),
                    icon: const Icon(Icons.chevron_right),
                  ),
              ],
            ),
        ],
      ),
    );
  }

  Future<void> _shift(int position, int delta) async {
    final order = [for (final photo in _media.photos) photo.position];
    final index = order.indexOf(position);
    final next = index + delta;
    if (index < 0 || next < 0 || next >= order.length) {
      return;
    }
    final swap = order[index];
    order[index] = order[next];
    order[next] = swap;
    await ProfileMediaStore.tryLive()?.move(order);
    await _load();
  }

  Widget _prompts(BuildContext context) {
    if (!widget.own) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          for (final prompt in _media.prompts) ...[
            Text(
              homiziText(context, prompt.question),
              style: const TextStyle(color: HomiziColors.inkSoft, fontSize: 12),
            ),
            const SizedBox(height: 2),
            Text(prompt.answer),
            const SizedBox(height: 10),
          ],
        ],
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (final entry in profilePromptQuestions.entries) ...[
          Text(
            homiziText(context, entry.value),
            style: const TextStyle(fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 4),
          TextField(
            key: Key('profile-prompt-${entry.key}'),
            controller: _answers[entry.key],
            maxLength: 150,
            minLines: 1,
            maxLines: 3,
            decoration: const InputDecoration(hintText: 'Optional'),
          ),
          Align(
            alignment: Alignment.centerLeft,
            child: TextButton(
              key: Key('profile-prompt-save-${entry.key}'),
              onPressed: () async {
                final error = await ProfileMediaStore.tryLive()?.savePrompt(
                  entry.key,
                  _answers[entry.key]?.text ?? '',
                );
                if (!mounted) {
                  return;
                }
                setState(() => _note = error);
                if (error == null) {
                  await _load();
                }
              },
              child: Text(homiziText(context, 'Save')),
            ),
          ),
        ],
      ],
    );
  }
}
