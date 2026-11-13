# RESUME_STATE — checkpoint hiện tại (thay nguyên file mỗi lần cập nhật)

Cập nhật: 2026-11-13 12:16 (+07) · Branch update-bao-ve · Writer: Claude Code
Nguồn việc: CHI TIẾT 13/11 (owner, mở khóa đến 12:50) sau PHONE HOÀN THIỆN 13/11. Không push.
Luật: dữ liệu cá nhân thật (không commit/không copy vào docs/log/fixture/APK/HANDOFF); không đọc/gõ mật khẩu
(người demo tự gõ); không sửa demo/dev; không gọi lms.dlu.edu.vn; không import; không đổi cài đặt điện thoại qua adb;
không bật máy ảo (đã tắt 11:54 để trả RAM).

## Trạng thái
- KHÓA CODE LẠI từ 12:14 13/11 (không sửa code, không build, không đổi cấu hình).
- CHI TIẾT 13/11 đã xong 3 việc, commit cục bộ: 7e216b8 + 8e08cf1 (1) màn Phân tích: trục biểu đồ "Vị trí của tôi
  trong lớp" không còn vệt số, nhãn không viết tắt, 76,1% dấu phẩy; 23e806d (2) Trang chủ: ô Tiến độ / Điểm chuyên
  cần mở bảng công thức + từng khóa (khớp trong 0,1), ô Khóa học chuyển tab; 0f0728f (3) Phân tích: 4 ô mở giải
  thích, chú thích biểu đồ tuần, chạm ô ngày hiện ngày + số lượt (ứng dụng không có danh sách việc theo ngày).
- Công thức (view derived.student_dashboard trên view real): Tiến độ = trung bình progress_percentage các khóa
  (khóa không có hoạt động chấm điểm = NULL, không tính); Điểm chuyên cần = trung bình attendance_percentage các khóa có điểm danh.
- Test: flutter analyze sạch; flutter test 355/355 (thêm test/chi_tiet_test.dart 7 test). Backend không đổi.
- APK real đang cài trên điện thoại: SHA-256 5033cc1d55953a304031090332eacd7372a40514419b0eb0146ce29ceb5fa698
  (D:\DLU-LMS\Artifacts\real\, SHA256.txt). Bản an toàn: prev-d33fc668\ (d33fc668…); cũ hơn: prev-80e646fc\.
- Kiểm trên điện thoại (bản 71f57941, khác bản cuối chỉ ở nhãn trục/nhãn nút): bảng Tiến độ 10 khóa trung bình 76,1
  (2 khóa không tính), Chuyên cần 7 khóa trung bình 96,1 (5 không có điểm danh), bấm khóa mở đúng khóa, ô Khóa học
  chuyển tab; Phân tích 4 ô mở giải thích, trục đọc được. Đường demo SV: GPA 2,30; Desktop K48 Đỏ 80/100; Kế hoạch tuần;
  Học vụ 2,30/6,47/135; Mô phỏng B → 2,36 (Khá cần 3,53); Rèn luyện 72,4; Khóa học; Back/← giữ phiên.
- Ảnh: D:\DLU-LMS\RealData\screens\phone\chi-tiet\ (trước) và chi-tiet\sau-sua\ (sau).
- Máy ảo đang tắt; trên máy ảo vẫn là bản d33fc668.

NEXT_ACTION: người demo đăng nhập 2212472 trên điện thoại (bản 5033cc1d); kiểm nhanh trục biểu đồ; để ở Trang chủ.
Sau đó quay lại A3, A4 của prompt CHỐT 13/11 (agent chưa có nội dung A1–A4: hỏi owner).
NEXT_ACTION_IS_MUTATING: no.

## DO_NOT_REPEAT
- Không làm lại REAL-DATA-1/2, không import lại, không chép dữ liệu vào repo, không chạy shift_demo_dates lên real. CẤM push.
- Không ghi đè D:\DLU-LMS\RealData\portal\*_bangdiem.csv / _renluyen.csv (2212472, 2212496).
- Nhắc riêng / "Nhắc N SV" chỉ bấm Hủy; không tạo ghi chú/dữ liệu cho sinh viên thật.
- Không quay video. Không đổi cài đặt điện thoại qua adb. Không bật máy ảo.
