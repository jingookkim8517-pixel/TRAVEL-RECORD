import 'dart:convert';
import 'dart:io';

import '../../core/format.dart';
import '../../core/models.dart';

/// 기록이 저장되는 곳. 기록 전체를 JSON 문자열 하나로 읽고 쓴다.
abstract class VisitStore {
  Future<String?> read();
  Future<void> write(String data);

  /// 읽을 수 없는 데이터를 덮어쓰기 전에 따로 보관한다.
  Future<void> backup(String data);
}

class MemoryVisitStore implements VisitStore {
  MemoryVisitStore([this.data]);

  String? data;
  String? backupData;

  @override
  Future<String?> read() async => data;

  @override
  Future<void> write(String data) async => this.data = data;

  @override
  Future<void> backup(String data) async => backupData = data;
}

class FileVisitStore implements VisitStore {
  FileVisitStore(this.file);

  final File file;

  @override
  Future<String?> read() async {
    if (!await file.exists()) return null;
    return file.readAsString();
  }

  @override
  Future<void> write(String data) async {
    final tmp = File('${file.path}.tmp');
    await tmp.writeAsString(data, flush: true);
    await tmp.rename(file.path);
  }

  @override
  Future<void> backup(String data) async {
    await File('${file.path}.corrupt').writeAsString(data, flush: true);
  }
}

Map<String, dynamic> placeToJson(Place p) => {
      'name': p.name,
      'address': p.address,
      'category': p.category,
      'lat': p.lat,
      'lng': p.lng,
      'kakaoId': p.kakaoId,
    };

Place placeFromJson(Map<String, dynamic> j) => Place(
      name: j['name'] as String,
      address: j['address'] as String?,
      category: j['category'] as String?,
      lat: (j['lat'] as num?)?.toDouble(),
      lng: (j['lng'] as num?)?.toDouble(),
      kakaoId: j['kakaoId'] as String?,
    );

Map<String, dynamic> visitToJson(Visit v) => {
      'id': v.id,
      'place': placeToJson(v.place),
      'startUtc': v.startUtc.toUtc().toIso8601String(),
      'endUtc': v.endUtc.toUtc().toIso8601String(),
      'assetIds': v.assetIds,
      'menus': [
        for (final m in v.menus) {'name': m.name, 'priceWon': m.priceWon},
      ],
      'rating': v.rating,
      'memo': v.memo,
      'tripId': v.tripId,
      'posts': {
        for (final e in v.posts.entries) e.key.name: e.value.name,
      },
    };

Visit visitFromJson(Map<String, dynamic> j) {
  final posts = <Channel, PostStatus>{};
  final rawPosts = j['posts'];
  if (rawPosts is Map) {
    for (final e in rawPosts.entries) {
      for (final c in Channel.values) {
        for (final s in PostStatus.values) {
          if (c.name == e.key && s.name == e.value) posts[c] = s;
        }
      }
    }
  }
  return Visit(
    id: j['id'] as int,
    place: placeFromJson((j['place'] as Map).cast<String, dynamic>()),
    startUtc: DateTime.parse(j['startUtc'] as String).toUtc(),
    endUtc: DateTime.parse(j['endUtc'] as String).toUtc(),
    assetIds: [for (final a in (j['assetIds'] as List? ?? const [])) '$a'],
    menus: [
      for (final m in (j['menus'] as List? ?? const []))
        if (m is Map)
          MenuLine('${m['name']}', priceWon: (m['priceWon'] as num?)?.toInt()),
    ],
    rating: (j['rating'] as num?)?.toInt(),
    memo: j['memo'] as String? ?? '',
    tripId: (j['tripId'] as num?)?.toInt(),
    posts: posts,
  );
}

/// 사용자가 기록을 모아 두는 그룹(여행, 맛집, 성수동 같은 키워드).
class VisitGroup {
  const VisitGroup(this.name, this.visitIds);

  final String name;
  final Set<int> visitIds;
}

class VisitRepository {
  VisitRepository(this._store);

  static const defaultGroups = ['여행', '맛집'];

  final VisitStore _store;
  final List<Visit> _visits = [];
  final Set<String> _dismissed = {};
  final Map<String, Set<int>> _groups = {
    for (final name in defaultGroups) name: <int>{},
  };
  int _nextId = 1;
  Future<void>? _loading;

  Future<void> _ensureLoaded() => _loading ??= _load();

