import 'dart:async';

import 'package:lms_mobile_app/core/app_features.dart';
import 'package:lms_mobile_app/core/app_settings.dart';

/// Applies to every test file: the first-run introduction would otherwise sit in front of
/// every role-selection flow. The onboarding test turns it back on for itself.
///
/// TINH-GON: các test cũ kiểm bản đầy đủ nên ghim `day_du`; test của bản gọn (`gon_mode_test.dart`)
/// tự ghim `gon`. Vì vậy `flutter test` và `flutter test --dart-define=APP_MODE=day_du` chạy cùng các kiểm tra.
Future<void> testExecutable(FutureOr<void> Function() testMain) async {
  AppSettings.onboardingEnabled = false;
  AppFeatures.debugSetCompact(false);
  await testMain();
}
