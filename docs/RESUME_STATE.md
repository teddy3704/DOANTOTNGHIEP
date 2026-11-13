# RESUME_STATE — checkpoint hiện tại (thay nguyên file mỗi lần cập nhật)

Cập nhật: 2026-11-13 12:55 (+07) · Branch update-bao-ve · Writer: Claude Code
Nguồn việc: GIẢNG VIÊN 13/11 (owner; dừng code 13:20, xong 13:45) sau CHI TIẾT 13/11. Không push.
Luật: dữ liệu cá nhân thật (không commit/không copy vào docs/log/fixture/APK/HANDOFF); không đọc/gõ mật khẩu
(người demo tự gõ); không sửa demo/dev; không gọi lms.dlu.edu.vn; không import; không đổi cài đặt điện thoại qua adb;
không bật máy ảo; không đổi cài đặt Windows (Windows hiện không chờ khởi động lại).

## Trạng thái
- KHÓA CODE LẠI từ 12:55 13/11 (không sửa code, không build, không đổi cấu hình).
- GIẢNG VIÊN 13/11, commit cục bộ:
  04a372a (1) RealResponseCache: /api/v1/auth/** không xóa cache; ghi dưới /api/v1/dev/students/{id}/ chỉ xóa mục của
  sinh viên đó (đường dẫn GV được cache chỉ đọc view LMS + app.teacher_notes); ghi khác xóa toàn bộ. TTL, nội dung,
  phân quyền giữ nguyên. Test: unit + chuỗi bảo mật thật (đọc của người khác vẫn 403 trước cache).
  50f372a (2) Trang chủ GV: chạm cột/nhãn biểu đồ tiến độ → bảng: số sinh viên, trung bình, xếp hạng, công thức
  (derived.teacher_course_overview: trung bình tiến độ từng sinh viên), số tổng từ class-insights + danh sách bài.
- Danh sách làm nóng (mặc định, không đổi): 13698 Mẫu Thiết kế CTK47, 12534 Nhập môn CNTT CTK49A,
  12918 OOPCTK49A, 13429 DATN-K46.
- Test: mvn 330/0/0/1; flutter analyze sạch; flutter test 356/356.
- APK real đang cài trên điện thoại: SHA-256 2c808aa34af339481e39f271dc289c3d31e3d8e652f9a48e5a9a3d80c9ac796c.
  Trước: prev-5033cc1d\ (CHI TIẾT); bản an toàn: prev-d33fc668\.
- Máy chủ khởi động lại 12:36; sau đó tắt hẳn, khởi động lại 13/11 (Start-Demo -PhysicalDevice: SẴN SÀNG, APK 2c808aa3 = bản real, app đã mở; làm nóng đang chạy).
- Kiểm trên điện thoại: SV 2212472 đường demo đúng (GPA 2,30; Desktop K48 Đỏ 80/100; Lập lại → 3 việc quá hạn;
  Học vụ 2,30/6,47/135; Mô phỏng B → 2,36; Rèn luyện 72,4; Back giữ phiên). GV ngaptt: tab Phân tích 3 khóa demo hiện
  đủ ngay lần đọc màn hình đầu (≤ 2,5 s gồm 2,4 s của chính lần đọc; trước sửa ~12 s đến > 30 s). DATN-K46: 1 hoạt động
  có chấm điểm, 93/93 sinh viên hoàn thành → 100,0%, cao nhất trong 17 khóa. Nút mở phân tích đúng; Back giữ phiên.
- Ảnh: D:\DLU-LMS\RealData\screens\phone\giang-vien\.

NEXT_ACTION: owner đăng xuất ngaptt; 13:40–13:50 giai đoạn B prompt CHỐT (agent chưa có nội dung); 13:50 đăng nhập 2212472.
NEXT_ACTION_IS_MUTATING: no.

## DO_NOT_REPEAT
- Không làm lại REAL-DATA-1/2, không import lại, không chép dữ liệu vào repo, không chạy shift_demo_dates lên real. CẤM push.
- Không ghi đè D:\DLU-LMS\RealData\portal\*_bangdiem.csv / _renluyen.csv (2212472, 2212496).
- Nhắc riêng / "Nhắc N SV" chỉ bấm Hủy; không tạo ghi chú/dữ liệu cho sinh viên thật.
- Không quay video. Không đổi cài đặt điện thoại qua adb. Không bật máy ảo.
