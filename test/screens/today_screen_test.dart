import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:travel_record/core/models.dart';
import 'package:travel_record/features/gallery/gallery_scanner.dart';
import 'package:travel_record/features/records/visit_repository.dart';
import 'package:travel_record/screens/today_screen.dart';

import '../fakes.dart';

Future<void> pumpToday(
  WidgetTester tester, {
  required FakeGallery gallery,
  FakePlaces? places,
  required VisitRepository repo,
}) async {
  await tester.pumpWidget(MaterialApp(
    home: Scaffold(
      body: TodayScreen(
        scanner: GalleryScanner(gallery),
        places: places ?? FakePlaces(),
        repo: repo,
        day: DateTime(2026, 12, 16),
      ),
    ),
  ));
  await tester.pumpAndSettle();
}

void main() {
  FakeGallery lunch() => FakeGallery(photos: [
        photoKst('a', 12, 0, lat: 34.31, lng: 126.75),
        photoKst('b', 12, 20, lat: 34.31, lng: 126.75),
      ]);

  testWidgets('권한이 없으면 안내와 다시 요청 버튼', (tester) async {
    await pumpToday(
      tester,
      gallery: FakeGallery(access: GalleryAccess.denied),
      repo: VisitRepository(MemoryVisitStore()),
    );
    expect(find.text('사진 접근 권한이 필요합니다'), findsOneWidget);
    expect(find.text('권한 다시 요청'), findsOneWidget);
  });

  testWidgets('사진이 없으면 안내 문구', (tester) async {
    await pumpToday(
      tester,
      gallery: FakeGallery(),
      repo: VisitRepository(MemoryVisitStore()),
    );
    expect(find.text('기록할 새 사진이 없습니다'), findsOneWidget);
  });

  testWidgets('방문 후보에 시간과 사진 수가 보인다', (tester) async {
    await pumpToday(
      tester,
      gallery: lunch(),
      repo: VisitRepository(MemoryVisitStore()),
    );
    expect(find.text('12:00~12:20 · 사진 2장 · 위치 있음'), findsOneWidget);
  });

  testWidgets('장소 후보가 없으면 직접 입력해서 저장한다', (tester) async {
    final repo = VisitRepository(MemoryVisitStore());
    await pumpToday(tester, gallery: lunch(), repo: repo);

    await tester.tap(find.text('기록하기'));
    await tester.pumpAndSettle();
    expect(find.text('장소를 직접 입력'), findsOneWidget);

    await tester.enterText(
        find.widgetWithText(TextField, '장소를 직접 입력'), '완도 전복거리');
    await tester.enterText(
        find.widgetWithText(TextField, '메뉴 (쉼표로 구분)'), '전복죽, 물회');
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('저장'));
    await tester.tap(find.text('저장'));
    await tester.pumpAndSettle();

    final saved = (await repo.all()).single;
    expect(saved.place.name, '완도 전복거리');
    expect(saved.place.lat, 34.31);
    expect(saved.menus.map((m) => m.name), ['전복죽', '물회']);
    expect(find.text('기록할 새 사진이 없습니다'), findsOneWidget);
  });

  testWidgets('장소를 고르기 전에는 저장할 수 없다', (tester) async {
    final repo = VisitRepository(MemoryVisitStore());
    await pumpToday(tester, gallery: lunch(), repo: repo);
    await tester.tap(find.text('기록하기'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('저장'));
    await tester.tap(find.text('저장'));
    await tester.pumpAndSettle();
    expect(await repo.all(), isEmpty);
    expect(find.text('방문 기록하기'), findsOneWidget);
  });

  testWidgets('장소 후보를 골라 저장한다', (tester) async {
    final repo = VisitRepository(MemoryVisitStore());
    await pumpToday(
      tester,
      gallery: lunch(),
      places: FakePlaces(const [
        Place(name: '전복식당', category: '음식점', kakaoId: '7'),
      ]),
      repo: repo,
    );
    await tester.tap(find.text('기록하기'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('전복식당'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('저장'));
    await tester.tap(find.text('저장'));
    await tester.pumpAndSettle();
    expect((await repo.all()).single.place.kakaoId, '7');
  });

  testWidgets('버린 후보는 다시 보이지 않는다', (tester) async {
    final repo = VisitRepository(MemoryVisitStore());
    await pumpToday(tester, gallery: lunch(), repo: repo);
    await tester.tap(find.text('버리기'));
    await tester.pumpAndSettle();
    expect(find.text('기록할 새 사진이 없습니다'), findsOneWidget);
    expect(await repo.dismissedAssetIds(), {'a', 'b'});
    expect(await repo.all(), isEmpty);
  });
}
