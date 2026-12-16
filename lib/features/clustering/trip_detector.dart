import '../../core/geo.dart';
import '../../core/models.dart';

class TripCandidate {
  const TripCandidate({
    required this.startUtc,
    required this.endUtc,
    required this.visitIndexes,
  });

  final DateTime startUtc;
  final DateTime endUtc;

  /// 입력 목록 기준 인덱스. 시작 시각 오름차순.
  final List<int> visitIndexes;
}

/// 한국 시간 기준 날짜를 일 단위 정수로 바꾼다.
int _kstDay(DateTime t) {
  final k = t.toUtc().add(const Duration(hours: 9));
  return DateTime.utc(k.year, k.month, k.day).millisecondsSinceEpoch ~/
      Duration.millisecondsPerDay;
}

/// 생활권에서 [awayKm] 넘게 떨어진 방문이 한국 날짜로 연속 [minDays]일
/// 이상 이어지면 여행으로 본다. 장소 미정 방문은 판단에서 빼되, 여행
/// 기간 안에 있으면 그 여행에 포함한다.
List<TripCandidate> detectTrips(
  List<VisitDraft> visits, {
  required double homeLat,
  required double homeLng,
  double awayKm = 50,
  int minDays = 2,
}) {
  final order = List<int>.generate(visits.length, (i) => i)
    ..sort((a, b) => visits[a].startUtc.compareTo(visits[b].startUtc));

  final trips = <TripCandidate>[];
  var run = <int>[];

  void close() {
    if (run.isNotEmpty) {
      final first = visits[run.first];
      final last = visits[run.last];
      final days = _kstDay(last.startUtc) - _kstDay(first.startUtc) + 1;
      if (days >= minDays) {
        final start = first.startUtc;
        var end = last.endUtc;
        for (final i in run) {
          if (visits[i].endUtc.isAfter(end)) end = visits[i].endUtc;
        }
        trips.add(TripCandidate(
          startUtc: start,
          endUtc: end,
          visitIndexes: [
            for (final i in order)
              if (!visits[i].startUtc.isBefore(start) &&
                  !visits[i].startUtc.isAfter(end))
                i,
          ],
        ));
      }
    }
    run = <int>[];
  }

  for (final i in order) {
    final v = visits[i];
    if (!v.hasLocation) continue;
    final away =
        distanceMeters(homeLat, homeLng, v.lat!, v.lng!) > awayKm * 1000;
    if (!away) {
      close();
      continue;
    }
    if (run.isNotEmpty &&
        _kstDay(v.startUtc) - _kstDay(visits[run.last].startUtc) > 1) {
      close();
    }
    run.add(i);
  }
  close();
  return trips;
}
