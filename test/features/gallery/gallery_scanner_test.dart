import 'package:flutter_test/flutter_test.dart';
import 'package:travel_record/features/gallery/gallery_scanner.dart';

import '../../fakes.dart';

void main() {
  final day = DateTime(2026, 12, 16);

  test('위치 권한이 없으면 모든 방문이 장소 미정', () async {
    final scanner = GalleryScanner(FakeGallery(
      access: GalleryAccess.photosOnly,
      photos: [
        photoKst('a', 12, 0, lat: 37.5, lng: 127.0),
        photoKst('b', 12, 5, lat: 37.5, lng: 127.0),
      ],
    ));
    final drafts = await scanner.draftsForDay(day);
    expect(drafts.single.lat, isNull);
    expect(drafts.single.photos.length, 2);
  });

  test('권한 거부면 빈 목록을 돌려주고 예외가 없다', () async {
    final scanner = GalleryScanner(FakeGallery(
      access: GalleryAccess.denied,
      photos: [photoKst('a', 12, 0, lat: 37.5, lng: 127.0)],
    ));
    expect(await scanner.draftsForDay(day), isEmpty);
  });

  test('다음 날 새벽 4시 이전 사진은 포함, 이후는 제외', () async {
    final scanner = GalleryScanner(FakeGallery(photos: [
      photoKst('late', 25, 0, lat: 37.5, lng: 127.0), // 12/17 01:00
      photoKst('next', 29, 0, lat: 37.5, lng: 127.0), // 12/17 05:00
    ]));
    final drafts = await scanner.draftsForDay(day);
    expect(drafts.single.photos.single.assetId, 'late');
  });

  test('전날 사진은 제외', () async {
    final scanner = GalleryScanner(FakeGallery(photos: [
      photoKst('yesterday', -1, 0, lat: 37.5, lng: 127.0), // 12/15 23:00
    ]));
    expect(await scanner.draftsForDay(day), isEmpty);
  });

  test('제외 목록의 사진은 묶기 전에 빠진다', () async {
    final scanner = GalleryScanner(FakeGallery(photos: [
      photoKst('a', 12, 0, lat: 37.5, lng: 127.0),
      photoKst('b', 12, 5, lat: 37.5, lng: 127.0),
    ]));
    final drafts = await scanner.draftsForDay(day, exclude: {'a'});
    expect(drafts.single.photos.single.assetId, 'b');
  });
}
