/// 화면 표시는 모두 한국 시간 기준이다.
DateTime toKst(DateTime t) => t.toUtc().add(const Duration(hours: 9));

String _two(int n) => n.toString().padLeft(2, '0');

String hm(DateTime utc) {
  final k = toKst(utc);
  return '${_two(k.hour)}:${_two(k.minute)}';
}

String ymd(DateTime utc) {
  final k = toKst(utc);
  return '${k.year}.${_two(k.month)}.${_two(k.day)}';
}

String timeRange(DateTime startUtc, DateTime endUtc) {
  final s = hm(startUtc);
  final e = hm(endUtc);
  return s == e ? s : '$s~$e';
}

/// 한국 시간 기준 오늘 날짜(연·월·일만 의미가 있다).
DateTime kstToday([DateTime? now]) {
  final k = toKst(now ?? DateTime.now());
  return DateTime(k.year, k.month, k.day);
}
