import 'dart:typed_data';

import '../../core/models.dart';
import '../clustering/visit_clusterer.dart';

/// granted: 사진과 위치를 읽음. photosOnly: 사진은 읽지만 위치는 못 읽음.
enum GalleryAccess { granted, photosOnly, denied }

/// 휴대폰의 사진 앨범(카메라, 스크린샷, 메신저 등 앱별 폴더).
class Album {
  const Album({required this.id, required this.name, required this.count});

  final String id;
  final String name;
  final int count;
}

abstract class GallerySource {
  Future<GalleryAccess> requestAccess();

  /// 사진이 들어 있는 앨범 목록.
  Future<List<Album>> albums();

  /// [albumIds]가 비어 있으면 모든 앨범에서 읽는다.
  Future<List<PhotoRef>> photosBetween(
    DateTime fromUtc,
    DateTime toUtc, {
    Set<String> albumIds = const {},
  });
  Future<bool> exists(String assetId);
  Future<Uint8List?> thumbnail(String assetId, {int size = 300});
}

class GalleryScanner {
  GalleryScanner(this.source);

  final GallerySource source;

  /// [dayKst] 00:00부터 다음 날 04:00(한국 시간)까지의 사진을 방문 후보로
  /// 묶는다. [exclude]에 든 사진은 묶기 전에 뺀다.
  Future<List<VisitDraft>> draftsForDay(
    DateTime dayKst, {
    Set<String> exclude = const {},
    Set<String> albumIds = const {},
  }) async {
    final access = await source.requestAccess();
    if (access == GalleryAccess.denied) return [];

    final fromUtc = DateTime.utc(dayKst.year, dayKst.month, dayKst.day)
        .subtract(const Duration(hours: 9));
    final toUtc = fromUtc.add(const Duration(hours: 28));

    var photos = (await source.photosBetween(fromUtc, toUtc, albumIds: albumIds))
        .where((p) => !exclude.contains(p.assetId))
        .toList();
    if (access == GalleryAccess.photosOnly) {
      photos = [
        for (final p in photos)
          PhotoRef(assetId: p.assetId, takenAtUtc: p.takenAtUtc),
      ];
    }
    return clusterVisits(photos);
  }
}
