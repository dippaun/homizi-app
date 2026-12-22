import 'package:flutter_test/flutter_test.dart';
import 'package:homizi/core/media/avatar_ref.dart';
import 'package:homizi/core/media/photo_source.dart';

const _host = 'https://example.supabase.co/storage/v1';

void main() {
  group('storageImageUrl never returns a render (transform) URL', () {
    test('public render urls become the plain object url', () {
      expect(
        storageImageUrl(
          '$_host/render/image/public/avatars/user/avatar.png?width=720',
        ),
        '$_host/object/public/avatars/user/avatar.png',
      );
      expect(
        storageImageUrl(
          '$_host/render/image/public/profile-photos/u/1.jpg'
          '?width=1080&quality=85&resize=contain',
        ),
        '$_host/object/public/profile-photos/u/1.jpg',
      );
    });

    test('a cache stamp or a signed token is kept', () {
      expect(
        storageImageUrl(
          '$_host/render/image/public/avatars/u/avatar.png?v=42&width=720',
        ),
        '$_host/object/public/avatars/u/avatar.png?v=42',
      );
      expect(
        storageImageUrl(
          '$_host/render/image/sign/listing-photos/a.jpg?token=abc&height=810',
        ),
        '$_host/object/sign/listing-photos/a.jpg?token=abc',
      );
    });

    test('object urls, assets and other hosts pass through', () {
      const object = '$_host/object/public/avatars/user/avatar.png?v=1';
      expect(storageImageUrl(object), object);
      expect(storageImageUrl('assets/avatars/a.webp'), 'assets/avatars/a.webp');
      const other = 'https://cdn.example.com/photo.jpg?width=300';
      expect(storageImageUrl(other), other);
    });

    test('display helpers never hand a render url to an image widget', () {
      const refs = [
        '$_host/render/image/public/avatars/u/avatar.png?width=720',
        '$_host/render/image/public/profile-photos/u/1.jpg?width=1080',
        '$_host/object/public/profile-photos/u/1.jpg',
        '$_host/object/public/avatars/u/avatar.png?v=3',
      ];
      for (final ref in refs) {
        final avatar = displayAvatarRef(ref);
        final photo = photoRefForDisplay(ref);
        expect(avatar, isNotNull);
        expect(avatar, isNot(contains('/render/image/')));
        expect(photo, isNot(contains('/render/image/')));
        expect(avatar, isNot(contains('width=')));
      }
    });
  });
}
