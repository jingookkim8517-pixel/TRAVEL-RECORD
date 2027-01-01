import 'package:flutter/material.dart';

import '../features/gallery/gallery_scanner.dart';
import '../features/settings/settings_repository.dart';

/// 어느 앨범의 사진으로 방문 후보를 만들지 고른다.
class AlbumPickerScreen extends StatefulWidget {
  const AlbumPickerScreen({
    super.key,
    required this.gallery,
    required this.settings,
  });

  final GallerySource gallery;
  final SettingsRepository settings;

  @override
  State<AlbumPickerScreen> createState() => _AlbumPickerScreenState();
}

class _AlbumPickerScreenState extends State<AlbumPickerScreen> {
  List<Album>? _albums;
  Set<String> _picked = {};

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final albums = await widget.gallery.albums();
    final picked = await widget.settings.albumIds();
    if (!mounted) return;
    setState(() {
      _albums = albums;
      _picked = picked;
    });
  }

  Future<void> _save() async {
    await widget.settings.setAlbumIds(_picked);
    if (!mounted) return;
    Navigator.of(context).pop(true);
  }

  @override
  Widget build(BuildContext context) {
    final albums = _albums;
    return Scaffold(
      appBar: AppBar(title: const Text('사진 가져오는 곳')),
      body: albums == null
          ? const Center(child: CircularProgressIndicator())
          : Column(
              children: [
                const Padding(
                  padding: EdgeInsets.fromLTRB(16, 12, 16, 4),
                  child: Text('카메라나 사진 앱별 앨범을 고르세요. 아무것도 고르지 않으면 모든 앨범을 읽습니다.'),
                ),
                Expanded(
                  child: albums.isEmpty
                      ? const Center(child: Text('앨범을 찾지 못했습니다'))
                      : ListView(
                          children: [
                            for (final album in albums)
                              CheckboxListTile(
                                value: _picked.contains(album.id),
                                title: Text(album.name),
                                subtitle: Text('사진 ${album.count}장'),
                                onChanged: (on) => setState(() {
                                  if (on == true) {
                                    _picked.add(album.id);
                                  } else {
                                    _picked.remove(album.id);
                                  }
                                }),
                              ),
                          ],
                        ),
                ),
                Padding(
                  padding: const EdgeInsets.all(16),
                  child: SizedBox(
                    width: double.infinity,
                    child: FilledButton(
                      onPressed: _save,
                      child: const Text('저장'),
                    ),
                  ),
                ),
              ],
            ),
    );
  }
}
