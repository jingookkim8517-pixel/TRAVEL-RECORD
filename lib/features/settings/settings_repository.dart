import 'dart:convert';

import '../records/visit_repository.dart';

/// 앱 설정. 지금은 사진을 읽어 올 앨범만 저장한다.
class SettingsRepository {
  SettingsRepository(this._store);

  final VisitStore _store;
  Set<String>? _albumIds;

  /// 사진을 읽을 앨범. 비어 있으면 모든 앨범.
  Future<Set<String>> albumIds() async {
    final cached = _albumIds;
    if (cached != null) return {...cached};
    final loaded = <String>{};
    try {
      final raw = await _store.read();
      if (raw != null && raw.trim().isNotEmpty) {
        final map = jsonDecode(raw);
        if (map is Map && map['albumIds'] is List) {
          for (final id in map['albumIds'] as List) {
            loaded.add('$id');
          }
        }
      }
    } catch (_) {
      // 읽을 수 없는 설정은 기본값(모든 앨범)으로 둔다.
    }
    _albumIds = loaded;
    return {...loaded};
  }

  Future<void> setAlbumIds(Set<String> ids) async {
    _albumIds = {...ids};
    await _store.write(jsonEncode({'albumIds': ids.toList()}));
  }
}
