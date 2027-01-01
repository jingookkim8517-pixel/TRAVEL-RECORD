import '../../core/format.dart';
import '../../core/models.dart';

/// 타임라인 검색에 자동으로 제안하는 조건 하나.
class SearchFacet {
  const SearchFacet(this.kind, this.value, this.label);

  /// region, category, time, weekend, menu, rating, photos 중 하나.
  final String kind;
  final String value;

  /// 화면에 보이는 이름.
  final String label;

  String get key => '$kind:$value';
}

final RegExp _regionToken = RegExp(r'(시|군|구|동|읍|면)$');

/// 주소에서 지역 이름(시·군·구·동·읍·면)을 뽑는다.
List<String> regionsOf(Visit v) => [
      for (final token in (v.place.address ?? '').split(RegExp(r'\s+')))
        if (token.length >= 2 && _regionToken.hasMatch(token)) token,
    ];

/// 한국 시간 기준 시간대 이름.
String timeBucket(DateTime utc) {
  final hour = toKst(utc).hour;
  if (hour >= 5 && hour <= 10) return '아침';
  if (hour >= 11 && hour <= 14) return '점심';
  if (hour >= 15 && hour <= 17) return '오후';
  if (hour >= 18 && hour <= 21) return '저녁';
  return '밤';
}

bool isWeekend(DateTime utc) => toKst(utc).weekday >= DateTime.saturday;

bool facetMatches(Visit v, SearchFacet f) {
  switch (f.kind) {
    case 'region':
      return regionsOf(v).contains(f.value);
    case 'category':
      return v.place.category == f.value;
    case 'time':
      return timeBucket(v.startUtc) == f.value;
    case 'weekend':
      return isWeekend(v.startUtc);
    case 'menu':
      return v.menus.any((m) => m.name == f.value);
    case 'rating':
      return (v.rating ?? 0) >= 4;
    case 'photos':
      return v.assetIds.length >= 5;
    default:
      return false;
  }
}

List<String> _top(Iterable<String> values, int limit) {
  final counts = <String, int>{};
  for (final v in values) {
    if (v.trim().isEmpty) continue;
    counts[v] = (counts[v] ?? 0) + 1;
  }
  final keys = counts.keys.toList()
    ..sort((a, b) {
      final byCount = counts[b]!.compareTo(counts[a]!);
      return byCount != 0 ? byCount : a.compareTo(b);
    });
  return keys.take(limit).toList();
}

/// 최근 [days]일 기록에서 검색 조건을 만든다. 실제로 해당하는 기록이 있는
/// 조건만 나오며, 순서는 지역 → 종류 → 시간대 → 주말 → 메뉴 → 별점 → 사진 수.
List<SearchFacet> buildFacets(
  List<Visit> visits, {
  required DateTime nowUtc,
  int days = 30,
}) {
  final since = nowUtc.subtract(Duration(days: days));
  final recent = visits.where((v) => !v.startUtc.isBefore(since)).toList();
  if (recent.isEmpty) return const [];

  const bucketOrder = ['아침', '점심', '오후', '저녁', '밤'];
  final buckets = {for (final v in recent) timeBucket(v.startUtc)};

  return [
    for (final r in _top(recent.expand(regionsOf), 6))
      SearchFacet('region', r, r),
    for (final c in _top(recent.map((v) => v.place.category ?? ''), 4))
      SearchFacet('category', c, c),
    for (final b in bucketOrder)
      if (buckets.contains(b)) SearchFacet('time', b, b),
    if (recent.any((v) => isWeekend(v.startUtc)))
      const SearchFacet('weekend', 'yes', '주말'),
    for (final m in _top(recent.expand((v) => v.menus.map((m) => m.name)), 6))
      SearchFacet('menu', m, '메뉴: $m'),
    if (recent.any((v) => (v.rating ?? 0) >= 4))
      const SearchFacet('rating', '4', '별점 4점 이상'),
    if (recent.any((v) => v.assetIds.length >= 5))
      const SearchFacet('photos', '5', '사진 5장 이상'),
  ];
}
