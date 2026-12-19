import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:homizi/features/host_flow/listing_spec.dart';
import 'package:homizi/features/listings/domain/listing_draft.dart';
import 'package:homizi/features/listings/domain/listing_payload.dart';
import 'package:homizi/features/listings/domain/listing_wizard.dart';

PhotoSlot _photo(String label, String asset, {bool primary = false}) =>
    PhotoSlot(
      label: label,
      isPrimary: primary,
      moderationStatus: 'approved',
      sampleAsset: asset,
    );

void main() {
  group('arrangeRoomPhotos', () {
    test('groups photos room by room in the shown order', () {
      final arranged = arrangeRoomPhotos([
        _photo('Kitchen', 'k1'),
        _photo('Room', 'r1', primary: true),
        _photo('WC', 'w1'),
        _photo('Room', 'r2'),
        _photo('Kitchen', 'k2'),
      ]);
      expect(
        [for (final p in arranged) p.sampleAsset],
        ['r1', 'r2', 'k1', 'k2', 'w1'],
      );
      expect(
        [for (final p in arranged) p.isPrimary],
        [true, false, false, false, false],
      );
      expect(photoSequenceGaps(arranged), isEmpty);
    });

    test('the chosen cover room photo moves first', () {
      final arranged = arrangeRoomPhotos([
        _photo('Room', 'r1'),
        _photo('Room', 'r2', primary: true),
        _photo('Kitchen', 'k1'),
        _photo('WC', 'w1'),
      ]);
      expect(arranged.first.sampleAsset, 'r2');
      expect(arranged.first.isPrimary, isTrue);
      expect(arranged.where((p) => p.isPrimary), hasLength(1));
    });

    test('a Kitchen, WC or Hall photo can be the cover', () {
      for (final label in ['Kitchen', 'WC', 'Hall']) {
        final arranged = arrangeRoomPhotos([
          _photo('Room', 'r1'),
          _photo('Kitchen', 'k1', primary: label == 'Kitchen'),
          _photo('WC', 'w1', primary: label == 'WC'),
          _photo('Hall', 'h1', primary: label == 'Hall'),
          _photo('Balcony', 'b1'),
        ]);
        expect(arranged.first.label, label);
        expect(arranged.first.isPrimary, isTrue);
        expect(arranged.where((p) => p.isPrimary), hasLength(1));
        // The rest keep the room order.
        expect(
          [for (final p in arranged.skip(1)) p.label],
          [
            for (final room in ['Room', 'Kitchen', 'WC', 'Hall', 'Balcony'])
              if (room != label) room,
          ],
        );
        expect(photoSequenceGaps(arranged), isEmpty);
      }
    });

    test('a balcony or exterior photo is never the cover', () {
      final arranged = arrangeRoomPhotos([
        _photo('Room', 'r1'),
        _photo('Kitchen', 'k1'),
        _photo('WC', 'w1'),
        _photo('Balcony', 'b1', primary: true),
        _photo('Building exterior', 'e1'),
      ]);
      expect(arranged.first.label, 'Room');
      expect(arranged.first.isPrimary, isTrue);
      expect(arranged.where((p) => p.isPrimary), hasLength(1));
      expect(canBeCoverPhoto('Balcony'), isFalse);
      expect(canBeCoverPhoto('Building exterior'), isFalse);
    });

    test('the chosen cover is saved at sort_order 0', () {
      final arranged = arrangeRoomPhotos([
        _photo('Room', 'r1'),
        _photo('Kitchen', 'k1', primary: true),
        _photo('WC', 'w1'),
        _photo('Building exterior', 'e1'),
      ]);
      final rows = photoSlotRows(
        propertyId: 'p-1',
        userId: 'u-1',
        photos: arranged,
      );
      expect(rows.first['sort_order'], 0);
      expect(rows.first['photo_type'], 'kitchen');
      expect(rows.last['photo_type'], 'exterior');
    });
  });

  testWidgets('the board shows each room with all its photos', (tester) async {
    PhotoSlot? removed;
    PhotoSlot? covered;
    String? picked;
    final photos = arrangeRoomPhotos([
      _photo('Room', 'assets/images/real/bedroom_b.webp', primary: true),
      _photo('Room', 'assets/images/real/bedroom_b.webp'),
      _photo('Kitchen', 'assets/images/real/kitchen.webp'),
    ]);
    await tester.binding.setSurfaceSize(const Size(390, 1600));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(
      ProviderScope(
        child: MaterialApp(
          home: Scaffold(
            body: SingleChildScrollView(
              child: ListingPhotoBoard(
                draft: ListingDraft(photos: photos),
                onPick: (label) => picked = label,
                onRemove: (photo) => removed = photo,
                onCover: (photo) => covered = photo,
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pump();

    for (final label in photoSequence) {
      expect(find.byKey(Key('listing-photo-room-$label')), findsOneWidget);
      expect(find.byKey(Key('listing-photo-slot-$label')), findsOneWidget);
    }
    expect(find.text('2 of $maxPhotosPerRoom'), findsOneWidget);
    expect(find.text('1 of $maxPhotosPerRoom'), findsOneWidget);
    expect(find.text('Needed'), findsOneWidget); // WC
    expect(find.text('Cover photo'), findsOneWidget);
    expect(find.byKey(const Key('listing-photo-remove')), findsNWidgets(3));
    // The second Room photo and the Kitchen photo can become the cover.
    expect(find.byKey(const Key('listing-photo-make-cover')), findsNWidgets(2));

    await tester.tap(find.byKey(const Key('listing-photo-make-cover')).first);
    expect(covered, same(photos[1]));
    await tester.tap(find.byKey(const Key('listing-photo-make-cover')).last);
    expect(covered, same(photos[2]));
    await tester.tap(find.byKey(const Key('listing-photo-remove')).last);
    expect(removed, same(photos[2]));
    await tester.tap(find.byKey(const Key('listing-photo-slot-Room')));
    expect(picked, 'Room');
  });

  testWidgets('a PG shows the Kitchen as optional', (tester) async {
    final photos = arrangeRoomPhotos([
      _photo('Room', 'assets/images/real/bedroom_b.webp', primary: true),
    ]);
    await tester.binding.setSurfaceSize(const Size(390, 1600));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(
      ProviderScope(
        child: MaterialApp(
          home: Scaffold(
            body: SingleChildScrollView(
              child: ListingPhotoBoard(
                draft: ListingDraft(
                  listingIntent: 'pg',
                  posterKind: 'pg',
                  photos: photos,
                ),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pump();

    // Only WC is still needed; Kitchen, Hall, Balcony and exterior are optional.
    expect(find.text('Needed'), findsOneWidget);
    expect(find.text('Optional'), findsNWidgets(4));
  });
}
