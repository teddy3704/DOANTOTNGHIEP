# Báo cáo cải tiến sau góp ý GVHD 20/11/2026 (thực hiện 21/11/2026)

Tài liệu hiện hành. Bí danh GV-1..GV-4; không có tên đăng nhập/MSSV. Liên quan:
[`BAN_DO_NGUON_DU_LIEU.md`](BAN_DO_NGUON_DU_LIEU.md) · [`NGHIEM_THU_21-11.md`](NGHIEM_THU_21-11.md) ·
[`HUONG_DAN_DIEM_DANH_VA_HANH_TRINH.md`](HUONG_DAN_DIEM_DANH_VA_HANH_TRINH.md).
Các tài liệu 17/11 trở về trước (CHAY_DEMO_TOI_17-11, THAY_DOI_SO_VOI_LAN_TRUOC, …) là lịch sử.

## 1. Vấn đề → thay đổi → bằng chứng → giới hạn

| # | Vấn đề (góp ý / kiểm tra) | Thay đổi | Bằng chứng | Giới hạn |
| --- | --- | --- | --- | --- |
| 1 | GV không có điểm vào "Lớp tôi dạy"; số lớp của GV chỉ trong 173 lớp CNTT dù nguồn có nhiều hơn | `80_teaching_scope.sql` nạp phân công + ghi danh mọi lớp của GV CNTT (DB `real_v3`); tab đầu "Lớp tôi dạy" | 4 GV: CSV gốc = DB = API = UI (109/70/46/60, lệch 0); E2E A1–A4 | 501 lớp ngoài CNTT chỉ có ghi danh (bản xuất không có bài tập/điểm của chúng) |
| 2 | "Cần hỗ trợ" lọc học phần B vẫn hiện mức/lý do của A; tiêu đề tính toàn bộ | Máy chủ chiếu dòng về đúng lớp (`?courseId`), tổng theo phạm vi, phân trang; app chiếu dòng kể cả với máy chủ cũ; ghi "mức của riêng học phần" / "mức tổng hợp xuyên học phần" | `SupportCourseScopeTest` (Đỏ A/Vàng B), V3 IT trên dữ liệu thật (có SV khác mức ở 2 lớp: đúng), E2E G4 | Dữ liệu chỉ có tín hiệu nộp bài (như trước) |
| 3 | Danh sách dài dồn một chỗ | Nhóm thu gọn (học kỳ / mã môn), chạm mới tải lớp (30/trang, máy chủ), SV của lớp 50/trang, nhóm Khóa tuyển/Ngành theo từng SV; tìm có debounce, bỏ phản hồi cũ | widget test (debounce, phản hồi cũ, trang), IT (trang không trùng, tổng nhóm = tổng) | Khóa tuyển/ngành không có trong bản xuất → "Chưa xác định" (vẫn trong tổng) |
| 4 | Số tổng không kiểm được | Bấm số tổng → bảng thành phần (lớp đủ dữ liệu + chỉ ghi danh, lượt vs người, theo nhóm) | widget test, E2E G1 (số trên màn = API) | — |
| 5 | Không có điểm danh | Hai nguồn: LMS chỉ đọc (chỉ có điểm chuyên cần → nói rõ) + buổi trên app (migration riêng, nháp/chốt/hủy, mặc định Chưa ghi nhận, requestId, version, audit, cờ dữ liệu thử) | IT runtime role, API W1–W5/V1, E2E G2–G3, S2 | Không có buổi LMS thật trong bản xuất; app không ghi lên Moodle |
| 6 | SV phải vào Cá nhân → Tiện ích để thấy Học phần / Việc cần làm | 5 tab: Tổng quan · Học phần (theo học kỳ) · Việc cần làm · Điểm cần đạt · GPA dự kiến; Cá nhân thành nút trên thanh tiêu đề; chi tiết học phần có điểm danh của mình | widget test, E2E S1–S2 | — |
| 7 | Lỗi phát hiện khi chạy thật (21/11) | Tạo buổi không mở màn ghi nhận (setState trả Future) → sửa + test; lớp chỉ có ghi danh làm tab Cần hỗ trợ gọi API 403 → chỉ áp phạm vi khi lớp có trong danh sách | test mới; E2E 3 lượt sau sửa | — |
| 8 | README ghi "dữ liệu mẫu" | README tách rõ LMS thật / bản mẫu / Portal mô phỏng / suy dẫn | README | — |

