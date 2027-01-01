import 'package:flutter_test/flutter_test.dart';
import 'package:travel_record/features/gallery/gallery_scanner.dart';
import 'package:travel_record/features/records/visit_repository.dart';
import 'package:travel_record/features/settings/settings_repository.dart';
import 'package:travel_record/main.dart';

import 'fakes.dart';

void main() {
  testWidgets('탭 네 개가 보이고 눌러서 이동한다', (tester) async {
    await tester.pumpWidget(TravelRecordApp(
      deps: AppDeps(
        gallery: FakeGallery(access: GalleryAccess.denied),
        places: FakePlaces(),
        repo: VisitRepository(MemoryVisitStore()),
        settings: SettingsRepository(MemoryVisitStore()),
        launcher: FakeLauncher(),
        sharer: FakeSharer(),
      ),
    ));
    await tester.pumpAndSettle();
    expect(find.text('사진 접근 권한이 필요합니다'), findsOneWidget);
    expect(find.text('지도'), findsOneWidget);
    expect(find.text('설정'), findsOneWidget);

    await tester.tap(find.text('타임라인'));
    await tester.pumpAndSettle();
    expect(find.text('아직 기록이 없습니다'), findsOneWidget);
  });
}
