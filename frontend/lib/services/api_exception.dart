class ApiException implements Exception {
  final String message;
  final int? statusCode;

  /// Machine-readable code from the server body, e.g. PORTAL_NOT_LINKED.
  final String? code;

  /// 21/11: other fields of an error body (e.g. currentVersion, unmarked for attendance 409s).
  final Map<String, dynamic> details;
  const ApiException(
    this.message, {
    this.statusCode,
    this.code,
    this.details = const {},
  });

  factory ApiException.http(
    int status, {
    String? code,
    Map<String, dynamic> details = const {},
  }) => ApiException(
    switch (code) {
      'NOT_YOUR_CLASS' => 'Bạn không được phân công dạy lớp này.',
      'VERSION_CONFLICT' =>
        'Buổi điểm danh vừa được thay đổi ở nơi khác. Tải lại để đối chiếu trước khi lưu.',
      'UNMARKED_REMAINING' => 'Còn sinh viên chưa ghi nhận.',
      'SESSION_CANCELLED' => 'Buổi này đã bị hủy.',
      'NOT_DRAFT' => 'Buổi này không còn ở trạng thái nháp.',
      'REQUEST_ID_REUSED' => 'Yêu cầu trùng mã. Vui lòng thử lại.',
      'RETRY' => 'Máy chủ đang xử lý yêu cầu trước. Vui lòng thử lại.',
      'APP_ATTENDANCE_NOT_INSTALLED' =>
        'Máy chủ chưa bật điểm danh trên ứng dụng.',
      'PORTAL_NOT_LINKED' => 'Tài khoản chưa liên kết với Portal đào tạo.',
      'PORTAL_DISABLED' => 'Chưa kết nối Portal đào tạo.',
      'PORTAL_UNAVAILABLE' =>
        'Portal đào tạo đang không phản hồi. Vui lòng thử lại sau.',
      _ => switch (status) {
        401 => 'Phiên đăng nhập đã hết hạn. Vui lòng quay lại đăng nhập.',
        403 => 'Tài khoản không có quyền truy cập nội dung này.',
        404 => 'Chưa tìm thấy dữ liệu hoặc chức năng trên máy chủ.',
        _ => 'Máy chủ chưa xử lý được yêu cầu. Vui lòng thử lại.',
      },
    },
    statusCode: status,
    code: code,
    details: details,
  );

  bool get portalNotLinked => code == 'PORTAL_NOT_LINKED';
  bool get portalDisabled => code == 'PORTAL_DISABLED';

  @override
  String toString() => statusCode == null ? message : '$message ($statusCode)';
}

String apiErrorMessage(Object error) => error is ApiException
    ? error.message
    : 'Không thể xử lý dữ liệu. Vui lòng thử lại.';
