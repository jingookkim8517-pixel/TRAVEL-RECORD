/// 사진 위 문구의 위치.
enum OverlayPosition { top, center, bottom }

/// 문장과 사진을 SNS 앱으로 넘긴다.
abstract class PostSharer {
  /// [overlayText]가 있으면 사진마다 그 문구를 얹은 사본을 만들어 넘긴다.
  /// 넘기는 화면을 띄웠으면 true.
  Future<bool> share({
    required String text,
    required List<String> assetIds,
    String overlayText = '',
    OverlayPosition position = OverlayPosition.bottom,
  });
}
