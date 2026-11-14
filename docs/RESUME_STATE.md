# RESUME_STATE — checkpoint hiện tại (thay nguyên file mỗi lần cập nhật)

Cập nhật: 2026-11-15 (+07) · Branch tinh-gon-sau-bao-ve (cục bộ, KHÔNG push) · Writer: Claude Code
Nguồn việc: owner 15/11 "thử trực tiếp trên emulator cũng được, cái tôi cần kết quả, cụ thể" (không cần Vương/Luật thử trên
điện thoại). Báo cáo: docs/BAO_CAO_CAI_TIEN_HOI_DONG.md mục "Thử 6 việc trên máy ảo", docs/BAO_CAO_KIEM_THU.md mục 12.
Luật: dữ liệu cá nhân chỉ ở D:\DLU-LMS\RealData; không gõ/đọc mật khẩu postgres; không sửa demo/dev; không sửa vùng lms; không
gửi nhắc thật; tài liệu Git dùng bí danh SV-A/SV-B/SV-C/GV-A.

## DONE (VERIFIED_DONE, có bằng chứng)
- 6 việc trên máy ảo (tools\Run-SixTasks.ps1, APK 42d651ed, DEMO_MODE): lượt 2–4 = 21 ĐẠT, 0 KHÔNG ĐẠT, 3 KHÔNG ÁP DỤNG
  (5 SV, 2 GV); số bấm = thiết kế; điểm cần đạt có bài đã chấm đã kiểm (45,8%, tính lại 45,85%). Lượt 1 hỏng do runner, giữ lịch sử.
  Bằng chứng: D:\DLU-LMS\RealData\sau-viec\sau-viec-{1,2}-15-11, -3-15-11-co-diem, -4-15-11-co-diem-duong.
- 14/11: runner e2e-3, Test-DbCheck 10/10; tài khoản 2.930/2.930 (tệp local, DEMO_MODE), API 2.930/2.930; gate mvn 393
  (392/0/1 bỏ qua), flutter 430/430 ×2, analyze sạch; E2E nt1/nt2/nt3 7/7 ×3 trên APK 42d651ed (commit 286c78c).

## IN_PROGRESS
- Không có.

## BLOCKED
- BLOCKED: thiếu credential quản trị PostgreSQL cho thao tác tạo lms_mobile_group_real_v2 và bảng app.user_accounts trên 55432.
  Gỡ: owner chạy `.\tools\Set-PgAdminCredential.ps1` (một lần, ô ẩn). Sau đó agent chạy `.\tools\Complete-AdminSteps.ps1 -NonInteractive`.
- Thử với người dùng mới (chỗ khựng lại, chữ khó hiểu): cần người; điện thoại thật: owner bỏ yêu cầu 15/11.

## NEXT_ACTION
Khi có %APPDATA%\postgresql\pgpass.conf: `.\tools\Complete-AdminSteps.ps1 -NonInteractive` → nếu Test-RealV2 đạt 19/19:
`.\tools\Demo-Accounts.ps1 -Init -Store Table` (DEMO_MODE=on, DLU_TEST_PASSWORD, DEMO_PASSWORD_POLICY=local-test) trên DB chọn,
`$env:DEMO_MODE='on'; .\tools\Start-Demo.ps1 -Database real_v2`, chạy 3 lượt Run-E2E -Screens và Run-SixTasks, cập nhật tài liệu.
NEXT_ACTION_IS_MUTATING: yes (chỉ khi có credential).

## Trạng thái máy
PostgreSQL 55432 chạy (cửa sổ "DLU Demo - PostgreSQL"); backend, máy ảo, daemon build, cụm sao chép 55499: tắt.

## DO_NOT_REPEAT
- Không dùng `-gpu swiftshader_indirect`. Ảnh trùng/trắng → Stop-Demo -KeepPostgres rồi Start-Demo.
- Biến môi trường không giữ giữa các lần gọi shell: đặt DLU_TEST_PASSWORD (và DEMO_MODE trước Start-Demo) trong cùng lệnh.
- Mỗi lượt Run-E2E ~4 phút, Run-SixTasks -IncludeOthers ~8 phút: chạy nền, -RunLabel mới (runner từ chối thư mục trùng).
- SV không có bảng điểm Portal: dòng tổng học kỳ chung nút với ghi chú (đừng neo `^` khi tìm). GPA giả định chỉ có cho SV có bảng điểm.
- Không chạy `dart format .` toàn bộ. `mvn clean test` xóa JAR: dùng Test-Backend -Package trước Demo-Accounts.
- Demo-Accounts -Init lần 2 chỉ thêm người thiếu (giữ hash đúng); không cần chạy lại khi Check báo 2.930/2.930.
