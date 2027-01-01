import 'package:flutter/material.dart';

import '../core/models.dart';
import '../features/caption/caption_builder.dart';
import '../features/gallery/gallery_scanner.dart';
import '../features/records/visit_repository.dart';
import '../features/share/post_sharer.dart';
import 'photo_thumb.dart';

/// 기록 한 건을 SNS에 올릴 문장과 사진을 고르고 SNS 앱으로 넘긴다.
class ComposePostScreen extends StatefulWidget {
  const ComposePostScreen({
    super.key,
    required this.visit,
    required this.channel,
    required this.repo,
    required this.gallery,
    required this.sharer,
  });

  final Visit visit;
  final Channel channel;
  final VisitRepository repo;
  final GallerySource gallery;
  final PostSharer sharer;

  @override
  State<ComposePostScreen> createState() => _ComposePostScreenState();
}

class _ComposePostScreenState extends State<ComposePostScreen> {
  late final _text = TextEditingController(text: buildCaption(widget.visit));
  final _overlay = TextEditingController();

  List<String> _photos = const [];
  final Set<String> _picked = {};
  OverlayPosition _position = OverlayPosition.bottom;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _loadPhotos();
  }

  @override
  void dispose() {
    _text.dispose();
    _overlay.dispose();
    super.dispose();
  }

  Future<void> _loadPhotos() async {
    final present = <String>[];
    for (final id in widget.visit.assetIds) {
      if (await widget.gallery.exists(id)) present.add(id);
    }
    if (!mounted) return;
    setState(() {
      _photos = present;
      _picked.addAll(present.take(10));
    });
  }

  Future<void> _share() async {
    setState(() => _busy = true);
    final ok = await widget.sharer.share(
      text: _text.text,
      assetIds: [
        for (final id in _photos)
          if (_picked.contains(id)) id,
      ],
      overlayText: _overlay.text,
      position: _position,
    );
    if (!mounted) return;
    setState(() => _busy = false);
    if (!ok) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('넘길 수 없습니다. 문장이나 사진을 확인해 주세요')),
      );
      return;
    }
    final name = channelLabel(widget.channel);
    final posted = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text('$name에 올렸나요?'),
        content: const Text('올렸다고 표시하면 기록에 게시됨으로 남습니다.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('아직'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('올렸음'),
          ),
        ],
      ),
    );
    if (posted != true) return;
    await widget.repo
        .setPostStatus(widget.visit.id, widget.channel, PostStatus.posted);
    if (!mounted) return;
    Navigator.of(context).pop(true);
  }

  @override
  Widget build(BuildContext context) {
    final name = channelLabel(widget.channel);
    final titles = Theme.of(context).textTheme.titleMedium;
    const positions = {
      OverlayPosition.top: '위',
      OverlayPosition.center: '가운데',
      OverlayPosition.bottom: '아래',
    };
    return Scaffold(
      appBar: AppBar(title: Text('$name에 올리기')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Text(widget.visit.place.name, style: titles),
          const SizedBox(height: 12),
          TextField(
            controller: _text,
            minLines: 3,
            maxLines: 8,
            decoration: const InputDecoration(
              labelText: '올릴 문장',
              border: OutlineInputBorder(),
            ),
          ),
          const SizedBox(height: 16),
          Text('사진 ${_picked.length}장 선택', style: titles),
          const SizedBox(height: 8),
          if (_photos.isEmpty)
            const Text('올릴 수 있는 사진이 없습니다')
          else
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                for (final id in _photos)
                  GestureDetector(
                    onTap: () => setState(() {
                      if (!_picked.remove(id) && _picked.length < 10) {
                        _picked.add(id);
                      }
                    }),
                    child: Stack(
                      children: [
                        PhotoThumb(gallery: widget.gallery, assetId: id, size: 88),
                        Positioned(
                          right: 4,
                          top: 4,
                          child: Icon(
                            _picked.contains(id)
                                ? Icons.check_circle
                                : Icons.radio_button_unchecked,
                            color: Theme.of(context).colorScheme.primary,
                          ),
                        ),
                      ],
                    ),
                  ),
              ],
            ),
          const SizedBox(height: 16),
          TextField(
            controller: _overlay,
            decoration: const InputDecoration(
              labelText: '사진 위에 넣을 문구 (선택)',
              border: OutlineInputBorder(),
            ),
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            children: [
              for (final e in positions.entries)
                ChoiceChip(
                  label: Text('문구 위치: ${e.value}'),
                  selected: _position == e.key,
                  onSelected: (_) => setState(() => _position = e.key),
                ),
            ],
          ),
          const SizedBox(height: 16),
          const Text('문장은 자동으로 복사됩니다. SNS 앱에서 붙여넣으면 됩니다.'),
          const SizedBox(height: 12),
          FilledButton.icon(
            icon: const Icon(Icons.send),
            label: Text('$name 앱으로 넘기기'),
            onPressed: _busy ? null : _share,
          ),
        ],
      ),
    );
  }
}
