import '../../core/geo.dart';
import '../../core/models.dart';

class _Group {
  _Group(PhotoRef first)
      : photos = [first],
        rangeStart = first.takenAtUtc,
        rangeEnd = first.takenAtUtc {
    _count(first);
  }

  final List<PhotoRef> photos;
  DateTime rangeStart;
  DateTime rangeEnd;
  double _sumLat = 0;
  double _sumLng = 0;
  int _located = 0;

  double? get lat => _located == 0 ? null : _sumLat / _located;
  double? get lng => _located == 0 ? null : _sumLng / _located;

  void _count(PhotoRef p) {
    if (p.hasLocation) {
      _sumLat += p.lat!;
      _sumLng += p.lng!;
      _located++;
    }
  }

  /// 묶음의 기준 시간 범위를 넓히며 사진을 넣는다.
  void extend(PhotoRef p) {
    photos.add(p);
    _count(p);
    if (p.takenAtUtc.isBefore(rangeStart)) rangeStart = p.takenAtUtc;
    if (p.takenAtUtc.isAfter(rangeEnd)) rangeEnd = p.takenAtUtc;
  }

  /// 기준 시간 범위는 그대로 두고 사진만 붙인다(위치 없는 사진용).
  void attach(PhotoRef p) => photos.add(p);

  Duration gapTo(DateTime t) {
    if (t.isBefore(rangeStart)) return rangeStart.difference(t);
    if (t.isAfter(rangeEnd)) return t.difference(rangeEnd);
    return Duration.zero;
  }

  VisitDraft toDraft() {
    final sorted = [...photos]
      ..sort((a, b) => a.takenAtUtc.compareTo(b.takenAtUtc));
    return VisitDraft(
      photos: sorted,
      startUtc: sorted.first.takenAtUtc,
      endUtc: sorted.last.takenAtUtc,
      lat: lat,
      lng: lng,
    );
  }
}

/// 사진을 방문 단위로 묶는다. 결과는 시작 시각 오름차순.
///
/// 위치 있는 사진은 직전 사진과 [maxGap] 이내이고 묶음 중심에서
/// [radiusMeters] 이내면 같은 방문이다. 위치 없는 사진은 [orphanWindow]
/// 이내의 방문에 붙이고, 붙을 곳이 없으면 장소 미정 방문이 된다.
List<VisitDraft> clusterVisits(
  List<PhotoRef> photos, {
  Duration maxGap = const Duration(hours: 2),
  double radiusMeters = 100,
  Duration orphanWindow = const Duration(minutes: 10),
}) {
  int byTime(PhotoRef a, PhotoRef b) => a.takenAtUtc.compareTo(b.takenAtUtc);
  final located = photos.where((p) => p.hasLocation).toList()..sort(byTime);
  final orphans = photos.where((p) => !p.hasLocation).toList()..sort(byTime);

  final groups = <_Group>[];
  for (final p in located) {
    if (groups.isNotEmpty) {
      final g = groups.last;
      final closeInTime = p.takenAtUtc.difference(g.rangeEnd) <= maxGap;
      final closeInSpace =
          distanceMeters(g.lat!, g.lng!, p.lat!, p.lng!) <= radiusMeters;
      if (closeInTime && closeInSpace) {
        g.extend(p);
        continue;
      }
    }
    groups.add(_Group(p));
  }

  final unplaced = <_Group>[];
  for (final p in orphans) {
    _Group? best;
    Duration? bestGap;
    for (final g in groups) {
      final gap = g.gapTo(p.takenAtUtc);
      if (bestGap == null || gap < bestGap) {
        best = g;
        bestGap = gap;
      }
    }
    if (best != null && bestGap! <= orphanWindow) {
      best.attach(p);
    } else if (unplaced.isNotEmpty &&
        p.takenAtUtc.difference(unplaced.last.rangeEnd) <= orphanWindow) {
      unplaced.last.extend(p);
    } else {
      unplaced.add(_Group(p));
    }
  }

  return [...groups, ...unplaced].map((g) => g.toDraft()).toList()
    ..sort((a, b) => a.startUtc.compareTo(b.startUtc));
}
