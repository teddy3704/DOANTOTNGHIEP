# Kịch bản phản biện ngắn (khoảng 8 phút) — 23/11/2026

Chuẩn bị: `tools\Start-Demo.ps1 -Database real_v3 -AttendanceTestData` (PostgreSQL 55499 tách rời, backend, emulator,
`adb reverse`). Kiểm `/api/v1/health` = UP/CONNECTED. Dữ liệu: bản xuất Moodle 11/2026 (không phải đồng bộ trực tiếp);
điểm danh tạo trong buổi trình bày là **dữ liệu thử** (is_test), dọn bằng `tools\Remove-AttendanceTestData.ps1 -Apply`.

## 1. Sinh viên giải quyết một việc từ đầu đến cuối (2 phút)

1. Đăng nhập SV → **Việc cần làm** → chọn một bài tập chưa nộp (thấy trạng thái, hạn).
2. **Thêm vào kế hoạch** → chọn *Ngày mai*, *60 phút*, ghi chú → *Thêm vào kế hoạch* → *Xem*.
3. Kế hoạch tuần mở đúng ngày: dòng "Bạn thêm", "Hạn LMS: …". Bấm lại *Thêm vào kế hoạch* cùng ngày → app báo đã có;
   ngày khác → hỏi "Thêm buổi nữa?" (chống trùng).
4. Từ mục kế hoạch → **Học tập trung** → bấm Back giữa chừng → app hỏi (*Tiếp tục học / Kết thúc và lưu / Rời màn hình*).
   Rời màn, mở lại: phiên tiếp tục đúng thời gian.
5. Tick mục kế hoạch = **đã học**; dòng LMS vẫn "Hạn LMS" cho tới khi nộp trên LMS (*Mở trên LMS*). Hai trạng thái khác nhau.

## 2. Giảng viên xử lý một lớp và một buổi điểm danh (3 phút)

1. Đăng nhập GV → **Lớp tôi dạy** → biểu tượng **So sánh tiến độ các lớp**: chọn học kỳ; mỗi lớp có "n/N SV có số liệu",
   lớp < 50% SV có số liệu ở nhóm riêng, lớp chỉ ghi danh không có con số. Chạm một lớp → chi tiết lớp.
2. Chi tiết lớp → **Sinh viên cần hỗ trợ** (đúng lớp) → chạm SV: từng lý do kèm điểm cộng (giải thích ở mục 4).
3. Chi tiết lớp → **Điểm danh** → *Tạo buổi* → ghi 4 trạng thái → *Lưu nháp* → *Chốt* (app nói rõ "Chưa ghi nhận" không
   thành vắng) → sửa một SV sau chốt (bắt buộc lý do) → *Lịch sử* thấy trước/sau.

## 3. Một tình huống lỗi/xung đột được xử lý đúng (1,5 phút)

Hai thiết bị cùng một buổi (emulator + `tools\e2e` gọi API như thiết bị B, hoặc hai emulator):
A sửa SV X (chưa lưu) → B lưu X = Vắng → A đổi bộ lọc (nhận version mới; dòng X hiện "Nơi khác vừa lưu: Vắng") → A lưu.
Kết quả: **không ghi đè**; hộp thoại liệt kê X, mặc định giữ kết quả của B; các thay đổi khác của A vẫn được lưu.
Mất mạng khi lưu: "Chưa lưu: n thay đổi", không báo thành công; thử lại không tạo bản ghi trùng (cùng requestId).
Bằng chứng tự động: `frontend/test/attendance_conflict_test.dart`, `TeachingScopeV3IT.twoDevicesNeverOverwriteEachOtherSilently`.

## 4. Một chỉ số được giải thích và đối chiếu (1,5 phút)

"Điểm theo dõi" của một SV ở Cần hỗ trợ: là **quy tắc cộng điểm**, không phải mô hình AI (bảng ở `BANG_CHI_SO_23-11.md`).
Ví dụ đọc trên màn: "3 bài quá hạn (≥3 bài) +30", "Tiến độ (theo hoạt động có chấm điểm) 25% (dưới 30%) +25", … tổng ≥ 60 →
Cần hỗ trợ. Đối chiếu: cùng SV, cùng lớp trong `derived.teacher_student_monitoring` (cột `overdue_tasks`, `progress`, …);
cộng lại đúng số trên màn. Giới hạn nói thẳng: bản xuất không có nhật ký truy cập, nên "ngày không hoạt động" = ngày chưa
nộp bài/làm bài kiểm tra.

## Câu hỏi có thể gặp

- *Dữ liệu có trực tiếp không?* Không: bản xuất 11/2026; app ghi "dữ liệu LMS (bản xuất) đến 12/11/2026".
- *1.018 SV thiếu MSSV?* 1.018 **tài khoản**, 187 là tài khoản giảng dạy; ≤ 831 có thể là SV (KIEM_TOAN mục 3).
- *Sẵn sàng vận hành?* Đã nghiệm thu cục bộ; vận hành thật cần máy chủ HTTPS, đăng nhập chính thức, khóa ký phát hành
  (BAN_CAI_VA_KET_NOI.md).
