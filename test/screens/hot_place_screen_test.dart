import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:travel_record/core/models.dart';
import 'package:travel_record/features/records/visit_repository.dart';
import 'package:travel_record/screens/hot_place_screen.dart';

import '../fakes.dart';

Future<void> pumpHot(
  WidgetTester tester, {
  required VisitRepository repo,
  required FakePlaces places,
}) async {
  await tester.pumpWidget(MaterialApp(
    home: Scaffold(
      body: HotPlaceScreen(repo: repo, places: places, gallery: FakeGallery()),
    ),
  ));
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('왼쪽에 내가 기록한 곳이 보인다', (tester) async {
    final repo = VisitRepository(MemoryVisitStore());
    await repo.confirm(
      draftOf([photoKst('a', 12, 0)]),
      const Place(name: '완도 전복거리'),
    );
    await pumpHot(tester, repo: repo, places: FakePlaces());
    expect(find.text('나의 핫플'), findsOneWidget);
    expect(find.text('완도 전복거리'), findsOneWidget);
    expect(find.text('2026.12.16'), findsOneWidget);
  });

  testWidgets('기록이 없으면 안내한다', (tester) async {
    await pumpHot(
      tester,
      repo: VisitRepository(MemoryVisitStore()),
      places: FakePlaces(),
    );
    expect(find.textContaining('아직 기록한 곳이 없습니다'), findsOneWidget);
  });

  testWidgets('키가 없으면 추천 대신 안내가 나온다', (tester) async {
    await pumpHot(
      tester,
      repo: VisitRepository(MemoryVisitStore()),
      places: FakePlaces(const [], false),
    );
    expect(find.textContaining('카카오 장소 검색 키'), findsOneWidget);
    expect(find.byType(TextField), findsNothing);
  });

  testWidgets('동네와 테마로 추천 장소를 찾는다', (tester) async {
    final places = FakePlaces(const [
      Place(name: '성수 카페 하나', category: '카페', address: '서울 성동구 성수동2가'),
    ]);
    await pumpHot(
      tester,
      repo: VisitRepository(MemoryVisitStore()),
      places: places,
    );
    expect(find.text('동네를 입력하고 테마를 고르세요.'), findsOneWidget);

    await tester.enterText(find.byType(TextField), '성수동');
    await tester.tap(find.text('카페'));
    await tester.pumpAndSettle();
    expect(places.lastKeyword, '성수동 카페');
    expect(find.text('성수 카페 하나'), findsOneWidget);
  });

  testWidgets('동네를 비우면 찾지 않는다', (tester) async {
    final places = FakePlaces(const [Place(name: '어딘가')]);
    await pumpHot(
      tester,
      repo: VisitRepository(MemoryVisitStore()),
      places: places,
    );
    await tester.tap(find.text('술집'));
    await tester.pumpAndSettle();
    expect(places.lastKeyword, isNull);
    expect(find.text('어딘가'), findsNothing);
  });
}