## 2. API mới (tất cả dưới `/api/v1`, JWT; path id = principal)

| Phương thức | Đường dẫn | Ghi chú |
| --- | --- | --- |
| GET | `/dev/teachers/{t}/classes/summary?groupBy=term\|subject&term=&q=` | tổng của cả tập lọc, nhóm, chip học kỳ |
| GET | `/dev/teachers/{t}/classes?groupBy&group&term&q&offset&limit≤100` | thứ tự ổn định (ngày bắt đầu giảm, id) |
| GET | `/dev/teachers/{t}/classes/{c}` | chi tiết lớp + điểm chuyên cần LMS |
| GET | `/dev/teachers/{t}/classes/{c}/students?groupBy=cohort\|major&group&q&offset&limit` | roster, nhóm theo từng SV |
| GET | `/dev/teachers/{t}/support?courseId&level&q&offset&limit` | không tham số = phản hồi cũ |
| GET | `/dev/teachers/{t}/classes/{c}/attendance` | `lms` (chỉ đọc) + `app` (buổi, thống kê) |
| POST | `/dev/teachers/{t}/classes/{c}/attendance/sessions` | `{requestId, date, startTime?, title?}` |
| GET | `/dev/teachers/{t}/attendance/sessions/{s}?q&status&offset&limit` | đếm, trôi danh sách lớp |
| PUT | `/dev/teachers/{t}/attendance/sessions/{s}/marks` | `{requestId, version, marks[], reason?}` (lý do bắt buộc khi đã chốt) |
| POST | `…/sessions/{s}/bulk` · `/finalize` · `/cancel` | `{requestId, version, …}`; 409 VERSION_CONFLICT / UNMARKED_REMAINING / NOT_DRAFT |
| GET | `…/sessions/{s}/audit` | ai (Bạn/GV khác), lúc, hành động, lý do, trước→sau |
| GET | `/dev/students/{u}/attendance` | chỉ của chính SV, buổi đã chốt |

Lỗi: 403 `NOT_YOUR_CLASS`, 409 có `code`; lỗi SQL không bị đổi thành rỗng/0.

## 3. Schema / migration

- `database/real/80_teaching_scope.sql` (guard: chỉ `lms_mobile_group_real_v3`): `realimport.scope_courses/teaching/roster/users`,
  view `derived.teaching_courses`, `derived.class_roster`, `derived.teaching_assignments`. Không sửa `lms.*`.
- `database/migrations/2026-11-21_attendance.sql` (+ `_rollback.sql`, từ chối nếu có buổi thật): `app.attendance_sessions`
  (request_id UNIQUE, version, status, is_test, timezone), `app.attendance_records` (PK session+user, status NULL = chưa ghi nhận),
  `app.attendance_audit`, `app.attendance_requests`. Runtime role: SELECT/INSERT/UPDATE, không DELETE. Không tự chạy khi khởi động.

## 4. Chạy lại / quay về

```powershell
# dựng lại DB v3 trên cụm thử 55499 (chỉ DROP đúng _v3; nguồn real chỉ đọc)
.\tools\Build-RealV3.ps1 -Recreate
$env:DEMO_MODE='on'; $env:DEMO_PASSWORD_POLICY='local-test'; $env:DLU_TEST_PASSWORD='<mật khẩu thử>'
.\tools\Set-LocalBackendDatabase.ps1 -Target real_v3; .\tools\Demo-Accounts.ps1 -Init -Store File
.\tools\Start-Demo.ps1 -Database real_v3 -AttendanceTestData -Apk D:\DLU-LMS\Artifacts\real\dlu-lms-group-v3-7883eb2-D7C4492F.apk
.\tools\Run-E2E-V3.ps1 -AllTeachers                               # E2E; dọn dữ liệu thử:
.\tools\Remove-AttendanceTestData.ps1 -Apply
# quay về bản ổn định 17/11: backend.json về real (55432) và APK cũ
.\tools\Set-LocalBackendDatabase.ps1 -Target real
```

Áp dụng lên cụm nhóm 55432 (owner, cần mật khẩu postgres): `.\tools\Build-RealV3.ps1 -Port 55432` — chưa làm (không có credential).
Commit cũ ổn định: `d260552` (17/11).
