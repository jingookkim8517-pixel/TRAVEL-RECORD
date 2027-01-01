import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:travel_record/core/models.dart';
import 'package:travel_record/features/records/visit_repository.dart';
import 'package:travel_record/screens/timeline_screen.dart';

import '../fakes.dart';

Future<void> pumpTimeline(WidgetTester tester, VisitRepository repo) async {
  await tester.pumpWidget(MaterialApp(
    home: Scaffold(
      body: TimelineScreen(
        repo: repo,
        gallery: FakeGallery(),
        now: DateTime.utc(2026, 12, 20),
      ),
    ),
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

  testWidgets('최근 기록으로 만든 조건을 누르면 걸러진다', (tester) async {
    await pumpTimeline(tester, await twoVisits());
    expect(find.text('아침'), findsOneWidget);
    expect(find.text('메뉴: 전복죽'), findsOneWidget);

    await tester.tap(find.text('저녁'));
    await tester.pumpAndSettle();
    expect(find.text('저녁 식당'), findsOneWidget);
    expect(find.text('아침 카페'), findsNothing);

    await tester.tap(find.text('저녁'));
    await tester.pumpAndSettle();
    expect(find.text('아침 카페'), findsOneWidget);
  });

  testWidgets('기록을 끌어다 그룹에 넣는다', (tester) async {
    final repo = await twoVisits();
    await pumpTimeline(tester, repo);
    expect(find.text('0곳'), findsNWidgets(2));

    final gesture =
        await tester.startGesture(tester.getCenter(find.text('저녁 식당')));
    await tester.pump(const Duration(milliseconds: 700));
    final target = tester.getCenter(find.byKey(const Key('group-맛집')));
    await gesture.moveTo(target - const Offset(20, 0));
    await tester.pump();
    await gesture.moveTo(target);
    await tester.pump();
    await gesture.up();
    await tester.pumpAndSettle();

    final groups = await repo.groups();
    expect(groups[1].name, '맛집');
    expect(groups[1].visitIds.length, 1);
    expect(groups[0].visitIds, isEmpty);
    expect(find.text('1곳'), findsOneWidget);
  });

  testWidgets('그룹을 누르면 그 그룹의 기록만 보이고 뺄 수 있다', (tester) async {
    final repo = await twoVisits();
    final evening = (await repo.all()).first;
    await repo.addToGroup('맛집', evening.id);
    await pumpTimeline(tester, repo);

    await tester.tap(find.byKey(const Key('group-맛집')));
    await tester.pumpAndSettle();
    expect(find.text('저녁 식당'), findsOneWidget);
    expect(find.text('아침 카페'), findsNothing);

    await tester.tap(find.byTooltip('그룹에서 빼기'));
    await tester.pumpAndSettle();
    expect((await repo.groups())[1].visitIds, isEmpty);
    expect(find.text('해당하는 기록이 없습니다'), findsOneWidget);
  });

  testWidgets('그룹을 새로 만든다', (tester) async {
    final repo = await twoVisits();
    await pumpTimeline(tester, repo);
    await tester.tap(find.text('그룹'));
    await tester.pumpAndSettle();
    await tester.enterText(
        find.widgetWithText(TextField, '그룹 이름 (예: 성수동)'), '성수동');
    await tester.tap(find.text('추가'));
    await tester.pumpAndSettle();
    expect((await repo.groups()).map((g) => g.name), ['여행', '맛집', '성수동']);
    expect(find.byKey(const Key('group-성수동')), findsOneWidget);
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
