# RESUME_STATE — checkpoint hiện tại (thay nguyên file mỗi lần cập nhật)

Cập nhật: 2026-11-14 chiều (+07) · Branch tinh-gon-sau-bao-ve (cục bộ, KHÔNG push) · Writer: Claude Code
Nguồn việc: "HOÀN THIỆN VÀ NGHIỆM THU TRỌN ĐỢT TRƯỚC 17/11/2026" + đính chính tài khoản. Báo cáo: docs/BAO_CAO_HOAN_THIEN_THU3.md.
Luật: dữ liệu cá nhân chỉ ở D:\DLU-LMS\RealData; không gõ/đọc mật khẩu postgres; không sửa demo/dev; không sửa vùng lms; không
gửi nhắc thật; tài liệu Git dùng bí danh SV-A/SV-B/SV-C/GV-A.

## DONE (VERIFIED_DONE, có bằng chứng)
- Runner e2e-3 (tools\Run-E2E.ps1 + e2e\AdbUi.ps1 + e2e\DbCheck.ps1): đối chiếu độc lập, DB/ADB kiểm exit code, ảnh theo lượt,
  phát hiện ảnh trắng/đóng băng; Test-DbCheck 10/10.
- Tài khoản: 2.930/2.930 người dùng hợp lệ có tài khoản (tệp .local\demo-accounts-lms_mobile_group_real.json, DEMO_MODE);
  API 2.930/2.930; giao diện 4 tài khoản (nt1–3 + nt-khac).
- Gate 14/11 chiều: mvn 393 (392/0/1 bỏ qua); flutter 430/430 ×2; analyze sạch.
- E2E nghiệm thu nt1/nt2/nt3: 7/7 ×3 trên APK 42d651ed (commit 286c78c).
- Không còn định danh thật trong 599 tệp thuộc Git (quét bằng danh sách từ DB local).

## IN_PROGRESS
- Không có.

## BLOCKED
- BLOCKED: thiếu credential quản trị PostgreSQL cho thao tác tạo lms_mobile_group_real_v2 và bảng app.user_accounts trên 55432.
  Gỡ: owner chạy `.\tools\Set-PgAdminCredential.ps1` (một lần, ô ẩn). Sau đó agent chạy `.\tools\Complete-AdminSteps.ps1 -NonInteractive`.
- Điện thoại thật; Vương/Luật thử: cần người.

## NEXT_ACTION
Khi có %APPDATA%\postgresql\pgpass.conf: `.\tools\Complete-AdminSteps.ps1 -NonInteractive` → nếu Test-RealV2 đạt 19/19:
`.\tools\Demo-Accounts.ps1 -Init -Store Table` (DEMO_MODE=on, DLU_TEST_PASSWORD, DEMO_PASSWORD_POLICY=local-test) trên DB chọn,
`$env:DEMO_MODE='on'; .\tools\Start-Demo.ps1 -Database real_v2`, chạy 3 lượt Run-E2E -Screens, cập nhật tài liệu.
NEXT_ACTION_IS_MUTATING: yes (chỉ khi có credential).

## Trạng thái máy
PostgreSQL 55432 chạy (cửa sổ "DLU Demo - PostgreSQL"); backend, máy ảo, daemon build, cụm sao chép 55499: tắt.

## DO_NOT_REPEAT
- Không dùng `-gpu swiftshader_indirect`. Ảnh trùng/trắng → Stop-Demo -KeepPostgres rồi Start-Demo.
- Biến môi trường không giữ giữa các lần gọi shell: đặt DLU_TEST_PASSWORD (và DEMO_MODE trước Start-Demo) trong cùng lệnh.
- Mỗi lượt Run-E2E ~4 phút: một lệnh mỗi lượt; -RunLabel mới (thư mục cũ không bị ghi đè, runner từ chối trùng).
- Không chạy `dart format .` toàn bộ. `mvn clean test` xóa JAR: dùng Test-Backend -Package trước Demo-Accounts.
- Demo-Accounts -Init lần 2 chỉ thêm người thiếu (giữ hash đúng); không cần chạy lại khi Check báo 2.930/2.930.
