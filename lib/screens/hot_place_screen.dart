import 'package:flutter/material.dart';

import '../core/format.dart';
import '../core/models.dart';
import '../features/gallery/gallery_scanner.dart';
import '../features/places/place_service.dart';
import '../features/records/visit_repository.dart';
import 'photo_thumb.dart';
import 'visit_detail_screen.dart';

/// 첫 화면. 왼쪽은 내가 기록한 곳, 오른쪽은 동네와 테마로 찾은 추천 장소.
class HotPlaceScreen extends StatefulWidget {
  const HotPlaceScreen({
    super.key,
    required this.repo,
    required this.places,
    required this.gallery,
  });

  final VisitRepository repo;
  final PlaceService places;
  final GallerySource gallery;

  @override
  State<HotPlaceScreen> createState() => _HotPlaceScreenState();
}

class _HotPlaceScreenState extends State<HotPlaceScreen> {
  static const _themes = ['맛집', '카페', '술집', '볼거리'];

  final _area = TextEditingController();
  List<Visit>? _visits;
  String _theme = _themes.first;
  bool _searching = false;
  List<Place>? _found;

  @override
  void initState() {
    super.initState();
    _loadVisits();
  }

  @override
  void dispose() {
    _area.dispose();
    super.dispose();
  }

  Future<void> _loadVisits() async {
    final visits = await widget.repo.all();
    if (!mounted) return;
    setState(() => _visits = visits);
  }

  Future<void> _search() async {
    final area = _area.text.trim();
    if (area.isEmpty || !widget.places.available) return;
    setState(() => _searching = true);
    final found = await widget.places.search('$area $_theme');
    if (!mounted) return;
    setState(() {
      _searching = false;
      _found = found;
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
    await _loadVisits();
  }

  @override
  Widget build(BuildContext context) {
    final titles = Theme.of(context).textTheme.titleMedium;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(12, 12, 8, 4),
                child: Text('나의 핫플', style: titles),
              ),
              Expanded(child: _mine()),
            ],
          ),
        ),
        const VerticalDivider(width: 1),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(12, 12, 8, 4),
                child: Text('추천 핫플', style: titles),
              ),
              Expanded(child: _recommended()),
            ],
          ),
        ),
      ],
    );
  }

  Widget _mine() {
    final visits = _visits;
    if (visits == null) return const Center(child: CircularProgressIndicator());
    if (visits.isEmpty) {
      return const Padding(
        padding: EdgeInsets.all(12),
        child: Text('아직 기록한 곳이 없습니다. 오늘 탭에서 기록해 보세요.'),
      );
    }
    return ListView.builder(
      itemCount: visits.length,
      itemBuilder: (context, i) {
        final v = visits[i];
        return ListTile(
          dense: true,
          contentPadding: const EdgeInsets.symmetric(horizontal: 10),
          leading: v.assetIds.isEmpty
              ? const Icon(Icons.place)
              : PhotoThumb(
                  gallery: widget.gallery,
                  assetId: v.assetIds.first,
                  size: 44,
                ),
          title: Text(v.place.name, maxLines: 1, overflow: TextOverflow.ellipsis),
          subtitle: Text(ymd(v.startUtc)),
          onTap: () => _open(v),
        );
      },
    );
  }

  Widget _recommended() {
    if (!widget.places.available) {
      return const Padding(
        padding: EdgeInsets.all(12),
        child: Text('추천을 보려면 카카오 장소 검색 키를 등록해야 합니다.'),
      );
    }
    final found = _found;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 10),
          child: TextField(
            controller: _area,
            textInputAction: TextInputAction.search,
            decoration: const InputDecoration(
              labelText: '동네 (예: 성수동)',
              isDense: true,
            ),
            onSubmitted: (_) => _search(),
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(10, 6, 10, 0),
          child: Wrap(
            spacing: 6,
            children: [
              for (final t in _themes)
                ChoiceChip(
                  label: Text(t),
                  selected: _theme == t,
                  onSelected: (_) {
                    setState(() => _theme = t);
                    _search();
                  },
                ),
            ],
          ),
        ),
        Expanded(
          child: _searching
              ? const Center(child: CircularProgressIndicator())
              : found == null
                  ? const Padding(
                      padding: EdgeInsets.all(12),
                      child: Text('동네를 입력하고 테마를 고르세요.'),
                    )
                  : found.isEmpty
                      ? const Padding(
                          padding: EdgeInsets.all(12),
                          child: Text('찾은 곳이 없습니다.'),
                        )
                      : ListView.builder(
                          itemCount: found.length,
                          itemBuilder: (context, i) {
                            final p = found[i];
                            return ListTile(
                              dense: true,
                              contentPadding:
                                  const EdgeInsets.symmetric(horizontal: 10),
                              leading: const Icon(Icons.local_fire_department),
                              title: Text(
                                p.name,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                              subtitle: Text(
                                [p.category, p.address]
                                    .whereType<String>()
                                    .join(' · '),
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                              ),
                            );
                          },
                        ),
        ),
      ],
    );
  }
}
