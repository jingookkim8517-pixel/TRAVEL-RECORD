import '../../core/models.dart';

const int _maxTags = 15;

String _won(int amount) {
  final digits = amount.toString();
  final out = StringBuffer();
  for (var i = 0; i < digits.length; i++) {
    if (i > 0 && (digits.length - i) % 3 == 0) out.write(',');
    out.write(digits[i]);
  }
  return '$out원';
}

/// SNS 게시용 문구 초안을 만든다.
///
/// 1줄: 장소 이름 — 메모. 2줄: 메뉴. 마지막 줄: 해시태그(지역, 종류,
/// 장소 이름, [extraTags] 순, 중복 없이 최대 15개).
/// 별점과 가격은 켰을 때만 들어간다.
String buildCaption(
  Visit v, {
  bool includeRating = false,
  bool includePrice = false,
  List<String> extraTags = const [],
}) {
  final lines = <String>[];

  var first = v.place.name.trim();
  final memo = v.memo.trim();
  if (memo.isNotEmpty) first = '$first — $memo';
  final rating = v.rating;
  if (includeRating && rating != null && rating > 0) {
    first = '$first ${'★' * (rating > 5 ? 5 : rating)}';
  }
  lines.add(first);

  final menus = [
    for (final m in v.menus)
      if (m.name.trim().isNotEmpty)
        includePrice && m.priceWon != null
            ? '${m.name.trim()} ${_won(m.priceWon!)}'
            : m.name.trim(),
  ];
  if (menus.isNotEmpty) lines.add(menus.join(', '));

  final tags = <String>[];
  void addTag(String? raw) {
    if (raw == null) return;
    final tag = raw.replaceAll(RegExp(r'[\s#]'), '');
    if (tag.isEmpty || tags.contains(tag) || tags.length >= _maxTags) return;
    tags.add(tag);
  }

  final region = RegExp(r'(시|군|구)$');
  for (final token in (v.place.address ?? '').split(RegExp(r'\s+'))) {
    if (token.length >= 2 && region.hasMatch(token)) addTag(token);
  }
  addTag(v.place.category);
  addTag(v.place.name);
  for (final t in extraTags) {
    addTag(t);
  }
  if (tags.isNotEmpty) lines.add(tags.map((t) => '#$t').join(' '));

  return lines.join('\n');
}
