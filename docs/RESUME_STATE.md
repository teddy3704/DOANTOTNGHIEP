# RESUME_STATE — checkpoint hiện tại (thay nguyên file mỗi lần cập nhật)

Cập nhật: 2026-11-21 ~04:40 (+07) · Branch tinh-gon-sau-bao-ve (cục bộ, không push) · Writer: Claude Code
Nguồn việc: prompt owner 20/11 `D:\DLU-LMS\Artifacts\ClaudeCodeSetup\PROMPT_NANG_CAP_DLU_LMS_SAU_GOP_Y_20-11-2026.txt`
(Lớp tôi dạy, nhóm danh sách dài, điểm danh hai nguồn, luồng SV, nghiệm thu). Tài liệu Git dùng bí danh GV-1..GV-4.

## DONE 21/11 (có bằng chứng)
- DB mới `lms_mobile_group_real_v3` trên cụm thử 55499 (D:\DLU-LMS\RealData\pgtest\data, trust, 127.0.0.1):
  `tools/Build-RealV3.ps1` = pg_dump real (chỉ đọc) + `database/real/80_teaching_scope.sql` + migration điểm danh.
  24 GV trong phạm vi, 670 lớp (169 đủ dữ liệu + 501 chỉ ghi danh), 1.410 phân công, 58.910 ghi danh SV.
- Đối chiếu 4 GV: Python đọc CSV gốc = DB v3 = API (Check-TeacherScopeApi.ps1): 70/60/46/109 lớp, lệch 0, không trùng;
  sửa id lớp / path GV khác → 403. Chi tiết cá nhân: D:\DLU-LMS\RealData\doi-chieu-20-11 (ngoài Git).
- Backend 6e7b56f: API Lớp tôi dạy, support lọc theo lớp ở server, điểm danh (app + LMS chỉ đọc). mvn test 408/0/1.
  TeachingScopeV3IT 5/5 trên v3 dưới quyền runtime (có SV khác mức ở hai lớp trong dữ liệu thật: lọc đúng mức lớp).
- App 6f99bf8: GV 5 tab (Lớp tôi dạy đầu), SV 5 tab (Học phần, Việc cần làm), điểm danh. flutter 453/453 x2, analyze sạch.
- Tài khoản thử v3: `.local\demo-accounts-lms_mobile_group_real_v3.json` 2.930/2.930 hash khớp (DLU_TEST_PASSWORD trong tiến trình).

## Trạng thái máy
PostgreSQL 55499 (cụm thử) chạy; 55432 KHÔNG chạy. backend.json → real_v3 (user lms_group_app_test trên 55499).
Backend 8081 (DEMO_MODE on, -AttendanceTestData) trong cửa sổ riêng; log D:\DLU-LMS\Logs\backend-v3-20261121.log.
Emulator-5554 đã boot, adb reverse 8081.

## NEXT_ACTION
Build APK (frontend) → cài emulator → E2E mới (tools/Run-E2E-V3.ps1) 3 lượt + 4 GV → tài liệu bàn giao.

## BLOCKED
- 55432: không có credential postgres (không PGPASSFILE/pgpass.conf) → v3/migration chỉ trên 55499. Owner áp dụng:
  `.\tools\Build-RealV3.ps1 -Port 55432` (gõ mật khẩu postgres) hoặc giữ demo trên 55499.

## DO_NOT_REPEAT
- Không dùng `-gpu swiftshader_indirect`. Không chạy `dart format .` toàn bộ. `mvn test` không `clean` khi backend chạy.
- Không đăng nhập lặp khi mật khẩu chưa chắc; `Demo-Accounts -Check` trước. DLU_TEST_PASSWORD đặt trong tiến trình.
- PowerShell: biến không phân biệt hoa/thường ($db đè $Db). Bash tool hỏng với heredoc có `\\D`/`'`: ghi script ra file.
- Java text block cắt khoảng trắng cuối dòng: nối SQL bằng " AND " rõ ràng.
- Trên 55499, lms_group_app là NOLOGIN: dùng lms_group_app_test (thành viên kế thừa). Không ALTER ROLE.
