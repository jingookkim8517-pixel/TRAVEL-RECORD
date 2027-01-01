import 'package:flutter_test/flutter_test.dart';
import 'package:travel_record/core/models.dart';
import 'package:travel_record/features/records/visit_repository.dart';
import 'package:travel_record/features/settings/settings_repository.dart';

void main() {
  test('처음에는 고른 앨범이 없다(모든 앨범)', () async {
    expect(await SettingsRepository(MemoryVisitStore()).albumIds(), isEmpty);
  });

  test('고른 앨범은 앱을 다시 켜도 남는다', () async {
    final store = MemoryVisitStore();
    await SettingsRepository(store).setAlbumIds({'Camera', 'Kakao'});
    expect(await SettingsRepository(store).albumIds(), {'Camera', 'Kakao'});
  });

  test('읽을 수 없는 설정은 모든 앨범으로 본다', () async {
    expect(await SettingsRepository(MemoryVisitStore('{깨짐')).albumIds(), isEmpty);
  });

  test('SNS는 처음에 인스타그램·페이스북', () async {
    expect(await SettingsRepository(MemoryVisitStore()).snsChannels(),
        [Channel.instagram, Channel.facebook]);
  });

  test('고른 SNS와 앨범은 서로 덮어쓰지 않는다', () async {
    final store = MemoryVisitStore();
    final first = SettingsRepository(store);
    await first.setAlbumIds({'Camera'});
    await first.setSnsChannels({Channel.x});
    final second = SettingsRepository(store);
    expect(await second.albumIds(), {'Camera'});
    expect(await second.snsChannels(), [Channel.x]);
  });

  test('SNS를 모두 끄면 빈 목록', () async {
    final store = MemoryVisitStore();
    await SettingsRepository(store).setSnsChannels({});
    expect(await SettingsRepository(store).snsChannels(), isEmpty);
  });
}
