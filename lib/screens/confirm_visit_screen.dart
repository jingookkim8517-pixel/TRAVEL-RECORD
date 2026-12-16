import 'package:flutter/material.dart';

import '../core/format.dart';
import '../core/models.dart';
import '../features/gallery/gallery_scanner.dart';
import '../features/places/place_service.dart';
import '../features/records/visit_repository.dart';
import 'photo_thumb.dart';

/// 쉼표로 구분한 메뉴 입력을 메뉴 목록으로 바꾼다.
List<MenuLine> parseMenus(String input) => [
      for (final part in input.split(','))
        if (part.trim().isNotEmpty) MenuLine(part.trim()),
    ];

/// 방문 후보의 장소를 확정하고 별점·메모·메뉴를 더해 저장한다.
class ConfirmVisitScreen extends StatefulWidget {
  const ConfirmVisitScreen({
    super.key,
    required this.draft,
    required this.places,
    required this.repo,
    required this.gallery,
  });

  final VisitDraft draft;
  final PlaceService places;
  final VisitRepository repo;
  final GallerySource gallery;

  @override
  State<ConfirmVisitScreen> createState() => _ConfirmVisitScreenState();
}

class _ConfirmVisitScreenState extends State<ConfirmVisitScreen> {
  final _placeName = TextEditingController();
  final _menus = TextEditingController();
  final _memo = TextEditingController();

  bool _loading = true;
  bool _saving = false;
  List<Place> _candidates = const [];
  Place? _picked;
  int _rating = 0;

  @override
  void initState() {
    super.initState();
    _placeName.addListener(() => setState(() {}));
    _loadCandidates();
  }

  @override
  void dispose() {
    _placeName.dispose();
    _menus.dispose();
    _memo.dispose();
    super.dispose();
  }

  Future<void> _loadCandidates() async {
    final d = widget.draft;
    final found = d.hasLocation
        ? await widget.places.nearby(d.lat!, d.lng!)
        : const <Place>[];
    if (!mounted) return;
    setState(() {
      _loading = false;
      _candidates = found;
    });
  }

  bool get _canSave =>
      !_saving && (_picked != null || _placeName.text.trim().isNotEmpty);

  Future<void> _save() async {
    setState(() => _saving = true);
    final typed = _placeName.text.trim();
    final place = typed.isNotEmpty
        ? Place(name: typed, lat: widget.draft.lat, lng: widget.draft.lng)
        : _picked!;
    await widget.repo.confirm(
      widget.draft,
      place,
      menus: parseMenus(_menus.text),
      rating: _rating == 0 ? null : _rating,
      memo: _memo.text.trim(),
    );
    if (!mounted) return;
    Navigator.of(context).pop(true);
  }

  @override
  Widget build(BuildContext context) {
    final d = widget.draft;
    return Scaffold(
      appBar: AppBar(title: const Text('방문 기록하기')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Text('${ymd(d.startUtc)} ${timeRange(d.startUtc, d.endUtc)}'),
          const SizedBox(height: 8),
          SizedBox(
            height: 72,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              itemCount: d.photos.length,
              separatorBuilder: (_, __) => const SizedBox(width: 6),
              itemBuilder: (_, i) => PhotoThumb(
                gallery: widget.gallery,
                assetId: d.photos[i].assetId,
              ),
            ),
          ),
          const SizedBox(height: 16),
          Text('장소', style: Theme.of(context).textTheme.titleMedium),
          if (_loading)
            const Padding(
              padding: EdgeInsets.all(12),
              child: Center(child: CircularProgressIndicator()),
            ),
          for (final place in _candidates)
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: Icon(
                identical(place, _picked)
                    ? Icons.radio_button_checked
                    : Icons.radio_button_unchecked,
              ),
              title: Text(place.name),
              subtitle: Text(
                [place.category, place.address]
                    .whereType<String>()
                    .join(' · '),
              ),
              onTap: () => setState(() {
                _picked = place;
                _placeName.clear();
              }),
            ),
          TextField(
            controller: _placeName,
            decoration: const InputDecoration(labelText: '장소를 직접 입력'),
            onChanged: (_) {
              if (_picked != null) setState(() => _picked = null);
            },
          ),
          const SizedBox(height: 16),
          Text('별점', style: Theme.of(context).textTheme.titleMedium),
          Row(
            children: [
              for (var star = 1; star <= 5; star++)
                IconButton(
                  tooltip: '별 $star개',
                  icon: Icon(star <= _rating ? Icons.star : Icons.star_border),
                  onPressed: () =>
                      setState(() => _rating = _rating == star ? 0 : star),
                ),
            ],
          ),
          TextField(
            controller: _menus,
            decoration: const InputDecoration(labelText: '메뉴 (쉼표로 구분)'),
          ),
          const SizedBox(height: 8),
          TextField(
            controller: _memo,
            decoration: const InputDecoration(labelText: '한 줄 메모'),
          ),
          const SizedBox(height: 24),
          FilledButton(
            onPressed: _canSave ? _save : null,
            child: const Text('저장'),
          ),
        ],
      ),
    );
  }
}
