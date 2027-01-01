import 'package:android_intent_plus/android_intent.dart';

/// 휴대폰에 설치된 다른 앱을 연다.
abstract class AppLauncher {
  /// 휴대폰의 카메라 앱을 연다. 열지 못하면 false.
  Future<bool> openCamera();

  /// 휴대폰의 갤러리(사진 관리) 앱을 연다. 열지 못하면 false.
  Future<bool> openGallery();
}

/// 안드로이드가 정한 기본 앱을 연다. 카메라·갤러리 앱이 여러 개면
/// 안드로이드가 어떤 앱을 쓸지 묻고, 사용자가 기본 앱으로 정할 수 있다.
class AndroidAppLauncher implements AppLauncher {
  @override
  Future<bool> openCamera() {
    return _launch(AndroidIntent(
      action: 'android.media.action.STILL_IMAGE_CAMERA',
    ));
  }

  @override
  Future<bool> openGallery() {
    return _launch(AndroidIntent(
      action: 'android.intent.action.MAIN',
      category: 'android.intent.category.APP_GALLERY',
    ));
  }

  Future<bool> _launch(AndroidIntent intent) async {
    try {
      await intent.launch();
      return true;
    } catch (_) {
      return false;
    }
  }
}
