import 'dart:typed_data';

import 'package:travel_record/core/models.dart';
import 'package:travel_record/features/gallery/gallery_scanner.dart';
import 'package:travel_record/features/places/place_service.dart';

class FakeGallery implements GallerySource {
  FakeGallery({this.access = GalleryAccess.granted, this.photos = const []});

  GalleryAccess access;
  List<PhotoRef> photos;

  @override
  Future<GalleryAccess> requestAccess() async => access;

  @override
  Future<List<PhotoRef>> photosBetween(DateTime fromUtc, DateTime toUtc) async {
    return [
      for (final p in photos)
        if (!p.takenAtUtc.isBefore(fromUtc) && p.takenAtUtc.isBefore(toUtc)) p,
    ];
  }

  @override
  Future<bool> exists(String assetId) async =>
      photos.any((p) => p.assetId == assetId);

  @override
  Future<Uint8List?> thumbnail(String assetId, {int size = 300}) async => null;
}

class FakePlaces implements PlaceService {
  FakePlaces([this.result = const []]);

  final List<Place> result;

  @override
  Future<List<Place>> nearby(double lat, double lng) async => result;

  @override
  Future<List<Place>> search(String keyword, {double? lat, double? lng}) async =>
      result;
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
