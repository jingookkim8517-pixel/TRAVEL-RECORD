import 'package:flutter/material.dart';

import '../core/format.dart';
import '../core/models.dart';
import '../features/gallery/gallery_scanner.dart';
import '../features/places/place_service.dart';
import '../features/records/visit_repository.dart';
import 'confirm_visit_screen.dart';
import 'photo_thumb.dart';

/// 오늘 찍은 사진으로 만든 방문 후보를 보여주고 기록하게 한다.
class TodayScreen extends StatefulWidget {
  const TodayScreen({
    super.key,
    required this.scanner,
    required this.places,
    required this.repo,
    this.day,
  });

  final GalleryScanner scanner;
  final PlaceService places;
  final VisitRepository repo;

  /// 한국 시간 기준 날짜. 비우면 오늘.
  final DateTime? day;

  @override
  State<TodayScreen> createState() => _TodayScreenState();
}

class _TodayScreenState extends State<TodayScreen> {
  bool _loading = true;
  bool _denied = false;
  List<VisitDraft> _drafts = const [];

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    final access = await widget.scanner.source.requestAccess();
    var drafts = const <VisitDraft>[];
    if (access != GalleryAccess.denied) {
      final exclude = {
        ...await widget.repo.usedAssetIds(),
        ...await widget.repo.dismissedAssetIds(),
      };
      drafts = await widget.scanner
          .draftsForDay(widget.day ?? kstToday(), exclude: exclude);
    }
    if (!mounted) return;
    setState(() {
      _loading = false;
      _denied = access == GalleryAccess.denied;
      _drafts = drafts;
    });
  }

  Future<void> _record(VisitDraft draft) async {
    final saved = await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (_) => ConfirmVisitScreen(
          draft: draft,
          places: widget.places,
          repo: widget.repo,
          gallery: widget.scanner.source,
        ),
      ),
    );
    if (saved == true) await _load();
  }

  Future<void> _dismiss(VisitDraft draft) async {
    await widget.repo.dismissDraft([for (final p in draft.photos) p.assetId]);
    await _load();
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) return const Center(child: CircularProgressIndicator());
    if (_denied) {
      return _Message(
        text: '사진 접근 권한이 필요합니다',
        actionLabel: '권한 다시 요청',
        onAction: _load,
      );
    }
    if (_drafts.isEmpty) {
      return _Message(
        text: '기록할 새 사진이 없습니다',
        actionLabel: '새로 고침',
        onAction: _load,
      );
    }
    return RefreshIndicator(
      onRefresh: _load,
      child: ListView.builder(
        padding: const EdgeInsets.all(12),
        itemCount: _drafts.length,
        itemBuilder: (context, i) => _DraftCard(
          draft: _drafts[i],
          gallery: widget.scanner.source,
          onRecord: () => _record(_drafts[i]),
          onDismiss: () => _dismiss(_drafts[i]),
        ),
      ),
    );
  }
}

class _Message extends StatelessWidget {
  const _Message({
    required this.text,
    required this.actionLabel,
    required this.onAction,
  });

  final String text;
  final String actionLabel;
  final VoidCallback onAction;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(text, textAlign: TextAlign.center),
          const SizedBox(height: 12),
          OutlinedButton(onPressed: onAction, child: Text(actionLabel)),
        ],
      ),
    );
  }
}

class _DraftCard extends StatelessWidget {
  const _DraftCard({
    required this.draft,
    required this.gallery,
    required this.onRecord,
    required this.onDismiss,
  });

  final VisitDraft draft;
  final GallerySource gallery;
  final VoidCallback onRecord;
  final VoidCallback onDismiss;

  @override
  Widget build(BuildContext context) {
    final where = draft.hasLocation ? '위치 있음' : '장소 미정';
    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              '${timeRange(draft.startUtc, draft.endUtc)} · 사진 ${draft.photos.length}장 · $where',
              style: Theme.of(context).textTheme.titleSmall,
            ),
            const SizedBox(height: 8),
            SizedBox(
              height: 72,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                itemCount: draft.photos.length > 6 ? 6 : draft.photos.length,
                separatorBuilder: (_, __) => const SizedBox(width: 6),
                itemBuilder: (_, i) => PhotoThumb(
                  gallery: gallery,
                  assetId: draft.photos[i].assetId,
                ),
              ),
            ),
            const SizedBox(height: 8),
            Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                TextButton(onPressed: onDismiss, child: const Text('버리기')),
                const SizedBox(width: 8),
                FilledButton(onPressed: onRecord, child: const Text('기록하기')),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
