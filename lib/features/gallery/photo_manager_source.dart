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
  Future<List<PhotoRef>> photosBetween(DateTime fromUtc, DateTime toUtc) async {
    final filter = FilterOptionGroup(
      createTimeCond: DateTimeCond(min: fromUtc.toLocal(), max: toUtc.toLocal()),
      orders: [const OrderOption(type: OrderOptionType.createDate, asc: true)],
    );
    final count = await PhotoManager.getAssetCount(
      filterOption: filter,
      type: RequestType.image,
    );
    if (count == 0) return [];
    final assets = await PhotoManager.getAssetListRange(
      start: 0,
      end: count,
      filterOption: filter,
      type: RequestType.image,
    );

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
