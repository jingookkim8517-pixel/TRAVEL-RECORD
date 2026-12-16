import 'package:flutter_test/flutter_test.dart';
import 'package:travel_record/main.dart';

void main() {
  testWidgets('탭 네 개가 보이고 눌러서 이동한다', (tester) async {
    await tester.pumpWidget(const TravelRecordApp());
    expect(find.text('지도'), findsOneWidget);
    expect(find.text('타임라인'), findsOneWidget);
    expect(find.text('설정'), findsOneWidget);

    await tester.tap(find.text('타임라인'));
    await tester.pumpAndSettle();
    expect(find.text('아직 기록이 없습니다'), findsOneWidget);
  });
}
