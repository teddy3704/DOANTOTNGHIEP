import 'package:flutter/foundation.dart';

/// TINH-GON: chỗ cấu hình duy nhất cho bản gọn và bản đầy đủ.
///
/// `flutter build apk` (mặc định) → bản **gọn**: chỉ ba điểm nổi bật (cảnh báo sớm, điểm cần đạt và GPA dự kiến,
/// dự báo qua môn). `--dart-define=APP_MODE=day_du` → bản **đầy đủ** như trước. Không xóa code: chức năng ẩn vẫn
/// được biên dịch, chỉ không còn lối vào trong bản gọn.
class AppFeatures {
  AppFeatures._();

  /// Giá trị lúc build: `gon` (mặc định) hoặc `day_du`.
  static const String mode = String.fromEnvironment(
    'APP_MODE',
    defaultValue: 'gon',
  );

  /// Dòng "Độ tin cậy" lấy từ đánh giá trên dữ liệu thật: tắt cho tới khi owner duyệt con số
  /// (`--dart-define=SHOW_CONFIDENCE=true`).
  static const bool showConfidenceBuild = bool.fromEnvironment(
    'SHOW_CONFIDENCE',
  );

  /// Chỉ tỉ lệ tổng của docs/DANH_GIA_DO_CHINH_XAC.md (tập CHÍNH, mốc 1/3 thời lượng). Chưa đủ 300 lượt nên mặc định tắt.
  static const String confidenceText =
      'Độ tin cậy: trên 8 khóa đã kết thúc (280 lượt sinh viên), ở mốc một phần ba thời lượng khóa, 65,2% sinh viên mức Đỏ '
      'không qua môn, so với 18,9% của toàn bộ.';

  static bool? _compactOverride;
  static bool? _confidenceOverride;

  /// Bản gọn đang bật.
  static bool get compact => _compactOverride ?? mode != 'day_du';

  static bool get showConfidence => _confidenceOverride ?? showConfidenceBuild;

  /// Chỉ cho test: chọn bản mà không cần build lại.
  @visibleForTesting
  static void debugSetCompact(bool? value) => _compactOverride = value;

  @visibleForTesting
  static void debugSetConfidence(bool? value) => _confidenceOverride = value;
}
