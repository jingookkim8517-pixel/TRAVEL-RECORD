import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:travel_record/core/models.dart';
import 'package:travel_record/features/gallery/gallery_scanner.dart';
import 'package:travel_record/features/records/visit_repository.dart';
import 'package:travel_record/features/settings/settings_repository.dart';
import 'package:travel_record/screens/today_screen.dart';

import '../fakes.dart';

Future<void> pumpToday(
  WidgetTester tester, {
  required FakeGallery gallery,
  FakePlaces? places,
  required VisitRepository repo,
  SettingsRepository? settings,
  FakeLauncher? launcher,
  FakeSharer? sharer,
}) async {
  await tester.pumpWidget(MaterialApp(
    home: Scaffold(
      body: TodayScreen(
        scanner: GalleryScanner(gallery),
        places: places ?? FakePlaces(),
        repo: repo,
        settings: settings ?? SettingsRepository(MemoryVisitStore()),
        launcher: launcher ?? FakeLauncher(),
        sharer: sharer ?? FakeSharer(),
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

  testWidgets('카메라 열기 버튼이 카메라 앱을 연다', (tester) async {
    final launcher = FakeLauncher();
    await pumpToday(
      tester,
      gallery: FakeGallery(),
      repo: VisitRepository(MemoryVisitStore()),
      launcher: launcher,
    );
    await tester.tap(find.text('카메라 열기'));
    await tester.pumpAndSettle();
    expect(launcher.cameraOpened, 1);
    await tester.tap(find.text('갤러리 열기'));
    await tester.pumpAndSettle();
    expect(launcher.galleryOpened, 1);
  });

  testWidgets('권한이 없어도 카메라 버튼은 보인다', (tester) async {
    await pumpToday(
      tester,
      gallery: FakeGallery(access: GalleryAccess.denied),
      repo: VisitRepository(MemoryVisitStore()),
    );
    expect(find.text('카메라 열기'), findsOneWidget);
  });

  testWidgets('카메라 앱을 못 열면 알려준다', (tester) async {
    await pumpToday(
      tester,
      gallery: FakeGallery(),
      repo: VisitRepository(MemoryVisitStore()),
      launcher: FakeLauncher(works: false),
    );
    await tester.tap(find.text('카메라 열기'));
    await tester.pumpAndSettle();
    expect(find.text('카메라 앱을 열 수 없습니다'), findsOneWidget);
  });

  testWidgets('카메라에서 돌아오면 새 사진이 후보로 보인다', (tester) async {
    final gallery = FakeGallery();
    await pumpToday(
      tester,
      gallery: gallery,
      repo: VisitRepository(MemoryVisitStore()),
    );
    expect(find.text('기록할 새 사진이 없습니다'), findsOneWidget);

    gallery.photos = [photoKst('new', 15, 0, lat: 34.31, lng: 126.75)];
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pumpAndSettle();
    expect(find.text('15:00 · 사진 1장 · 위치 있음'), findsOneWidget);
  });

  testWidgets('고른 앨범의 사진만 후보가 된다', (tester) async {
    final settings = SettingsRepository(MemoryVisitStore());
    final gallery = FakeGallery(
      photos: [
        photoKst('c1', 12, 0, lat: 34.31, lng: 126.75),
        photoKst('s1', 18, 0),
      ],
      albumOf: {'c1': 'Camera', 's1': 'Screenshots'},
    );
    await pumpToday(
      tester,
      gallery: gallery,
      repo: VisitRepository(MemoryVisitStore()),
      settings: settings,
    );
    expect(find.text('모든 앨범'), findsOneWidget);
    expect(find.text('기록하기'), findsNWidgets(2));

    await tester.tap(find.text('변경'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Camera'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('저장'));
    await tester.pumpAndSettle();

    expect(await settings.albumIds(), {'Camera'});
    expect(find.text('앨범 1개'), findsOneWidget);
    expect(find.text('기록하기'), findsOneWidget);
    expect(find.text('12:00 · 사진 1장 · 위치 있음'), findsOneWidget);
  });

  testWidgets('기록이 없을 때 SNS 버튼을 누르면 안내한다', (tester) async {
    await pumpToday(
      tester,
      gallery: FakeGallery(),
      repo: VisitRepository(MemoryVisitStore()),
    );
    expect(find.text('인스타그램'), findsOneWidget);
    expect(find.text('페이스북'), findsOneWidget);
    await tester.tap(find.text('인스타그램'));
    await tester.pumpAndSettle();
    expect(find.text('먼저 방문을 기록해 주세요'), findsOneWidget);
  });

  testWidgets('SNS 버튼으로 문장과 사진을 넘기고 올렸음으로 표시한다', (tester) async {
    final gallery = lunch();
    final repo = VisitRepository(MemoryVisitStore());
    final id = await repo.confirm(
      draftOf(gallery.photos, lat: 34.31, lng: 126.75),
      const Place(name: '완도 전복거리', address: '전남 완도군 완도읍'),
      memo: '국물이 진하다',
    );
    final sharer = FakeSharer();
    await pumpToday(tester, gallery: gallery, repo: repo, sharer: sharer);

    await tester.tap(find.text('인스타그램'));
    await tester.pumpAndSettle();
    expect(find.text('인스타그램에 올리기'), findsOneWidget);
    expect(find.text('사진 2장 선택'), findsOneWidget);

    await tester.enterText(
        find.widgetWithText(TextField, '사진 위에 넣을 문구 (선택)'), '완도 여행');
    await tester.ensureVisible(find.text('인스타그램 앱으로 넘기기'));
    await tester.tap(find.text('인스타그램 앱으로 넘기기'));
    await tester.pumpAndSettle();

    final call = sharer.calls.single;
    expect(call['text'], '완도 전복거리 — 국물이 진하다\n#완도군 #완도읍 #완도전복거리');
    expect(call['assetIds'], ['a', 'b']);
    expect(call['overlayText'], '완도 여행');

    expect(find.text('인스타그램에 올렸나요?'), findsOneWidget);
    await tester.tap(find.text('올렸음'));
    await tester.pumpAndSettle();
    final saved = (await repo.byId(id))!;
    expect(saved.statusOf(Channel.instagram), PostStatus.posted);
    expect(saved.statusOf(Channel.facebook), PostStatus.notPosted);
  });

  testWidgets('넘기지 못하면 올렸는지 묻지 않는다', (tester) async {
    final gallery = lunch();
    final repo = VisitRepository(MemoryVisitStore());
    final id = await repo.confirm(
      draftOf(gallery.photos),
      const Place(name: '식당'),
    );
    await pumpToday(
      tester,
      gallery: gallery,
      repo: repo,
      sharer: FakeSharer(works: false),
    );
    await tester.tap(find.text('페이스북'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('페이스북 앱으로 넘기기'));
    await tester.tap(find.text('페이스북 앱으로 넘기기'));
    await tester.pumpAndSettle();
    expect(find.text('페이스북에 올렸나요?'), findsNothing);
    expect((await repo.byId(id))!.statusOf(Channel.facebook),
        PostStatus.notPosted);
  });

  testWidgets('사용하는 SNS를 고르면 올리기 줄이 바뀐다', (tester) async {
    final settings = SettingsRepository(MemoryVisitStore());
    await pumpToday(
      tester,
      gallery: FakeGallery(),
      repo: VisitRepository(MemoryVisitStore()),
      settings: settings,
    );
    expect(find.text('블로그'), findsNothing);
    await tester.tap(find.byTooltip('사용하는 SNS 고르기'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('블로그'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('확인'));
    await tester.pumpAndSettle();
    expect(find.text('블로그'), findsOneWidget);
    expect(await settings.snsChannels(),
        [Channel.instagram, Channel.facebook, Channel.naverBlog]);
  });
}
