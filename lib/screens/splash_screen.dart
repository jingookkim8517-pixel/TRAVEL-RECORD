import 'package:flutter/material.dart';

/// 앱을 켤 때 잠깐 보이는 시작 화면. [hold]가 지나면 [child]로 바뀐다.
class SplashScreen extends StatefulWidget {
  const SplashScreen({
    super.key,
    required this.child,
    this.hold = const Duration(milliseconds: 1400),
  });

  final Widget child;
  final Duration hold;

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen> {
  bool _done = false;

  @override
  void initState() {
    super.initState();
    Future<void>.delayed(widget.hold, () {
      if (mounted) setState(() => _done = true);
    });
  }

  @override
  Widget build(BuildContext context) {
    if (_done) return widget.child;
    return const Scaffold(
      backgroundColor: Color(0xFF1A0F16),
      body: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            _Mark(),
            SizedBox(height: 28),
            Text(
              'Hot Place rec.',
              style: TextStyle(
                color: Colors.white,
                fontSize: 34,
                fontWeight: FontWeight.w700,
              ),
            ),
            SizedBox(height: 14),
            Text(
              '다녀온 곳은 기록으로',
              style: TextStyle(
                color: Colors.white,
                fontSize: 18,
                fontWeight: FontWeight.w600,
              ),
            ),
            SizedBox(height: 6),
            Text(
              '내 핫플과 가볼 만한 곳을 한 화면에서',
              style: TextStyle(color: Color(0xFFD9C2CC), fontSize: 15),
            ),
          ],
        ),
      ),
    );
  }
}

/// 앱 표시: 둥근 로즈 바탕 위의 하트 핀.
class _Mark extends StatelessWidget {
  const _Mark();

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 112,
      height: 112,
      decoration: const BoxDecoration(
        color: Color(0xFFB5134F),
        shape: BoxShape.circle,
      ),
      child: const Stack(
        alignment: Alignment.center,
        children: [
          Icon(Icons.location_on, size: 84, color: Colors.white),
          Positioned(
            top: 30,
            child: Icon(Icons.favorite, size: 26, color: Color(0xFFB5134F)),
          ),
        ],
      ),
    );
  }
}
