import 'package:flutter_test/flutter_test.dart';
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
}
