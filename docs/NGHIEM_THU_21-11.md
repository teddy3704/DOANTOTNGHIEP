# Ma trận nghiệm thu 21/11/2026 — kết quả thật

Môi trường: DB `lms_mobile_group_real_v3` (cụm thử 55499, D:), backend 8081 profile real, DEMO_MODE on, `-AttendanceTestData`;
emulator-5554 (Pixel, 1080×2400, 420 dpi ≈ 411 dp); APK `dlu-lms-group-v3-7883eb2-D7C4492F.apk`
SHA-256 `D7C4492FF0A7F6CE72F6FCEBE733DB4BF2F72B2FDE3DABF129008B5FA3F62415` (D:\DLU-LMS\Artifacts\real\). Bằng chứng ngoài Git:
`D:\DLU-LMS\RealData\e2e\<lượt>\result.json`, ảnh `D:\DLU-LMS\RealData\screens\v3\<lượt>\` (ảnh có MSSV thật: không đưa vào báo cáo
khi chưa che; dùng chế độ trình chiếu khi chụp cho slide).

## Gate

| Gate | Kết quả | Thời điểm / commit |
| --- | --- | --- |
| `mvn test` (backend) | 408 chạy, 0 lỗi, 1 bỏ qua (có sẵn) | 21/11 ~03:58, sau 6e7b56f |
| `TeachingScopeV3IT` (SQL thật trên v3, quyền lms_group_app) | 5/5 | 21/11 |
| `flutter analyze` | sạch | 7883eb2 |
| `flutter test` bản gọn / bản đầy đủ | 456/456 · 456/456 | 7883eb2 |

## Ma trận

| Mã | Yêu cầu | Kiểm bằng | Kết quả |
| --- | --- | --- | --- |
| A1 | 4 GV: nguồn → DB → API → UI cùng tập lớp | Python đọc CSV gốc; SQL; `Check-TeacherScopeApi.ps1`; E2E A1–A4 (số trên màn = API) | PASS (109/70/46/60, lệch 0) |
| A2 | Lớp không dạy / sửa id trong request | API: classes/students/attendance của lớp GV khác → 403; path GV khác → 403; W5 | PASS |
| A3 | Đồng giảng | IT: lớp ≥ 2 GV, cả hai `teaches`; nhãn "Đồng giảng (n GV)" | PASS |
| A4 | Đỏ ở A / Vàng ở B: lọc A/B/tất cả | unit + widget + IT dữ liệu thật + E2E G4 | PASS |
| A5 | Trùng tên khác kỳ, nhiều lớp cùng môn, nhiều phương thức ghi danh, metadata NULL | unit (nhóm theo mã, không ghép theo tên), IT (1 dòng/SV dù 2 phương thức, tổng nhóm = tổng, "Chưa xác định") | PASS |
| B1 | Tạo buổi đúng lớp, 4 trạng thái, lưu, mở lại app, khởi động lại backend | E2E G2/G3/G5; API V1 sau restart | PASS |
| B2 | Hủy, mất mạng, retry hai lần, xung đột, chưa ghi nhận, buổi hủy, roster đổi | widget (mất mạng giữ thay đổi + cùng requestId; xung đột; rời màn); IT (hủy không tính, sửa sau chốt có lý do + audit); API W1–W4; roster: ảnh chụp + cảnh báo trôi | PASS (trôi roster: chỉ kiểm bằng code/IT, không có thay đổi ghi danh thật để tái hiện) |
| B3 | SV chỉ xem bản thân; GV khác không đọc/ghi; LMS chỉ đọc | API 403 (S2, W5); không có endpoint ghi LMS | PASS |
| B4 | LMS thật có buổi? | Bản xuất không có bảng buổi → hiển thị "Điểm chuyên cần từ LMS"/"chưa có dữ liệu" | PASS (trạng thái trống trung thực) |
| B5 | Dữ liệu thử có nhãn trong mô hình, loại khỏi số thật, dọn có kiểm soát | `is_test` + cấu hình; IT: chế độ thật không thấy buổi thử; `Remove-AttendanceTestData.ps1` (đã dọn, còn 0) | PASS |
| C1 | 360–412 dp, chữ 1,3–1,5 | widget 360 dp × 1,0/1,5 (Lớp tôi dạy) và 1,0/1,3 (ghi nhận); emulator 360 dp × 1,3 (ảnh `small-360dp-1.3`) | PASS (không tràn, nút Lưu/Chốt luôn hiện) |
| C2 | Lọc/tìm/đổi nhóm/quay lại/đổi tài khoản không stale | widget (phản hồi cũ bị bỏ); shell mới mỗi lần đăng nhập; E2E đổi 4 tài khoản liên tiếp | PASS |
| C3 | Phân trang thật | máy chủ offset/limit; widget kiểm offset=30/50 | PASS |
| C4 | Luồng SV/GV trên bản gọn mặc định | E2E 3 lượt | PASS |

## E2E (Run-E2E-V3.ps1, cùng APK D7C4492F, runner ff8830d)

| Lượt | Bắt đầu | GV hành trình | Kết quả |
| --- | --- | --- | --- |
| final-r1b | 21/11 05:13 | GV-1 (+ A1–A4 cả 4 GV) | 11/11 PASS |
| final-r2b | 21/11 05:20 | GV-2 | 7/7 PASS |
| final-r3b | 21/11 05:24 | GV-4 | 7/7 PASS |

Các lượt thử trước (v3-try1..3, v3-run1..4, final-r1/r2) có FAIL do runner và 2 lỗi app thật (mục 7 báo cáo); giữ trong
`D:\DLU-LMS\RealData\e2e\` làm lịch sử. Kiểm UI mẫu: 4 GV + 3 SV (SV lấy từ danh sách buổi). Kiểm toàn tập 2.930 tài khoản bằng
`Demo-Accounts -Check` (hash), không bằng UI.

## Hiệu năng (phương pháp)

API: `tools\e2e\Measure-ClassApis.ps1`, Stopwatch ở máy khách quanh HTTP trên loopback, 3 lần; lần 1 có thể MISS. Không đặt SLA.

| API | Lần đầu | Lần sau (cache) | Kích thước |
| --- | --- | --- | --- |
| support cũ (tải hết), GV nhiều SV nhất | (đã làm nóng: HIT 71 ms) | ≤ 117 ms | 1,34 MB |
| support?courseId (1 lớp, 30 dòng) | 2,1–3,1 s (MISS: view giám sát) | ≤ 9 ms | 144–269 KB |
| classes/summary | ≤ 145 ms | ≤ 7 ms | 2,3–3,5 KB |
| classes (30 lớp) | 68–134 ms | ≤ 5 ms | 11–12 KB |
| classes/{id}/students (50) | 0,66–0,95 s | ≤ 13 ms | 10–11 KB |

UI (E2E, gồm cả thời gian dump uiautomator ~2–4 s mỗi lần chờ, nên là cận trên): đăng nhập → Lớp tôi dạy 5,0–5,5 s; mở chi tiết lớp
2,4 s; mở điểm danh lớp 4,5 s; lưu nháp 4,6 s. Truy vấn: "Lớp tôi dạy" 1 truy vấn danh sách + 1 truy vấn đếm SV duy nhất; trang SV
3 truy vấn; không vòng lặp theo lớp (support theo lớp chỉ tải đúng một lớp).
