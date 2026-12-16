import 'package:flutter_test/flutter_test.dart';
import 'package:travel_record/core/models.dart';
import 'package:travel_record/features/clustering/visit_clusterer.dart';

PhotoRef pAt(String id, DateTime t, double? lat, double? lng) =>
    PhotoRef(assetId: id, takenAtUtc: t, lat: lat, lng: lng);

PhotoRef p(String id, String hhmm, double? lat, double? lng) {
  final parts = hhmm.split(':');
  return pAt(
    id,
    DateTime.utc(2026, 12, 16, int.parse(parts[0]), int.parse(parts[1])),
    lat,
    lng,
  );
}

void main() {
  test('같은 장소·2시간 이내 사진은 한 방문', () {
    final v = clusterVisits(
        [p('a', '12:00', 37.5, 127.0), p('b', '13:30', 37.5001, 127.0)]);
    expect(v.length, 1);
    expect(v.first.photos.length, 2);
    expect(v.first.lat, closeTo(37.50005, 0.00001));
  });

  test('100m 넘게 떨어지면 다른 방문', () {
    final v = clusterVisits(
        [p('a', '12:00', 37.5, 127.0), p('b', '12:10', 37.51, 127.0)]);
    expect(v.length, 2);
  });

  test('같은 장소라도 2시간 넘게 비면 다른 방문', () {
    final v = clusterVisits(
        [p('a', '12:00', 37.5, 127.0), p('b', '14:01', 37.5, 127.0)]);
    expect(v.length, 2);
  });

  test('정확히 2시간 간격은 같은 방문', () {
    final v = clusterVisits(
        [p('a', '12:00', 37.5, 127.0), p('b', '14:00', 37.5, 127.0)]);
    expect(v.length, 1);
  });

  test('위치 없는 사진은 10분 이내 방문에 붙는다', () {
    final v = clusterVisits(
        [p('a', '12:00', 37.5, 127.0), p('b', '12:08', null, null)]);
    expect(v.length, 1);
    expect(v.first.photos.length, 2);
    expect(v.first.lat, 37.5);
  });

  test('붙을 곳 없는 위치 없는 사진은 장소 미정 방문', () {
    final v = clusterVisits(
        [p('a', '12:00', 37.5, 127.0), p('b', '15:00', null, null)]);
    expect(v.length, 2);
    expect(v.last.lat, isNull);
    expect(v.last.hasLocation, isFalse);
  });

  test('위치 없는 사진만 있으면 10분 간격으로 묶인 장소 미정 방문', () {
    final v = clusterVisits([
      p('a', '12:00', null, null),
      p('b', '12:05', null, null),
      p('c', '13:00', null, null),
    ]);
    expect(v.length, 2);
    expect(v.first.photos.length, 2);
    expect(v.every((d) => d.lat == null), isTrue);
  });

  test('자정을 넘겨도 한 방문', () {
    final v = clusterVisits([
      pAt('a', DateTime.utc(2026, 12, 16, 14, 30), 37.5, 127.0), // KST 23:30
      pAt('b', DateTime.utc(2026, 12, 16, 15, 40), 37.5, 127.0), // KST 00:40
    ]);
    expect(v.length, 1);
    expect(v.first.startUtc, DateTime.utc(2026, 12, 16, 14, 30));
  });

  test('입력 순서가 섞여도 시간순으로 묶는다', () {
    final v = clusterVisits(
        [p('b', '13:00', 37.5, 127.0), p('a', '12:00', 37.5, 127.0)]);
    expect(v.single.photos.first.assetId, 'a');
  });

  test('UTC가 아닌 시각이 섞여도 순서가 뒤집히지 않는다', () {
    final utc = DateTime.utc(2026, 12, 16, 3, 0);
    final local = DateTime.utc(2026, 12, 16, 3, 30).toLocal();
    final v = clusterVisits([
      pAt('late', local, 37.5, 127.0),
      pAt('early', utc, 37.5, 127.0),
    ]);
    expect(v.single.photos.map((x) => x.assetId), ['early', 'late']);
  });

  test('돌아와서 다시 찍으면 방문이 나뉜다', () {
    final v = clusterVisits([
      p('a', '12:00', 37.5, 127.0),
      p('b', '12:20', 37.52, 127.0),
      p('c', '12:40', 37.5, 127.0),
    ]);
    expect(v.length, 3);
  });

  test('빈 목록은 빈 결과', () {
    expect(clusterVisits([]), isEmpty);
  });
}
