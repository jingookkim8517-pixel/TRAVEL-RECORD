import 'dart:io';
import 'dart:ui' as ui;

import 'package:cross_file/cross_file.dart';
import 'package:flutter/painting.dart';
import 'package:flutter/services.dart';
import 'package:path_provider/path_provider.dart';
import 'package:photo_manager/photo_manager.dart';
import 'package:share_plus/share_plus.dart';

import 'post_sharer.dart';

/// 안드로이드 공유 화면으로 넘긴다. 문장은 클립보드에도 복사해 둔다
/// (인스타그램처럼 넘겨받은 문장을 쓰지 않는 앱에서 붙여넣기 위해).
class PhotoSharer implements PostSharer {
  static const int maxPhotos = 10;

  @override
  Future<bool> share({
    required String text,
    required List<String> assetIds,
    String overlayText = '',
    OverlayPosition position = OverlayPosition.bottom,
  }) async {
    try {
      final overlay = overlayText.trim();
      final tmp = await getTemporaryDirectory();
      final files = <XFile>[];
      var index = 0;
      for (final id in assetIds.take(maxPhotos)) {
        final asset = await AssetEntity.fromId(id);
        final file = await asset?.file;
        if (file == null) continue;
        if (overlay.isEmpty) {
          files.add(XFile(file.path));
        } else {
          final out = File('${tmp.path}/hotplace_share_$index.png');
          await out.writeAsBytes(await _draw(file, overlay, position));
          files.add(XFile(out.path));
        }
        index++;
      }
      if (files.isEmpty && text.trim().isEmpty) return false;
      if (text.trim().isNotEmpty) {
        await Clipboard.setData(ClipboardData(text: text));
      }
      await SharePlus.instance.share(ShareParams(
        text: text.trim().isEmpty ? null : text,
        files: files.isEmpty ? null : files,
      ));
      return true;
    } catch (_) {
      return false;
    }
  }

  /// 사진에 반투명 띠와 흰 글자를 얹은 PNG를 만든다.
  Future<Uint8List> _draw(
    File source,
    String text,
    OverlayPosition position,
  ) async {
    final codec = await ui.instantiateImageCodec(
      await source.readAsBytes(),
      targetWidth: 1440,
    );
    final image = (await codec.getNextFrame()).image;
    final w = image.width.toDouble();
    final h = image.height.toDouble();

    final recorder = ui.PictureRecorder();
    final canvas = ui.Canvas(recorder);
    canvas.drawImage(image, ui.Offset.zero, ui.Paint());

    final fontSize = w * 0.055;
    final painter = TextPainter(
      text: TextSpan(
        text: text,
        style: TextStyle(
          color: const ui.Color(0xFFFFFFFF),
          fontSize: fontSize,
          fontWeight: FontWeight.w700,
          height: 1.25,
        ),
      ),
      textDirection: ui.TextDirection.ltr,
      textAlign: TextAlign.center,
      maxLines: 3,
      ellipsis: '…',
    )..layout(maxWidth: w * 0.88);

    final bandHeight = painter.height + fontSize * 1.2;
    final double top;
    switch (position) {
      case OverlayPosition.top:
        top = h * 0.05;
      case OverlayPosition.center:
        top = (h - bandHeight) / 2;
      case OverlayPosition.bottom:
        top = h - bandHeight - h * 0.05;
    }
    canvas.drawRect(
      ui.Rect.fromLTWH(0, top, w, bandHeight),
      ui.Paint()..color = const ui.Color(0x99000000),
    );
    painter.paint(
      canvas,
      ui.Offset((w - painter.width) / 2, top + fontSize * 0.6),
    );

    final rendered =
        await recorder.endRecording().toImage(image.width, image.height);
    final data = await rendered.toByteData(format: ui.ImageByteFormat.png);
    return data!.buffer.asUint8List();
  }
}
