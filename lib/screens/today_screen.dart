import 'package:flutter/material.dart';

import '../core/format.dart';
import '../core/models.dart';
import '../features/gallery/gallery_scanner.dart';
import '../features/launch/app_launcher.dart';
import '../features/places/place_service.dart';
import '../features/records/visit_repository.dart';
import '../features/settings/settings_repository.dart';
import '../features/share/post_sharer.dart';
import 'album_picker_screen.dart';
import 'compose_post_screen.dart';
import 'confirm_visit_screen.dart';
import 'photo_thumb.dart';

/// 오늘 찍은 사진으로 만든 방문 후보를 보여주고 기록하게 한다.
class TodayScreen extends StatefulWidget {
  const TodayScreen({
    super.key,
    required this.scanner,
    required this.places,
    required this.repo,
    required this.settings,
    required this.launcher,
    required this.sharer,
    this.day,
  });

  final GalleryScanner scanner;
  final PlaceService places;
  final VisitRepository repo;
  final SettingsRepository settings;
  final AppLauncher launcher;
  final PostSharer sharer;

  /// 한국 시간 기준 날짜. 비우면 오늘.
  final DateTime? day;

  @override
  State<TodayScreen> createState() => _TodayScreenState();
}

class _TodayScreenState extends State<TodayScreen>
    with WidgetsBindingObserver {
  bool _loading = true;
  bool _denied = false;
  int _albumCount = 0;
  List<Channel> _sns = const [];
  List<VisitDraft> _drafts = const [];

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _load();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  /// 카메라나 갤러리 앱에서 돌아오면 새 사진을 다시 읽는다.
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) _load();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    final access = await widget.scanner.source.requestAccess();
    var drafts = const <VisitDraft>[];
    final albumIds = await widget.settings.albumIds();
    final sns = await widget.settings.snsChannels();
    if (access != GalleryAccess.denied) {
      final exclude = {
        ...await widget.repo.usedAssetIds(),
        ...await widget.repo.dismissedAssetIds(),
      };
      drafts = await widget.scanner
          .draftsForDay(
        widget.day ?? kstToday(),
        exclude: exclude,
        albumIds: albumIds,
      );
    }
    if (!mounted) return;
    setState(() {
      _loading = false;
      _denied = access == GalleryAccess.denied;
      _albumCount = albumIds.length;
      _sns = sns;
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

  Future<void> _pickAlbums() async {
    final changed = await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (_) => AlbumPickerScreen(
          gallery: widget.scanner.source,
          settings: widget.settings,
        ),
      ),
    );
    if (changed == true) await _load();
  }

  /// SNS 버튼: 올릴 기록을 고르고 작성 화면을 연다.
  Future<void> _post(Channel channel) async {
    final visits = await widget.repo.all();
    if (!mounted) return;
    if (visits.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('먼저 방문을 기록해 주세요')),
      );
      return;
    }
    Visit? visit = visits.first;
    if (visits.length > 1) {
      visit = await showModalBottomSheet<Visit>(
        context: context,
        builder: (context) => SafeArea(
          child: ListView(
            shrinkWrap: true,
            children: [
              const ListTile(title: Text('어느 기록을 올릴까요?')),
              for (final v in visits.take(10))
                ListTile(
                  leading: const Icon(Icons.place),
                  title: Text(v.place.name),
                  subtitle: Text('${ymd(v.startUtc)} ${hm(v.startUtc)}'),
                  onTap: () => Navigator.of(context).pop(v),
                ),
            ],
          ),
        ),
      );
    }
    if (visit == null || !mounted) return;
    final picked = visit;
    await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (_) => ComposePostScreen(
          visit: picked,
          channel: channel,
          repo: widget.repo,
          gallery: widget.scanner.source,
          sharer: widget.sharer,
        ),
      ),
    );
  }

  /// 올리기 줄에 보일 SNS를 고른다.
  Future<void> _editSns() async {
    final picked = {..._sns};
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setLocal) => AlertDialog(
          title: const Text('사용하는 SNS'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              for (final c in Channel.values)
                CheckboxListTile(
                  value: picked.contains(c),
                  title: Text(channelLabel(c)),
                  onChanged: (on) => setLocal(() {
                    if (on == true) {
                      picked.add(c);
                    } else {
                      picked.remove(c);
                    }
                  }),
                ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(false),
              child: const Text('취소'),
            ),
            FilledButton(
              onPressed: () => Navigator.of(context).pop(true),
              child: const Text('확인'),
            ),
          ],
        ),
      ),
    );
    if (ok != true) return;
    await widget.settings.setSnsChannels(picked);
    await _load();
  }

  Future<void> _open(Future<bool> Function() launch, String failure) async {
    final ok = await launch();
    if (ok || !mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(failure)));
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        ListTile(
          leading: const Icon(Icons.photo_library_outlined),
          title: const Text('사진 가져오는 곳'),
          subtitle: Text(_albumCount == 0 ? '모든 앨범' : '앨범 $_albumCount개'),
          trailing: TextButton(
            onPressed: _pickAlbums,
            child: const Text('변경'),
          ),
        ),
        Expanded(child: _content()),
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 4, 12, 0),
          child: Row(
            children: [
              const Text(
                'SNS 올리기',
                style: TextStyle(fontWeight: FontWeight.bold),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: [
                      for (final c in _sns)
                        Padding(
                          padding: const EdgeInsets.only(right: 6),
                          child: ActionChip(
                            label: Text(channelLabel(c)),
                            onPressed: () => _post(c),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
              IconButton(
                tooltip: '사용하는 SNS 고르기',
                icon: const Icon(Icons.add_circle_outline),
                onPressed: _editSns,
              ),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 4, 12, 12),
          child: Row(
            children: [
              Expanded(
                child: FilledButton.icon(
                  icon: const Icon(Icons.photo_camera),
                  label: const Text('카메라 열기'),
                  onPressed: () => _open(
                    widget.launcher.openCamera,
                    '카메라 앱을 열 수 없습니다',
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: OutlinedButton.icon(
                  icon: const Icon(Icons.photo),
                  label: const Text('갤러리 열기'),
                  onPressed: () => _open(
                    widget.launcher.openGallery,
                    '갤러리 앱을 열 수 없습니다',
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _content() {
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
