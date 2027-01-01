import 'dart:typed_data';

import 'package:travel_record/core/models.dart';
import 'package:travel_record/features/gallery/gallery_scanner.dart';
import 'package:travel_record/features/launch/app_launcher.dart';
import 'package:travel_record/features/places/place_service.dart';
import 'package:travel_record/features/share/post_sharer.dart';

class FakeGallery implements GallerySource {
  FakeGallery({
    this.access = GalleryAccess.granted,
    this.photos = const [],
    this.albumOf = const {},
  });

  GalleryAccess access;
  List<PhotoRef> photos;

  /// 사진 ID → 앨범 ID. 없는 사진은 'etc' 앨범.
  Map<String, String> albumOf;

  @override
  Future<List<Album>> albums() async {
    final counts = <String, int>{};
    for (final p in photos) {
      final id = albumOf[p.assetId] ?? 'etc';
      counts[id] = (counts[id] ?? 0) + 1;
    }
    return [
      for (final e in counts.entries)
        Album(id: e.key, name: e.key, count: e.value),
    ];
  }

  @override
  Future<GalleryAccess> requestAccess() async => access;

  @override
  Future<List<PhotoRef>> photosBetween(
    DateTime fromUtc,
    DateTime toUtc, {
    Set<String> albumIds = const {},
  }) async {
    return [
      for (final p in photos)
        if (!p.takenAtUtc.isBefore(fromUtc) &&
            p.takenAtUtc.isBefore(toUtc) &&
            (albumIds.isEmpty ||
                albumIds.contains(albumOf[p.assetId] ?? 'etc')))
          p,
    ];
  }

  @override
  Future<bool> exists(String assetId) async =>
      photos.any((p) => p.assetId == assetId);

  @override
  Future<Uint8List?> thumbnail(String assetId, {int size = 300}) async => null;
}

class FakePlaces implements PlaceService {
  FakePlaces([this.result = const [], this.available = true]);

  final List<Place> result;

  @override
  final bool available;

  String? lastKeyword;

  @override
  Future<List<Place>> nearby(double lat, double lng) async => result;

  @override
  Future<List<Place>> search(String keyword, {double? lat, double? lng}) async {
    lastKeyword = keyword;
    return result;
  }
}

/// 2026-12-16 한국 시간 [hourKst]시 [minute]분에 찍은 사진.
PhotoRef photoKst(String id, int hourKst, int minute, {double? lat, double? lng}) {
  return PhotoRef(
    assetId: id,
    takenAtUtc: DateTime.utc(2026, 12, 16, hourKst, minute)
        .subtract(const Duration(hours: 9)),
    lat: lat,
    lng: lng,
  );
}

VisitDraft draftOf(List<PhotoRef> photos, {double? lat, double? lng}) {
  return VisitDraft(
    photos: photos,
    startUtc: photos.first.takenAtUtc,
    endUtc: photos.last.takenAtUtc,
    lat: lat,
    lng: lng,
  );
}

class FakeLauncher implements AppLauncher {
  FakeLauncher({this.works = true});

  final bool works;
  int cameraOpened = 0;
  int galleryOpened = 0;

  @override
  Future<bool> openCamera() async {
    cameraOpened++;
    return works;
  }

  @override
  Future<bool> openGallery() async {
    galleryOpened++;
    return works;
  }
}

class FakeSharer implements PostSharer {
  FakeSharer({this.works = true});

  final bool works;
  final List<Map<String, Object>> calls = [];

  @override
  Future<bool> share({
    required String text,
    required List<String> assetIds,
    String overlayText = '',
    OverlayPosition position = OverlayPosition.bottom,
  }) async {
    calls.add({
      'text': text,
      'assetIds': assetIds,
      'overlayText': overlayText,
      'position': position,
    });
    return works;
  }
}
