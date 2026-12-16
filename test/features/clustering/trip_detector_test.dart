import 'package:flutter_test/flutter_test.dart';
import 'package:travel_record/core/models.dart';
import 'package:travel_record/features/clustering/trip_detector.dart';

const homeLat = 37.55;
const homeLng = 126.97;

VisitDraft v(int day, int hourUtc, double? lat, double? lng) {
  final t = DateTime.utc(2026, 12, day, hourUtc);
  return VisitDraft(photos: const [], startUtc: t, endUtc: t, lat: lat, lng: lng);
}

VisitDraft jeju(int day, [int hourUtc = 3]) => v(day, hourUtc, 33.50, 126.53);
VisitDraft busan(int day) => v(day, 3, 35.18, 129.08);
VisitDraft seoul(int day) => v(day, 3, 37.56, 126.98);

List<TripCandidate> detect(List<VisitDraft> visits) =>
    detectTrips(visits, homeLat: homeLat, homeLng: homeLng);

void main() {
  test('제주에서 이틀 연속 방문이면 여행 1건', () {
    final trips = detect([jeju(10), jeju(11)]);
    expect(trips.length, 1);
    expect(trips.single.visitIndexes, [0, 1]);
  });

  test('당일치기는 여행이 아니다', () {
    expect(detect([jeju(10, 1), jeju(10, 5)]), isEmpty);
  });

  test('생활권 방문만 있으면 여행 없음', () {
    expect(detect([seoul(10), seoul(11), seoul(12)]), isEmpty);
  });

  test('사이에 집에 다녀오면 여행 2건', () {
    final trips =
        detect([jeju(10), jeju(11), seoul(12), busan(13), busan(14)]);
    expect(trips.length, 2);
    expect(trips[0].visitIndexes, [0, 1]);
    expect(trips[1].visitIndexes, [3, 4]);
  });

  test('하루 이상 비면 여행이 끊긴다', () {
    expect(detect([jeju(10), jeju(13)]), isEmpty);
  });

  test('여행 기간 안의 장소 미정 방문도 포함된다', () {
    final trips = detect([jeju(10), v(10, 8, null, null), jeju(11)]);
    expect(trips.single.visitIndexes, [0, 1, 2]);
  });

  test('입력 순서가 섞여도 같은 결과', () {
    final trips = detect([jeju(11), jeju(10)]);
    expect(trips.single.visitIndexes, [1, 0]);
    expect(trips.single.startUtc, DateTime.utc(2026, 12, 10, 3));
  });

  test('빈 목록은 빈 결과', () {
    expect(detect([]), isEmpty);
  });
}
