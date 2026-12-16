import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../core/format.dart';
import '../core/models.dart';
import '../features/caption/caption_builder.dart';
import '../features/gallery/gallery_scanner.dart';
import '../features/records/visit_repository.dart';
import 'photo_thumb.dart';

/// 방문 기록 한 건의 사진·장소·메뉴·메모와 문구 초안을 보여준다.
class VisitDetailScreen extends StatefulWidget {
  const VisitDetailScreen({
    super.key,
    required this.visitId,
    required this.repo,
    required this.gallery,
  });

  final int visitId;
  final VisitRepository repo;
  final GallerySource gallery;

  @override
  State<VisitDetailScreen> createState() => _VisitDetailScreenState();
}

class _VisitDetailScreenState extends State<VisitDetailScreen> {
  bool _loading = true;
  Visit? _visit;
  List<String> _present = const [];

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final visit = await widget.repo.byId(widget.visitId);
    final present = <String>[];
    if (visit != null) {
      for (final id in visit.assetIds) {
        if (await widget.gallery.exists(id)) present.add(id);
      }
    }
    if (!mounted) return;
    setState(() {
      _loading = false;
      _visit = visit;
      _present = present;
    });
  }

  Future<void> _delete() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('기록을 삭제할까요?'),
        content: const Text('갤러리의 사진은 지워지지 않습니다.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('취소'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('삭제'),
          ),
        ],
      ),
    );
    if (ok != true) return;
    await widget.repo.delete(widget.visitId);
    if (!mounted) return;
    Navigator.of(context).pop();
  }

  Future<void> _copy(String caption) async {
    await Clipboard.setData(ClipboardData(text: caption));
    if (!mounted) return;
    ScaffoldMessenger.of(context)
        .showSnackBar(const SnackBar(content: Text('문구를 복사했습니다')));
  }

  @override
  Widget build(BuildContext context) {
    final v = _visit;
    return Scaffold(
      appBar: AppBar(
        title: Text(v?.place.name ?? '방문 기록'),
        actions: [
          if (v != null)
            IconButton(
              tooltip: '기록 삭제',
              icon: const Icon(Icons.delete_outline),
              onPressed: _delete,
            ),
        ],
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : v == null
              ? const Center(child: Text('기록을 찾을 수 없습니다'))
              : _body(context, v),
    );
  }

  Widget _body(BuildContext context, Visit v) {
    final caption = buildCaption(v);
    final missing = v.assetIds.length - _present.length;
    final titles = Theme.of(context).textTheme.titleMedium;
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Text('${ymd(v.startUtc)} ${timeRange(v.startUtc, v.endUtc)}'),
        if (v.place.address != null) Text(v.place.address!),
        const SizedBox(height: 12),
        if (_present.isNotEmpty)
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              for (final id in _present)
                PhotoThumb(gallery: widget.gallery, assetId: id, size: 96),
            ],
          ),
        if (v.assetIds.isNotEmpty && _present.isEmpty)
          const Text('사진이 갤러리에서 삭제되었습니다')
        else if (missing > 0)
          Text('사진 $missing장이 갤러리에서 삭제되었습니다'),
        const SizedBox(height: 16),
        if (v.rating != null) Text('★' * v.rating!),
        if (v.menus.isNotEmpty) ...[
          Text('메뉴', style: titles),
          Text(v.menus.map((m) => m.name).join(', ')),
          const SizedBox(height: 12),
        ],
        if (v.memo.isNotEmpty) ...[
          Text('메모', style: titles),
          Text(v.memo),
          const SizedBox(height: 12),
        ],
        Text('문구 초안', style: titles),
        const SizedBox(height: 4),
        SelectableText(caption),
        const SizedBox(height: 8),
        Align(
          alignment: Alignment.centerLeft,
          child: OutlinedButton.icon(
            icon: const Icon(Icons.copy),
            label: const Text('문구 복사'),
            onPressed: () => _copy(caption),
          ),
        ),
      ],
    );
  }
}
