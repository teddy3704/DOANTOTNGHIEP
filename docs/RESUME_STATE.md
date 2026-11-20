# RESUME_STATE — checkpoint hiện tại (thay nguyên file mỗi lần cập nhật)

Cập nhật: 2026-11-21 ~03:25 (+07) · Branch tinh-gon-sau-bao-ve (cục bộ) · Writer: Claude Code
Nguồn việc: prompt owner 20/11 `D:\DLU-LMS\Artifacts\ClaudeCodeSetup\PROMPT_NANG_CAP_DLU_LMS_SAU_GOP_Y_20-11-2026.txt`
(Lớp tôi dạy, nhóm danh sách dài, điểm danh hai nguồn, luồng SV, nghiệm thu). Tài liệu Git dùng bí danh GV-1..GV-4.

## DONE 21/11
- Cụm thử 55499 (D:\DLU-LMS\RealData\pgtest\data, trust, chỉ 127.0.0.1) đã start; có lms_mobile_group_real (bản sao từ CSV).
- `tools/Build-RealV3.ps1` + `database/real/80_teaching_scope.sql` + `database/migrations/2026-11-21_attendance.sql`
  → DB mới `lms_mobile_group_real_v3` trên 55499: 24 GV trong phạm vi, 670 lớp (169 đầy đủ + 501 chỉ ghi danh),
  1.410 phân công, 58.910 ghi danh SV. Báo cáo D:\DLU-LMS\RealData\import-v3-report-*.txt.
- Đối chiếu độc lập (Python đọc CSV gốc, không qua view) = DB v3 cho 4 GV: 70/60/46/109 lớp, lệch 0; phần CNTT 17/24/4/22
  = view gốc teacher_course_overview. Chi tiết cá nhân: D:\DLU-LMS\RealData\doi-chieu-20-11 (ngoài Git).

## NEXT_ACTION
Backend: API Lớp tôi dạy (summary/drill-down, phân trang), support lọc theo lớp ở server, điểm danh (app + LMS chỉ đọc).

## BLOCKED
- 55432 (cụm nhóm): không có credential postgres (không PGPASSFILE/pgpass.conf) → v3 + migration chỉ dựng trên 55499.

## DO_NOT_REPEAT
- Không dùng `-gpu swiftshader_indirect`. Không chạy `dart format .` toàn bộ. `mvn test` không `clean` khi backend chạy.
- Không đăng nhập lặp khi mật khẩu chưa chắc; `Demo-Accounts -Check` trước. DLU_TEST_PASSWORD đặt trong tiến trình.
- PowerShell: biến không phân biệt hoa/thường ($db đè $Db).
