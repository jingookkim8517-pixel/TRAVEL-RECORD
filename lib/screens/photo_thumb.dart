import 'dart:typed_data';

import 'package:flutter/material.dart';

import '../features/gallery/gallery_scanner.dart';

/// 갤러리 사진의 작은 미리보기. 사진이 없으면 회색 칸을 보여준다.
class PhotoThumb extends StatefulWidget {
  const PhotoThumb({
    super.key,
    required this.gallery,
    required this.assetId,
    this.size = 72,
  });

  final GallerySource gallery;
  final String assetId;
  final double size;

  @override
  State<PhotoThumb> createState() => _PhotoThumbState();
}

class _PhotoThumbState extends State<PhotoThumb> {
  late final Future<Uint8List?> _bytes =
      widget.gallery.thumbnail(widget.assetId);

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(8),
      child: SizedBox(
        width: widget.size,
        height: widget.size,
        child: FutureBuilder<Uint8List?>(
          future: _bytes,
          builder: (context, snapshot) {
            final data = snapshot.data;
            if (data == null) {
              return const ColoredBox(
                color: Color(0xFFE0E0E0),
                child: Icon(Icons.photo, color: Color(0xFF9E9E9E)),
              );
            }
            return Image.memory(data, fit: BoxFit.cover, gaplessPlayback: true);
          },
        ),
      ),
    );
  }
}
