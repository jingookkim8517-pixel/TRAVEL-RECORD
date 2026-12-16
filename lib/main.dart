import 'package:flutter/material.dart';

void main() => runApp(const TravelRecordApp());

class TravelRecordApp extends StatelessWidget {
  const TravelRecordApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: '여행 기록',
      theme: ThemeData(
        colorSchemeSeed: const Color(0xFF1F3A5F),
        useMaterial3: true,
      ),
      home: const HomeShell(),
    );
  }
}

class HomeShell extends StatefulWidget {
  const HomeShell({super.key});

  @override
  State<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends State<HomeShell> {
  static const _titles = ['오늘', '지도', '타임라인', '설정'];
  static const _placeholders = [
    '오늘 찍은 사진으로 방문 후보를 보여줄 화면입니다',
    '다녀온 곳을 지도에 표시할 화면입니다',
    '아직 기록이 없습니다',
    '계정과 권한을 설정할 화면입니다',
  ];

  int _index = 0;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(_titles[_index])),
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Text(_placeholders[_index], textAlign: TextAlign.center),
        ),
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _index,
        onDestinationSelected: (i) => setState(() => _index = i),
        destinations: const [
          NavigationDestination(icon: Icon(Icons.today), label: '오늘'),
          NavigationDestination(icon: Icon(Icons.map), label: '지도'),
          NavigationDestination(icon: Icon(Icons.list), label: '타임라인'),
          NavigationDestination(icon: Icon(Icons.settings), label: '설정'),
        ],
      ),
    );
  }
}
