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
      'MARK_CONFLICT' =>
        'Một số sinh viên vừa được ghi nhận ở nơi khác. Hãy chọn giữ kết quả nào.',
      'REASON_REQUIRED' => 'Buổi đã được chốt: sửa sau chốt cần nhập lý do.',
      'UNMARKED_REMAINING' => 'Còn sinh viên chưa ghi nhận.',
      'PLAN_DUPLICATE_SAME_DAY' => 'Việc này đã có trong kế hoạch ngày này.',
      'PLAN_ALREADY_PLANNED' => 'Việc này đã có trong kế hoạch.',
      'PLAN_TASK_DONE' => 'Việc này đã hoàn thành trên LMS.',
      'PLAN_ITEM_CLOSED' =>
        'Chỉ sửa được việc chưa xong; hãy khôi phục việc trước.',
      'PLAN_ITEM_AUTO' =>
        'Việc do kế hoạch tự động tạo: dùng "Bỏ qua" thay vì xóa.',
      'PLAN_PERSONAL_UNAVAILABLE' =>
        'Máy chủ chưa hỗ trợ thêm việc vào kế hoạch.',
      'SESSION_CANCELLED' => 'Buổi này đã bị hủy.',
      'NOT_DRAFT' => 'Buổi này không còn ở trạng thái nháp.',
      'REQUEST_ID_REUSED' =>
        'Lần lưu này không còn hợp lệ. Tải lại dữ liệu rồi thử lại.',
      'RETRY' => 'Yêu cầu trước đang được xử lý. Vui lòng thử lại sau.',
      'APP_ATTENDANCE_NOT_INSTALLED' =>
        'Điểm danh trên ứng dụng chưa sẵn sàng. Vui lòng thử lại sau.',
      'PORTAL_NOT_LINKED' => 'Tài khoản chưa liên kết với Portal đào tạo.',
      'PORTAL_DISABLED' => 'Chưa kết nối Portal đào tạo.',
      'PORTAL_UNAVAILABLE' =>
        'Portal đào tạo đang không phản hồi. Vui lòng thử lại sau.',
      _ => switch (status) {
        401 => 'Phiên đăng nhập đã hết hạn. Vui lòng quay lại đăng nhập.',
        403 => 'Tài khoản không có quyền truy cập nội dung này.',
        404 => 'Không tìm thấy nội dung này. Hãy tải lại danh sách.',
        _ => 'Chưa xử lý được yêu cầu. Vui lòng thử lại.',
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
