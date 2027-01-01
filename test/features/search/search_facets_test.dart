import 'package:flutter_test/flutter_test.dart';
import 'package:travel_record/core/models.dart';
import 'package:travel_record/features/search/search_facets.dart';

Visit visit(
  int id,
  DateTime startUtc, {
  String name = '장소',
  String? address,
  String? category,
  List<String> menus = const [],
  int? rating,
  int photos = 1,
}) {
  return Visit(
    id: id,
    place: Place(name: name, address: address, category: category),
    startUtc: startUtc,
    endUtc: startUtc,
    assetIds: [for (var i = 0; i < photos; i++) '$id-$i'],
    menus: [for (final m in menus) MenuLine(m)],
    rating: rating,
  );
}

void main() {
  final now = DateTime.utc(2026, 12, 20);
  // 2026-12-19는 토요일. UTC 10시 = 한국 19시(저녁).
  final seongsu = visit(
    1,
    DateTime.utc(2026, 12, 19, 10),
    address: '서울 성동구 성수동2가 300',
    category: '카페',
    menus: ['라떼'],
    rating: 5,
    photos: 6,
  );
  // 2026-12-16은 수요일. UTC 3시 = 한국 12시(점심).
  final wando = visit(
    2,
    DateTime.utc(2026, 12, 16, 3),
    address: '전남 완도군 완도읍 1',
    category: '음식점',
    menus: ['전복죽'],
  );
  final old = visit(
    3,
    DateTime.utc(2026, 10, 1, 3),
    address: '제주 제주시 애월읍',
    category: '관광명소',
  );

  test('최근 한 달 기록에서만 조건을 만든다', () {
    final labels =
        buildFacets([seongsu, wando, old], nowUtc: now).map((f) => f.label);
    expect(labels, containsAll(['성동구', '완도군', '완도읍', '카페', '음식점']));
    expect(labels, containsAll(['점심', '저녁', '주말', '메뉴: 라떼', '메뉴: 전복죽']));
    expect(labels, containsAll(['별점 4점 이상', '사진 5장 이상']));
    expect(labels, isNot(contains('제주시')));
    expect(labels, isNot(contains('관광명소')));
  });

  test('해당하는 기록이 없는 조건은 나오지 않는다', () {
    final labels = buildFacets([wando], nowUtc: now).map((f) => f.label);
    expect(labels, isNot(contains('주말')));
    expect(labels, isNot(contains('별점 4점 이상')));
    expect(labels, isNot(contains('사진 5장 이상')));
    expect(labels, isNot(contains('저녁')));
  });

  test('최근 기록이 없으면 조건도 없다', () {
    expect(buildFacets([old], nowUtc: now), isEmpty);
    expect(buildFacets([], nowUtc: now), isEmpty);
  });

  test('조건은 맞는 기록만 통과시킨다', () {
    final facets = {
      for (final f in buildFacets([seongsu, wando], nowUtc: now)) f.label: f,
    };
    expect(facetMatches(seongsu, facets['성동구']!), isTrue);
    expect(facetMatches(wando, facets['성동구']!), isFalse);
    expect(facetMatches(seongsu, facets['주말']!), isTrue);
    expect(facetMatches(wando, facets['주말']!), isFalse);
    expect(facetMatches(wando, facets['점심']!), isTrue);
    expect(facetMatches(wando, facets['메뉴: 전복죽']!), isTrue);
    expect(facetMatches(seongsu, facets['메뉴: 전복죽']!), isFalse);
    expect(facetMatches(seongsu, facets['사진 5장 이상']!), isTrue);
    expect(facetMatches(wando, facets['별점 4점 이상']!), isFalse);
  });

  test('시간대는 한국 시간 기준', () {
    expect(timeBucket(DateTime.utc(2026, 12, 16, 0)), '아침'); // 09시
    expect(timeBucket(DateTime.utc(2026, 12, 16, 6)), '오후'); // 15시
    expect(timeBucket(DateTime.utc(2026, 12, 16, 15)), '밤'); // 00시
  });
}
