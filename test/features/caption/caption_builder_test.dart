import 'package:flutter_test/flutter_test.dart';
import 'package:travel_record/core/models.dart';
import 'package:travel_record/features/caption/caption_builder.dart';

Visit visit({
  required String name,
  String memo = '',
  List<MenuLine> menus = const [],
  String? address,
  String? category,
  int? rating,
}) {
  final t = DateTime.utc(2026, 12, 16, 3);
  return Visit(
    id: 1,
    place: Place(name: name, address: address, category: category),
    startUtc: t,
    endUtc: t,
    menus: menus,
    memo: memo,
    rating: rating,
  );
}

void main() {
  final wando = visit(
    name: '완도 전복거리',
    memo: '국물이 진하다',
    menus: const [MenuLine('전복죽', priceWon: 15000), MenuLine('물회')],
    address: '전남 완도군 완도읍',
    category: '음식점',
    rating: 5,
  );

  test('기본 문구', () {
    expect(
      buildCaption(wando),
      '완도 전복거리 — 국물이 진하다\n전복죽, 물회\n#완도군 #음식점 #완도전복거리',
    );
  });

  test('메모와 메뉴가 없으면 해당 부분 생략', () {
    expect(buildCaption(visit(name: 'A카페')), 'A카페\n#A카페');
  });

  test('별점은 켰을 때만', () {
    expect(buildCaption(wando), isNot(contains('★')));
    expect(buildCaption(wando, includeRating: true), contains('★★★★★'));
  });

  test('가격은 켰을 때만, 가격 없는 메뉴는 이름만', () {
    expect(buildCaption(wando), isNot(contains('원')));
    expect(
      buildCaption(wando, includePrice: true),
      contains('전복죽 15,000원, 물회'),
    );
  });

  test('태그는 중복 없이 15개까지', () {
    final extra = [for (var i = 0; i < 30; i++) '태그$i', '음식점'];
    final caption = buildCaption(wando, extraTags: extra);
    expect('#'.allMatches(caption).length, 15);
    expect('#음식점'.allMatches(caption).length, 1);
  });

  test('태그의 공백과 # 기호는 지운다', () {
    final caption = buildCaption(visit(name: 'B'), extraTags: ['#제주 맛집']);
    expect(caption, 'B\n#B #제주맛집');
  });
}
