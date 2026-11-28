/// 28/11 (P1): thời điểm của dữ liệu LMS — "bây giờ" của mọi phép tính trên dữ liệu LMS (quá hạn, còn N ngày,
/// sắp đến hạn, số ngày chưa nộp) để khớp với mức cảnh báo của máy chủ.
///
/// Máy chủ gửi `dataAsOf` trong phản hồi đăng nhập khi dữ liệu là một bản xuất cố định (ví dụ bản xuất LMS ngày
/// 12/11/2026 20:51). Khi máy chủ không gửi (kết nối LMS trực tiếp, bản demo, máy chủ cũ) thì dùng giờ thực.
/// Việc của chính người dùng trên ứng dụng (kế hoạch tuần, phiên học, mục tiêu, điểm danh, nhắc nhở) vẫn theo giờ thực.
class DataClock {
  DataClock._();

  static DateTime? _asOf;

  /// Mốc dữ liệu cố định, hoặc null khi dữ liệu theo thời gian thực.
  static DateTime? get asOf => _asOf;

  static DateTime now() => _asOf ?? DateTime.now();

  static void set(Object? value) {
    final parsed = value is String ? DateTime.tryParse(value) : null;
    _asOf = parsed?.toLocal();
  }

  static void reset() => _asOf = null;

  /// "Số liệu tính đến 12/11/2026 20:51", hoặc null khi dữ liệu theo thời gian thực.
  static String? get label {
    final d = _asOf;
    if (d == null) return null;
    String two(int v) => v.toString().padLeft(2, '0');
    return 'Số liệu tính đến ${two(d.day)}/${two(d.month)}/${d.year} ${two(d.hour)}:${two(d.minute)}';
  }
}
