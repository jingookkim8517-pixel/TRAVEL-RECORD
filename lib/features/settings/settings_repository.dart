import 'dart:convert';

import '../../core/models.dart';
import '../records/visit_repository.dart';

/// 앱 설정: 사진을 읽어 올 앨범과, 올리기 줄에 보일 SNS.
class SettingsRepository {
  SettingsRepository(this._store);

  static const defaultSns = [Channel.instagram, Channel.facebook];

  final VisitStore _store;
  Map<String, dynamic>? _data;

  Future<Map<String, dynamic>> _load() async {
    final cached = _data;
    if (cached != null) return cached;
    var loaded = <String, dynamic>{};
    try {
      final raw = await _store.read();
      if (raw != null && raw.trim().isNotEmpty) {
        final decoded = jsonDecode(raw);
        if (decoded is Map) loaded = decoded.cast<String, dynamic>();
      }
    } catch (_) {
      // 읽을 수 없는 설정은 기본값으로 둔다.
    }
    _data = loaded;
    return loaded;
  }

  Future<void> _set(String key, Object value) async {
    final data = await _load();
    data[key] = value;
    await _store.write(jsonEncode(data));
  }

  /// 사진을 읽을 앨범. 비어 있으면 모든 앨범.
  Future<Set<String>> albumIds() async {
    final raw = (await _load())['albumIds'];
    return {
      if (raw is List)
        for (final id in raw) '$id',
    };
  }

  Future<void> setAlbumIds(Set<String> ids) => _set('albumIds', ids.toList());

  /// 올리기 줄에 보일 SNS. 정한 적이 없으면 인스타그램·페이스북.
  Future<List<Channel>> snsChannels() async {
    final raw = (await _load())['sns'];
    if (raw is! List) return [...defaultSns];
    return [
      for (final c in Channel.values)
        if (raw.contains(c.name)) c,
    ];
  }

  Future<void> setSnsChannels(Set<Channel> channels) {
    return _set('sns', [
      for (final c in Channel.values)
        if (channels.contains(c)) c.name,
    ]);
  }
}
