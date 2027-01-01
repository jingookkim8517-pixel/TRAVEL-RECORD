import 'dart:convert';

import 'package:http/http.dart' as http;

import '../../core/models.dart';

abstract class PlaceService {
  /// 장소 검색을 쓸 수 있는지(키가 등록되어 있는지).
  bool get available;

  /// 좌표 주변의 장소 후보. 가까운 순으로 최대 3개.
  Future<List<Place>> nearby(double lat, double lng);

  /// 이름으로 장소 검색. 좌표를 주면 가까운 곳을 우선한다.
  Future<List<Place>> search(String keyword, {double? lat, double? lng});
}

class _Hit {
  _Hit(this.place, this.distance);

  final Place place;
  final double distance;

  static _Hit? from(Map<dynamic, dynamic> d) {
    final name = '${d['place_name'] ?? ''}'.trim();
    if (name.isEmpty) return null;
    String? nonEmpty(Object? v) {
      final s = '${v ?? ''}'.trim();
      return s.isEmpty ? null : s;
    }

    final categoryPath = nonEmpty(d['category_name']);
    return _Hit(
      Place(
        name: name,
        // 지번 주소에는 동 이름이 있어 지역 검색에 쓰기 좋다.
        address: nonEmpty(d['address_name']) ?? nonEmpty(d['road_address_name']),
        category: nonEmpty(d['category_group_name']) ??
            categoryPath?.split('>').last.trim(),
        lat: double.tryParse('${d['y']}'),
        lng: double.tryParse('${d['x']}'),
        kakaoId: nonEmpty(d['id']),
      ),
      double.tryParse('${d['distance']}') ?? double.infinity,
    );
  }
}

/// 카카오 로컬 API. 키가 없거나 요청이 실패하면 예외 대신 빈 목록을 준다.
class KakaoPlaceService implements PlaceService {
  KakaoPlaceService(
    this._client,
    this._restKey, {
    this.timeout = const Duration(seconds: 5),
  });

  /// 음식점, 카페, 관광명소.
  static const _groups = ['FD6', 'CE7', 'AT4'];

  final http.Client _client;
  final String _restKey;
  final Duration timeout;

  @override
  bool get available => _restKey.isNotEmpty;

  @override
  Future<List<Place>> nearby(double lat, double lng) async {
    if (_restKey.isEmpty) return [];
    final hits = <_Hit>[];
    for (final code in _groups) {
      hits.addAll(await _get('category.json', {
        'category_group_code': code,
        'x': '$lng',
        'y': '$lat',
        'radius': '100',
        'sort': 'distance',
      }));
    }
    hits.sort((a, b) => a.distance.compareTo(b.distance));
    return _unique(hits).take(3).toList();
  }

  @override
  Future<List<Place>> search(String keyword, {double? lat, double? lng}) async {
    final query = keyword.trim();
    if (_restKey.isEmpty || query.isEmpty) return [];
    final hits = await _get('keyword.json', {
      'query': query,
      if (lat != null && lng != null) ...{'x': '$lng', 'y': '$lat'},
    });
    return _unique(hits).take(10).toList();
  }

  Iterable<Place> _unique(List<_Hit> hits) sync* {
    final seen = <String>{};
    for (final h in hits) {
      final key = h.place.kakaoId ?? h.place.name;
      if (seen.add(key)) yield h.place;
    }
  }

  Future<List<_Hit>> _get(String path, Map<String, String> query) async {
    try {
      final uri = Uri.https('dapi.kakao.com', '/v2/local/search/$path', query);
      final res = await _client
          .get(uri, headers: {'Authorization': 'KakaoAK $_restKey'})
          .timeout(timeout);
      if (res.statusCode != 200) return [];
      final body = jsonDecode(utf8.decode(res.bodyBytes));
      final docs = body is Map ? body['documents'] : null;
      if (docs is! List) return [];
      final hits = <_Hit>[];
      for (final d in docs) {
        if (d is Map) {
          final hit = _Hit.from(d);
          if (hit != null) hits.add(hit);
        }
      }
      return hits;
    } catch (_) {
      return [];
    }
  }
}
