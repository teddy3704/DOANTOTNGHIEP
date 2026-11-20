# RESUME_STATE — checkpoint hiện tại (thay nguyên file mỗi lần cập nhật)

Cập nhật: 2026-11-21 ~05:45 (+07) · Branch tinh-gon-sau-bao-ve (cục bộ, KHÔNG push) · Writer: Claude Code
Nguồn việc: prompt owner 20/11 `D:\DLU-LMS\Artifacts\ClaudeCodeSetup\PROMPT_NANG_CAP_DLU_LMS_SAU_GOP_Y_20-11-2026.txt`.
Tài liệu hiện hành: BAO_CAO_SAU_GOP_Y_20-11, NGHIEM_THU_21-11, BAN_DO_NGUON_DU_LIEU, HUONG_DAN_DIEM_DANH_VA_HANH_TRINH.

## DONE 21/11 (có bằng chứng)
- DB `lms_mobile_group_real_v3` (cụm thử 55499): phân công + ghi danh mọi lớp của 24 GV CNTT; migration điểm danh.
- 4 GV: CSV gốc = DB = API = UI (109/70/46/60, lệch 0).
- Backend: Lớp tôi dạy, support theo lớp, điểm danh hai nguồn. mvn test 408/0/1; V3 IT 5/5.
- App: GV 4–5 tab (Lớp tôi dạy đầu), SV 5 tab, điểm danh. flutter 456/456 x2, analyze sạch (7883eb2).
- APK D:\DLU-LMS\Artifacts\real\dlu-lms-group-v3-7883eb2-D7C4492F.apk (SHA-256 D7C4492F…2415), đã cài emulator-5554.
- E2E Run-E2E-V3 (runner ff8830d): final-r1b 11/11 (+4 GV), final-r2b 7/7, final-r3b 7/7. API W1–W5 + V1 (sau restart backend) PASS.
- Dữ liệu điểm danh thử đã dọn (0 buổi). Emulator đã khôi phục density/font.

## Trạng thái máy
PostgreSQL 55499 (cụm thử) chạy; 55432 không chạy. backend.json → real_v3 (user lms_group_app_test).
Backend 8081 chạy -AttendanceTestData (DEMO_MODE on), log D:\DLU-LMS\Logs\backend-v3-20261121-b.log. Emulator-5554 chạy.

## NEXT_ACTION
Owner xem bàn giao. Tùy chọn: áp dụng v3 lên 55432 (`.\tools\Build-RealV3.ps1 -Port 55432`, cần mật khẩu postgres);
chụp ảnh slide ở chế độ trình chiếu (ảnh hiện có chứa MSSV thật, ngoài Git).

## BLOCKED
- 55432: không có credential postgres → v3/migration chỉ trên 55499.
- Push: không làm (không có quyền trong prompt 20/11).

## DO_NOT_REPEAT
- Không dùng `-gpu swiftshader_indirect`. Không chạy `dart format .` toàn bộ. `mvn test` không `clean` khi backend chạy.
- Không đăng nhập lặp khi mật khẩu chưa chắc; `Demo-Accounts -Check` trước. DLU_TEST_PASSWORD đặt trong tiến trình.
- PowerShell: biến không phân biệt hoa/thường; `Measure` là alias. Bash tool hỏng với heredoc có `\\D`/`'`: ghi script ra file.
- Java text block cắt khoảng trắng cuối dòng. Flutter: không viết `setState(() => _future = …)`.
- Trên 55499, lms_group_app là NOLOGIN: dùng lms_group_app_test. Không ALTER ROLE.
- E2E: ẩn bàn phím trước khi chạm thanh điều hướng; ngưỡng "ảnh trắng" 5 màu.
