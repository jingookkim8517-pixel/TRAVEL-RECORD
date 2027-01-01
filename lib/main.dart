import 'dart:io';

import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:path_provider/path_provider.dart';

import 'features/gallery/gallery_scanner.dart';
import 'features/gallery/photo_manager_source.dart';
import 'features/launch/app_launcher.dart';
import 'features/places/place_service.dart';
import 'features/records/visit_repository.dart';
import 'features/settings/settings_repository.dart';
import 'features/share/photo_sharer.dart';
import 'features/share/post_sharer.dart';
import 'screens/hot_place_screen.dart';
import 'screens/splash_screen.dart';
import 'screens/timeline_screen.dart';
import 'screens/today_screen.dart';

/// 화면이 쓰는 서비스 묶음. 테스트에서는 가짜로 바꿔 넣는다.
class AppDeps {
  const AppDeps({
    required this.gallery,
    required this.places,
    required this.repo,
    required this.settings,
    required this.launcher,
    required this.sharer,
  });

  final GallerySource gallery;
  final PlaceService places;
  final VisitRepository repo;
  final SettingsRepository settings;
  final AppLauncher launcher;
  final PostSharer sharer;
}

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final dir = await getApplicationDocumentsDirectory();
  runApp(TravelRecordApp(
    showSplash: true,
    deps: AppDeps(
      gallery: PhotoManagerGallerySource(),
      places: KakaoPlaceService(
        http.Client(),
        const String.fromEnvironment('KAKAO_REST_KEY'),
      ),
      repo: VisitRepository(FileVisitStore(File('${dir.path}/visits.json'))),
      settings: SettingsRepository(
        FileVisitStore(File('${dir.path}/settings.json')),
      ),
      launcher: AndroidAppLauncher(),
      sharer: PhotoSharer(),
    ),
  ));
}

class TravelRecordApp extends StatelessWidget {
  const TravelRecordApp({
    super.key,
    required this.deps,
    this.showSplash = false,
  });

  final AppDeps deps;

  /// 앱을 켤 때 시작 화면을 잠깐 보여줄지.
  final bool showSplash;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Hot Place rec.',
      theme: ThemeData(
        colorSchemeSeed: const Color(0xFFB5134F),
        scaffoldBackgroundColor: const Color(0xFFFFF6F4),
        useMaterial3: true,
      ),
      home: showSplash
          ? SplashScreen(child: HomeShell(deps: deps))
          : HomeShell(deps: deps),
    );
  }
}

class HomeShell extends StatefulWidget {
  const HomeShell({super.key, required this.deps});

  final AppDeps deps;

  @override
  State<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends State<HomeShell> {
  static const _titles = ['핫플', '오늘', '지도', '타임라인', '설정'];

  int _index = 0;

  Widget _page() {
    final deps = widget.deps;
    switch (_index) {
      case 0:
        return HotPlaceScreen(
          repo: deps.repo,
          places: deps.places,
          gallery: deps.gallery,
        );
      case 1:
        return TodayScreen(
          scanner: GalleryScanner(deps.gallery),
          places: deps.places,
          repo: deps.repo,
          settings: deps.settings,
          launcher: deps.launcher,
          sharer: deps.sharer,
        );
      case 3:
        return TimelineScreen(repo: deps.repo, gallery: deps.gallery);
      case 2:
        return const Center(child: Text('지도는 다음 단계에서 추가됩니다'));
      default:
        return const Center(child: Text('설정은 다음 단계에서 추가됩니다'));
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(_titles[_index])),
      body: KeyedSubtree(key: ValueKey(_index), child: _page()),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _index,
        onDestinationSelected: (i) => setState(() => _index = i),
        destinations: const [
          NavigationDestination(icon: Icon(Icons.favorite), label: '핫플'),
          NavigationDestination(icon: Icon(Icons.today), label: '오늘'),
          NavigationDestination(icon: Icon(Icons.map), label: '지도'),
          NavigationDestination(icon: Icon(Icons.list), label: '타임라인'),
          NavigationDestination(icon: Icon(Icons.settings), label: '설정'),
        ],
      ),
    );
  }
}
