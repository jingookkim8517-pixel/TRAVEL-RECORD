import 'package:flutter/material.dart';

import '../core/format.dart';
import '../core/models.dart';
import '../features/gallery/gallery_scanner.dart';
import '../features/records/visit_repository.dart';
import 'photo_thumb.dart';
import 'visit_detail_screen.dart';

/// 검색어가 장소 이름·주소·메뉴·메모 중 하나에 들어 있으면 참.
bool visitMatches(Visit v, String query) {
  final q = query.trim().toLowerCase();
  if (q.isEmpty) return true;
  final fields = [
    v.place.name,
    v.place.address ?? '',
    v.memo,
    for (final m in v.menus) m.name,
  ];
  return fields.any((f) => f.toLowerCase().contains(q));
}

/// 저장된 방문 기록을 최신순으로 보여준다.
class TimelineScreen extends StatefulWidget {
  const TimelineScreen({super.key, required this.repo, required this.gallery});

  final VisitRepository repo;
  final GallerySource gallery;

  @override
  State<TimelineScreen> createState() => _TimelineScreenState();
}

class _TimelineScreenState extends State<TimelineScreen> {
  List<Visit>? _visits;
  String _query = '';

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final visits = await widget.repo.all();
    if (!mounted) return;
    setState(() => _visits = visits);
  }

  Future<void> _open(Visit v) async {
    await Navigator.of(context).push<void>(
      MaterialPageRoute(
        builder: (_) => VisitDetailScreen(
          visitId: v.id,
          repo: widget.repo,
          gallery: widget.gallery,
        ),
      ),
    );
    await _load();
  }

  @override
  Widget build(BuildContext context) {
    final visits = _visits;
    if (visits == null) return const Center(child: CircularProgressIndicator());
    if (visits.isEmpty) return const Center(child: Text('아직 기록이 없습니다'));
    final shown = visits.where((v) => visitMatches(v, _query)).toList();
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 8, 12, 0),
          child: TextField(
            decoration: const InputDecoration(
              prefixIcon: Icon(Icons.search),
              hintText: '장소, 메뉴, 메모 검색',
            ),
            onChanged: (value) => setState(() => _query = value),
          ),
        ),
        Expanded(
          child: shown.isEmpty
              ? const Center(child: Text('검색 결과가 없습니다'))
              : ListView.builder(
                  itemCount: shown.length,
                  itemBuilder: (context, i) {
                    final v = shown[i];
                    final menus = v.menus.map((m) => m.name).join(', ');
                    return ListTile(
                      leading: v.assetIds.isEmpty
                          ? const Icon(Icons.place)
                          : PhotoThumb(
                              gallery: widget.gallery,
                              assetId: v.assetIds.first,
                              size: 48,
                            ),
                      title: Text(v.place.name),
                      subtitle: Text(
                        [
                          '${ymd(v.startUtc)} ${hm(v.startUtc)}',
                          if (menus.isNotEmpty) menus,
                        ].join(' · '),
                      ),
                      onTap: () => _open(v),
                    );
                  },
                ),
        ),
      ],
    );
  }
}
