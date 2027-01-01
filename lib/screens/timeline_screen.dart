import 'package:flutter/material.dart';

import '../core/format.dart';
import '../core/models.dart';
import '../features/gallery/gallery_scanner.dart';
import '../features/records/visit_repository.dart';
import '../features/search/search_facets.dart';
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

/// 저장된 기록을 최신순으로 보여준다. 위에는 최근 한 달 기록에서 만든
/// 검색 조건이, 오른쪽에는 기록을 끌어다 넣는 그룹이 있다.
class TimelineScreen extends StatefulWidget {
  const TimelineScreen({
    super.key,
    required this.repo,
    required this.gallery,
    this.now,
  });

  final VisitRepository repo;
  final GallerySource gallery;

  /// 검색 조건을 만들 기준 시각. 비우면 지금.
  final DateTime? now;

  @override
  State<TimelineScreen> createState() => _TimelineScreenState();
}

class _TimelineScreenState extends State<TimelineScreen> {
  List<Visit>? _visits;
  List<VisitGroup> _groups = const [];
  String _query = '';
  final Set<String> _picked = {};
  String? _group;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final visits = await widget.repo.all();
    final groups = await widget.repo.groups();
    if (!mounted) return;
    setState(() {
      _visits = visits;
      _groups = groups;
      if (!groups.any((g) => g.name == _group)) _group = null;
    });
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

  Future<void> _drop(String group, int visitId) async {
    await widget.repo.addToGroup(group, visitId);
    await _load();
  }

  Future<void> _removeFromGroup(String group, int visitId) async {
    await widget.repo.removeFromGroup(group, visitId);
    await _load();
  }

  Future<void> _addGroup() async {
    final controller = TextEditingController();
    final name = await showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('그룹 추가'),
        content: TextField(
          controller: controller,
          autofocus: true,
          decoration: const InputDecoration(labelText: '그룹 이름 (예: 성수동)'),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('취소'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(controller.text),
            child: const Text('추가'),
          ),
        ],
      ),
    );
    if (name == null) return;
    await widget.repo.addGroup(name);
    await _load();
  }

  Future<void> _deleteGroup(String name) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text("'$name' 그룹을 삭제할까요?"),
        content: const Text('그룹만 없어지고 기록은 그대로 남습니다.'),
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
    await widget.repo.removeGroup(name);
    await _load();
  }

  @override
  Widget build(BuildContext context) {
    final visits = _visits;
    if (visits == null) return const Center(child: CircularProgressIndicator());
    if (visits.isEmpty) return const Center(child: Text('아직 기록이 없습니다'));

    final facets = buildFacets(
      visits,
      nowUtc: (widget.now ?? DateTime.now()).toUtc(),
    );
    final active = facets.where((f) => _picked.contains(f.key)).toList();
    final group = _group;
    Set<int>? groupIds;
    for (final g in _groups) {
      if (g.name == group) groupIds = g.visitIds;
    }
    final shown = visits
        .where((v) =>
            visitMatches(v, _query) &&
            active.every((f) => facetMatches(v, f)) &&
            (groupIds == null || groupIds.contains(v.id)))
        .toList();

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
        if (facets.isNotEmpty)
          SizedBox(
            height: 52,
            child: ListView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
              children: [
                for (final f in facets)
                  Padding(
                    padding: const EdgeInsets.only(right: 6),
                    child: FilterChip(
                      label: Text(f.label),
                      selected: _picked.contains(f.key),
                      onSelected: (on) => setState(() {
                        if (on) {
                          _picked.add(f.key);
                        } else {
                          _picked.remove(f.key);
                        }
                      }),
                    ),
                  ),
              ],
            ),
          ),
        const Padding(
          padding: EdgeInsets.fromLTRB(12, 0, 12, 4),
          child: Align(
            alignment: Alignment.centerLeft,
            child: Text(
              '기록을 길게 눌러 오른쪽 그룹으로 끌어다 놓으세요',
              style: TextStyle(fontSize: 12),
            ),
          ),
        ),
        Expanded(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: shown.isEmpty
                    ? const Center(child: Text('해당하는 기록이 없습니다'))
                    : ListView.builder(
                        itemCount: shown.length,
                        itemBuilder: (context, i) => _tile(shown[i], group),
                      ),
              ),
              SizedBox(width: 116, child: _groupColumn(context)),
            ],
          ),
        ),
      ],
    );
  }

  Widget _tile(Visit v, String? group) {
    final menus = v.menus.map((m) => m.name).join(', ');
    return LongPressDraggable<int>(
      data: v.id,
      feedback: Material(
        elevation: 6,
        borderRadius: BorderRadius.circular(12),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
          child: Text(v.place.name),
        ),
      ),
      child: ListTile(
        contentPadding: const EdgeInsets.only(left: 12, right: 4),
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
        trailing: group == null
            ? null
            : IconButton(
                tooltip: '그룹에서 빼기',
                icon: const Icon(Icons.remove_circle_outline),
                onPressed: () => _removeFromGroup(group, v.id),
              ),
        onTap: () => _open(v),
      ),
    );
  }

  Widget _groupColumn(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return ListView(
      padding: const EdgeInsets.only(right: 8, bottom: 8),
      children: [
        for (final g in _groups)
          DragTarget<int>(
            key: Key('group-${g.name}'),
            onAcceptWithDetails: (details) => _drop(g.name, details.data),
            builder: (context, candidates, rejected) {
              final selected = g.name == _group;
              return Card(
                color: candidates.isNotEmpty
                    ? scheme.primaryContainer
                    : selected
                        ? scheme.secondaryContainer
                        : null,
                child: InkWell(
                  onTap: () => setState(
                    () => _group = selected ? null : g.name,
                  ),
                  onLongPress: () => _deleteGroup(g.name),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 14,
                    ),
                    child: Column(
                      children: [
                        Text(
                          g.name,
                          textAlign: TextAlign.center,
                          style: const TextStyle(fontWeight: FontWeight.bold),
                        ),
                        Text('${g.visitIds.length}곳'),
                      ],
                    ),
                  ),
                ),
              );
            },
          ),
        TextButton.icon(
          onPressed: _addGroup,
          icon: const Icon(Icons.add),
          label: const Text('그룹'),
        ),
      ],
    );
  }
}
