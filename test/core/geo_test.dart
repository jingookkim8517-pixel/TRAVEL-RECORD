import 'package:flutter_test/flutter_test.dart';
import 'package:travel_record/core/geo.dart';

void main() {
  test('서울시청-광화문 거리는 약 600m', () {
    final d = distanceMeters(37.5663, 126.9779, 37.5716, 126.9769);
    expect(d, closeTo(596, 30));
  });

  test('같은 좌표는 0m', () {
    expect(distanceMeters(35, 127, 35, 127), 0);
  });

  test('서울-제주는 400km 이상', () {
    expect(distanceMeters(37.55, 126.97, 33.50, 126.53), greaterThan(400000));
  });
}