  Future<void> _load() async {
    final raw = await _store.read();
    if (raw == null || raw.trim().isEmpty) return;
    try {
      final map = (jsonDecode(raw) as Map).cast<String, dynamic>();
      final visits = [
        for (final v in (map['visits'] as List? ?? const []))
          visitFromJson((v as Map).cast<String, dynamic>()),
      ];
      final dismissed = [
        for (final a in (map['dismissed'] as List? ?? const [])) '$a',
      ];
      final rawGroups = map['groups'];
      final groups = <String, Set<int>>{};
      if (rawGroups is List) {
        for (final g in rawGroups) {
          if (g is Map && '${g['name'] ?? ''}'.trim().isNotEmpty) {
            groups['${g['name']}'.trim()] = {
              for (final id in (g['visitIds'] as List? ?? const []))
                (id as num).toInt(),
            };
          }
        }
      }
      _visits.addAll(visits);
      _dismissed.addAll(dismissed);
      if (rawGroups is List) {
        _groups
          ..clear()
          ..addAll(groups);
      }
      final maxId = _visits.fold<int>(0, (m, v) => v.id > m ? v.id : m);
      final stored = (map['nextId'] as num?)?.toInt() ?? 1;
      _nextId = stored > maxId ? stored : maxId + 1;
    } catch (_) {
      // 읽을 수 없는 파일은 보관해 두고 빈 상태로 시작한다.
      _visits.clear();
      _dismissed.clear();
      _groups
        ..clear()
        ..addAll({for (final name in defaultGroups) name: <int>{}});
      _nextId = 1;
      await _store.backup(raw);
    }
  }

  Future<void> _save() {
    return _store.write(jsonEncode({
      'version': 1,
      'nextId': _nextId,
      'visits': [for (final v in _visits) visitToJson(v)],
      'dismissed': _dismissed.toList(),
      'groups': [
        for (final e in _groups.entries)
          {'name': e.key, 'visitIds': e.value.toList()},
      ],
    }));
  }

  /// 그룹 목록. 처음에는 여행·맛집 두 개가 있다.
  Future<List<VisitGroup>> groups() async {
    await _ensureLoaded();
    return [
      for (final e in _groups.entries) VisitGroup(e.key, {...e.value}),
    ];
  }

  /// 이름이 비었거나 이미 있으면 아무것도 하지 않는다.
  Future<void> addGroup(String name) async {
    await _ensureLoaded();
    final clean = name.trim();
    if (clean.isEmpty || _groups.containsKey(clean)) return;
    _groups[clean] = <int>{};
    await _save();
  }

  Future<void> removeGroup(String name) async {
    await _ensureLoaded();
    if (_groups.remove(name) != null) await _save();
  }

  Future<void> addToGroup(String name, int visitId) async {
    await _ensureLoaded();
    final group = _groups[name];
    if (group == null || !_visits.any((v) => v.id == visitId)) return;
    if (group.add(visitId)) await _save();
  }

  Future<void> removeFromGroup(String name, int visitId) async {
    await _ensureLoaded();
    if (_groups[name]?.remove(visitId) ?? false) await _save();
  }

  /// 방문 후보를 사용자가 고른 장소로 확정해 저장하고 새 ID를 돌려준다.
  Future<int> confirm(
    VisitDraft draft,
    Place place, {
    List<MenuLine> menus = const [],
    int? rating,
    String memo = '',
  }) async {
    await _ensureLoaded();
    final id = _nextId++;
    _visits.add(Visit(
      id: id,
      place: place,
      startUtc: draft.startUtc,
      endUtc: draft.endUtc,
      assetIds: [for (final p in draft.photos) p.assetId],
      menus: menus,
      rating: rating,
      memo: memo,
      posts: {for (final c in Channel.values) c: PostStatus.notPosted},
    ));
    await _save();
    return id;
  }

  Future<void> update(Visit visit) async {
    await _ensureLoaded();
    final i = _visits.indexWhere((v) => v.id == visit.id);
    if (i < 0) return;
    _visits[i] = visit;
    await _save();
  }

  Future<void> delete(int id) async {
    await _ensureLoaded();
    _visits.removeWhere((v) => v.id == id);
    for (final ids in _groups.values) {
      ids.remove(id);
    }
    await _save();
  }

  /// 모든 기록. 최신 방문이 먼저.
  Future<List<Visit>> all() async {
    await _ensureLoaded();
    return [..._visits]..sort((a, b) => b.startUtc.compareTo(a.startUtc));
  }

  Future<List<Visit>> onDay(DateTime dayKst) async {
    final day = ymd(DateTime.utc(dayKst.year, dayKst.month, dayKst.day)
        .subtract(const Duration(hours: 9)));
    return (await all()).where((v) => ymd(v.startUtc) == day).toList();
  }

  Future<Visit?> byId(int id) async {
    await _ensureLoaded();
    for (final v in _visits) {
      if (v.id == id) return v;
    }
    return null;
  }

  Future<void> setPostStatus(int id, Channel channel, PostStatus status) async {
    final visit = await byId(id);
    if (visit == null) return;
    await update(visit.copyWith(posts: {...visit.posts, channel: status}));
  }

  Future<Set<String>> usedAssetIds() async {
    await _ensureLoaded();
    return {for (final v in _visits) ...v.assetIds};
  }

  /// 기록하지 않기로 한 후보의 사진을 기억해 다시 보이지 않게 한다.
  Future<void> dismissDraft(List<String> assetIds) async {
    await _ensureLoaded();
    _dismissed.addAll(assetIds);
    await _save();
  }

  Future<Set<String>> dismissedAssetIds() async {
    await _ensureLoaded();
    return {..._dismissed};
  }
}
