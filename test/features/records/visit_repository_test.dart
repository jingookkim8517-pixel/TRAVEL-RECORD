import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:travel_record/core/models.dart';
import 'package:travel_record/features/records/visit_repository.dart';

import '../../fakes.dart';

void main() {
  final draft = draftOf(
    [photoKst('a', 12, 0), photoKst('b', 12, 30)],
    lat: 34.31,
    lng: 126.75,
  );
  const place = Place(name: '완도 전복거리', address: '전남 완도군', lat: 34.31, lng: 126.75);

  test('확정 전에는 아무것도 저장되지 않는다', () async {
    final store = MemoryVisitStore();
    expect(await VisitRepository(store).all(), isEmpty);
    expect(store.data, isNull);
  });

  test('확정하면 저장되고 사진 ID가 남는다', () async {
    final repo = VisitRepository(MemoryVisitStore());
    final id = await repo.confirm(
      draft,
      place,
      menus: const [MenuLine('전복죽', priceWon: 15000)],
      rating: 4,
      memo: '좋았다',
    );
    final v = (await repo.byId(id))!;
    expect(v.assetIds, ['a', 'b']);
    expect(v.place.name, '완도 전복거리');
    expect(v.menus.single.priceWon, 15000);
    expect(v.rating, 4);
    expect(await repo.usedAssetIds(), {'a', 'b'});
  });

  test('새 기록의 게시 상태는 두 채널 모두 미게시', () async {
    final repo = VisitRepository(MemoryVisitStore());
    final v = (await repo.byId(await repo.confirm(draft, place)))!;
    expect(v.posts[Channel.instagram], PostStatus.notPosted);
    expect(v.posts[Channel.facebook], PostStatus.notPosted);
  });

  test('앱을 다시 켜도 기록이 그대로 있다', () async {
    final store = MemoryVisitStore();
    final first = VisitRepository(store);
    final id = await first.confirm(draft, place, memo: '메모');
    await first.setPostStatus(id, Channel.instagram, PostStatus.posted);
    await first.dismissDraft(['x']);

    final second = VisitRepository(store);
    final v = (await second.byId(id))!;
    expect(v.memo, '메모');
    expect(v.startUtc, draft.startUtc);
    expect(v.statusOf(Channel.instagram), PostStatus.posted);
    expect(v.statusOf(Channel.facebook), PostStatus.notPosted);
    expect(await second.dismissedAssetIds(), {'x'});
  });

  test('삭제한 기록의 번호는 다시 쓰지 않는다', () async {
    final store = MemoryVisitStore();
    final first = VisitRepository(store);
    final id = await first.confirm(draft, place);
    await first.delete(id);
    expect(await first.all(), isEmpty);
    expect(await VisitRepository(store).confirm(draft, place), id + 1);
  });

  test('목록은 최신 방문이 먼저', () async {
    final repo = VisitRepository(MemoryVisitStore());
    await repo.confirm(draftOf([photoKst('old', 9, 0)]), const Place(name: '아침'));
    await repo.confirm(draftOf([photoKst('new', 19, 0)]), const Place(name: '저녁'));
    expect((await repo.all()).map((v) => v.place.name), ['저녁', '아침']);
    expect((await repo.onDay(DateTime(2026, 12, 16))).length, 2);
    expect(await repo.onDay(DateTime(2026, 12, 17)), isEmpty);
  });

  test('읽을 수 없는 데이터는 보관하고 빈 상태로 시작한다', () async {
    final store = MemoryVisitStore('{깨진 파일');
    final repo = VisitRepository(store);
    expect(await repo.all(), isEmpty);
    expect(store.backupData, '{깨진 파일');
    await repo.confirm(draft, place);
    expect((await VisitRepository(store).all()).length, 1);
  });

  test('없는 기록을 고치거나 상태를 바꿔도 오류가 없다', () async {
    final repo = VisitRepository(MemoryVisitStore());
    await repo.setPostStatus(99, Channel.facebook, PostStatus.posted);
    expect(await repo.byId(99), isNull);
  });

  test('파일 저장소에 쓰고 다시 읽는다', () async {
    final dir = await Directory.systemTemp.createTemp('visits');
    addTearDown(() => dir.delete(recursive: true));
    final file = File('${dir.path}/visits.json');
    expect(await FileVisitStore(file).read(), isNull);
    final id = await VisitRepository(FileVisitStore(file)).confirm(draft, place);
    final again = await VisitRepository(FileVisitStore(file)).byId(id);
    expect(again!.place.address, '전남 완도군');
  });

  test('처음에는 여행·맛집 그룹이 있다', () async {
    final groups = await VisitRepository(MemoryVisitStore()).groups();
    expect(groups.map((g) => g.name), ['여행', '맛집']);
    expect(groups.every((g) => g.visitIds.isEmpty), isTrue);
  });

  test('그룹에 넣은 기록은 앱을 다시 켜도 남는다', () async {
    final store = MemoryVisitStore();
    final first = VisitRepository(store);
    final id = await first.confirm(draft, place);
    await first.addGroup(' 성수동 ');
    await first.addGroup('성수동');
    await first.addGroup('  ');
    await first.addToGroup('성수동', id);
    await first.addToGroup('맛집', id);
    await first.addToGroup('맛집', id);
    await first.addToGroup('없는 그룹', id);
    await first.addToGroup('여행', 999);

    final groups = await VisitRepository(store).groups();
    expect(groups.map((g) => g.name), ['여행', '맛집', '성수동']);
    expect(groups[0].visitIds, isEmpty);
    expect(groups[1].visitIds, {id});
    expect(groups[2].visitIds, {id});
  });

  test('기록을 지우면 그룹에서도 빠지고, 그룹을 지워도 기록은 남는다', () async {
    final repo = VisitRepository(MemoryVisitStore());
    final a = await repo.confirm(draft, place);
    final b = await repo.confirm(draft, place);
    await repo.addToGroup('맛집', a);
    await repo.addToGroup('맛집', b);
    await repo.removeFromGroup('맛집', b);
    await repo.delete(a);
    expect((await repo.groups())[1].visitIds, isEmpty);

    await repo.removeGroup('여행');
    expect((await repo.groups()).map((g) => g.name), ['맛집']);
    expect((await repo.all()).length, 1);
  });

  test('그룹 정보가 없던 예전 저장 파일도 읽는다', () async {
    final store = MemoryVisitStore('{"version":1,"nextId":1,"visits":[],"dismissed":[]}');
    final groups = await VisitRepository(store).groups();
    expect(groups.map((g) => g.name), ['여행', '맛집']);
  });
}
