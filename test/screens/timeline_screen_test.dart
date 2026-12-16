import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:travel_record/core/models.dart';
import 'package:travel_record/features/records/visit_repository.dart';
import 'package:travel_record/screens/timeline_screen.dart';

import '../fakes.dart';

Future<void> pumpTimeline(WidgetTester tester, VisitRepository repo) async {
  await tester.pumpWidget(MaterialApp(
    home: Scaffold(body: TimelineScreen(repo: repo, gallery: FakeGallery())),
  ));
  await tester.pumpAndSettle();
}

Future<VisitRepository> twoVisits() async {
  final repo = VisitRepository(MemoryVisitStore());
  await repo.confirm(
    draftOf([photoKst('old', 9, 0)]),
    const Place(name: '아침 카페'),
  );
  await repo.confirm(
    draftOf([photoKst('new', 19, 0)]),
    const Place(name: '저녁 식당'),
    menus: const [MenuLine('전복죽')],
  );
  return repo;
}

void main() {
  testWidgets('기록이 없으면 안내 문구', (tester) async {
    await pumpTimeline(tester, VisitRepository(MemoryVisitStore()));
    expect(find.text('아직 기록이 없습니다'), findsOneWidget);
  });

  testWidgets('최신 방문이 위에 온다', (tester) async {
    await pumpTimeline(tester, await twoVisits());
    final evening = tester.getTopLeft(find.text('저녁 식당')).dy;
    final morning = tester.getTopLeft(find.text('아침 카페')).dy;
    expect(evening, lessThan(morning));
  });

  testWidgets('검색어가 메뉴에 있으면 걸린다', (tester) async {
    await pumpTimeline(tester, await twoVisits());
    await tester.enterText(find.byType(TextField), '전복죽');
    await tester.pumpAndSettle();
    expect(find.text('저녁 식당'), findsOneWidget);
    expect(find.text('아침 카페'), findsNothing);
  });

  testWidgets('지워진 사진만 있는 기록도 상세 화면이 열린다', (tester) async {
    await pumpTimeline(tester, await twoVisits());
    await tester.tap(find.text('저녁 식당'));
    await tester.pumpAndSettle();
    expect(find.text('사진이 갤러리에서 삭제되었습니다'), findsOneWidget);
    expect(find.text('문구 초안'), findsOneWidget);
  });

  test('검색은 장소·주소·메뉴·메모를 본다', () {
    final t = DateTime.utc(2026, 12, 16);
    final v = Visit(
      id: 1,
      place: const Place(name: 'A식당', address: '전남 완도군'),
      startUtc: t,
      endUtc: t,
      menus: const [MenuLine('물회')],
      memo: '시원하다',
    );
    expect(visitMatches(v, ''), isTrue);
    expect(visitMatches(v, 'a식당'), isTrue);
    expect(visitMatches(v, '완도'), isTrue);
    expect(visitMatches(v, '물회'), isTrue);
    expect(visitMatches(v, '시원'), isTrue);
    expect(visitMatches(v, '제주'), isFalse);
  });
}
