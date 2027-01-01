import 'dart:typed_data';

import 'package:photo_manager/photo_manager.dart';

import '../../core/models.dart';
import 'gallery_scanner.dart';

/// 휴대폰 갤러리를 photo_manager로 읽는다.
class PhotoManagerGallerySource implements GallerySource {
  @override
  Future<GalleryAccess> requestAccess() async {
    final state = await PhotoManager.requestPermissionExtend();
    return state.hasAccess ? GalleryAccess.granted : GalleryAccess.denied;
  }

  @override
  Future<List<Album>> albums() async {
    final paths = await PhotoManager.getAssetPathList(
      type: RequestType.image,
      hasAll: false,
    );
    final out = <Album>[];
    for (final path in paths) {
      out.add(Album(
        id: path.id,
        name: path.name,
        count: await path.assetCountAsync,
      ));
    }
    return out;
  }

  @override
  Future<List<PhotoRef>> photosBetween(
    DateTime fromUtc,
    DateTime toUtc, {
    Set<String> albumIds = const {},
  }) async {
    final filter = FilterOptionGroup(
      createTimeCond: DateTimeCond(min: fromUtc.toLocal(), max: toUtc.toLocal()),
    );
    final all = albumIds.isEmpty;
    final paths = await PhotoManager.getAssetPathList(
      type: RequestType.image,
      filterOption: filter,
      hasAll: all,
      onlyAll: all,
    );
    final seen = <String>{};
    final assets = <AssetEntity>[];
    for (final path in paths) {
      if (!all && !albumIds.contains(path.id)) continue;
      final count = await path.assetCountAsync;
      if (count == 0) continue;
      for (final asset in await path.getAssetListRange(start: 0, end: count)) {
        if (seen.add(asset.id)) assets.add(asset);
      }
    }
    assets.sort((a, b) => a.createDateTime.compareTo(b.createDateTime));

    final out = <PhotoRef>[];
    for (final asset in assets) {
      double? lat;
      double? lng;
      try {
        final dynamic position = await asset.latlngAsync();
        lat = (position?.latitude as num?)?.toDouble();
        lng = (position?.longitude as num?)?.toDouble();
      } catch (_) {
        // 위치를 읽지 못한 사진은 위치 없음으로 둔다.
      }
      final missing = lat == null || lng == null || (lat == 0 && lng == 0);
      out.add(PhotoRef(
        assetId: asset.id,
        takenAtUtc: asset.createDateTime.toUtc(),
        lat: missing ? null : lat,
        lng: missing ? null : lng,
      ));
    }
    return out;
  }

  @override
  Future<bool> exists(String assetId) async {
    return await AssetEntity.fromId(assetId) != null;
  }

  @override
  Future<Uint8List?> thumbnail(String assetId, {int size = 300}) async {
    final asset = await AssetEntity.fromId(assetId);
    if (asset == null) return null;
    return asset.thumbnailDataWithSize(ThumbnailSize(size, size));
  }
}
